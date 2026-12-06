// [Alien pure view (ts) | 684 fns, 0 structs | 0 effectful]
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Builds a list of `n` `0` (`any`) gradual-type tags. */
export function xaTypMkZeros(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaTypMkZeros((n - 1n), cons(0n, acc));
  }
}

/** Returns the tail (result-producing) expression of a `progn`/`let`/clause body list. */
export function xaTypLastExpr(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaTypLastExpr(tail(xs));
  }
}

/** Lattice join of two gradual types: ignores unreachable `"__err__"` branches and widens mismatches to `0` (`any`). */
export function xaTypJoin2(acc: unknown, val: unknown): unknown {
  if (al_equal(val, "__err__")) {
    return acc;
  } else if (al_equal(val, 0n)) {
    return 0n;
  } else if ((acc === null)) {
    return val;
  } else if (al_equal(acc, val)) {
    return acc;
  } else {
    return 0n;
  }
}

/** Tests whether a mono-pass descriptor is one of the four numeric scalars (`1` is `i64`). */
export function xaTypNumBaseMonoP(d: unknown): unknown {
  return (al_equal(d, 1n) || (al_equal(d, "int") || (al_equal(d, "num") || al_equal(d, "f64"))));
}

/**
 * Mono-pass result type of a 2-argument `+`/`-`/`*`/`/`: keeps the legacy `f64 x f64 -> f64` and
 * `otherwise gradual` rules untouched, and adds the exact lattice once an `int` or `num` operand appears
 * (`i64 x int -> int`, `int x f64 -> num`, `num x anything-numeric -> num`), so an inexact result never
 * reaches an `i64`, `int` or `f64` slot unchecked.
 */
export function xaTypNumResMono(a: unknown, b: unknown): unknown {
  if ((al_equal(a, "f64") && al_equal(b, "f64"))) {
    return "f64";
  } else if (((al_truthy(xaTypNumBaseMonoP(a)) ? xaTypNumBaseMonoP(b) : null) === null)) {
    return 0n;
  } else if (((xaStrIn(a, "int", "num") === null) && (xaStrIn(b, "int", "num") === null))) {
    return 0n;
  } else if (((al_equal(a, 1n) || al_equal(a, "int")) && (al_equal(b, 1n) || al_equal(b, "int")))) {
    return "int";
  } else {
    return "num";
  }
}

/**
 * Mono descriptor of an integer literal in Pass A, matching the generic checker's `xa-gtyp-int-lit-type`: a
 * 61-bit fixnum is `i64` (`1`); a BigInt still inside the signed 64-bit range stays gradual (`0`), because raw
 * `i64` struct fields, `i64-vec` slots and the 64-bit builtins legitimately take one (the `allowbig` codegen
 * path); anything wider is the exact `int`, whose `"int"` runtime guards AIR lowering now emits.
 */
export function xaTypIntLitType(x: unknown): unknown {
  if (al_truthy(xaFixnumFits(x))) {
    return 1n;
  } else if (((x >= -9223372036854775808n) && (x <= 9223372036854775807n))) {
    return 0n;
  } else {
    return "int";
  }
}

export function xaTypQuoteType(qv: unknown): unknown {
  if ((qv === null)) {
    return 0n;
  } else if (al_eq(qv, true)) {
    return "bool";
  } else if (f64p(qv)) {
    return "f64";
  } else if (numberp(qv)) {
    return xaTypIntLitType(qv);
  } else if (stringp(qv)) {
    return "str";
  } else if (symbolp(qv)) {
    return "sym";
  } else if (pairp(qv)) {
    if ((symbolp(head(qv)) && al_equal(al_str(head(qv)), "__xa_vec_lit"))) {
      return "vec";
    } else {
      return "pair";
    }
  } else if (vecp(qv)) {
    return "vec";
  } else {
    return 0n;
  }
}

/** Queues short-circuit operands that must have the selected truth value. */
export function xaTypF64PushTests(tests: unknown, truth: unknown, stk: unknown): unknown {
  if (pairp(tests)) {
    return xaTypF64PushTests(tail(tests), truth, cons(cons(head(tests), truth), stk));
  } else {
    return stk;
  }
}

/**
 * Names the scalar type a 1-argument numeric predicate proves about its argument, or `nil` for every other
 * builtin: `f64p` proves `f64`, `integerp` proves the exact `int`, and `fixnump` proves the 61-bit `i64`.
 */
export function xaTypScalarPredTarget(name: unknown): unknown {
  if (al_equal(name, "f64p")) {
    return "f64";
  } else if (al_equal(name, "integerp")) {
    return "int";
  } else if (al_equal(name, "fixnump")) {
    return "i64";
  } else {
    return null;
  }
}

/** Collects `(local . proved-scalar-type)` facts from unshadowed `f64p` / `integerp` / `fixnump` calls along a test path. */
export function xaTypF64TestVars(stk: unknown, env: unknown, funs: unknown, mset: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const test = head(head(stk));
    const truth = tail(head(stk));
    const rem = tail(stk);
    if ((pairp(test) && symbolp(head(test)))) {
      const hn = al_str(head(test));
      const args = tail(test);
      if (((al_truthy(truth) && al_equal(hn, "and")) || ((truth === null) && al_equal(hn, "or")))) {
        return xaTypF64TestVars(xaTypF64PushTests(args, truth, rem), env, funs, mset, acc);
      } else if ((pairp(args) && (tail(args) === null))) {
        const name = xaBiName(hn);
        const isnot = al_equal(name, "not");
        const tgt = ((al_truthy(truth) && symbolp(head(args))) ? xaTypScalarPredTarget(name) : null);
        if ((!(al_truthy(isnot) || al_truthy(tgt)))) {
          return xaTypF64TestVars(rem, env, funs, mset, acc);
        } else if (((!al_truthy(xaBiAliasP(hn))) &&
          (al_truthy(xaSbHasP(hn, env)) || al_truthy(xaSbHasP(hn, funs))))) {
          return xaTypF64TestVars(rem, env, funs, mset, acc);
        } else if (al_truthy(isnot)) {
          return xaTypF64TestVars(cons(cons(head(args), al_bool((truth === null))), rem), env, funs, mset, acc);
        } else {
          const vn = al_str(head(args));
          return xaTypF64TestVars(rem, env, funs, mset, (
            (al_truthy(xaSbHasP(vn, env)) && (xaSbHasP(vn, mset) === null))
              ? cons(cons(vn, tgt), acc)
              : acc
          ));
        }
      } else {
        return xaTypF64TestVars(rem, env, funs, mset, acc);
      }
    } else {
      return xaTypF64TestVars(rem, env, funs, mset, acc);
    }
  }
}

/**
 * Refined mono descriptor a local of current type `tp` takes once a scalar predicate proving `tgt` holds,
 * or `'dead` when no value of `tp` can satisfy the predicate (making the branch unreachable). `fixnump` and
 * `integerp` accept any numeric or gradual current type, and both keep the narrower side of the lattice.
 * A compound `(or ...)` / `(opt ...)` descriptor is refined, never killed: `(or int str)` under `integerp`
 * narrows to its integer member exactly as `(or f64 str)` under `f64p` narrows to `f64`.
 */
export function xaTypPredRefineOne(tp: unknown, tgt: unknown): unknown {
  if (al_equal(tgt, "f64")) {
    if ((al_equal(tp, 1n) ||
      (stringp(tp) &&
        (!(al_truthy(xaStrIn(tp, "f64", "opt:f64", "float", "any", "__err__", "num", "opt:num"))))))) {
      return sym("dead");
    } else {
      return "f64";
    }
  } else if (al_equal(tgt, "int")) {
    if (al_equal(tp, 1n)) {
      return 1n;
    } else if (((tp === null) || al_equal(tp, 0n))) {
      return "int";
    } else if ((stringp(tp) === null)) {
      return "int";
    } else if (al_truthy(xaStrIn(tp, "int", "num", "opt:int", "opt:num", "any", "__err__"))) {
      return "int";
    } else {
      return sym("dead");
    }
  } else {
    if (al_equal(tp, 1n)) {
      return 1n;
    } else if (((tp === null) || al_equal(tp, 0n))) {
      return 1n;
    } else if ((stringp(tp) === null)) {
      return 1n;
    } else if (al_truthy(xaStrIn(tp, "int", "num", "opt:int", "opt:num", "any", "__err__"))) {
      return 1n;
    } else {
      return sym("dead");
    }
  }
}

/**
 * Refines immutable locals through `(local . proved-type)` facts and returns nil when one of them makes the
 * path unreachable.
 */
export function xaTypF64Refine(vars: unknown, env: unknown): unknown {
  if ((vars === null)) {
    return cons(true, env);
  } else {
    const vn = head(head(vars));
    const tgt = tail(head(vars));
    const nt = xaTypPredRefineOne(xaSbGetVal(vn, env), tgt);
    if (al_eq(nt, sym("dead"))) {
      return null;
    } else {
      return xaTypF64Refine(tail(vars), xaAvlPut(vn, nt, env));
    }
  }
}

/** Extracts `(vnm . struct-name)` from a `match`-generated boxed or raw struct predicate expression, or `nil`. */
export function xaStructMatchTestPair(test: unknown): unknown {
  if ((pairp(test) &&
    symbolp(head(test)) &&
    (al_equal(al_str(head(test)), "__xa_raw_f64_struct_p") ||
      al_equal(al_str(head(test)), "__xa_raw_i64_struct_p")) &&
    al_equal(xaListLen(tail(test)), 3n) &&
    symbolp(nth(1n, test)))) {
    const qtag = nth(3n, test);
    if ((pairp(qtag) &&
      al_equal(head(qtag), sym("quote")) &&
      pairp(tail(qtag)) &&
      symbolp(nth(1n, qtag)))) {
      const qs = al_str(nth(1n, qtag));
      if (((al_len(qs) >= 10n) && al_equal(al_sub(qs, 0n, 9n), "__struct_"))) {
        return cons(al_str(nth(1n, test)), al_sub(qs, 9n, al_len(qs)));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if ((pairp(test) &&
    symbolp(head(test)) &&
    al_equal(al_str(head(test)), "and") &&
    al_equal(xaListLen(tail(test)), 2n))) {
    const p1 = nth(1n, test);
    const p2 = nth(2n, test);
    if ((pairp(p1) &&
      symbolp(head(p1)) &&
      (al_equal(al_str(head(p1)), "__xa_plain_vec_p") || al_equal(al_str(head(p1)), "__xa_b_vecp")) &&
      al_equal(xaListLen(tail(p1)), 1n) &&
      symbolp(nth(1n, p1)) &&
      pairp(p2) &&
      symbolp(head(p2)) &&
      al_equal(al_str(head(p2)), "and") &&
      al_equal(xaListLen(tail(p2)), 2n))) {
      const p2b = nth(2n, p2);
      if ((pairp(p2b) &&
        symbolp(head(p2b)) &&
        al_equal(al_str(head(p2b)), "__xa_b_eq") &&
        al_equal(xaListLen(tail(p2b)), 2n))) {
        const qtag = nth(2n, p2b);
        if ((pairp(qtag) &&
          al_equal(head(qtag), sym("quote")) &&
          pairp(tail(qtag)) &&
          symbolp(nth(1n, qtag)))) {
          const qs = al_str(nth(1n, qtag));
          if (((al_len(qs) >= 10n) && al_equal(al_sub(qs, 0n, 9n), "__struct_"))) {
            return cons(al_str(nth(1n, p1)), al_sub(qs, 9n, al_len(qs)));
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

/** Tests whether a `match`-generated struct predicate is statically guaranteed true in mono env `env`. */
export function xaTypStructMatchAlwaysTrueP(test: unknown, env: unknown, state: unknown): unknown {
  const pr = xaStructMatchTestPair(test);
  if ((pr === null)) {
    return null;
  } else {
    const vnm = head(pr);
    const sn = tail(pr);
    const hit = (al_truthy(xaSbHasP(vnm, nth(3n, state))) ? null : xaAvlGet(vnm, env));
    return (al_bool((!(hit === null))) && al_equal(tail(hit), ("struct:" + sn)));
  }
}

/** Applies float facts to the selected branch of a test, pruning unreachable `else` branches of `match` struct checks. */
export function xaTypF64TestEnv(test: unknown, truth: unknown, env: unknown, state: unknown): unknown {
  if (((truth === null) && al_truthy(xaTypStructMatchAlwaysTrueP(test, env, state)))) {
    return null;
  } else {
    return xaTypF64Refine(xaTypF64TestVars([cons(test, truth)], env, nth(5n, state), nth(3n, state), null), env);
  }
}

/** Looks up a variable's gradual type in the local type environment, defaulting to `0` (`any`). */
export function xaTypEnvGet(nm: unknown, env: unknown): unknown {
  const hit = xaAvlGet(nm, env);
  if ((hit === null)) {
    return 0n;
  } else {
    return tail(hit);
  }
}

/** Binds formal parameters to their declared gradual types in the local type environment (shadowing extras to `0`). */
export function xaTypEnvBindParams(params: unknown, ptypes: unknown, env: unknown): unknown {
  if ((params === null)) {
    return env;
  } else if ((ptypes === null)) {
    return xaTypEnvShadow(params, env);
  } else {
    return xaTypEnvBindParams(tail(params), tail(ptypes), xaAvlPut(al_str(head(params)), head(ptypes), env));
  }
}

/** Refines dynamic locals without replacing type parameters or unresolved unification variables. */
export function xaGtypF64Refine(vars: unknown, env: unknown, subst: unknown): unknown {
  if ((vars === null)) {
    return cons(true, env);
  } else {
    const vn = head(head(vars));
    const tgt = tail(head(vars));
    const tp = xaGtypDeref(xaSbGetVal(vn, head(env)), subst);
    if ((!(al_equal(tgt, "f64")))) {
      return xaGtypF64Refine(tail(vars), env, subst);
    } else if ((pairp(tp) && al_equal(head(tp), "?"))) {
      const in_ = xaGtypDeref(nth(1n, tp), subst);
      if ((pairp(in_) && al_equal(head(in_), "tp"))) {
        return xaGtypF64Refine(tail(vars), env, subst);
      } else if (((in_ === null) ||
        al_equal(in_, "f64") ||
        al_equal(in_, "float") ||
        (pairp(in_) && al_equal(head(in_), "uv")))) {
        return xaGtypF64Refine(tail(vars), xaGtypEnvPut(vn, "f64", env), subst);
      } else {
        return null;
      }
    } else if (pairp(tp)) {
      if ((al_equal(head(tp), "g") ||
        al_equal(head(tp), "fn") ||
        al_equal(head(tp), "h") ||
        al_equal(head(tp), "values"))) {
        return null;
      } else {
        return xaGtypF64Refine(tail(vars), env, subst);
      }
    } else if (((tp === null) ||
      al_equal(tp, 0n) ||
      al_truthy(xaStrIn(tp, "f64", "float", "any", "__err__", "num")))) {
      return xaGtypF64Refine(tail(vars), xaGtypEnvPut(vn, "f64", env), subst);
    } else {
      return null;
    }
  }
}

/** Tests whether a `match`-generated boxed or raw struct predicate is statically guaranteed true because `v` already holds non-nullable `struct:<name>`. */
export function xaGtypStructMatchAlwaysTrueP(test: unknown, env: unknown, state: unknown, subst: unknown): unknown {
  const pr = xaStructMatchTestPair(test);
  if ((pr === null)) {
    return null;
  } else {
    const vnm = head(pr);
    const sn = tail(pr);
    const hit = (al_truthy(xaSbHasP(vnm, al_vec_ref(state, 4n))) ? null : xaAvlGet(vnm, head(env)));
    const cur = ((hit === null) ? null : xaGtypDeref(tail(hit), subst));
    return (
      al_equal(cur, ("struct:" + sn)) ||
      (pairp(cur) && (al_equal(head(cur), "g") && al_equal(nth(1n, cur), sn)))
    );
  }
}

/**
 * Applies float facts after resolving any substitutions already established by the test, and prunes
 * unreachable `else` branches of `match`-generated struct checks when the scrutinee already has that struct type.
 */
export function xaGtypF64TestEnv(test: unknown, truth: unknown, env: unknown, state: unknown, subst: unknown): unknown {
  if (((truth === null) && al_truthy(xaGtypStructMatchAlwaysTrueP(test, env, state, subst)))) {
    return null;
  } else {
    return xaGtypF64Refine(xaTypF64TestVars([cons(test, truth)], head(env), al_vec_ref(state, 1n), al_vec_ref(state, 4n), null), env, subst);
  }
}

/** Shadows a list of newly bound variable names (bare or typed pairs) to `0` (`any`) in the gradual type environment. */
export function xaTypEnvShadow(syms: unknown, env: unknown): unknown {
  if ((syms === null)) {
    return env;
  } else {
    const nm = xaChkBinderName(head(syms));
    return xaTypEnvShadow(tail(syms), ((nm === null) ? env : xaAvlPut(al_str(nm), 0n, env)));
  }
}

/** Explicit-stack scan collecting `__xa_setq`-mutated variable names so the type inferencer widens them to `0` (`any`). */
export function xaTypScanMsetLoop(stk: unknown, mset: unknown): unknown {
  if ((stk === null)) {
    return mset;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if ((pairp(expr) === null)) {
      return xaTypScanMsetLoop(rem, mset);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaTypScanMsetLoop(xaRevPrepend(expr, rem), mset);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaTypScanMsetLoop(rem, mset);
        } else if (al_equal(hn, "__xa_setq")) {
          const nmset = ((pairp(args) && symbolp(head(args))) ? xaAvlPut(al_str(head(args)), true, mset) : mset);
          return xaTypScanMsetLoop((pairp(tail(args)) ? cons(nth(1n, args), rem) : rem), nmset);
        } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
          return xaTypScanMsetLoop(xaRevPrepend(tail(args), xaPushMcRhss(head(args), rem)), mset);
        } else if (al_equal(hn, "mv-let")) {
          return xaTypScanMsetLoop(xaRevPrepend(tail(args), rem), mset);
        } else if (al_equal(hn, "lambda")) {
          return xaTypScanMsetLoop(xaRevPrepend(nth(4n, xaParseLambdaHdr(args)), rem), mset);
        } else if (al_equal(hn, "case")) {
          return xaTypScanMsetLoop(cons(head(args), xaRefScanPushCase(tail(args), rem)), mset);
        } else if (al_equal(hn, "cond")) {
          return xaTypScanMsetLoop(xaLeafCondPush(args, rem), mset);
        } else {
          return xaTypScanMsetLoop(xaRevPrepend(args, rem), mset);
        }
      }
    }
  }
}

/**
 * Recognizes a `cond` catch-all that codegen also treats as unconditional: `t` unless a local `t` is in scope, or
 * `else`/`otherwise` unless bound as a local or a module function (the `xa-air-l-kw-free-p` rule).
 */
export function xaTypCondCatchAllP(test: unknown, lex: unknown, funs: unknown): unknown {
  if (((test === null) || (symbolp(test) === null))) {
    return null;
  } else if (al_equal(test, true)) {
    return al_bool((xaAvlGet("t", lex) === null));
  } else {
    const nm = al_str(test);
    return (
      (al_equal(nm, "else") || al_equal(nm, "otherwise")) &&
      (al_bool((xaAvlGet(nm, lex) === null)) && al_bool((xaSbHasP(nm, funs) === null)))
    );
  }
}

/**
 * Tests whether a mono gradual type never holds `nil` at runtime (fixnum, `f64`, string, symbol, slice, pid, packed
 * vector, `vec`, `pvec`, `map`, `pair`, function, future, tuple or struct/ADT); `any`, `bool`, `list` and `opt:*` may.
 */
export function xaTypNeverNilP(tp: unknown): unknown {
  if (al_equal(tp, 1n)) {
    return true;
  } else if (al_truthy(xaNormOrDescP(tp))) {
    return xaTypNeverNilAllP(tail(tp));
  } else if ((stringp(tp) === null)) {
    return null;
  } else if ((al_truthy(xaTypIsStructP(tp)) || al_truthy(xaTypIsTupP(tp)) || al_truthy(xaTypIsVecnP(tp)))) {
    return true;
  } else {
    return xaStrIn(
      tp,
      "f64",
      "str",
      "sym",
      "slice",
      "strbuf",
      "pid",
      "vec",
      "pvec",
      "map",
      "pair",
      "fn",
      "future",
      "i64-vec",
      "f64-vec",
      "f32-vec",
      "i32-vec",
      "u8-vec"
    );
  }
}

/** Tests whether every member of a closed-union descriptor never holds `nil` at runtime. */
export function xaTypNeverNilAllP(ms: unknown): unknown {
  if ((ms === null)) {
    return true;
  } else if (al_truthy(xaTypNeverNilP(head(ms)))) {
    return xaTypNeverNilAllP(tail(ms));
  } else {
    return null;
  }
}

/**
 * Recognizes a `cond` test naming an unmutated local whose mono type never holds `nil`, so the clause always runs;
 * with `defer` (checking only) an `opt:*` local also qualifies under `?has_gen`, as `xa-gtyp-check-mod` then checks
 * its flow-narrowed fallthrough precisely.
 */
export function xaTypCondLocalNeverNilP(test: unknown, env: unknown, state: unknown, defer: unknown): unknown {
  if (((test === null) || (symbolp(test) === null))) {
    return null;
  } else {
    const nm = al_str(test);
    const hit = xaAvlGet(nm, env);
    const stypes = nth(2n, state);
    return (
      (!(hit === null))
        ? (
          (xaSbHasP(nm, nth(3n, state)) === null)
            ? al_or(
              xaTypNeverNilP(tail(hit)),
              () => (
                al_truthy(defer)
                  ? (
                    al_truthy(xaTypIsOptP(tail(hit)))
                      ? ((!(stypes === null)) ? xaSbHasP(" ?has_gen", stypes) : null)
                      : null
                  )
                  : null
              )
            )
            : null
        )
        : null
    );
  }
}

/**
 * Collects reachable `cond` arm tails when no path can fall through the last clause: a catch-all ends the scan, while
 * a never-`nil` local test (`exh`) closes the fallthrough and later arms still join.
 */
export function xaTypCondExprs(cls: unknown, env: unknown, state: unknown, acc: unknown, exh: unknown): unknown {
  if ((cls === null)) {
    if (al_truthy(exh)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return null;
    } else {
      const test = head(cl);
      const branch = xaTypF64TestEnv(test, true, env, state);
      const next = xaTypF64TestEnv(test, null, env, state);
      const nacc = (al_truthy(branch) ? cons(cons(xaTypLastExpr(tail(cl)), tail(branch)), acc) : acc);
      if (((next === null) || al_truthy(xaTypCondCatchAllP(test, env, nth(5n, state))))) {
        return reverse(nacc);
      } else {
        return xaTypCondExprs(tail(cls), tail(next), state, nacc, (al_truthy(exh) ? exh : xaTypCondLocalNeverNilP(test, env, state, null)));
      }
    }
  }
}

/** Extracts tail expressions of all `case` branches when an `else`/`t` default arm is present. */
export function xaTypCaseExprs(cls: unknown, hasdef: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    if (al_truthy(hasdef)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return null;
    } else {
      const isdef = (al_truthy(hasdef) ? hasdef : xaCaseIsDefHeadP(head(cl)));
      return xaTypCaseExprs(tail(cls), isdef, cons(xaTypLastExpr(tail(cl)), acc));
    }
  }
}

/** Looks up a struct's 1-based field type directly in the `stypes` table, defaulting to `0`. */
export function xaTypStField(sname: unknown, idx: unknown, stypes: unknown): unknown {
  if ((stypes === null)) {
    return 0n;
  } else {
    const rec = xaSbGetVal(sname, stypes);
    if ((rec === null)) {
      return 0n;
    } else if (((idx < 1n) || (idx > head(rec)))) {
      return 0n;
    } else {
      return nth((idx - 1n), tail(rec));
    }
  }
}

/**
 * Checks whether `(quote __struct_<name>)` names a declared struct matching `hn`'s layout (`vec` vs raw f64/i64),
 * returning `(list st ftypes)` or `nil`.
 */
export function xaTypVecStructSpec(hn: unknown, args: unknown, stypes: unknown): unknown {
  if ((pairp(args) &&
    pairp(head(args)) &&
    symbolp(head(head(args))) &&
    al_equal(al_str(head(head(args))), "quote") &&
    pairp(tail(head(args))) &&
    (tail(tail(head(args))) === null) &&
    symbolp(nth(1n, head(args))))) {
    const qs = stringDowncase(al_str(nth(1n, head(args))));
    if (al_equal(qs, "__pvec")) {
      if ((al_equal(hn, "vec") && al_equal(xaListLen(args), 5n))) {
        return ["pvec", [0n, 0n, 0n, 0n]];
      } else {
        return null;
      }
    } else if (((al_len(qs) >= 10n) && al_equal(al_sub(qs, 0n, 9n), "__struct_"))) {
      const st = ("struct:" + al_sub(qs, 9n, al_len(qs)));
      const rec = xaSbGetVal(st, stypes);
      if (((!(rec === null)) && (head(rec) >= 0n) && al_equal(xaListLen(tail(args)), head(rec)))) {
        const ftypes = tail(rec);
        const isgen = xaTypStypesGenericP(st, stypes);
        const israwf64 = ((isgen === null) ? xaTypAllF64FieldsP(ftypes) : null);
        const israwi64 = ((israwf64 === null) ? ((isgen === null) ? xaTypAllI64FieldsP(ftypes) : null) : null);
        const repok = (al_equal(hn, "vec") ? (al_bool((israwf64 === null)) && al_bool((israwi64 === null))) : (al_equal(hn, "__xa_raw_f64_struct") ? israwf64 : israwi64));
        if (al_truthy(repok)) {
          return [st, ftypes];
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

/** Checks whether `(vec <tagk> ...)` names a declared ADT variant with matching arity, returning `(list dstr ftypes)` or `nil`. */
export function xaTypVecAdtSpec(hn: unknown, args: unknown, stypes: unknown): unknown {
  if ((al_equal(hn, "vec") && pairp(args) && numberp(head(args)))) {
    const tagk = head(args);
    const dstr = xaSbGetVal(("datatag:" + al_str(tagk)), stypes);
    if ((dstr === null)) {
      return null;
    } else {
      const tname = al_sub(dstr, 7n, al_len(dstr));
      const dhit = xaSbGetVal(("data:" + tname), stypes);
      if ((dhit === null)) {
        return null;
      } else {
        const base = head(dhit);
        const vmeta = nth(1n, dhit);
        const idx = (tagk - base);
        if (((idx >= 0n) && (idx < xaListLen(vmeta)))) {
          const ftypes = nth(3n, nth(idx, vmeta));
          if (al_equal(xaListLen(tail(args)), xaListLen(ftypes))) {
            return [dstr, ftypes];
          } else {
            return null;
          }
        } else {
          return null;
        }
      }
    }
  } else {
    return null;
  }
}

/** Gives the generated nullary constructor's singleton literal its declared ADT type without retyping user literals. */
export function xaTypNullaryAdtLiteral(args: unknown, fn: unknown, stypes: unknown): unknown {
  if ((pairp(args) && (tail(args) === null) && numberp(head(args)) && (!f64p(head(args))))) {
    const tag = head(args);
    const spec = xaTypVecAdtSpec("vec", args, stypes);
    if ((spec === null)) {
      return null;
    } else {
      const ty = head(spec);
      const rec = xaSbGetVal(("data:" + al_sub(ty, 7n, al_len(ty))), stypes);
      const variant = nth((tag - head(rec)), nth(1n, rec));
      if (al_equal(fn, al_str(head(variant)))) {
        return ty;
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Advances explicit-stack field-type validation for a candidate struct/ADT `(vec tag ...)` constructor call. */
export function xaTypVecChkStep(st: unknown, fb: unknown, es: unknown, fts: unknown, env: unknown, kstk: unknown, state: unknown): unknown {
  if ((es === null)) {
    return xaTypCont(st, kstk, state);
  } else {
    const ft = head(fts);
    if (((ft === null) || al_equal(ft, 0n) || al_equal(ft, "bool"))) {
      return xaTypVecChkStep(st, fb, tail(es), tail(fts), env, kstk, state);
    } else {
      return xaTypEval(head(es), env, cons([12n, st, fb, tail(es), tail(fts), env, ft], kstk), state);
    }
  }
}

/**
 * Types `(vec tag ...)` and raw struct constructors as `"struct:<name>"` or `"pvec"` only when arity, layout,
 * and every element statically fit the declared fields; otherwise falls back to `"vec"` (or `0` for raw ops).
 */
export function xaTypEvalVec(hn: unknown, args: unknown, env: unknown, kstk: unknown, state: unknown): unknown {
  const stypes = nth(2n, state);
  const fb = (al_equal(hn, "vec") ? "vec" : 0n);
  const sp0 = xaTypVecStructSpec(hn, args, stypes);
  const sp = ((!(sp0 === null)) ? sp0 : xaTypVecAdtSpec(hn, args, stypes));
  if ((sp === null)) {
    return xaTypCont(fb, kstk, state);
  } else {
    return xaTypVecChkStep(nth(0n, sp), fb, tail(args), nth(1n, sp), env, kstk, state);
  }
}

/** Looks up a struct or ADT record in `stypes`, normalizing bare names with the `"struct:"` prefix. */
export function xaTypStypesRec(sname: unknown, stypes: unknown): unknown {
  if ((stypes === null)) {
    return null;
  } else {
    const hit = xaSbGetVal(sname, stypes);
    if ((!(hit === null))) {
      return hit;
    } else if (((al_len(sname) >= 7n) && al_equal(al_sub(sname, 0n, 7n), "struct:"))) {
      return null;
    } else {
      return xaSbGetVal(("struct:" + stringDowncase(sname)), stypes);
    }
  }
}

/**
 * Infers the result type of `vec-set`/`put` on a struct: preserves `"struct:<name>"` only if the updated
 * slot's value matches; an ADT target always widens to `"vec"` (its variant, hence field types, is unknown).
 */
export function xaTypVecsetStruct(val: unknown, args: unknown, env: unknown, rem: unknown, state: unknown): unknown {
  const rec = xaTypStypesRec(val, nth(2n, state));
  if ((rec === null)) {
    return xaTypCont(val, rem, state);
  } else if ((head(rec) < 0n)) {
    return xaTypCont("vec", rem, state);
  } else {
    const nf = head(rec);
    const ftypes = tail(rec);
    const isgen = xaTypStypesGenericP(val, nth(2n, state));
    const israwf64 = (
      (isgen === null)
        ? ((nf >= 1n) ? ((nf <= 6n) ? xaTypAllF64FieldsP(ftypes) : null) : null)
        : null
    );
    const israwi64 = (
      al_truthy(israwf64)
        ? null
        : (
          (isgen === null)
            ? ((nf >= 1n) ? ((nf <= 6n) ? xaTypAllI64FieldsP(ftypes) : null) : null)
            : null
        )
    );
    if ((al_equal(xaListLen(args), 3n) &&
      numberp(nth(1n, args)) &&
      (nth(1n, args) >= 1n) &&
      (nth(1n, args) <= nf))) {
      const exp = (al_truthy(israwf64) ? "f64" : (al_truthy(israwi64) ? 1n : nth((nth(1n, args) - 1n), ftypes)));
      if (((exp === null) || al_equal(exp, 0n))) {
        return xaTypCont(val, rem, state);
      } else {
        return xaTypEval(nth(2n, args), env, cons([13n, val, exp], rem), state);
      }
    } else {
      return xaTypCont("vec", rem, state);
    }
  }
}

/**
 * Detects whether a function body is a single `__xa_raw_i64_ref` accessor (which may return arbitrary i64,
 * not guaranteed 61-bit fixnum).
 */
export function xaTypBodyIsRawI64RefP(body: unknown): unknown {
  if ((pairp(body) && (tail(body) === null))) {
    const e = head(body);
    return (pairp(e) && (symbolp(head(e)) && al_equal(al_str(head(e)), "__xa_raw_i64_ref")));
  } else {
    return null;
  }
}

/** Detects whether a function body is a raw-i64 struct constructor or single-field `vec-set` updater. */
export function xaTypBodyIsRawI64CtorP(body: unknown): unknown {
  if ((pairp(body) && (tail(body) === null))) {
    const e = head(body);
    if ((pairp(e) && symbolp(head(e)))) {
      const hn = al_str(head(e));
      if (al_equal(hn, "__xa_raw_i64_struct")) {
        return true;
      } else if (al_equal(hn, "vec-set")) {
        return (
          al_equal(xaListLen(tail(e)), 3n) &&
          (symbolp(nth(1n, e)) && (numberp(nth(2n, e)) && symbolp(nth(3n, e))))
        );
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

/** Verifies that `fname` was originally a pre-`-O2` generated raw-i64 field accessor (not a user wrapper expanded by `-O2`). */
export function xaTypStypesHasRi64RefP(fname: unknown, body: unknown, stypes: unknown): unknown {
  if ((xaTypBodyIsRawI64RefP(body) === null)) {
    return null;
  } else if (((!(stypes === null)) && al_truthy(xaSbHasP(" ?ri64_tracked", stypes)))) {
    return al_bool((!(xaSbGetVal((" ?ri64ref:" + fname), stypes) === null)));
  } else {
    return true;
  }
}

/** Verifies that `fname` was originally a pre-`-O2` generated raw-i64 constructor/updater (not a user wrapper expanded by `-O2`). */
export function xaTypStypesHasRi64CtorP(fname: unknown, body: unknown, stypes: unknown): unknown {
  if ((xaTypBodyIsRawI64CtorP(body) === null)) {
    return null;
  } else if (((!(stypes === null)) && al_truthy(xaSbHasP(" ?ri64_tracked", stypes)))) {
    return al_bool((!(xaSbGetVal((" ?ri64ctor:" + fname), stypes) === null)));
  } else {
    return true;
  }
}

/** Checks whether a function name is a genuine raw-i64 struct field accessor via `xa-typ-stypes-has-ri64-ref-p`. */
export function xaTypFnIsRawI64P(hn: unknown, funs: unknown, stypes: unknown): unknown {
  const frec = xaSbGetVal(hn, funs);
  if ((frec === null)) {
    return null;
  } else {
    return xaTypStypesHasRi64RefP(hn, nth(3n, frec), stypes);
  }
}

/**
 * Returns a struct field's gradual type. Under sound/inference modes (`(nth 4 state)` non-nil), only
 * unforgeable raw-f64 structs guarantee their field type (`"f64"`); boxed and raw-i64 structs widen to `0`.
 */
export function xaTypStFieldFor(sname: unknown, idx: unknown, state: unknown): unknown {
  const ft = xaTypStField(sname, idx, nth(2n, state));
  if ((nth(4n, state) === null)) {
    return ft;
  } else {
    const rec = xaTypStypesRec(sname, nth(2n, state));
    if (((!(rec === null)) &&
      (xaTypStypesGenericP(sname, nth(2n, state)) === null) &&
      (head(rec) >= 1n) &&
      (head(rec) <= 6n) &&
      al_truthy(xaTypAllF64FieldsP(tail(rec))) &&
      al_equal(ft, "f64"))) {
      return "f64";
    } else {
      return 0n;
    }
  }
}

/**
 * Looks up a callee's gradual return type (widening raw-i64 accessors in infer/sound mode and treating
 * direct self-calls as `"__err__"` bottom in return-inference mode).
 */
export function xaTypEvalFnRet(hn: unknown, kstk: unknown, state: unknown): unknown {
  const fhit = xaSbGetVal(hn, nth(1n, state));
  const rt = ((fhit === null) ? 0n : tail(fhit));
  if ((!(al_equal(rt, 0n)))) {
    if (((!(nth(4n, state) === null)) &&
      al_equal(rt, 1n) &&
      al_truthy(xaTypFnIsRawI64P(hn, nth(5n, state), nth(2n, state))))) {
      return xaTypCont(0n, kstk, state);
    } else {
      return xaTypCont(rt, kstk, state);
    }
  } else if ((al_eq(nth(4n, state), true) && al_equal(hn, head(state)))) {
    return xaTypCont("__err__", kstk, state);
  } else {
    return xaTypCont(0n, kstk, state);
  }
}

/**
 * Type-inference call dispatcher handling internal parallel ops, shadowing locals, struct/ADT constructors,
 * `vec-ref`/`at`/`put`, and builtins.
 */
export function xaTypEvalCall(hn0: unknown, args: unknown, env: unknown, kstk: unknown, state: unknown): unknown {
  if ((al_equal(hn0, "__xa_par_vec") || al_equal(hn0, "__xa_par_run"))) {
    return xaTypCont("vec", kstk, state);
  } else if (al_equal(hn0, "__xa_par_ref")) {
    return xaTypCont(0n, kstk, state);
  } else if (al_equal(hn0, "__xa_future")) {
    return xaTypCont("future", kstk, state);
  } else if ((!(xaSbHasP(hn0, env) === null))) {
    return xaTypCont(0n, kstk, state);
  } else if (al_truthy(xaSbHasP(hn0, nth(5n, state)))) {
    const fhit = xaSbGetVal(hn0, nth(1n, state));
    const rt = ((fhit === null) ? 0n : tail(fhit));
    if ((al_equal(rt, 0n) &&
      (nth(4n, state) === null) &&
      al_truthy(xaPubStdNameP(hn0)) &&
      (xaSbGetVal((" ?user_std:" + hn0), nth(2n, state)) === null))) {
      const bt = xaTypBuiltinRet(hn0, xaListLen(args));
      if ((!(al_equal(bt, 0n)))) {
        return xaTypCont(bt, kstk, state);
      } else {
        return xaTypEvalFnRet(hn0, kstk, state);
      }
    } else {
      return xaTypEvalFnRet(hn0, kstk, state);
    }
  } else {
    const hn = xaBiName(hn0);
    const argc = xaListLen(args);
    if ((al_equal(hn, "error") || al_equal(hn, "__xa_contract_fail"))) {
      return xaTypCont("__err__", kstk, state);
    } else if (al_equal(hn, "not")) {
      return xaTypCont("bool", kstk, state);
    } else if (al_equal(hn, "cons")) {
      return xaTypCont((al_equal(argc, 2n) ? "pair" : 0n), kstk, state);
    } else if (al_equal(hn, "list")) {
      return xaTypCont(((argc > 0n) ? "list" : 0n), kstk, state);
    } else if ((al_equal(hn, "vec") ||
      al_equal(hn, "__xa_raw_f64_struct") ||
      al_equal(hn, "__xa_raw_i64_struct"))) {
      return xaTypEvalVec(hn, args, env, kstk, state);
    } else if (al_equal(hn, "__xa_raw_f64_ref")) {
      return xaTypCont("f64", kstk, state);
    } else if (al_equal(hn, "__xa_raw_i64_ref")) {
      return xaTypCont(0n, kstk, state);
    } else if ((al_equal(hn, "__xa_plain_vec_p") ||
      al_equal(hn, "__xa_raw_f64_struct_p") ||
      al_equal(hn, "__xa_raw_i64_struct_p"))) {
      return xaTypCont("bool", kstk, state);
    } else if (al_equal(hn, "vec-set")) {
      if ((argc >= 1n)) {
        return xaTypEval(head(args), env, cons([5n, args, env], kstk), state);
      } else {
        return xaTypCont("vec", kstk, state);
      }
    } else if (al_equal(hn, "vec-ref")) {
      if ((al_equal(argc, 2n) && numberp(nth(1n, args)) && (nth(1n, args) >= 1n))) {
        return xaTypEval(head(args), env, cons([4n, nth(1n, args)], kstk), state);
      } else {
        return xaTypCont(0n, kstk, state);
      }
    } else if ((al_equal(hn, "at") && al_equal(argc, 2n))) {
      return xaTypEval(head(args), env, cons([6n, nth(1n, args)], kstk), state);
    } else if ((al_equal(hn, "put") && al_equal(argc, 3n))) {
      return xaTypEval(head(args), env, cons([7n, args, env], kstk), state);
    } else if ((al_equal(hn, "int") && al_equal(argc, 1n))) {
      return xaTypEval(head(args), env, cons([8n], kstk), state);
    } else if ((al_equal(argc, 2n) &&
      (al_equal(hn, "+") || al_equal(hn, "-") || al_equal(hn, "*") || al_equal(hn, "/")))) {
      return xaTypEval(head(args), env, cons([9n, nth(1n, args), env], kstk), state);
    } else {
      const bt = xaTypBuiltinRet(hn, argc);
      if ((!(al_equal(bt, 0n)))) {
        return xaTypCont(bt, kstk, state);
      } else {
        return xaTypEvalFnRet(hn0, kstk, state);
      }
    }
  }
}

/**
 * Lowercase numeric-tower name the `(quote <T>)` tag of a typed `let`/`let*` binder declares, or nil for every
 * other tag. Only `int` and `num` are read here, and only when the module declares no struct or ADT shadowing
 * that name: they are the two annotations the generic pass reads back wider than a literal initializer's own
 * `i64` or `f64`, so Pass A must honour them or the two passes disagree about the binding's type.
 */
export function xaTypAnnNumName(tag: unknown, state: unknown): unknown {
  if ((pairp(tag) &&
    symbolp(head(tag)) &&
    al_equal(al_str(head(tag)), "quote") &&
    pairp(tail(tag)) &&
    (tail(tail(tag)) === null) &&
    symbolp(nth(1n, tag)) &&
    (!(nth(1n, tag) === null)))) {
    const s = stringDowncase(al_str(nth(1n, tag)));
    if ((!(xaTypStypesRec(s, nth(2n, state)) === null))) {
      return null;
    } else if (al_equal(s, "int")) {
      return "int";
    } else if ((al_equal(s, "num") || al_equal(s, "number"))) {
      return "num";
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Widens a typed binder's initializer type to the `int` or `num` the binder declares, leaving every other
 * inferred type exactly as it was: `(let (((x int) 5)) x)` infers `int`, not the literal's `i64`.
 */
export function xaTypAnnWiden(d: unknown, val: unknown): unknown {
  if (al_equal(d, "int")) {
    if ((al_equal(val, 1n) || al_equal(val, "int"))) {
      return "int";
    } else {
      return val;
    }
  } else if (al_equal(d, "num")) {
    if ((al_equal(val, 1n) || (stringp(val) && al_truthy(xaStrIn(val, "int", "num", "f64", "float"))))) {
      return "num";
    } else {
      return val;
    }
  } else {
    return val;
  }
}

/** Type-inference step for `let`/`let*`, threading inferred initializer types into the body environment. */
export function xaTypEvalLet(isstar: unknown, args: unknown, env: unknown, kstk: unknown, state: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  if ((body === null)) {
    return xaTypCont(0n, kstk, state);
  } else {
    const lastb = xaTypLastExpr(body);
    if ((bnds === null)) {
      return xaTypEval(lastb, env, kstk, state);
    } else {
      const b0 = head(bnds);
      const v0 = al_str(xaMacBndVar(b0));
      const fr = (al_truthy(isstar) ? [2n, v0, tail(bnds), lastb, env] : [1n, v0, tail(bnds), lastb, env, env]);
      return xaTypEval(nth(1n, b0), env, cons(fr, kstk), state);
    }
  }
}

/** Core explicit-stack gradual type inferencer computing the static type of an expression under `env` and `state`. */
export function xaTypEval(expr: unknown, env: unknown, kstk: unknown, state: unknown): unknown {
  if ((expr === null)) {
    return xaTypCont("nil", kstk, state);
  } else if (f64p(expr)) {
    return xaTypCont("f64", kstk, state);
  } else if (numberp(expr)) {
    return xaTypCont(xaTypIntLitType(expr), kstk, state);
  } else if (stringp(expr)) {
    return xaTypCont("str", kstk, state);
  } else if (symbolp(expr)) {
    const nm = al_str(expr);
    const hit = xaAvlGet(nm, env);
    if ((al_bool((hit === null)) === null)) {
      return xaTypCont(tail(hit), kstk, state);
    } else if (al_equal(nm, "t")) {
      return xaTypCont("bool", kstk, state);
    } else {
      return xaTypCont(0n, kstk, state);
    }
  } else if ((pairp(expr) === null)) {
    return xaTypCont(0n, kstk, state);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaTypCont(0n, kstk, state);
    } else {
      const hn = al_str(hd);
      if (al_equal(hn, "quote")) {
        return xaTypCont(xaTypQuoteType(head(args)), kstk, state);
      } else if (al_equal(hn, "__xa_vec_lit")) {
        return xaTypCont(al_or(xaTypNullaryAdtLiteral(args, nth(0n, state), nth(2n, state)), () => "vec"), kstk, state);
      } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
        if ((args === null)) {
          return xaTypCont(0n, kstk, state);
        } else {
          return xaTypEval(xaTypLastExpr(args), env, kstk, state);
        }
      } else if (al_equal(hn, "__xa_uniq")) {
        if ((pairp(tail(args)) && pairp(tail(tail(args))) && al_truthy(xaCcCopyTagP(nth(2n, args))))) {
          return xaTypEval(nth(1n, nth(2n, args)), env, kstk, state);
        } else if (pairp(tail(args))) {
          const d = (pairp(tail(tail(args))) ? xaTypAnnNumName(nth(2n, args), state) : null);
          return xaTypEval(nth(1n, args), env, ((d === null) ? kstk : cons([14n, d], kstk)), state);
        } else {
          return xaTypCont(0n, kstk, state);
        }
      } else if (al_equal(hn, "let")) {
        return xaTypEvalLet(null, args, env, kstk, state);
      } else if (al_equal(hn, "let*")) {
        return xaTypEvalLet(true, args, env, kstk, state);
      } else if (al_equal(hn, "mv-let")) {
        const body = tail(tail(args));
        if ((body === null)) {
          return xaTypCont(0n, kstk, state);
        } else {
          return xaTypEval(xaTypLastExpr(body), xaTypEnvShadow(head(args), env), kstk, state);
        }
      } else if (al_equal(hn, "lambda")) {
        return xaTypCont("fn", kstk, state);
      } else if (al_equal(hn, "__xa_setq")) {
        if (pairp(tail(args))) {
          return xaTypEval(nth(1n, args), env, kstk, state);
        } else {
          return xaTypCont(0n, kstk, state);
        }
      } else if (al_equal(hn, "if")) {
        if (al_equal(xaListLen(args), 3n)) {
          const yes = xaTypF64TestEnv(head(args), true, env, state);
          const no = xaTypF64TestEnv(head(args), null, env, state);
          if ((yes === null)) {
            if (al_truthy(no)) {
              return xaTypEval(nth(2n, args), tail(no), kstk, state);
            } else {
              return xaTypCont("__err__", kstk, state);
            }
          } else if ((no === null)) {
            return xaTypEval(nth(1n, args), tail(yes), kstk, state);
          } else {
            return xaTypEval(nth(1n, args), tail(yes), cons([0n, null, [nth(2n, args)], tail(no)], kstk), state);
          }
        } else {
          return xaTypCont(0n, kstk, state);
        }
      } else if (al_equal(hn, "cond")) {
        const es = xaTypCondExprs(args, env, state, null, null);
        if ((es === null)) {
          return xaTypCont(0n, kstk, state);
        } else {
          return xaTypEval(head(head(es)), tail(head(es)), cons([11n, null, tail(es)], kstk), state);
        }
      } else if (al_equal(hn, "case")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return xaTypCont(0n, kstk, state);
        } else {
          const es = xaTypCaseExprs(tail(args), null, null);
          if ((es === null)) {
            return xaTypCont(0n, kstk, state);
          } else {
            return xaTypEval(head(es), env, cons([0n, null, tail(es), env], kstk), state);
          }
        }
      } else if (al_equal(hn, "and")) {
        if ((args === null)) {
          return xaTypCont("bool", kstk, state);
        } else {
          return xaTypEval(xaTypLastExpr(args), env, cons([3n], kstk), state);
        }
      } else if (al_equal(hn, "or")) {
        if ((args === null)) {
          return xaTypCont(0n, kstk, state);
        } else {
          return xaTypEval(head(args), env, cons([0n, null, tail(args), env], kstk), state);
        }
      } else if ((al_equal(hn, "__xa_while") || al_equal(hn, "catch-return") || al_equal(hn, "return-val"))) {
        return xaTypCont(0n, kstk, state);
      } else if (al_equal(hn, "values")) {
        if ((args === null)) {
          return xaTypCont("nil", kstk, state);
        } else {
          return xaTypCont(0n, kstk, state);
        }
      } else {
        return xaTypEvalCall(hn, args, env, kstk, state);
      }
    }
  }
}

/**
 * Continuation machine for `xa-typ-eval` handling branch joins, `let`/`let*` bindings, struct
 * indexing/updates, `int`, and `+`/`-`/`*`/`/` f64 propagation.
 */
export function xaTypCont(val: unknown, kstk: unknown, state: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const nacc = xaTypJoin2(nth(1n, fr), val);
      const todo = nth(2n, fr);
      if (al_equal(nacc, 0n)) {
        return xaTypCont(0n, rem, state);
      } else if ((todo === null)) {
        return xaTypCont(((nacc === null) ? 0n : nacc), rem, state);
      } else {
        return xaTypEval(head(todo), nth(3n, fr), cons([0n, nacc, tail(todo), nth(3n, fr)], rem), state);
      }
    } else if (al_equal(kind, 11n)) {
      const joined = xaTypJoin2(nth(1n, fr), val);
      const todo = nth(2n, fr);
      if ((al_equal(joined, 0n) || (todo === null))) {
        return xaTypCont(joined, rem, state);
      } else {
        return xaTypEval(head(head(todo)), tail(head(todo)), cons([11n, joined, tail(todo)], rem), state);
      }
    } else if (al_equal(kind, 1n)) {
      const vn = nth(1n, fr);
      const btodo = nth(2n, fr);
      const lastb = nth(3n, fr);
      const oenv = nth(4n, fr);
      const cenv = nth(5n, fr);
      const btyp = ((al_equal(val, "__err__") || (!(xaSbHasP(vn, nth(3n, state)) === null))) ? 0n : val);
      const nenv = xaAvlPut(vn, btyp, cenv);
      if ((btodo === null)) {
        return xaTypEval(lastb, nenv, rem, state);
      } else {
        const bn = head(btodo);
        const nvn = al_str(xaMacBndVar(bn));
        return xaTypEval(nth(1n, bn), oenv, cons([1n, nvn, tail(btodo), lastb, oenv, nenv], rem), state);
      }
    } else if (al_equal(kind, 2n)) {
      const vn = nth(1n, fr);
      const btodo = nth(2n, fr);
      const lastb = nth(3n, fr);
      const cenv = nth(4n, fr);
      const btyp = ((al_equal(val, "__err__") || (!(xaSbHasP(vn, nth(3n, state)) === null))) ? 0n : val);
      const nenv = xaAvlPut(vn, btyp, cenv);
      if ((btodo === null)) {
        return xaTypEval(lastb, nenv, rem, state);
      } else {
        const bn = head(btodo);
        const nvn = al_str(xaMacBndVar(bn));
        return xaTypEval(nth(1n, bn), nenv, cons([2n, nvn, tail(btodo), lastb, nenv], rem), state);
      }
    } else if (al_equal(kind, 3n)) {
      return xaTypCont((al_equal(val, "bool") ? "bool" : 0n), rem, state);
    } else if (al_equal(kind, 4n)) {
      if (al_truthy(xaTypIsStructP(val))) {
        return xaTypCont(xaTypStFieldFor(val, nth(1n, fr), state), rem, state);
      } else {
        return xaTypCont(0n, rem, state);
      }
    } else if (al_equal(kind, 5n)) {
      if (al_truthy(xaTypIsStructP(val))) {
        return xaTypVecsetStruct(val, nth(1n, fr), nth(2n, fr), rem, state);
      } else {
        return xaTypCont("vec", rem, state);
      }
    } else if (al_equal(kind, 6n)) {
      if ((al_equal(val, "str") ||
        al_equal(val, "slice") ||
        al_equal(val, "i32-vec") ||
        al_equal(val, "u8-vec"))) {
        return xaTypCont(1n, rem, state);
      } else if ((al_equal(val, "f64-vec") || al_equal(val, "f32-vec"))) {
        return xaTypCont("f64", rem, state);
      } else {
        const arg1 = nth(1n, fr);
        if ((al_truthy(xaTypIsStructP(val)) && numberp(arg1) && (arg1 >= 1n))) {
          return xaTypCont(xaTypStFieldFor(val, arg1, state), rem, state);
        } else {
          return xaTypCont(0n, rem, state);
        }
      }
    } else if (al_equal(kind, 7n)) {
      if ((al_equal(val, "map") ||
        al_equal(val, "vec") ||
        al_equal(val, "i64-vec") ||
        al_equal(val, "f64-vec") ||
        al_equal(val, "f32-vec") ||
        al_equal(val, "i32-vec") ||
        al_equal(val, "u8-vec"))) {
        return xaTypCont(val, rem, state);
      } else if (al_truthy(xaTypIsStructP(val))) {
        return xaTypVecsetStruct(val, nth(1n, fr), nth(2n, fr), rem, state);
      } else {
        return xaTypCont(0n, rem, state);
      }
    } else if (al_equal(kind, 8n)) {
      return xaTypCont((al_equal(val, 1n) ? 1n : ((al_equal(val, "int") || al_equal(val, "num")) ? "int" : 0n)), rem, state);
    } else if (al_equal(kind, 9n)) {
      if (al_truthy(xaTypNumBaseMonoP(val))) {
        return xaTypEval(nth(1n, fr), nth(2n, fr), cons([10n, val], rem), state);
      } else {
        return xaTypCont(0n, rem, state);
      }
    } else if (al_equal(kind, 10n)) {
      return xaTypCont(xaTypNumResMono(nth(1n, fr), val), rem, state);
    } else if (al_equal(kind, 12n)) {
      if (al_equal(val, nth(6n, fr))) {
        return xaTypVecChkStep(nth(1n, fr), nth(2n, fr), nth(3n, fr), nth(4n, fr), nth(5n, fr), rem, state);
      } else {
        return xaTypCont(nth(2n, fr), rem, state);
      }
    } else if (al_equal(kind, 13n)) {
      if (al_equal(val, "__err__")) {
        return xaTypCont("__err__", rem, state);
      } else {
        return xaTypCont((al_equal(val, nth(2n, fr)) ? nth(1n, fr) : "vec"), rem, state);
      }
    } else if (al_equal(kind, 14n)) {
      return xaTypCont(xaTypAnnWiden(nth(1n, fr), val), rem, state);
    } else {
      return xaTypCont(0n, rem, state);
    }
  }
}

/** Evaluates `xa-typ-eval` and maps unreachable `"__err__"` bottom results back to `0` (`any`). */
export function xaTypInferVal(expr: unknown, env: unknown, state: unknown): unknown {
  const r = xaTypEval(expr, env, null, state);
  if (al_equal(r, "__err__")) {
    return 0n;
  } else {
    return r;
  }
}

/** Merges declared `i64` parameter types with inferred fixparam flags so codegen treats either as proven fixnum. */
export function xaTypMergeFpFlags(ptypes: unknown, pflags: unknown, acc: unknown): unknown {
  if ((ptypes === null)) {
    return reverse(acc);
  } else {
    const pt = head(ptypes);
    const pf = ((pflags === null) ? 0n : head(pflags));
    const nf = ((al_equal(pt, 1n) || al_equal(pf, 1n)) ? 1n : 0n);
    return xaTypMergeFpFlags(tail(ptypes), ((pflags === null) ? null : tail(pflags)), cons(nf, acc));
  }
}

/** Checks whether a fixparam flag list contains at least one proven fixnum (`1`) parameter. */
export function xaTypHasOneP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), 1n)) {
    return true;
  } else {
    return xaTypHasOneP(tail(xs));
  }
}

/**
 * Refines untyped (`0`) parameter slots in `ftypes` to `1` (`i64`) whenever inter-procedural fixparam
 * inference proved them fixnum.
 */
export function xaTypEnrichPtypes(ptypes: unknown, pflags: unknown, acc: unknown): unknown {
  if ((ptypes === null)) {
    return reverse(acc);
  } else {
    const pt = head(ptypes);
    const pf = ((pflags === null) ? 0n : head(pflags));
    const nt = ((al_equal(pt, 0n) && al_equal(pf, 1n)) ? 1n : pt);
    return xaTypEnrichPtypes(tail(ptypes), ((pflags === null) ? null : tail(pflags)), cons(nt, acc));
  }
}

/**
 * Converts a fixparam flag list (`1`/`0`) into a gradual parameter-type list for functions lacking explicit
 * annotations.
 */
export function xaTypFlagsToPtypes(pflags: unknown, acc: unknown): unknown {
  if ((pflags === null)) {
    return reverse(acc);
  } else {
    return xaTypFlagsToPtypes(tail(pflags), cons((al_equal(head(pflags), 1n) ? 1n : 0n), acc));
  }
}

/**
 * Synchronizes `ftypes` and `xcmfixparams` bidirectionally across all functions so declared `i64` params
 * and inferred fixparams reinforce each other.
 */
export function xaTypSyncFixLoop(names: unknown, funs: unknown, ftypes: unknown, fixp: unknown): unknown {
  if ((names === null)) {
    return cons(ftypes, fixp);
  } else {
    const fn = head(names);
    const fhit = xaSbGetVal(fn, ftypes);
    const pflags = xaSbGetVal(fn, fixp);
    if ((!(fhit === null))) {
      const ptypes = head(fhit);
      const ret = tail(fhit);
      const mflags = xaTypMergeFpFlags(ptypes, pflags, null);
      const nfixp = (al_truthy(xaTypHasOneP(mflags)) ? xaSbPut(fn, mflags, fixp) : fixp);
      const eptypes = ((pflags === null) ? ptypes : xaTypEnrichPtypes(ptypes, pflags, null));
      const nftypes = ((pflags === null) ? ftypes : xaSbPut(fn, cons(eptypes, ret), ftypes));
      return xaTypSyncFixLoop(tail(names), funs, nftypes, nfixp);
    } else if ((!(pflags === null))) {
      if (al_truthy(xaTypHasOneP(pflags))) {
        const nptypes = xaTypFlagsToPtypes(pflags, null);
        return xaTypSyncFixLoop(tail(names), funs, xaSbPut(fn, cons(nptypes, 0n), ftypes), fixp);
      } else {
        return xaTypSyncFixLoop(tail(names), funs, ftypes, fixp);
      }
    } else {
      return xaTypSyncFixLoop(tail(names), funs, ftypes, fixp);
    }
  }
}

/** Reuse mutability facts across the gradual passes, generic inference, and bottom-flag probes. */
export function xaTypBuildMsets(names: unknown, funs: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fn = head(names);
    const body = nth(3n, funs.get(fn));
    const ms = ((body === null) ? null : xaTypScanMsetLoop(body, null));
    return xaTypBuildMsets(tail(names), funs, ((ms === null) ? acc : mapPut(acc, fn, ms)));
  }
}

/** Runs one inter-procedural gradual return-type inference pass over functions whose return type is still `0` (`any`). */
export function xaTypInferRound(names: unknown, funs: unknown, ftypes: unknown, stypes: unknown, msets: unknown): unknown {
  if ((names === null)) {
    return ftypes;
  } else {
    const fn = head(names);
    const fhit = xaSbGetVal(fn, ftypes);
    const ptypes = ((fhit === null) ? null : head(fhit));
    const ret = ((fhit === null) ? 0n : tail(fhit));
    if ((!(al_equal(ret, 0n)))) {
      return xaTypInferRound(tail(names), funs, ftypes, stypes, msets);
    } else {
      const frec = xaSbGetVal(fn, funs);
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      if ((body === null)) {
        return xaTypInferRound(tail(names), funs, ftypes, stypes, msets);
      } else {
        const mset = msets.get(fn);
        const env0 = xaTypEnvBindParams(params, ptypes, null);
        const state = [fn, ftypes, stypes, mset, true, funs];
        const inf = xaTypInferVal(xaTypLastExpr(body), env0, state);
        if ((al_equal(inf, 0n) || al_equal(inf, "nil"))) {
          return xaTypInferRound(tail(names), funs, ftypes, stypes, msets);
        } else {
          const nptypes = ((ptypes === null) ? xaTypMkZeros(xaListLen(params), null) : ptypes);
          return xaTypInferRound(tail(names), funs, xaSbPut(fn, cons(nptypes, inf), ftypes), stypes, msets);
        }
      }
    }
  }
}

/**
 * Expected argument-type table for `f32-vec`, `i32-vec`, and `u8-vec` builtins indexed by call arity and
 * argument position.
 */
export function xaTypBuiltinVec3Arg(hn: unknown, argc: unknown, idx: unknown): unknown {
  if (((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "f32-vec-len", "f32-vec-sum"))) ||
    (al_equal(argc, 2n) && al_truthy(xaStrIn(hn, "f32-vec-dot", "f32-vec-add"))))) {
    return "f32-vec";
  } else if ((al_equal(argc, 2n) && al_equal(hn, "f32-vec-scale"))) {
    if (al_equal(idx, 0n)) {
      return "f32-vec";
    } else {
      return 0n;
    }
  } else if (((al_equal(argc, 2n) && al_equal(hn, "f32-vec-ref")) ||
    (al_equal(argc, 3n) && al_equal(hn, "f32-vec-set")))) {
    if (al_equal(idx, 0n)) {
      return "f32-vec";
    } else if (al_equal(idx, 1n)) {
      return 1n;
    } else {
      return 0n;
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "f32-vec-make"))) {
    if (al_equal(idx, 0n)) {
      return 1n;
    } else {
      return 0n;
    }
  } else if (((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "i32-vec-len", "i32-vec-sum"))) ||
    (al_equal(argc, 2n) && al_truthy(xaStrIn(hn, "i32-vec-add", "i32-vec-dot"))))) {
    return "i32-vec";
  } else if (((al_equal(argc, 2n) && al_equal(hn, "i32-vec-ref")) ||
    (al_equal(argc, 3n) && al_equal(hn, "i32-vec-set")))) {
    if (al_equal(idx, 0n)) {
      return "i32-vec";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "i32-vec-make"))) {
    return 1n;
  } else if ((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "u8-vec-len", "u8-vec-sum")))) {
    return "u8-vec";
  } else if (((al_equal(argc, 2n) && al_equal(hn, "u8-vec-ref")) ||
    (al_equal(argc, 3n) && al_truthy(xaStrIn(hn, "u8-vec-set", "u8-vec-find"))))) {
    if (al_equal(idx, 0n)) {
      return "u8-vec";
    } else {
      return 1n;
    }
  } else if ((al_equal(argc, 2n) && al_equal(hn, "u8-vec-make"))) {
    return 1n;
  } else if ((al_equal(argc, 3n) && al_equal(hn, "u8-vec-copy-str"))) {
    if (al_equal(idx, 0n)) {
      return "u8-vec";
    } else if (al_equal(idx, 1n)) {
      return 1n;
    } else {
      return "str";
    }
  } else {
    return null;
  }
}

/** Recognize the arity of each strbuf append for typing and ownership transfer. */
export function xaStrbufUpdateP(hn: unknown, argc: unknown): unknown {
  return al_or(
    (
      al_equal(argc, 2n)
        ? xaStrIn(hn, "strbuf-push-byte!", "strbuf-push-str!", "strbuf-push-i64!")
        : null
    ),
    () => (
      al_equal(argc, (al_equal(hn, "strbuf-push-backref!") ? 3n : 4n))
        ? xaStrIn(hn, "strbuf-push-slice!", "strbuf-push-backref!")
        : null
    )
  );
}

/** Filters builtin signatures by initial byte before checking arity and argument position. */
export function xaTypBuiltinArgType(hn: unknown, argc: unknown, idx: unknown): unknown {
  if ((al_len(hn) === 0n)) {
    return 0n;
  } else {
    switch (al_at(hn, 0n)) {
      case 102n:
      {
        if (((al_equal(hn, "fx-") && (al_equal(argc, 1n) || al_equal(argc, 2n))) ||
          (al_equal(argc, 2n) &&
            al_truthy(xaStrIn(
              hn,
              "fx+",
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
              "fxshr"
            ))))) {
          return 1n;
        } else if (((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "f64sqrt", "f64->int", "f64->str"))) ||
          (al_equal(argc, 2n) &&
            al_truthy(xaStrIn(hn, "f64+", "f64-", "f64*", "f64/", "f64<", "f64>", "f64="))))) {
          return "f64";
        } else if (((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "f64-vec-len", "f64-vec-sum"))) ||
          (al_equal(argc, 2n) && al_truthy(xaStrIn(hn, "f64-vec-dot", "f64-vec-add", "f64-vec-mul"))))) {
          return "f64-vec";
        } else if ((al_equal(argc, 2n) && al_equal(hn, "f64-vec-scale"))) {
          if (al_equal(idx, 0n)) {
            return "f64-vec";
          } else {
            return "f64";
          }
        } else if ((al_equal(argc, 3n) && al_equal(hn, "f64-vec-set"))) {
          if (al_equal(idx, 0n)) {
            return "f64-vec";
          } else if (al_equal(idx, 1n)) {
            return 1n;
          } else {
            return 0n;
          }
        } else if ((al_equal(argc, 2n) && al_equal(hn, "f64-vec-ref"))) {
          if (al_equal(idx, 0n)) {
            return "f64-vec";
          } else {
            return 1n;
          }
        } else if ((al_equal(argc, 1n) && al_equal(hn, "force"))) {
          return "future";
        } else {
          const ty = xaTypBuiltinVec3Arg(hn, argc, idx);
          if ((ty === null)) {
            return 0n;
          } else {
            return ty;
          }
        }
      }
      case 105n:
      {
        if ((al_equal(argc, 2n) && al_equal(hn, "i64-vec-make"))) {
          return 1n;
        } else if ((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "i64-vec-len", "i64-vec-sum")))) {
          return "i64-vec";
        } else if (((al_equal(argc, 2n) && al_equal(hn, "i64-vec-ref")) ||
          (al_equal(argc, 3n) && al_equal(hn, "i64-vec-set")))) {
          if (al_equal(idx, 0n)) {
            return "i64-vec";
          } else {
            return 1n;
          }
        } else {
          const ty = xaTypBuiltinVec3Arg(hn, argc, idx);
          if ((ty === null)) {
            return 0n;
          } else {
            return ty;
          }
        }
      }
      case 117n:
      {
        const ty = xaTypBuiltinVec3Arg(hn, argc, idx);
        if ((ty === null)) {
          return 0n;
        } else {
          return ty;
        }
      }
      case 98n:
      case 99n:
      case 104n:
      case 110n:
      case 115n:
      case 116n:
      {
        if ((al_equal(argc, 1n) && al_equal(hn, "strbuf-new"))) {
          return 1n;
        } else if ((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "strbuf-to-str", "strbuf-len", "strbuf-clear!")))) {
          return "strbuf";
        } else if (al_truthy(xaStrbufUpdateP(hn, argc))) {
          if (al_equal(idx, 0n)) {
            return "strbuf";
          } else if (al_equal(hn, "strbuf-push-i64!")) {
            return 0n;
          } else if ((al_equal(idx, 1n) && al_truthy(xaStrIn(hn, "strbuf-push-str!", "strbuf-push-slice!")))) {
            return "str";
          } else {
            return 1n;
          }
        } else if (((al_equal(argc, 4n) && al_equal(hn, "bytes-find-byte-in")) ||
          (al_equal(argc, 3n) && al_truthy(xaStrIn(hn, "bytes-find-json-special", "bytes-skip-json-ws"))))) {
          if (al_equal(idx, 0n)) {
            return "str";
          } else {
            return 1n;
          }
        } else if ((al_equal(argc, 3n) && al_equal(hn, "bytes-span-eq"))) {
          if (al_equal(idx, 1n)) {
            return 1n;
          } else {
            return "str";
          }
        } else if ((al_truthy(xaStrIn(hn, "string-append", "cat")) ||
          (al_equal(argc, 2n) && al_equal(hn, "hmac-sha256")) ||
          (al_equal(argc, 1n) &&
            al_truthy(xaStrIn(hn, "string-length", "string-downcase", "string-to-symbol", "sha256", "try-parse-lisp"))))) {
          return "str";
        } else if (((al_equal(argc, 2n) && al_truthy(xaStrIn(hn, "string-ref", "char-code-at", "byte"))) ||
          (al_equal(argc, 3n) && al_truthy(xaStrIn(hn, "substring", "sub"))))) {
          if (al_equal(idx, 0n)) {
            return "str";
          } else {
            return 1n;
          }
        } else if ((al_equal(argc, 1n) && al_equal(hn, "symbol-to-string"))) {
          return "sym";
        } else if ((al_equal(argc, 1n) && al_equal(hn, "number-to-string"))) {
          return "int";
        } else if ((al_equal(argc, 2n) && al_equal(idx, 0n) && al_equal(hn, "send"))) {
          return "pid";
        } else if ((al_equal(argc, 2n) && al_equal(idx, 0n) && al_equal(hn, "has"))) {
          return "map";
        } else {
          return 0n;
        }
      }
      case 100n:
      case 103n:
      case 109n:
      {
        if ((al_equal(argc, 1n) && al_equal(hn, "monitor"))) {
          return "pid";
        } else if ((al_equal(argc, 2n) && al_equal(hn, "mod"))) {
          return "int";
        } else if (((al_equal(argc, 1n) && al_truthy(xaStrIn(hn, "map-len", "map-keys"))) ||
          (al_equal(argc, 2n) &&
            (al_equal(hn, "map-merge") ||
              (al_equal(idx, 0n) && al_truthy(xaStrIn(hn, "map-get", "get", "map-has", "map-del", "del"))))) ||
          (al_equal(argc, 3n) &&
            al_equal(idx, 0n) &&
            al_truthy(xaStrIn(hn, "map-put", "map-get-or", "get-or"))))) {
          return "map";
        } else {
          return 0n;
        }
      }
      case 112n:
      {
        if (((al_equal(argc, 1n) && al_equal(hn, "pvec-len")) ||
          (al_equal(argc, 2n) && al_equal(idx, 0n) && al_truthy(xaStrIn(hn, "pvec-ref", "pvec-push"))) ||
          (al_equal(argc, 3n) && al_equal(idx, 0n) && al_truthy(xaStrIn(hn, "pvec-set", "pvec-get-or"))))) {
          return "pvec";
        } else if (((al_equal(argc, 2n) && al_equal(idx, 1n) && al_equal(hn, "pvec-ref")) ||
          (al_equal(argc, 3n) && al_equal(idx, 1n) && al_truthy(xaStrIn(hn, "pvec-set", "pvec-get-or"))))) {
          return 1n;
        } else if ((al_equal(argc, 2n) && al_equal(idx, 1n) && al_equal(hn, "pmap-vec"))) {
          return "vec";
        } else {
          return 0n;
        }
      }
      case 118n:
      {
        if ((al_equal(argc, 3n) && al_equal(hn, "vec-get-or"))) {
          if (al_equal(idx, 0n)) {
            return "vec";
          } else if (al_equal(idx, 1n)) {
            return 1n;
          } else {
            return 0n;
          }
        } else {
          return 0n;
        }
      }
      case 97n:
      {
        if ((al_equal(argc, 2n) && al_equal(idx, 1n) && al_equal(hn, "at"))) {
          return 1n;
        } else {
          return 0n;
        }
      }
      default:
      {
        return 0n;
      }
    }
  }
}

/**
 * Pushes a sequence of body expressions onto the bidirectional typecheck stack, passing `exp` only to the
 * final tail expression.
 */
export function xaTypChkPushSeq(exprs: unknown, env: unknown, exp: unknown, stk: unknown): unknown {
  if ((exprs === null)) {
    return stk;
  } else if ((tail(exprs) === null)) {
    return cons([head(exprs), env, exp], stk);
  } else {
    return xaTypChkPushSeq(tail(exprs), env, exp, cons([head(exprs), env, 0n], stk));
  }
}

/** Checks `let` initializers in outer scope and extends the type environment with inferred types of unmutated bindings. */
export function xaTypChkLetBnds(bnds: unknown, oenv: unknown, cenv: unknown, state: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return cons(cenv, stk);
  } else {
    const b = head(bnds);
    const vn = al_str(xaMacBndVar(b));
    const rhs = nth(1n, b);
    const tb = xaTypInferVal(rhs, oenv, state);
    const tbind = ((xaSbHasP(vn, nth(3n, state)) === null) ? tb : 0n);
    return xaTypChkLetBnds(tail(bnds), oenv, xaAvlPut(vn, tbind, cenv), state, cons([rhs, oenv, 0n], stk));
  }
}

/**
 * Checks `let*` initializers sequentially while threading each unmutated binding's inferred type into
 * subsequent bindings.
 */
export function xaTypChkLetstarBnds(bnds: unknown, cenv: unknown, state: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return cons(cenv, stk);
  } else {
    const b = head(bnds);
    const vn = al_str(xaMacBndVar(b));
    const rhs = nth(1n, b);
    const tb = xaTypInferVal(rhs, cenv, state);
    const tbind = ((xaSbHasP(vn, nth(3n, state)) === null) ? tb : 0n);
    return xaTypChkLetstarBnds(tail(bnds), xaAvlPut(vn, tbind, cenv), state, cons([rhs, cenv, 0n], stk));
  }
}

/**
 * Checks the value of a reachable test-only `cond` clause, which is its truthy test (`t` for a catch-all keyword): the
 * test's mono type minus `opt:` must be compatible with `exp`; a `nil`-typed test never takes the clause.
 */
export function xaTypChkTestOnly(test: unknown, env: unknown, exp: unknown, state: unknown): unknown {
  if (al_equal(exp, 0n)) {
    return true;
  } else {
    const tr = (
      al_truthy(xaTypCondCatchAllP(test, env, nth(5n, state)))
        ? "bool"
        : xaTypEval(test, env, null, state)
    );
    const vt = (al_truthy(xaTypIsOptP(tr)) ? xaTypOptInner(tr) : tr);
    if ((al_equal(tr, "nil") || al_equal(tr, "__err__"))) {
      return true;
    } else if (al_truthy(xaTypCompatP(vt, exp))) {
      return true;
    } else {
      throw new Error(("Type error in " + (head(state) + (": return expected " + (xaTypName(exp) + (", got " + xaTypName(vt)))))));
    }
  }
}

/**
 * Checks each reachable `cond` test and body with facts from preceding tests and its own guard, stopping after a
 * catch-all and checking the implicit `nil` fallthrough against `exp` unless a never-`nil` local test (`exh`) closed it.
 */
export function xaTypChkCondCls(cls: unknown, env: unknown, exp: unknown, stk: unknown, state: unknown, exh: unknown): unknown {
  if ((cls === null)) {
    if ((al_truthy(exh) || al_equal(exp, 0n))) {
      return stk;
    } else {
      return cons([null, env, exp], stk);
    }
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaTypChkCondCls(tail(cls), env, exp, stk, state, exh);
    } else {
      const test = head(cl);
      const testStk = cons([test, env, 0n], stk);
      const branch = xaTypF64TestEnv(test, true, env, state);
      const next = xaTypF64TestEnv(test, null, env, state);
      const bodyStk = (
        al_truthy(branch)
          ? (
            (tail(cl) === null)
              ? (() => {
                const _ok = xaTypChkTestOnly(test, env, exp, state);
                return testStk;
              })()
              : xaTypChkPushSeq(tail(cl), tail(branch), exp, testStk)
          )
          : testStk
      );
      if (((next === null) || al_truthy(xaTypCondCatchAllP(test, env, nth(5n, state))))) {
        return bodyStk;
      } else {
        return xaTypChkCondCls(tail(cls), tail(next), exp, bodyStk, state, (al_truthy(exh) ? exh : xaTypCondLocalNeverNilP(test, env, state, true)));
      }
    }
  }
}

/**
 * Pushes all `case` clause body sequences checked against `exp` onto the typecheck stack,
 * checking implicit `nil` fallthrough against `exp` when no `else`/`t` default arm is present.
 */
export function xaTypChkCaseCls(cls: unknown, hasdef: unknown, env: unknown, exp: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    if ((al_truthy(hasdef) || al_equal(exp, 0n))) {
      return stk;
    } else {
      return cons([null, env, exp], stk);
    }
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaTypChkCaseCls(tail(cls), hasdef, env, exp, stk);
    } else {
      const nd = (al_truthy(hasdef) ? hasdef : (pairp(tail(cl)) ? xaCaseIsDefHeadP(head(cl)) : null));
      const s1 = (
        (tail(cl) === null)
          ? (al_equal(exp, 0n) ? stk : cons([null, env, exp], stk))
          : xaTypChkPushSeq(tail(cl), env, exp, stk)
      );
      return xaTypChkCaseCls(tail(cls), nd, env, exp, s1);
    }
  }
}

/** Pushes a list of expressions onto the typecheck stack with unconstrained (`0`) expected return type. */
export function xaTypChkPushAll0(exprs: unknown, env: unknown, stk: unknown): unknown {
  if ((exprs === null)) {
    return stk;
  } else {
    return xaTypChkPushAll0(tail(exprs), env, cons([head(exprs), env, 0n], stk));
  }
}

/**
 * Defers an `opt:*` mismatch against a nil-accepting target to `xa-gtyp-check-mod-lim` when `?has_gen` is set,
 * because flow-sensitive nullable narrowing runs in `xa-gtyp-check-mod-lim` rather than the legacy mono pass.
 */
export function xaTypOptDeferP(ta: unknown, exp: unknown, stypes: unknown): unknown {
  return (
    al_truthy(xaTypOptLikeP(ta))
      ? (
        al_truthy(al_or(
          xaTypOptLikeP(exp),
          () => (al_equal(exp, "nil") || (al_equal(exp, "bool") || al_equal(exp, "list")))
        ))
          ? ((!(stypes === null)) ? xaSbHasP(" ?has_gen", stypes) : null)
          : null
      )
      : null
  );
}

/** Recognizes both nullable runtime descriptor forms: the `"opt:<inner>"` string and the `(opt . inner)` pair. */
export function xaTypOptLikeP(tp: unknown): unknown {
  return al_or(xaTypIsOptP(tp), () => (pairp(tp) && al_eq(head(tp), sym("opt"))));
}

/** Verifies every call argument's inferred gradual type is compatible with the callee's declared parameter type. */
export function xaTypChkFnArgs(hn: unknown, args: unknown, ptypes: unknown, env: unknown, state: unknown): unknown {
  if (((args === null) || (ptypes === null))) {
    return true;
  } else {
    const tk = head(ptypes);
    if (al_equal(tk, 0n)) {
      return xaTypChkFnArgs(hn, tail(args), tail(ptypes), env, state);
    } else {
      const ta = xaTypInferVal(head(args), env, state);
      if ((al_truthy(xaTypCompatP(ta, tk)) || al_truthy(xaTypOptDeferP(ta, tk, nth(2n, state))))) {
        return xaTypChkFnArgs(hn, tail(args), tail(ptypes), env, state);
      } else {
        throw new Error(("Type error in " + (head(state) + (": argument to " + (hn + (" expected " + (xaTypName(tk) + (", got " + xaTypName(ta)))))))));
      }
    }
  }
}

/** Tests whether a non-generic gradual type is statically known to be non-numeric (unwrapping `opt:` for coarse legacy checking). */
export function xaTypNonNumP(ta0: unknown): unknown {
  const ta = (al_truthy(xaTypIsOptP(ta0)) ? xaTypOptInner(ta0) : ta0);
  if (al_truthy(xaNormOrDescP(ta))) {
    return xaTypNonNumAllP(tail(ta));
  } else if ((pairp(ta) && al_eq(head(ta), sym("opt")))) {
    return xaTypNonNumP(tail(ta));
  } else {
    return (
      al_bool((!(al_equal(ta, 0n)))) &&
      (
        al_bool((!(al_equal(ta, 1n)))) &&
        (
          al_bool((!(al_equal(ta, "int")))) &&
          (
            al_bool((!(al_equal(ta, "num")))) &&
            (al_bool((!(al_equal(ta, "f64")))) && al_bool((!(al_equal(ta, "__err__")))))
          )
        )
      )
    );
  }
}

/**
 * Tests whether EVERY member of a closed-union descriptor is non-numeric. The legacy mono pass stays
 * permissive on a union that still has a numeric member, because flow-sensitive narrowing
 * (`(if (numberp x) (+ x 1) 0)`) is proved by `xa-gtyp-check-mod-lim`, which rejects the un-narrowed call.
 */
export function xaTypNonNumAllP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if ((xaTypNonNumP(head(ms)) === null)) {
    return null;
  } else if ((tail(ms) === null)) {
    return true;
  } else {
    return xaTypNonNumAllP(tail(ms));
  }
}

export function xaTypNonPairP(ta0: unknown): unknown {
  const ta = (al_truthy(xaTypIsOptP(ta0)) ? xaTypOptInner(ta0) : ta0);
  if (al_truthy(xaNormOrDescP(ta))) {
    return xaTypNonPairAllP(tail(ta));
  } else if ((pairp(ta) && al_eq(head(ta), sym("opt")))) {
    return xaTypNonPairP(tail(ta));
  } else {
    return (
      al_bool((!(al_equal(ta, 0n)))) &&
      (
        al_bool((!(al_equal(ta, "__err__")))) &&
        (
          al_bool((!(al_equal(ta, "nil")))) &&
          (al_bool((!(al_equal(ta, "pair")))) && al_bool((!(al_equal(ta, "list")))))
        )
      )
    );
  }
}

/**
 * Tests whether EVERY member of a closed-union descriptor is a non-pair type. The legacy mono pass stays
 * permissive on a union that still has a pair/list member; `xa-gtyp-check-mod-lim` rejects the
 * un-narrowed `car` / `cdr` call and accepts the `pairp`-narrowed one.
 */
export function xaTypNonPairAllP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if ((xaTypNonPairP(head(ms)) === null)) {
    return null;
  } else if ((tail(ms) === null)) {
    return true;
  } else {
    return xaTypNonPairAllP(tail(ms));
  }
}

/** Strips one or more leading `"opt:"` prefixes from a mono-pass type string, mapping `"i64"` back to `1`. */
export function xaTypUnwrapOptStr(t0: unknown): unknown {
  if ((stringp(t0) && (al_len(t0) >= 5n) && al_equal(al_sub(t0, 0n, 4n), "opt:"))) {
    const inner = al_sub(t0, 4n, al_len(t0));
    if (al_equal(inner, "i64")) {
      return 1n;
    } else {
      return xaTypUnwrapOptStr(inner);
    }
  } else {
    return t0;
  }
}

/** Unwraps `"opt:..."` on a non-mutated local variable in the else branch of an unshadowed `(null v)` / `(__xa_b_null v)` test. */
export function xaTypNullElseEnv(test: unknown, env: unknown, state: unknown): unknown {
  if ((pairp(test) &&
    symbolp(head(test)) &&
    pairp(tail(test)) &&
    (tail(tail(test)) === null) &&
    symbolp(nth(1n, test)))) {
    const rhn = al_str(head(test));
    const bn = xaBiName(rhn);
    const unshad = al_or(
      xaBiAliasP(rhn),
      () => (al_bool((xaSbHasP(rhn, env) === null)) && al_bool((xaSbHasP(rhn, nth(5n, state)) === null)))
    );
    if ((al_equal(bn, "null") && al_truthy(unshad))) {
      const vn = al_str(nth(1n, test));
      const mset = nth(4n, state);
      const cur = (al_truthy(xaSbHasP(vn, mset)) ? 0n : xaTypEnvGet(vn, env));
      if ((stringp(cur) && (al_len(cur) >= 5n) && al_equal(al_sub(cur, 0n, 4n), "opt:"))) {
        return xaAvlPut(vn, xaTypUnwrapOptStr(cur), env);
      } else {
        return env;
      }
    } else {
      return env;
    }
  } else {
    return env;
  }
}

/** Refines local variable types to `"pair"` inside truthy branches guarded by unshadowed `(pairp v)` (including `and` conjunctions). */
export function xaTypPairpEnvLoop(stk: unknown, env: unknown, state: unknown): unknown {
  if ((stk === null)) {
    return env;
  } else {
    const c = head(stk);
    const rem = tail(stk);
    if ((pairp(c) && symbolp(head(c)) && al_equal(al_str(head(c)), "and"))) {
      return xaTypPairpEnvLoop(xaRevPrepend(tail(c), rem), env, state);
    } else if ((pairp(c) &&
      symbolp(head(c)) &&
      al_equal(xaBiName(al_str(head(c))), "pairp") &&
      pairp(tail(c)) &&
      (tail(tail(c)) === null) &&
      symbolp(nth(1n, c)))) {
      const rhn = al_str(head(c));
      const unshad = al_or(
        xaBiAliasP(rhn),
        () => (al_bool((xaSbHasP(rhn, env) === null)) && al_bool((xaSbHasP(rhn, nth(5n, state)) === null)))
      );
      const vn = al_str(nth(1n, c));
      const mset = nth(4n, state);
      const cur = xaTypEnvGet(vn, env);
      return xaTypPairpEnvLoop(rem, (
        ((unshad === null) ||
          al_truthy(xaSbHasP(vn, mset)) ||
          al_equal(cur, "pair") ||
          al_equal(cur, "list"))
          ? env
          : xaAvlPut(vn, "pair", env)
      ), state);
    } else {
      return xaTypPairpEnvLoop(rem, env, state);
    }
  }
}

/**
 * Verifies every builtin call argument's inferred gradual type matches `xa-typ-bi-argk` (allowing
 * `"bool"` for `symbol-to-string` and rejecting known non-numeric / non-pair arguments).
 */
export function xaTypChkBiArgs(hn: unknown, argc: unknown, args: unknown, idx: unknown, env: unknown, state: unknown): unknown {
  if ((args === null)) {
    return true;
  } else {
    const tk = xaTypBiArgk(hn, argc, args, idx, env, state);
    if ((!(al_equal(tk, 0n)))) {
      const ta = xaTypInferVal(head(args), env, state);
      const ok = (
        (al_equal(hn, "symbol-to-string") && al_equal(argc, 1n))
          ? al_or(xaTypCompatP(ta, "sym"), () => xaTypCompatP(ta, "bool"))
          : xaTypCompatP(ta, tk)
      );
      if (al_truthy(ok)) {
        return xaTypChkBiArgs(hn, argc, tail(args), (idx + 1n), env, state);
      } else {
        throw new Error(("Type error in " + (head(state) + (": argument to " + (hn + (" expected " + (xaTypName(tk) + (", got " + xaTypName(ta)))))))));
      }
    } else if (al_truthy(xaStrIn(hn, "+", "-", "*", "/", "<", "<=", ">", ">="))) {
      const ta = xaTypInferVal(head(args), env, state);
      if (al_truthy(xaTypNonNumP(ta))) {
        throw new Error(("Type error in " + (head(state) + (": argument to " + (hn + (" expected numeric, got " + xaTypName(ta)))))));
      } else {
        return xaTypChkBiArgs(hn, argc, tail(args), (idx + 1n), env, state);
      }
    } else if (((al_equal(hn, "car") || al_equal(hn, "cdr")) && al_equal(argc, 1n) && (!numberp(head(args))))) {
      const ta = xaTypInferVal(head(args), env, state);
      if (al_truthy(xaTypNonPairP(ta))) {
        throw new Error(("Type error in " + (head(state) + (": argument to " + (hn + (" expected pair/list, got " + xaTypName(ta)))))));
      } else {
        return xaTypChkBiArgs(hn, argc, tail(args), (idx + 1n), env, state);
      }
    } else {
      return xaTypChkBiArgs(hn, argc, tail(args), (idx + 1n), env, state);
    }
  }
}

/**
 * Verifies an expression's inferred gradual type is compatible with its expected return type `exp`
 * (skipping `"__err__"` and deferring `opt:*` narrowing mismatches to `xa-gtyp-check-mod-lim`).
 */
export function xaTypChkRet(expr: unknown, env: unknown, exp: unknown, state: unknown): unknown {
  if (al_equal(exp, 0n)) {
    return true;
  } else {
    const tr = xaTypEval(expr, env, null, state);
    if (al_equal(tr, "__err__")) {
      return true;
    } else if (al_truthy(xaTypCompatP(tr, exp))) {
      return true;
    } else if (al_truthy(xaTypOptDeferP(tr, exp, nth(2n, state)))) {
      return true;
    } else {
      throw new Error(("Type error in " + (head(state) + (": return expected " + (xaTypName(exp) + (", got " + xaTypName(tr)))))));
    }
  }
}

/**
 * Bidirectional call-site checker validating return compatibility, callee/builtin argument types, and
 * recursively checking arguments.
 */
export function xaTypChkCall(hn: unknown, args: unknown, expr: unknown, env: unknown, exp: unknown, rem: unknown, state: unknown): unknown {
  const ok1 = (al_equal(exp, 0n) ? true : xaTypChkRet(expr, env, exp, state));
  const ok2 = (
    (xaSbHasP(hn, env) === null)
      ? (() => {
        const fhit = xaSbGetVal(hn, nth(1n, state));
        if ((!(fhit === null))) {
          const ptypes = head(fhit);
          if ((al_equal(xaListLen(args), xaListLen(ptypes)) &&
            ((al_truthy(xaRestAnyP(nth(2n, state))) ? xaSbGet((" ?rest:" + hn), nth(2n, state)) : null) === null))) {
            return xaTypChkFnArgs(hn, args, ptypes, env, state);
          } else {
            return true;
          }
        } else if ((xaSbHasP(hn, nth(5n, state)) === null)) {
          return xaTypChkBiArgs(xaBiName(hn), xaListLen(args), args, 0n, env, state);
        } else {
          return true;
        }
      })()
      : true
  );
  if ((al_truthy(ok1) && al_truthy(ok2))) {
    return xaTypChkLoop(xaTypChkPushAll0(args, env, rem), state);
  } else {
    return null;
  }
}

/**
 * Type-checks `__xa_setq` RHS compatibility against both the target variable's declared type and the
 * enclosing expected type.
 */
export function xaTypChkSetq(args: unknown, env: unknown, exp: unknown, rem: unknown, state: unknown): unknown {
  const rhs = (pairp(tail(args)) ? nth(1n, args) : null);
  const trhs = xaTypInferVal(rhs, env, state);
  const tv = ((pairp(args) && symbolp(head(args))) ? xaTypEnvGet(al_str(head(args)), env) : 0n);
  if (((!(al_equal(tv, 0n))) && (!(al_truthy(xaTypCompatP(trhs, tv)))))) {
    throw new Error(("Type error in " + (head(state) + (": setq expected " + (xaTypName(tv) + (", got " + xaTypName(trhs)))))));
  } else if (((!(al_equal(exp, 0n))) && (!(al_truthy(xaTypCompatP(trhs, exp)))))) {
    throw new Error(("Type error in " + (head(state) + (": return expected " + (xaTypName(exp) + (", got " + xaTypName(trhs)))))));
  } else {
    return xaTypChkLoop((pairp(tail(args)) ? cons([rhs, env, 0n], rem) : rem), state);
  }
}

/** Checks short-circuit operands with `f64p` and `(pairp v)` refinements from preceding tests. */
export function xaTypChkShortCircuit(args: unknown, truth: unknown, env: unknown, stk: unknown, state: unknown): unknown {
  if ((args === null)) {
    return stk;
  } else {
    const test = head(args);
    const next = xaTypF64TestEnv(test, truth, env, state);
    const s1 = cons([test, env, 0n], stk);
    if (al_truthy(next)) {
      const nenv = (al_truthy(truth) ? xaTypPairpEnvLoop([test], tail(next), state) : tail(next));
      return xaTypChkShortCircuit(tail(args), truth, nenv, s1, state);
    } else {
      return s1;
    }
  }
}

/** Explicit-stack bidirectional gradual typechecker enforcing declared parameter, builtin, `setq`, and return types. */
export function xaTypChkLoop(stk: unknown, state: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const item = head(stk);
    const rem = tail(stk);
    const expr = head(item);
    const env = nth(1n, item);
    const exp = nth(2n, item);
    if ((pairp(expr) === null)) {
      if ((al_equal(exp, 0n) || al_truthy(xaTypChkRet(expr, env, exp, state)))) {
        return xaTypChkLoop(rem, state);
      } else {
        return null;
      }
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaTypChkLoop(xaTypChkPushAll0(expr, env, rem), state);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            if ((al_equal(exp, 0n) || al_truthy(xaTypChkRet(expr, env, exp, state)))) {
              return xaTypChkLoop(rem, state);
            } else {
              return null;
            }
          }
          case sym("progn"):
          case sym("with-arena"):
          {
            return xaTypChkLoop(xaTypChkPushSeq(args, env, exp, rem), state);
          }
          case sym("let"):
          {
            const res = xaTypChkLetBnds(head(args), env, env, state, rem);
            return xaTypChkLoop(xaTypChkPushSeq(tail(args), head(res), exp, tail(res)), state);
          }
          case sym("let*"):
          {
            const res = xaTypChkLetstarBnds(head(args), env, state, rem);
            return xaTypChkLoop(xaTypChkPushSeq(tail(args), head(res), exp, tail(res)), state);
          }
          case sym("mv-let"):
          {
            const s1 = cons([nth(1n, args), env, 0n], rem);
            const nenv = xaTypEnvShadow(head(args), env);
            return xaTypChkLoop(xaTypChkPushSeq(tail(tail(args)), nenv, exp, s1), state);
          }
          case sym("lambda"):
          {
            if (al_truthy(xaTypChkRet(expr, env, exp, state))) {
              const lh = xaParseLambdaHdr(args);
              const nenv = xaTypEnvShadow(nth(1n, lh), env);
              return xaTypChkLoop(xaTypChkPushAll0(nth(4n, lh), nenv, rem), state);
            } else {
              return null;
            }
          }
          case sym("if"):
          {
            const yes = (pairp(args) ? xaTypF64TestEnv(head(args), true, env, state) : cons(true, env));
            const no = (pairp(args) ? xaTypF64TestEnv(head(args), null, env, state) : cons(true, env));
            const tenv = ((al_truthy(yes) && pairp(args)) ? xaTypPairpEnvLoop([head(args)], tail(yes), state) : (al_truthy(yes) ? tail(yes) : env));
            const eenv = ((al_truthy(no) && pairp(args)) ? xaTypNullElseEnv(head(args), tail(no), state) : (al_truthy(no) ? tail(no) : env));
            const s1 = (al_truthy(no) ? cons([(pairp(tail(tail(args))) ? nth(2n, args) : null), eenv, exp], rem) : rem);
            const s2 = ((al_truthy(yes) && pairp(tail(args))) ? cons([nth(1n, args), tenv, exp], s1) : s1);
            const s3 = (pairp(args) ? cons([head(args), env, 0n], s2) : s2);
            return xaTypChkLoop(s3, state);
          }
          case sym("and"):
          case sym("or"):
          {
            if (al_truthy(xaTypChkRet(expr, env, exp, state))) {
              return xaTypChkLoop(xaTypChkShortCircuit(args, al_eq(hd, sym("and")), env, rem, state), state);
            } else {
              return null;
            }
          }
          case sym("cond"):
          {
            return xaTypChkLoop(xaTypChkCondCls(args, env, exp, rem, state, null), state);
          }
          case sym("case"):
          {
            const s1 = (pairp(args) ? cons([head(args), env, 0n], rem) : rem);
            const s2 = (pairp(tail(args)) ? xaTypChkCaseCls(tail(args), null, env, exp, s1) : (al_equal(exp, 0n) ? s1 : cons([null, env, exp], s1)));
            return xaTypChkLoop(s2, state);
          }
          case sym("error"):
          {
            if (((xaSbHasP("error", env) === null) && (xaSbHasP("error", nth(5n, state)) === null))) {
              return xaTypChkLoop(xaTypChkPushAll0(args, env, rem), state);
            } else {
              return xaTypChkCall("error", args, expr, env, exp, rem, state);
            }
          }
          default:
          {
            const hn = al_str(hd);
            if (((al_len(hn) > 0n) && (al_at(hn, 0n) === 95n))) {
              if (al_equal(hn, "__xa_vec_lit")) {
                if (al_truthy(xaTypChkRet(expr, env, exp, state))) {
                  return xaTypChkLoop(rem, state);
                } else {
                  return null;
                }
              } else if (al_equal(hn, "__xa_contract_fail")) {
                return xaTypChkLoop(xaTypChkPushAll0(args, env, rem), state);
              } else if (al_equal(hn, "__xa_uniq")) {
                if ((pairp(tail(args)) && pairp(tail(tail(args))) && al_truthy(xaCcCopyTagP(nth(2n, args))))) {
                  return xaTypChkLoop(cons([nth(1n, nth(2n, args)), env, exp], rem), state);
                } else if (pairp(tail(args))) {
                  return xaTypChkLoop(cons([nth(1n, args), env, exp], rem), state);
                } else {
                  return xaTypChkLoop(rem, state);
                }
              } else if (al_equal(hn, "__xa_setq")) {
                return xaTypChkSetq(args, env, exp, rem, state);
              } else {
                return xaTypChkCall(hn, args, expr, env, exp, rem, state);
              }
            } else {
              return xaTypChkCall(hn, args, expr, env, exp, rem, state);
            }
          }
        }
      }
    }
  }
}

/**
 * Normalizes a gradual base type to the generic unifier's representation (`nil` for any,
 * `"i64"`/`"f64"`/canonical string, or `("?" inner)` for `"opt:..."`).
 */
export function xaGtypNormBase(t0: unknown): unknown {
  if (((t0 === null) || al_equal(t0, 0n))) {
    return null;
  } else if (al_equal(t0, 1n)) {
    return "i64";
  } else if (stringp(t0)) {
    if (al_equal(t0, "any")) {
      return null;
    } else if ((al_equal(t0, "i64") || al_equal(t0, "fixnum"))) {
      return "i64";
    } else if (al_equal(t0, "int")) {
      return "int";
    } else if ((al_equal(t0, "num") || al_equal(t0, "number"))) {
      return "num";
    } else if (al_equal(t0, "float")) {
      return "f64";
    } else if (al_equal(t0, "boolean")) {
      return "bool";
    } else if (al_equal(t0, "string")) {
      return "str";
    } else if (al_equal(t0, "symbol")) {
      return "sym";
    } else if (al_equal(t0, "vector")) {
      return "vec";
    } else if (al_equal(t0, "pvec")) {
      return "pvec";
    } else if (al_equal(t0, "function")) {
      return "fn";
    } else if (al_truthy(xaTypIsVecnP(t0))) {
      const vk = xaTypVecnKind(t0);
      return xaGtypMkVn(vk, (al_equal(vk, "vec") ? null : xaVecnPackedElem(vk)), xaTypVecnLen(t0));
    } else if (al_truthy(xaTypIsTupP(t0))) {
      return "vec";
    } else if (al_truthy(xaTypIsOptP(t0))) {
      const in_ = xaTypOptInner(t0);
      return xaGtypMkOpt((al_equal(in_, 1n) ? "i64" : in_));
    } else {
      return t0;
    }
  } else if (al_truthy(xaNormOrDescP(t0))) {
    return xaGtypMkOr(xaGtypNormList(tail(t0), null));
  } else if ((pairp(t0) && al_eq(head(t0), sym("opt")) && al_truthy(xaNormOrDescP(tail(t0))))) {
    return xaGtypMkOpt(xaGtypMkOr(xaGtypNormList(tail(tail(t0)), null)));
  } else {
    return null;
  }
}

/**
 * Static type of an integer literal in the generic checker: a 61-bit fixnum is `i64`; a BigInt still inside
 * the signed 64-bit range stays gradual, because raw `i64` struct fields, `i64-vec` slots and the 64-bit
 * builtins legitimately take one (the `allowbig` codegen path); anything wider is the exact `int`.
 */
export function xaGtypIntLitType(x: unknown): unknown {
  if (al_truthy(xaFixnumFits(x))) {
    return "i64";
  } else if (((x >= -9223372036854775808n) && (x <= 9223372036854775807n))) {
    return null;
  } else {
    return "int";
  }
}

/**
 * Exact-integer and numeric widening lattice shared by unification, container element positions and branch
 * joins: `i64 <: int <: num` and `f64 <: num` hold one way only, so narrowing (`int -> i64`, `num -> int`,
 * `num -> f64`) stays statically rejected and only a predicate refinement recovers the narrower type.
 */
export function xaGtypNumWidenOkP(t1: unknown, t2: unknown): unknown {
  if (al_equal(t2, "num")) {
    return xaStrIn(t1, "i64", "int", "f64", "num");
  } else if (al_equal(t2, "int")) {
    return xaStrIn(t1, "i64", "int");
  } else {
    return null;
  }
}

/** Tests whether a normalized base name is one of the four numeric scalars. */
export function xaGtypNumBaseP(s: unknown): unknown {
  return xaStrIn(s, "i64", "int", "f64", "num");
}

/**
 * Least upper bound of two numeric scalar bases, or `nil` when the pair has no `int`/`num` member (keeping the
 * legacy `i64` vs `f64` join, which widens to gradual `any` rather than collapsing to `num`).
 */
export function xaGtypNumJoinBase(s1: unknown, s2: unknown): unknown {
  if (((al_truthy(xaGtypNumBaseP(s1)) ? xaGtypNumBaseP(s2) : null) === null)) {
    return null;
  } else if (((xaStrIn(s1, "int", "num") === null) && (xaStrIn(s2, "int", "num") === null))) {
    return null;
  } else if ((al_truthy(xaStrIn(s1, "i64", "int")) && al_truthy(xaStrIn(s2, "i64", "int")))) {
    return "int";
  } else {
    return "num";
  }
}

/**
 * Constructs a normalized nullable generic type `("?" t0)` (or `("?" t0 'inf)` when `inf` is non-nil for
 * inferred branch-join nullability), collapsing `any`, `bool`, `list`, `(list T)`, heterogeneous lists, `nil`, and nested `(? ...)`.
 */
export function xaGtypMkOptK(t0: unknown, inf: unknown): unknown {
  if ((t0 === null)) {
    return null;
  } else if (al_equal(t0, "__err__")) {
    return "nil";
  } else if ((al_equal(t0, "bool") || al_equal(t0, "list") || al_equal(t0, "nil"))) {
    return t0;
  } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
    if ((al_truthy(inf) && (!(xaNthSafe(2n, t0) === null)))) {
      return t0;
    } else {
      return ["?", nth(1n, t0)];
    }
  } else if ((pairp(t0) &&
    (al_equal(head(t0), "g") || al_equal(head(t0), "h")) &&
    al_equal(nth(1n, t0), "list"))) {
    return t0;
  } else {
    if (al_truthy(inf)) {
      return ["?", t0, sym("inf")];
    } else {
      return ["?", t0];
    }
  }
}

/** Constructs an explicit normalized nullable generic type `("?" t0)`. */
export function xaGtypMkOpt(t0: unknown): unknown {
  return xaGtypMkOptK(t0, null);
}

/** Tail-recursive structural membership test deduplicating closed-union members. */
export function xaGtypOrMemberP(m: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), m)) {
    return true;
  } else {
    return xaGtypOrMemberP(m, tail(xs));
  }
}

/**
 * Adds one member to a closed-union accumulator `(reversed-members . nullable-flag)`, flattening nested
 * `("or" ...)`, extracting `"nil"` / `("?" T)` nullability, dropping bottom and duplicates; a gradual `any`
 * member poisons the whole union, recorded as the `'any` accumulator.
 */
export function xaGtypOrAdd(m: unknown, acc: unknown): unknown {
  if (al_eq(acc, sym("any"))) {
    return acc;
  } else if ((m === null)) {
    return sym("any");
  } else if (al_equal(m, "__err__")) {
    return acc;
  } else if (al_equal(m, "nil")) {
    return cons(head(acc), true);
  } else if ((pairp(m) && al_equal(head(m), "?"))) {
    return xaGtypOrAdd(nth(1n, m), cons(head(acc), true));
  } else if ((pairp(m) && al_equal(head(m), "or"))) {
    return xaGtypOrAddList(nth(1n, m), acc);
  } else if (al_truthy(xaGtypOrMemberP(m, head(acc)))) {
    return acc;
  } else {
    return cons(cons(m, head(acc)), tail(acc));
  }
}

/** Folds a member list into a closed-union accumulator. */
export function xaGtypOrAddList(ms: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return acc;
  } else {
    return xaGtypOrAddList(tail(ms), xaGtypOrAdd(head(ms), acc));
  }
}

/** Finalizes canonicalized union members into `T`, `("or" ms)`, or their nullable `("?" ...)` wrapper. */
export function xaGtypMkOrFin(rs: unknown, optp: unknown): unknown {
  if ((rs === null)) {
    if (al_truthy(optp)) {
      return "nil";
    } else {
      return null;
    }
  } else if ((tail(rs) === null)) {
    if (al_truthy(optp)) {
      return xaGtypMkOpt(head(rs));
    } else {
      return head(rs);
    }
  } else {
    const u = ["or", rs];
    if (al_truthy(optp)) {
      return xaGtypMkOpt(u);
    } else {
      return u;
    }
  }
}

/**
 * Maximum member count of one canonical closed union; it bounds the member-by-member search the unifier
 * runs for union subtyping.
 */
export function xaGtypOrLim(): unknown {
  return 32n;
}

/**
 * Constructs the canonical closed-union type of `ms`: flattened, deduplicated, `any`-absorbing, with
 * `"nil"` members hoisted into a surrounding `("?" ...)`.
 */
export function xaGtypMkOr(ms: unknown): unknown {
  const acc = xaGtypOrAddList(ms, cons(null, null));
  if (al_eq(acc, sym("any"))) {
    return null;
  } else {
    const rs = reverse(head(acc));
    if ((xaListLen(rs) > xaGtypOrLim())) {
      throw new Error("Type error: closed union exceeds the member type budget");
    } else {
      return xaGtypMkOrFin(rs, tail(acc));
    }
  }
}

/**
 * Tests whether `nil` is a value of some member of a closed union (`"nil"`, `"bool"`, a `list` of any
 * shape, or a nullable `(? T)` member), so `nil` may flow into `(or (list i64) str)` and `(or bool i64)`.
 */
export function xaGtypOrNilOkP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if ((al_equal(head(ms), "nil") ||
    al_equal(head(ms), "bool") ||
    al_equal(head(ms), "list") ||
    (pairp(head(ms)) && al_equal(head(head(ms)), "?")) ||
    (pairp(head(ms)) &&
      (al_equal(head(head(ms)), "g") || al_equal(head(head(ms)), "h")) &&
      al_equal(nth(1n, head(ms)), "list")))) {
    return true;
  } else {
    return xaGtypOrNilOkP(tail(ms));
  }
}

/**
 * Tests whether any member of a closed union is statically known not to be a vector-like value, so an
 * un-narrowed union never reaches `vec-ref` / `vec-set`.
 */
export function xaGtypOrNonVecP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if (al_truthy((() => {
    const k = xaGtypMemberKind(head(ms));
    return (al_bool((!(k === null))) && al_bool((xaStrIn(k, "vec", "tuple", "struct") === null)));
  })())) {
    return true;
  } else {
    return xaGtypOrNonVecP(tail(ms));
  }
}

/**
 * Tests whether a dereferenced type term carries no length or index at all (`pid`, `future`, `strbuf`, a function
 * value), so `len` / `vec-len` / `at` never silently report `i64` for a value that traps at runtime.
 */
export function xaGtypNoLenP(t0: unknown): unknown {
  return (
    al_equal(t0, "pid")
      ? true
      : (
        al_equal(t0, "future")
          ? true
          : (
            al_equal(t0, "strbuf")
              ? true
              : (
                (pairp(t0) && al_equal(head(t0), "fn"))
                  ? true
                  : (
                    pairp(t0)
                      ? (
                        (al_equal(head(t0), "g") || al_equal(head(t0), "m"))
                          ? xaStrIn(nth(1n, t0), "pid", "future")
                          : null
                      )
                      : null
                  )
              )
          )
      )
  );
}

/**
 * Tests whether any member of a closed union carries no length or index, so an un-narrowed union never
 * reaches `len` / `at`.
 */
export function xaGtypOrNonLenP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if (al_truthy((() => {
    const k = xaGtypMemberKind(head(ms));
    return (
      al_bool((!(k === null))) &&
      al_bool((xaStrIn(
        k,
        "str",
        "vec",
        "tuple",
        "struct",
        "map",
        "pvec",
        "list",
        "pair",
        "slice",
        "i64-vec",
        "f64-vec",
        "f32-vec",
        "i32-vec",
        "u8-vec",
        "nil"
      ) === null))
    );
  })())) {
    return true;
  } else {
    return xaGtypOrNonLenP(tail(ms));
  }
}

/**
 * Tests whether any member of a closed union is a value the runtime `at` never indexes: besides the members
 * `xa-gtyp-or-non-len-p` rejects, a map (`at` traps; use `get`) or a persistent vector (use `pvec-ref`).
 */
export function xaGtypOrNonIdxP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if (al_truthy((() => {
    const k = xaGtypMemberKind(head(ms));
    return (
      al_bool((!(k === null))) &&
      al_bool((xaStrIn(
        k,
        "str",
        "vec",
        "tuple",
        "struct",
        "list",
        "pair",
        "slice",
        "i64-vec",
        "f64-vec",
        "f32-vec",
        "i32-vec",
        "u8-vec",
        "nil"
      ) === null))
    );
  })())) {
    return true;
  } else {
    return xaGtypOrNonIdxP(tail(ms));
  }
}

/** Recognizes the canonical closed-union generic type term `("or" (m1 m2 ...))`. */
export function xaGtypOrP(tp: unknown): unknown {
  return (pairp(tp) && (al_equal(head(tp), "or") && pairp(nth(1n, tp))));
}

/** Constructs a 3-elem `("fn" ps r)` when effect is unconstrained (`nil`) or a 4-elem `("fn" ps r eff)` otherwise. */
export function xaGtypMkFn(fps: unknown, fret: unknown, eff: unknown): unknown {
  if ((eff === null)) {
    return ["fn", fps, fret];
  } else {
    return ["fn", fps, fret, eff];
  }
}

/** Returns the optional 4th effect slot `("eff" mask evars)` of a function type term, or `nil` if unconstrained. */
export function xaGtypFnEff(ft: unknown): unknown {
  if ((pairp(ft) && al_equal(head(ft), "fn"))) {
    return xaNthSafe(3n, ft);
  } else {
    return null;
  }
}

/** Formats a parsed effect `("eff" mask evars)` into readable surface syntax (`()`, `!io`, `!e`, `(!io !e)`). */
export function xaGtypFmtEffItems(cs: unknown, evs: unknown, acc: unknown): unknown {
  if ((!(cs === null))) {
    return xaGtypFmtEffItems(tail(cs), evs, cons(("!" + head(cs)), acc));
  } else if ((!(evs === null))) {
    const ev = head(evs);
    return xaGtypFmtEffItems(null, tail(evs), cons((stringp(ev) ? ("!" + ev) : "!e?"), acc));
  } else {
    return reverse(acc);
  }
}

/** Joins a non-empty list of formatted effect tokens with spaces inside parentheses. */
export function xaGtypFmtEffJoin(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return (acc + ")");
  } else {
    const sep = (al_equal(al_len(acc), 1n) ? "" : " ");
    return xaGtypFmtEffJoin(tail(xs), (acc + (sep + head(xs))));
  }
}

/** Pretty-prints an effect term `("eff" mask evars)` for type and capability diagnostics (formatting `nil` as `"dynamic"`). */
export function xaGtypFmtEff(eff: unknown): unknown {
  if ((eff === null)) {
    return "dynamic";
  } else {
    const mask = nth(1n, eff);
    const evs = nth(2n, eff);
    const cs = (al_equal(mask, 0n) ? null : xaMaskToCaps(mask));
    const items = xaGtypFmtEffItems(cs, evs, null);
    if ((items === null)) {
      return "()";
    } else if ((tail(items) === null)) {
      return head(items);
    } else {
      return xaGtypFmtEffJoin(items, "(");
    }
  }
}

/**
 * Generic-unifier term of an effect used as a type argument: a concrete capability (or `!pure`) becomes a
 * closed `("eff" mask ())`, and an effect variable resolves through `tmap` so an instantiated
 * effect-parameterized type substitutes the effect its use site supplied, else it stays rigid.
 */
export function xaGtypEffTerm(x: unknown, tmap: unknown): unknown {
  if (al_truthy(xaEffListTargP(x))) {
    const eff = xaParseFnTypeEff(x, null, null);
    const _chk = xaGtypChkEffVarNames(nth(2n, eff));
    return xaGtypSubstEff(eff, tmap);
  } else {
    const nm = xaEffTokenName(x);
    if (al_eq(nm, sym("cap"))) {
      return xaParseFnTypeEff(x, null, null);
    } else {
      const hit = xaAvlGet(("!" + nm), tmap);
      if (((!(hit === null)) && pairp(tail(hit)) && al_equal(head(tail(hit)), "eff"))) {
        return tail(hit);
      } else {
        return ["eff", 0n, [nm]];
      }
    }
  }
}

/** Tests whether an effect variable token (string or `("euv" id)`) already appears in `xs`. */
export function xaGtypEffVarMemP(v: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(v, head(xs))) {
    return true;
  } else {
    return xaGtypEffVarMemP(v, tail(xs));
  }
}

/** Prepends each effect variable of `xs` not already present in `acc`, keeping substituted effect sets duplicate-free. */
export function xaGtypEffAddUniq(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (al_truthy(xaGtypEffVarMemP(head(xs), acc))) {
    return xaGtypEffAddUniq(tail(xs), acc);
  } else {
    return xaGtypEffAddUniq(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Substitutes effect parameters bound in `tmap` into a parsed `("eff" mask evars)` term, so a field such as
 * `(fn (A) R !e)` of `(Router !io)` is read back with `!io` instead of the formal `!e`.
 */
export function xaGtypSubstEff(eff: unknown, tmap: unknown): unknown {
  if (((eff === null) || (tmap === null) || (nth(2n, eff) === null))) {
    return eff;
  } else {
    return xaGtypSubstEffLoop(nth(2n, eff), tmap, nth(1n, eff), null);
  }
}

/**
 * Tail-recursive worker of `xa-gtyp-subst-eff` folding each formal effect variable into the substituted
 * capability mask and deduplicated residual effect-variable list.
 */
export function xaGtypSubstEffLoop(evs: unknown, tmap: unknown, mask: unknown, acc: unknown): unknown {
  if ((evs === null)) {
    return ["eff", mask, reverse(acc)];
  } else {
    const ev = head(evs);
    const hit = (stringp(ev) ? xaAvlGet(("!" + ev), tmap) : null);
    if (((!(hit === null)) && pairp(tail(hit)) && al_equal(head(tail(hit)), "eff"))) {
      return xaGtypSubstEffLoop(tail(evs), tmap, (mask | nth(1n, tail(hit))), xaGtypEffAddUniq(nth(2n, tail(hit)), acc));
    } else {
      return xaGtypSubstEffLoop(tail(evs), tmap, mask, (al_truthy(xaGtypEffVarMemP(ev, acc)) ? acc : cons(ev, acc)));
    }
  }
}

/**
 * Rejects `!unique` and any other reserved word used as an effect VARIABLE. `!unique` reads as a
 * uniqueness annotation everywhere else in the surface syntax, so binding it as an effect parameter
 * would make `(Bad !unique)` mean two different things in two different passes.
 */
export function xaGtypChkEffVarName(nm: unknown): unknown {
  if (al_equal(nm, "unique")) {
    throw new Error("Type error: !unique is not a valid effect variable");
  } else {
    return true;
  }
}

/** Validates every effect variable name in an effect-list type argument against `xa-gtyp-chk-eff-var-name`. */
export function xaGtypChkEffVarNames(evs: unknown): unknown {
  if ((evs === null)) {
    return true;
  } else {
    const _c = xaGtypChkEffVarName(head(evs));
    return xaGtypChkEffVarNames(tail(evs));
  }
}

/**
 * Raises the kind mismatch between a declared type parameter and the argument written at a use site:
 * an effect parameter (`!e`) demands an effect argument (`!io`, `!pure`, `!e2`) and a type parameter
 * demands a type, because the two live in different kinds and are substituted by different machinery.
 */
export function xaGtypKindErr(hs: unknown, param: unknown, arg: unknown, wantEff: unknown): unknown {
  throw new Error(("Type error: Type " + (hs + ((al_truthy(wantEff) ? " expects an effect argument for " : " expects a type argument for ") + (param + (", got " + al_str(arg)))))));
}

/**
 * Checks every written type argument of a parameterized nominal type against its declared parameter's
 * kind. `params` keeps declaration order with effect parameters marked by their `!` prefix; a `nil`
 * `params` (a builtin container, or a type whose header is not recorded) admits no effect argument at all.
 */
export function xaGtypChkTargKinds(hs: unknown, params: unknown, args: unknown): unknown {
  if ((args === null)) {
    return true;
  } else {
    const p = (pairp(params) ? head(params) : null);
    const pstr = (stringp(p) ? p : "");
    const wantEff = (al_bool((al_len(pstr) > 0n)) && al_equal(al_at(pstr, 0n), 33n));
    const got = (al_truthy(xaEffListTargP(head(args))) ? sym("cap") : xaEffTokenName(head(args)));
    if ((al_truthy(wantEff) && (got === null))) {
      return xaGtypKindErr(hs, pstr, head(args), true);
    } else if (((wantEff === null) && (!(got === null)))) {
      return xaGtypKindErr(hs, (al_equal(pstr, "") ? "this position" : pstr), head(args), null);
    } else {
      return xaGtypChkTargKinds(hs, (pairp(params) ? tail(params) : null), tail(args));
    }
  }
}

/**
 * Primitive or declared type a bare type symbol names in the generic pass. A `num` or `number` the program
 * declares a struct, ADT or alias for resolves to that declaration; every other name keeps `xa-norm-sym-type`.
 */
export function xaGtypSymType(low: unknown, st0: unknown): unknown {
  if ((al_truthy(xaNumPrimNameP(low)) && al_truthy(xaTdeclAnyP(low, st0)))) {
    return ("struct:" + low);
  } else {
    return xaNormSymType(low);
  }
}

/**
 * Explicit-stack evaluator instantiating a raw surface type expression into a generic-unifier term (`"tp"`,
 * `"uv"`, `"g"`, `"?"`, `"values"`, `"fn"`, or base string).
 */
export function xaGtypRawEval(rawt: unknown, tmap: unknown, st0: unknown, kstk: unknown): unknown {
  if (((rawt === null) || al_equal(rawt, 0n))) {
    return xaGtypRawCont(null, tmap, st0, kstk);
  } else if (al_equal(rawt, 1n)) {
    return xaGtypRawCont("i64", tmap, st0, kstk);
  } else if ((!(xaEffTokenName(rawt) === null))) {
    const _evn = xaGtypChkEffVarName(xaEffTokenName(rawt));
    return xaGtypRawCont(xaGtypEffTerm(rawt, tmap), tmap, st0, kstk);
  } else if (al_truthy(xaEffListTargP(rawt))) {
    return xaGtypRawCont(xaGtypEffTerm(rawt, tmap), tmap, st0, kstk);
  } else if ((!(xaVecnParse(rawt) === null))) {
    const pr = xaVecnParse(rawt);
    const vn = xaVecnCheckLen(pr, rawt);
    const vk = nth(0n, pr);
    if (al_equal(vk, "vec")) {
      return xaGtypRawEval(nth(1n, pr), tmap, st0, cons([10n, vk, vn], kstk));
    } else {
      return xaGtypRawCont(xaGtypMkVn(vk, xaVecnPackedElem(vk), vn), tmap, st0, kstk);
    }
  } else if (al_truthy(xaTypeIsUniqueP(rawt))) {
    const ubase = xaTypeUniqueBase(rawt);
    if ((pairp(rawt) && pairp(tail(rawt)))) {
      const args = tail(rawt);
      return xaGtypRawEval(head(args), tmap, st0, cons([0n, ubase, null, tail(args)], kstk));
    } else {
      return xaGtypRawCont(xaGtypNormBase(ubase), tmap, st0, kstk);
    }
  } else if (stringp(rawt)) {
    return xaGtypRawCont(xaGtypNormBase(rawt), tmap, st0, kstk);
  } else if (symbolp(rawt)) {
    const low = stringDowncase(al_str(rawt));
    const thit = xaAvlGet(low, tmap);
    if ((!(thit === null))) {
      return xaGtypRawCont(tail(thit), tmap, st0, kstk);
    } else {
      const alltp = xaSbGetVal(" ?all_tparams", st0);
      if (al_truthy(xaSbHasP(low, alltp))) {
        return xaGtypRawCont(["tp", low], tmap, st0, kstk);
      } else {
        return xaGtypRawCont(xaGtypNormBase(xaGtypSymType(low, st0)), tmap, st0, kstk);
      }
    }
  } else if ((pairp(rawt) && symbolp(head(rawt)))) {
    const hs = stringDowncase(al_str(head(rawt)));
    const tm = xaSbGetVal((" ?typmeta:" + hs), st0);
    if (((!(tm === null)) && (nth(0n, tm) > 0n))) {
      const args = tail(rawt);
      if ((args === null)) {
        return xaGtypRawCont(("struct:" + hs), tmap, st0, kstk);
      } else {
        const _kc = xaGtypChkTargKinds(hs, nth(1n, tm), args);
        return xaGtypRawEval(head(args), tmap, st0, cons([0n, hs, null, tail(args)], kstk));
      }
    } else if ((al_equal(hs, "vec") ||
      al_equal(hs, "list") ||
      al_equal(hs, "pvec") ||
      al_equal(hs, "map") ||
      al_equal(hs, "pair") ||
      al_equal(hs, "tuple") ||
      al_equal(hs, "pid") ||
      al_equal(hs, "future"))) {
      const args = tail(rawt);
      if ((args === null)) {
        return xaGtypRawCont(hs, tmap, st0, kstk);
      } else {
        const _kc = xaGtypChkTargKinds(hs, null, args);
        return xaGtypRawEval(head(args), tmap, st0, cons([0n, hs, null, tail(args)], kstk));
      }
    } else if (al_equal(hs, "or")) {
      const args = xaOrNilMembersAsType(tail(rawt), null);
      if ((args === null)) {
        return xaGtypRawCont(null, tmap, st0, kstk);
      } else if ((tail(args) === null)) {
        return xaGtypRawEval(head(args), tmap, st0, kstk);
      } else {
        return xaGtypRawEval(head(args), tmap, st0, cons([5n, null, tail(args)], kstk));
      }
    } else if (al_equal(hs, "?")) {
      if (pairp(tail(rawt))) {
        return xaGtypRawEval(nth(1n, rawt), tmap, st0, cons([4n], kstk));
      } else {
        return xaGtypRawCont(null, tmap, st0, kstk);
      }
    } else if (al_equal(hs, "fn")) {
      const args = tail(rawt);
      const alen = xaListLen(args);
      if (((al_equal(alen, 2n) || al_equal(alen, 3n)) && al_truthy(xaProperListP(head(args))))) {
        const fps = head(args);
        const fret = nth(1n, args);
        const feff = (al_equal(alen, 3n) ? xaGtypSubstEff(xaParseFnTypeEff(nth(2n, args), null, null), tmap) : null);
        if ((fps === null)) {
          return xaGtypRawEval(fret, tmap, st0, cons([2n, null, feff], kstk));
        } else {
          return xaGtypRawEval(head(fps), tmap, st0, cons([1n, null, tail(fps), fret, feff], kstk));
        }
      } else {
        return xaGtypRawCont("fn", tmap, st0, kstk);
      }
    } else if (al_equal(hs, "values")) {
      const args = tail(rawt);
      if ((args === null)) {
        return xaGtypRawCont(null, tmap, st0, kstk);
      } else if ((tail(args) === null)) {
        return xaGtypRawEval(head(args), tmap, st0, kstk);
      } else {
        return xaGtypRawEval(head(args), tmap, st0, cons([3n, null, tail(args)], kstk));
      }
    } else if ((al_equal(hs, "struct") && pairp(tail(rawt)) && symbolp(nth(1n, rawt)))) {
      return xaGtypRawCont(("struct:" + stringDowncase(al_str(nth(1n, rawt)))), tmap, st0, kstk);
    } else {
      const args = tail(rawt);
      if ((args === null)) {
        return xaGtypRawCont(("struct:" + hs), tmap, st0, kstk);
      } else {
        return xaGtypRawEval(head(args), tmap, st0, cons([0n, hs, null, tail(args)], kstk));
      }
    }
  } else {
    return xaGtypRawCont(null, tmap, st0, kstk);
  }
}

/** Continuation step of `xa-gtyp-raw-eval` assembling `("g" ...)`, `("fn" ...)`, `("values" ...)`, and `("?" ...)` terms. */
export function xaGtypRawCont(val: unknown, tmap: unknown, st0: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(2n, fr));
      const todo = nth(3n, fr);
      if ((todo === null)) {
        return xaGtypRawCont(["g", nth(1n, fr), reverse(ndone)], tmap, st0, rem);
      } else {
        return xaGtypRawEval(head(todo), tmap, st0, cons([0n, nth(1n, fr), ndone, tail(todo)], rem));
      }
    } else if (al_equal(kind, 1n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypRawEval(nth(3n, fr), tmap, st0, cons([2n, reverse(ndone), nth(4n, fr)], rem));
      } else {
        return xaGtypRawEval(head(todo), tmap, st0, cons([1n, ndone, tail(todo), nth(3n, fr), nth(4n, fr)], rem));
      }
    } else if (al_equal(kind, 2n)) {
      return xaGtypRawCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), tmap, st0, rem);
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypRawCont(["values", reverse(ndone), true], tmap, st0, rem);
      } else {
        return xaGtypRawEval(head(todo), tmap, st0, cons([3n, ndone, tail(todo)], rem));
      }
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypRawCont(xaGtypMkOr(reverse(ndone)), tmap, st0, rem);
      } else {
        return xaGtypRawEval(head(todo), tmap, st0, cons([5n, ndone, tail(todo)], rem));
      }
    } else if (al_equal(kind, 10n)) {
      return xaGtypRawCont(xaGtypMkVn(nth(1n, fr), val, nth(2n, fr)), tmap, st0, rem);
    } else {
      return xaGtypRawCont(xaGtypMkOpt(val), tmap, st0, rem);
    }
  }
}

/** Builds a rigid skolem substitution map (`tp -> ("tp" tp)`) for checking a generic function's own body. */
export function xaGtypSkolemTmap(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    return xaGtypSkolemTmap(tail(tps), xaAvlPut(head(tps), ["tp", head(tps)], acc));
  }
}

/** Instantiates a list of raw surface type expressions under a type-parameter substitution map `tmap`. */
export function xaGtypRawList(xs: unknown, tmap: unknown, st0: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaGtypRawList(tail(xs), tmap, st0, cons(xaGtypRawEval(head(xs), tmap, st0, null), acc));
  }
}

/** Zips formal generic type-parameter names with concrete type arguments into an AVL substitution map. */
export function xaGtypBindTmap(tps: unknown, targs: unknown, tmap: unknown): unknown {
  if (((tps === null) || (targs === null))) {
    return tmap;
  } else {
    return xaGtypBindTmap(tail(tps), tail(targs), xaAvlPut(head(tps), head(targs), tmap));
  }
}

/** Allocates fresh unification variables `("uv" id)` for every generic type parameter referenced in a signature. */
export function xaGtypFreshTmapLoop(stk: unknown, alltp: unknown, tmap: unknown, gid: unknown): unknown {
  if (((alltp === null) || (stk === null))) {
    return cons(tmap, gid);
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const low = stringDowncase(al_str(x));
      if (((!(xaSbHasP(low, alltp) === null)) && (xaSbHasP(low, tmap) === null))) {
        return xaGtypFreshTmapLoop(rem, alltp, xaAvlPut(low, ["uv", gid], tmap), (gid + 1n));
      } else {
        return xaGtypFreshTmapLoop(rem, alltp, tmap, gid);
      }
    } else if (pairp(x)) {
      return xaGtypFreshTmapLoop(cons(head(x), cons(tail(x), rem)), alltp, tmap, gid);
    } else {
      return xaGtypFreshTmapLoop(rem, alltp, tmap, gid);
    }
  }
}

/** Marks type parameters absent from a variant's fields as bottom, so joins can use the other variant's payload type. */
export function xaGtypVariantBottom(params: unknown, used: unknown, tmap: unknown): unknown {
  if ((params === null)) {
    return tmap;
  } else {
    return xaGtypVariantBottom(tail(params), used, (al_truthy(xaSbHasP(head(params), used)) ? tmap : xaAvlPut(head(params), "__err__", tmap)));
  }
}

/** Refines a variant's return type without constraining any type parameter that its fields actually use. */
export function xaGtypVariantTmap(params: unknown, fields: unknown, tmap: unknown): unknown {
  return xaGtypVariantBottom(params, head(xaGtypFreshTmapLoop([fields], xaStrListToAvl(params, null), null, 0n)), tmap);
}

/** Allocates fresh unification variables for an explicit list of generic type-parameter names. */
export function xaGtypFreshFromList(tps: unknown, tmap: unknown, gid: unknown): unknown {
  if ((tps === null)) {
    return cons(tmap, gid);
  } else {
    const tp = head(tps);
    if ((xaSbHasP(tp, tmap) === null)) {
      return xaGtypFreshFromList(tail(tps), xaAvlPut(tp, ["uv", gid], tmap), (gid + 1n));
    } else {
      return xaGtypFreshFromList(tail(tps), tmap, gid);
    }
  }
}

/** Extracts the ordered list of allocated unification variables corresponding to a type's formal `tps`. */
export function xaGtypUvsFromTmap(tps: unknown, tmap: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    const hit = xaAvlGet(head(tps), tmap);
    return xaGtypUvsFromTmap(tail(tps), tmap, cons(((hit === null) ? null : tail(hit)), acc));
  }
}

/**
 * Substitution key of unification variable id `id`: the fixnum itself (hashed and compared without building a
 * string), else its printed form as before.
 */
export function xaGtypUvKey(id: unknown): unknown {
  if ((numberp(id) && (!f64p(id)))) {
    return id;
  } else {
    return al_str(id);
  }
}

/** Follows unification-variable chains without a presence pair; a stored nil still means `any`. */
export function xaGtypDeref(tp: unknown, subst: unknown): unknown {
  if ((al_truthy(subst) && pairp(tp) && al_equal(head(tp), "uv"))) {
    const key = xaGtypUvKey(nth(1n, tp));
    const val = subst.get(key);
    if (al_truthy(val)) {
      return xaGtypDeref(val, subst);
    } else if (subst.has(key)) {
      return null;
    } else {
      return tp;
    }
  } else {
    return tp;
  }
}

/**
 * Size budget (term nodes) for one resolved/unified generic type: resolution copies shared sub-terms per occurrence,
 * so `(cons v v)` chains and nested generic calls (`(dup (dup ...))`) would otherwise grow exponentially.
 */
export function xaGtypSizeLim(): unknown {
  return 4096n;
}

/** Rejects a generic type operation whose node count `n` passed the budget with a clean compile-time error. */
export function xaGtypSizeChk(n: unknown, lim: unknown): unknown {
  if ((n > lim)) {
    throw new Error("Type error: inferred type exceeds the type size budget");
  } else {
    return true;
  }
}

/**
 * Module-wide generic inference work budget: 200000 charged type nodes in Tier-1 sandbox compiles (a typed program
 * plus the stdlib uses about 20000-60000), else unbounded (nil).
 */
export function xaGtypWorkLim(mod: unknown): unknown {
  if (al_truthy(xaCmodSandboxP(mod))) {
    return 200000n;
  } else {
    return null;
  }
}

/** Counts the nodes of generic type terms (dereferencing bound unification variables), stopping once past `lim`. */
export function xaGtypSizeN(stk: unknown, subst: unknown, n: unknown, lim: unknown): unknown {
  if (((stk === null) || (n > lim))) {
    return n;
  } else {
    const t0 = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m")))) {
      const s1 = xaRevPrepend(nth(2n, t0), rem);
      const lits = xaNthSafe(3n, t0);
      const s2 = (pairp(lits) ? xaRevPrepend(lits, s1) : s1);
      return xaGtypSizeN(s2, subst, (n + 1n), lim);
    } else if ((pairp(t0) && al_equal(head(t0), "h"))) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypSizeN((pairp(lits) ? xaRevPrepend(lits, rem) : rem), subst, (n + 1n), lim);
    } else if ((pairp(t0) && al_equal(head(t0), "values"))) {
      return xaGtypSizeN(xaRevPrepend(nth(1n, t0), rem), subst, (n + 1n), lim);
    } else if (al_truthy(xaGtypOrP(t0))) {
      return xaGtypSizeN(xaRevPrepend(nth(1n, t0), rem), subst, (n + 1n), lim);
    } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
      return xaGtypSizeN(cons(nth(1n, t0), rem), subst, (n + 1n), lim);
    } else if ((pairp(t0) && al_equal(head(t0), "fn"))) {
      return xaGtypSizeN(cons(nth(2n, t0), xaRevPrepend(nth(1n, t0), rem)), subst, (n + 1n), lim);
    } else if ((pairp(t0) && al_equal(head(t0), "u"))) {
      return xaGtypSizeN(cons(nth(1n, t0), cons(nth(2n, t0), rem)), subst, (n + 1n), lim);
    } else if (al_truthy(xaGtypVnP(t0))) {
      return xaGtypSizeN(cons(nth(2n, t0), rem), subst, (n + 1n), lim);
    } else if ((pairp(t0) && al_equal(head(t0), "poly"))) {
      return xaGtypSizeN(cons(nth(2n, t0), rem), subst, (n + 1n), lim);
    } else {
      return xaGtypSizeN(rem, subst, (n + 1n), lim);
    }
  }
}

/**
 * Checker state slots: fn, funs, ft2, st0, mset, grtbl, isinf, skolem map, wlim, raw-signature index,
 * `" ?strict_tc"`, precomputed monomorphic signature index, pre-normalized `ft2` index, `" ?has-user-std"`, and `" ?has-struct-data"`.
 */
export function xaGtypMakeState(fn: unknown, funs: unknown, ft2: unknown, st0: unknown, mset: unknown, grtbl: unknown, isinf: unknown, sktmap: unknown, wlim: unknown): unknown {
  return [
    fn,
    funs,
    ft2,
    st0,
    mset,
    grtbl,
    isinf,
    sktmap,
    wlim,
    xaSbGetVal(" ?gfn-index", st0),
    (al_bool((!(st0 === null))) && al_bool((!(xaSbGetVal(" ?strict_tc", st0) === null)))),
    xaSbGetVal(" ?gfn-mono", st0),
    xaSbGetVal(" ?ft2-norm", st0),
    (al_bool((!(st0 === null))) && al_bool((!(xaSbGetVal(" ?has-user-std", st0) === null)))),
    (al_bool((!(st0 === null))) && al_bool((!(xaSbGetVal(" ?has-struct-data", st0) === null))))
  ];
}

/**
 * Charges a sub-expression's type size (capped by `xa-gtyp-size-lim`) to the work clock kept in the fresh-id counter
 * of `dyn` (ids only stay monotone) whenever `state` carries a budget, failing once the clock passes it.
 */
export function xaGtypCharge(val: unknown, wlim: unknown, dyn: unknown): unknown {
  const w = (tail(dyn) + xaGtypSizeN([val], head(dyn), 0n, xaGtypSizeLim()));
  if ((w > wlim)) {
    throw new Error("Type error: type inference exceeds the sandbox work budget");
  } else {
    return cons(head(dyn), w);
  }
}

/**
 * Explicit-stack deep substitution replacing all bound unification variables inside `"g"`, `"m"`, `"h"`,
 * `"values"`, `"?"`, `"fn"`, and `"u"` types; every visited node counts toward `xa-gtyp-size-lim`.
 */
export function xaGtypResolveEval(tp: unknown, subst: unknown, kstk: unknown): unknown {
  if (((kstk === null) && (!pairp(tp)))) {
    return tp;
  } else {
    return xaGtypResolveEv(tp, subst, kstk, 0n);
  }
}

/** Worker of `xa-gtyp-resolve-eval` threading the visited-node count `n`. */
export function xaGtypResolveEv(tp: unknown, subst: unknown, kstk: unknown, n: unknown): unknown {
  const d = xaGtypDeref(tp, subst);
  const _c = xaGtypSizeChk(n, xaGtypSizeLim());
  if ((pairp(d) && (al_equal(head(d), "g") || al_equal(head(d), "m")) && pairp(nth(2n, d)))) {
    const args = nth(2n, d);
    const lits = xaNthSafe(3n, d);
    return xaGtypResolveEv(head(args), subst, cons([0n, head(d), nth(1n, d), null, tail(args), lits], kstk), (n + 1n));
  } else if ((pairp(d) && al_equal(head(d), "h") && pairp(xaNthSafe(2n, d)))) {
    const lits = nth(2n, d);
    return xaGtypResolveEv(head(lits), subst, cons([8n, nth(1n, d), null, tail(lits)], kstk), (n + 1n));
  } else if ((pairp(d) && al_equal(head(d), "values") && pairp(nth(1n, d)))) {
    const ts = nth(1n, d);
    const expl = xaNthSafe(2n, d);
    return xaGtypResolveEv(head(ts), subst, cons([5n, null, tail(ts), expl], kstk), (n + 1n));
  } else if (al_truthy(xaGtypOrP(d))) {
    const ms = nth(1n, d);
    return xaGtypResolveEv(head(ms), subst, cons([9n, null, tail(ms)], kstk), (n + 1n));
  } else if ((pairp(d) && al_equal(head(d), "?"))) {
    return xaGtypResolveEv(nth(1n, d), subst, cons([6n, xaNthSafe(2n, d)], kstk), (n + 1n));
  } else if ((pairp(d) && al_equal(head(d), "fn"))) {
    const fps = nth(1n, d);
    const fret = nth(2n, d);
    const feff = xaGtypFnEff(d);
    if ((fps === null)) {
      return xaGtypResolveEv(fret, subst, cons([2n, null, feff], kstk), (n + 1n));
    } else {
      return xaGtypResolveEv(head(fps), subst, cons([1n, null, tail(fps), fret, feff], kstk), (n + 1n));
    }
  } else if ((pairp(d) && al_equal(head(d), "u"))) {
    return xaGtypResolveEv(nth(1n, d), subst, cons([3n, nth(2n, d)], kstk), (n + 1n));
  } else if (al_truthy(xaGtypVnP(d))) {
    return xaGtypResolveEv(nth(2n, d), subst, cons([10n, nth(1n, d), nth(3n, d), xaNthSafe(4n, d)], kstk), (n + 1n));
  } else {
    return xaGtypResolveCont(d, subst, kstk, (n + 1n));
  }
}

/** Continuation step of `xa-gtyp-resolve-eval` rebuilding resolved `"g"`, `"h"`, `"values"`, `"?"`, `"fn"`, and `"u"` terms. */
export function xaGtypResolveCont(val: unknown, subst: unknown, kstk: unknown, n: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(3n, fr));
      const todo = nth(4n, fr);
      const lits = nth(5n, fr);
      if ((todo === null)) {
        const rargs = reverse(ndone);
        if (pairp(lits)) {
          return xaGtypResolveEv(head(lits), subst, cons([7n, nth(1n, fr), nth(2n, fr), rargs, null, tail(lits)], rem), n);
        } else if ((!(lits === null))) {
          return xaGtypResolveCont([nth(1n, fr), nth(2n, fr), rargs, lits], subst, rem, n);
        } else {
          return xaGtypResolveCont([nth(1n, fr), nth(2n, fr), rargs], subst, rem, n);
        }
      } else {
        return xaGtypResolveEv(head(todo), subst, cons([0n, nth(1n, fr), nth(2n, fr), ndone, tail(todo), lits], rem), n);
      }
    } else if (al_equal(kind, 1n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypResolveEv(nth(3n, fr), subst, cons([2n, reverse(ndone), nth(4n, fr)], rem), n);
      } else {
        return xaGtypResolveEv(head(todo), subst, cons([1n, ndone, tail(todo), nth(3n, fr), nth(4n, fr)], rem), n);
      }
    } else if (al_equal(kind, 2n)) {
      return xaGtypResolveCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), subst, rem, n);
    } else if (al_equal(kind, 3n)) {
      return xaGtypResolveEv(nth(1n, fr), subst, cons([4n, val], rem), n);
    } else if (al_equal(kind, 4n)) {
      return xaGtypResolveCont(["u", nth(1n, fr), val], subst, rem, n);
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      const expl = nth(3n, fr);
      if ((todo === null)) {
        return xaGtypResolveCont((al_truthy(expl) ? ["values", reverse(ndone), true] : ["values", reverse(ndone)]), subst, rem, n);
      } else {
        return xaGtypResolveEv(head(todo), subst, cons([5n, ndone, tail(todo), expl], rem), n);
      }
    } else if (al_equal(kind, 6n)) {
      return xaGtypResolveCont(xaGtypMkOptK(val, nth(1n, fr)), subst, rem, n);
    } else if (al_equal(kind, 7n)) {
      const ndone = cons(val, nth(4n, fr));
      const todo = nth(5n, fr);
      if ((todo === null)) {
        return xaGtypResolveCont([nth(1n, fr), nth(2n, fr), nth(3n, fr), reverse(ndone)], subst, rem, n);
      } else {
        return xaGtypResolveEv(head(todo), subst, cons([7n, nth(1n, fr), nth(2n, fr), nth(3n, fr), ndone, tail(todo)], rem), n);
      }
    } else if (al_equal(kind, 9n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypResolveCont(xaGtypMkOr(reverse(ndone)), subst, rem, n);
      } else {
        return xaGtypResolveEv(head(todo), subst, cons([9n, ndone, tail(todo)], rem), n);
      }
    } else if (al_equal(kind, 10n)) {
      return xaGtypResolveCont(xaGtypMkVnK(nth(1n, fr), val, nth(2n, fr), nth(3n, fr)), subst, rem, n);
    } else {
      const ndone = cons(val, nth(2n, fr));
      const todo = nth(3n, fr);
      if ((todo === null)) {
        return xaGtypResolveCont(["h", nth(1n, fr), reverse(ndone)], subst, rem, n);
      } else {
        return xaGtypResolveEv(head(todo), subst, cons([8n, nth(1n, fr), ndone, tail(todo)], rem), n);
      }
    }
  }
}

/** Deeply resolves every type term in a list under `subst`. */
export function xaGtypResolveList(xs: unknown, subst: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaGtypResolveList(tail(xs), subst, cons(xaGtypResolveEval(head(xs), subst, null), acc));
  }
}

/** Explicit-stack pretty-printer formatting a generic/unifier/function/nullable/values/union type for diagnostics (bounded at 256 visited nodes). */
export function xaGtypFmtEval(tp: unknown, subst: unknown, kstk: unknown): unknown {
  return xaGtypFmtEvalN(tp, subst, kstk, 0n);
}

/** Worker of `xa-gtyp-fmt-eval` threading visited-node budget `n`, truncating huge DAGs to `"..."` once `n > 256`. */
export function xaGtypFmtEvalN(tp: unknown, subst: unknown, kstk: unknown, n: unknown): unknown {
  if ((n > 256n)) {
    return xaGtypFmtContN("...", subst, kstk, n);
  } else {
    const d = xaGtypDeref(tp, subst);
    const n1 = al_wrap((n + 1n));
    if ((d === null)) {
      return xaGtypFmtContN("any", subst, kstk, n1);
    } else if (al_equal(d, "__het__")) {
      return xaGtypFmtContN("mixed", subst, kstk, n1);
    } else if (al_equal(d, "__err__")) {
      return xaGtypFmtContN("?", subst, kstk, n1);
    } else if (stringp(d)) {
      return xaGtypFmtContN(d, subst, kstk, n1);
    } else if ((pairp(d) && al_equal(head(d), "uv"))) {
      return xaGtypFmtContN("?", subst, kstk, n1);
    } else if ((pairp(d) && al_equal(head(d), "tp"))) {
      return xaGtypFmtContN(nth(1n, d), subst, kstk, n1);
    } else if ((pairp(d) && al_equal(head(d), "h"))) {
      return xaGtypFmtContN((nth(1n, d) + " (heterogeneous)"), subst, kstk, n1);
    } else if ((pairp(d) && al_equal(head(d), "values"))) {
      const ts = nth(1n, d);
      if (pairp(ts)) {
        return xaGtypFmtEvalN(head(ts), subst, cons([0n, "values", "", tail(ts)], kstk), n1);
      } else {
        return xaGtypFmtContN("(values)", subst, kstk, n1);
      }
    } else if (al_truthy(xaGtypOrP(d))) {
      const ms = nth(1n, d);
      return xaGtypFmtEvalN(head(ms), subst, cons([0n, "or", "", tail(ms)], kstk), n1);
    } else if ((pairp(d) && al_equal(head(d), "?"))) {
      return xaGtypFmtEvalN(nth(1n, d), subst, cons([5n], kstk), n1);
    } else if ((pairp(d) &&
      al_equal(head(d), "g") &&
      al_equal(nth(1n, d), "vec") &&
      pairp(nth(2n, d)) &&
      (xaGtypDeref(head(nth(2n, d)), subst) === null) &&
      (!(xaNthSafe(3n, d) === null)))) {
      return xaGtypFmtContN("vec", subst, kstk, n1);
    } else if ((pairp(d) && (al_equal(head(d), "g") || al_equal(head(d), "m")) && pairp(nth(2n, d)))) {
      const args = nth(2n, d);
      return xaGtypFmtEvalN(head(args), subst, cons([0n, nth(1n, d), "", tail(args)], kstk), n1);
    } else if ((pairp(d) && al_equal(head(d), "fn"))) {
      const fps = nth(1n, d);
      const fret = nth(2n, d);
      const feff = xaGtypFnEff(d);
      if ((fps === null)) {
        return xaGtypFmtEvalN(fret, subst, cons([2n, "", feff], kstk), n1);
      } else {
        return xaGtypFmtEvalN(head(fps), subst, cons([1n, "", tail(fps), fret, feff], kstk), n1);
      }
    } else if ((pairp(d) && al_equal(head(d), "u"))) {
      return xaGtypFmtEvalN(nth(1n, d), subst, cons([3n, nth(2n, d)], kstk), n1);
    } else if ((pairp(d) && al_equal(head(d), "eff"))) {
      return xaGtypFmtContN(xaGtypFmtEff(d), subst, kstk, n1);
    } else if (al_truthy(xaGtypVnP(d))) {
      if (al_equal(nth(1n, d), "vec")) {
        return xaGtypFmtEvalN(nth(2n, d), subst, cons([6n, "vec", al_str(nth(3n, d))], kstk), n1);
      } else {
        return xaGtypFmtContN(("(" + (nth(1n, d) + (" " + (al_str(nth(3n, d)) + ")")))), subst, kstk, n1);
      }
    } else {
      return xaGtypFmtContN("any", subst, kstk, n1);
    }
  }
}

/** Continuation step of `xa-gtyp-fmt-eval-n` formatting `(Name Arg1 Arg2)`, `(? T)`, `(fn (A B) R [eff])`, and `(union A B)`. */
export function xaGtypFmtContN(val: unknown, subst: unknown, kstk: unknown, n: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if ((n > 256n)) {
      return xaGtypFmtContN("...", subst, rem, n);
    } else if (al_equal(kind, 0n)) {
      const nacc = (nth(2n, fr) + (" " + val));
      const todo = nth(3n, fr);
      if ((todo === null)) {
        return xaGtypFmtContN(("(" + (nth(1n, fr) + (nacc + ")"))), subst, rem, n);
      } else {
        return xaGtypFmtEvalN(head(todo), subst, cons([0n, nth(1n, fr), nacc, tail(todo)], rem), n);
      }
    } else if (al_equal(kind, 1n)) {
      const cur = nth(1n, fr);
      const nacc = (al_equal(al_len(cur), 0n) ? val : (cur + (" " + val)));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypFmtEvalN(nth(3n, fr), subst, cons([2n, nacc, nth(4n, fr)], rem), n);
      } else {
        return xaGtypFmtEvalN(head(todo), subst, cons([1n, nacc, tail(todo), nth(3n, fr), nth(4n, fr)], rem), n);
      }
    } else if (al_equal(kind, 2n)) {
      const feff = nth(2n, fr);
      if (((feff === null) || (al_equal(nth(1n, feff), 0n) && (nth(2n, feff) === null)))) {
        return xaGtypFmtContN(("(fn (" + (nth(1n, fr) + (") " + (val + ")")))), subst, rem, n);
      } else {
        return xaGtypFmtContN(("(fn (" + (nth(1n, fr) + (") " + (val + (" " + (xaGtypFmtEff(feff) + ")")))))), subst, rem, n);
      }
    } else if (al_equal(kind, 3n)) {
      return xaGtypFmtEvalN(nth(1n, fr), subst, cons([4n, val], rem), n);
    } else if (al_equal(kind, 4n)) {
      return xaGtypFmtContN(("(union " + (nth(1n, fr) + (" " + (val + ")")))), subst, rem, n);
    } else if (al_equal(kind, 6n)) {
      return xaGtypFmtContN(("(" + (nth(1n, fr) + (" " + (val + (" " + (nth(2n, fr) + ")")))))), subst, rem, n);
    } else {
      return xaGtypFmtContN(("(? " + (val + ")")), subst, rem, n);
    }
  }
}

/** Explicit-stack occurs check preventing cyclic/infinite unification bindings (bounded by 4x `xa-gtyp-size-lim` nodes). */
export function xaGtypOccursP(uid: unknown, stk: unknown, subst: unknown): unknown {
  return xaGtypOccursN(uid, stk, subst, 0n);
}

/** Worker of `xa-gtyp-occurs-p` threading the visited-node count `n`. */
export function xaGtypOccursN(uid: unknown, stk: unknown, subst: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const t0 = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    const n1 = (n + 1n);
    const _c = xaGtypSizeChk(n1, (4n * xaGtypSizeLim()));
    if ((pairp(t0) && al_equal(head(t0), "uv"))) {
      if (al_equal(nth(1n, t0), uid)) {
        return true;
      } else {
        return xaGtypOccursN(uid, rem, subst, n1);
      }
    } else if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m")))) {
      const s1 = xaRevPrepend(nth(2n, t0), rem);
      const lits = xaNthSafe(3n, t0);
      const s2 = (pairp(lits) ? xaRevPrepend(lits, s1) : s1);
      return xaGtypOccursN(uid, s2, subst, n1);
    } else if ((pairp(t0) && al_equal(head(t0), "h"))) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypOccursN(uid, (pairp(lits) ? xaRevPrepend(lits, rem) : rem), subst, n1);
    } else if ((pairp(t0) && al_equal(head(t0), "values"))) {
      return xaGtypOccursN(uid, xaRevPrepend(nth(1n, t0), rem), subst, n1);
    } else if (al_truthy(xaGtypOrP(t0))) {
      return xaGtypOccursN(uid, xaRevPrepend(nth(1n, t0), rem), subst, n1);
    } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
      return xaGtypOccursN(uid, cons(nth(1n, t0), rem), subst, n1);
    } else if ((pairp(t0) && al_equal(head(t0), "fn"))) {
      return xaGtypOccursN(uid, cons(nth(2n, t0), xaRevPrepend(nth(1n, t0), rem)), subst, n1);
    } else if ((pairp(t0) && al_equal(head(t0), "u"))) {
      return xaGtypOccursN(uid, cons(nth(1n, t0), cons(nth(2n, t0), rem)), subst, n1);
    } else if (al_truthy(xaGtypVnP(t0))) {
      return xaGtypOccursN(uid, cons(nth(2n, t0), rem), subst, n1);
    } else {
      return xaGtypOccursN(uid, rem, subst, n1);
    }
  }
}

/** Zips two parallel type-argument lists onto the unification constraint stack. */
export function xaGtypPushPairs<A, B>(xs: readonly A[], ys: readonly B[], stk: XaCompAnaPairList<A, B>): XaCompAnaPairList<A, B> {
  if (((xs === null) || (ys === null))) {
    return stk;
  } else {
    return xaGtypPushPairs(tail(xs), tail(ys), cons(cons(head(xs), head(ys)), stk));
  }
}

/**
 * Tests gradual compatibility between a parameterized container `("g"|"m" ctor args)` and a bare
 * container base name (`vec`, `list`/`pair`, `map`, `pvec`, `future`, `tuple`).
 */
export function xaGtypGradualCompatP(g: unknown, s: string): boolean {
  const c = nth(1n, g);
  if (al_equal(c, "vec")) {
    return al_equal(s, "vec");
  } else if (al_equal(c, "tuple")) {
    return al_equal(s, "vec");
  } else if (al_equal(c, "list")) {
    return (al_equal(s, "list") || al_equal(s, "pair"));
  } else if (al_equal(c, "map")) {
    return al_equal(s, "map");
  } else if (al_equal(c, "pair")) {
    return (al_equal(s, "pair") || al_equal(s, "list"));
  } else if (al_equal(c, "pvec")) {
    return al_equal(s, "pvec");
  } else if (al_equal(c, "future")) {
    return al_equal(s, "future");
  } else if (al_equal(c, "pid")) {
    return al_equal(s, "pid");
  } else {
    return null;
  }
}

/**
 * Tests gradual compatibility between a statically heterogeneous container `("h" ctor)` and a bare
 * container base string (allowing `"pair"` for `"list"`).
 */
export function xaGtypHetCompatStrP(h: unknown, s: string): boolean {
  const c = nth(1n, h);
  return (al_equal(c, s) || (al_equal(c, "list") && al_equal(s, "pair")));
}

/**
 * Tests whether a statically heterogeneous container `("h" ctor)` may unify with a parameterized type
 * `("g" ctor args)`, permitting only unconstrained `any` (`nil`) element slots.
 */
export function xaGtypHetCompatGP(h: unknown, g: unknown, subst: unknown): unknown {
  const hc = nth(1n, h);
  const gc = nth(1n, g);
  const gargs = nth(2n, g);
  if ((al_equal(hc, gc) && al_equal(xaListLen(gargs), 1n))) {
    return al_bool((xaGtypDeref(head(gargs), subst) === null));
  } else if ((al_equal(hc, "list") && al_equal(gc, "pair") && al_equal(xaListLen(gargs), 2n))) {
    return (
      al_bool((xaGtypDeref(nth(0n, gargs), subst) === null)) &&
      al_bool((xaGtypDeref(nth(1n, gargs), subst) === null))
    );
  } else {
    return null;
  }
}

/**
 * Type of a heterogeneous `(list ...)` literal: `("h" "list" ds)` records its distinct element types `ds` so
 * the literal can still flow into a closed-union element type such as `(list (or i64 str))`. It stays the
 * element-less `("h" "list")` past `xa-gtyp-or-lim` distinct types or when an element type is not closed
 * (`xa-gtyp-het-closed-p`), so `ds` never holds a variable, skolem or function type that the instantiation,
 * generalization, erasure and effect-binding walkers would have to rewrite.
 */
export function xaGtypMkHetList(ts: unknown, subst: unknown): unknown {
  const ds = xaGtypHetDistinct(ts, subst, null, 0n);
  if ((ds === null)) {
    return ["h", "list"];
  } else {
    return ["h", "list", ds];
  }
}

/**
 * Collects the distinct (`equal`) dereferenced element types of a heterogeneous list literal, or `nil` once
 * more than `xa-gtyp-or-lim` of them turn up or one of them is not closed.
 */
export function xaGtypHetDistinct(ts: unknown, subst: unknown, acc: unknown, n: unknown): unknown {
  if ((ts === null)) {
    return reverse(acc);
  } else {
    const d = xaGtypDeref(head(ts), subst);
    if (al_truthy(xaGtypOrMemberP(d, acc))) {
      return xaGtypHetDistinct(tail(ts), subst, acc, n);
    } else if ((n >= xaGtypOrLim())) {
      return null;
    } else if ((xaGtypHetClosedP([d], subst, 0n) === null)) {
      return null;
    } else {
      return xaGtypHetDistinct(tail(ts), subst, cons(d, acc), (n + 1n));
    }
  }
}

/**
 * Explicit-stack test that a type term is closed and first-order within a 64-node budget: no gradual `any`,
 * unbound unification variable, rigid skolem, generalized binding or function type (whose effects an
 * effect-polymorphic callee would have to bind) at any depth. Bound variables are followed through `subst`.
 */
export function xaGtypHetClosedP(stk: unknown, subst: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const t0 = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((n > 64n)) {
      return null;
    } else if ((t0 === null)) {
      return null;
    } else if (stringp(t0)) {
      if ((al_equal(t0, "fn") || al_equal(t0, "__het__"))) {
        return null;
      } else {
        return xaGtypHetClosedP(rem, subst, (n + 1n));
      }
    } else if ((pairp(t0) === null)) {
      return null;
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      const s1 = xaRevPrepend(nth(2n, t0), rem);
      const lits = xaNthSafe(3n, t0);
      return xaGtypHetClosedP((pairp(lits) ? xaRevPrepend(lits, s1) : s1), subst, (n + 1n));
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypHetClosedP((pairp(lits) ? xaRevPrepend(lits, rem) : rem), subst, (n + 1n));
    } else if ((al_equal(head(t0), "or") || al_equal(head(t0), "values"))) {
      return xaGtypHetClosedP(xaRevPrepend(nth(1n, t0), rem), subst, (n + 1n));
    } else if (al_equal(head(t0), "?")) {
      return xaGtypHetClosedP(cons(nth(1n, t0), rem), subst, (n + 1n));
    } else if (al_equal(head(t0), "u")) {
      return xaGtypHetClosedP(cons(nth(1n, t0), cons(nth(2n, t0), rem)), subst, (n + 1n));
    } else {
      return null;
    }
  }
}

/**
 * True when a heterogeneous list type records its element types. Only a literal (`xa-gtyp-mk-het-list`) or a
 * branch join of two literals records them; a type-variable binding or a container-literal element join
 * strips them (`xa-gtyp-strip-vec-tp`), so a recorded list always covers every element the value can hold.
 */
export function xaGtypHetListElemsP(h: unknown): unknown {
  return (al_equal(nth(1n, h), "list") && pairp(xaNthSafe(2n, h)));
}

/** Tests whether a dereferenced element type is a closed union or a nullable closed union. */
export function xaGtypOrElemTypeP(d: unknown, subst: unknown): unknown {
  return al_or(
    xaGtypOrP(d),
    () => (pairp(d) ? (al_equal(head(d), "?") ? xaGtypOrP(xaGtypDeref(nth(1n, d), subst)) : null) : null)
  );
}

/**
 * True when a heterogeneous list literal type meets `(list E)` with a closed-union element `E`: the unifier
 * then checks every recorded element type against `E` on its own (`(list 1 "a")` into `(list (or i64 str))`).
 */
export function xaGtypHetOrElemP(h: unknown, g: unknown, subst: unknown): unknown {
  return (
    al_truthy(xaGtypHetListElemsP(h))
      ? (
        al_equal(nth(1n, g), "list")
          ? (
            al_equal(xaListLen(nth(2n, g)), 1n)
              ? xaGtypOrElemTypeP(xaGtypDeref(head(nth(2n, g)), subst), subst)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Branch join of two heterogeneous list types: the result records the element types of both sides, or none
 * when either side records none.
 */
export function xaGtypHetListJoin(h1: unknown, h2: unknown, subst: unknown): unknown {
  if ((al_truthy(xaGtypHetListElemsP(h1)) && al_truthy(xaGtypHetListElemsP(h2)))) {
    return xaGtypMkHetList(xaAppendFast(nth(2n, h1), nth(2n, h2)), subst);
  } else {
    return ["h", "list"];
  }
}

/**
 * Element types a heterogeneous literal type `("h" ctor elems)` carries (one per literal slot or distinct closed
 * set from `xa-gtyp-mk-het-list`), or `nil` when it carries none (an `append` result or non-closed element).
 */
export function xaGtypHetElems(h: unknown): unknown {
  const es = xaNthSafe(2n, h);
  if (pairp(es)) {
    return es;
  } else {
    return null;
  }
}

/** Tests whether every rigid effect variable string in `evs1` appears in `evs2`. */
export function xaGtypEvarsSubsetP(evs1: unknown, evs2: unknown): unknown {
  if ((evs1 === null)) {
    return true;
  } else if (pairp(head(evs1))) {
    return xaGtypEvarsSubsetP(tail(evs1), evs2);
  } else if (al_truthy(xaStrInListP(head(evs1), evs2))) {
    return xaGtypEvarsSubsetP(tail(evs1), evs2);
  } else {
    return null;
  }
}

/** Tests whether an effect variable list contains an instantiated call-site effect unification variable `("euv" ...)`. */
export function xaGtypEvarsHasEuvP(evs: unknown): unknown {
  if ((evs === null)) {
    return null;
  } else if ((pairp(head(evs)) && al_equal(head(head(evs)), "euv"))) {
    return true;
  } else {
    return xaGtypEvarsHasEuvP(tail(evs));
  }
}

/**
 * Sub-effecting check: returns `t` when actual effect `eff1` is permitted by expected effect `eff2`
 * (an unconstrained `nil` actual effect cannot satisfy an explicit monomorphic effect bound).
 */
export function xaGtypEffSubP(eff1: unknown, eff2: unknown): unknown {
  if ((eff2 === null)) {
    return true;
  } else if (al_truthy(xaGtypEvarsHasEuvP(nth(2n, eff2)))) {
    return true;
  } else if ((eff1 === null)) {
    return null;
  } else {
    return (
      al_equal((nth(1n, eff1) & nth(1n, eff2)), nth(1n, eff1))
        ? xaGtypEvarsSubsetP(nth(2n, eff1), nth(2n, eff2))
        : null
    );
  }
}

/**
 * True when an effect record pins a DEFINITE effect (a capability set, `!pure` or a rigid effect variable) rather
 * than `!dyn`, which already admits every effect, or an instantiated call-site placeholder still to be bound.
 */
export function xaGtypEffDefiniteP(ef: unknown): unknown {
  return (
    pairp(ef) &&
    (
      al_equal(head(ef), "eff") &&
      (al_equal((nth(1n, ef) & 256n), 0n) && al_bool((xaGtypEvarsHasEuvP(nth(2n, ef)) === null)))
    )
  );
}

/**
 * True when type `t0` (bound unification variables followed through `subst`) makes a definite effect claim in a
 * POSITIVE position: a nominal effect argument (`(Router !pure)`) or a function type's effect (`(fn (i64) i64 !e)`)
 * that is `xa-gtyp-eff-definite-p`, wherever the holder reads a value of the type (the type itself, a function's
 * effect and result, a container's elements) or receives one back through a callback (a parameter of a parameter).
 * A user nominal whose declared fields make such a claim (`xa-gtyp-nom-claim-p`) and a type parameter a generic
 * re-check marks (`xa-gtyp-tp-marked-p`) claim too. A function's own parameters are negative: they only constrain
 * what the holder passes in. Effects are erased at runtime, so no value of unknown type may be cast to such a type:
 * a `(Router !pure)` forged from `any` would let an effect-tracked call through it run its real effect uncharged.
 */
export function xaGtypEffClaimP(stk: unknown, subst: unknown, n: unknown): unknown {
  return xaGtypEffClaimPolP(xaGtypClaimPushPol(stk, true, null), subst, n);
}

/** Pushes each type of `xs` onto worklist `rem` as a `(type . positive-p)` item of polarity `pol`. */
export function xaGtypClaimPushPol(xs: unknown, pol: unknown, rem: unknown): unknown {
  if ((pairp(xs) === null)) {
    return rem;
  } else {
    return xaGtypClaimPushPol(tail(xs), pol, cons(cons(head(xs), pol), rem));
  }
}

/**
 * Pushes each type argument of a `("g"/"m" name args)` term onto `xa-gtyp-eff-claim-pol-p`'s worklist using
 * that parameter's computed variance (`'strict` pushes both polarities, `'contra` flips `pos`).
 */
export function xaGtypClaimPushG(name: unknown, args: unknown, pos: unknown, idx: unknown, subst: unknown, rem: unknown): unknown {
  if ((pairp(args) === null)) {
    return rem;
  } else {
    const m = xaGtypInvModeAt(name, xaGtypInvMode(name), idx, subst);
    const a = head(args);
    const rem1 = (al_eq(m, sym("strict")) ? cons(cons(a, true), cons(cons(a, null), rem)) : (al_eq(m, sym("contra")) ? cons(cons(a, al_bool((!al_truthy(pos)))), rem) : cons(cons(a, pos), rem)));
    return xaGtypClaimPushG(name, tail(args), pos, (idx + 1n), subst, rem1);
  }
}

/**
 * Worker of `xa-gtyp-eff-claim-p` over `(type . positive-p)` items; a function type's parameters flip polarity,
 * and parameterized containers/nominals apply each argument position's computed variance (`xa-gtyp-claim-push-g`).
 */
export function xaGtypEffClaimPolP(stk: unknown, subst: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const it = head(stk);
    const t0 = xaGtypDeref(head(it), subst);
    const pos = tail(it);
    const rem = tail(stk);
    if ((n > (4n * xaGtypSizeLim()))) {
      return true;
    } else if ((pairp(t0) === null)) {
      if ((al_truthy(pos) && stringp(t0) && al_truthy(xaGtypNomClaimP(t0, subst)))) {
        return true;
      } else {
        return xaGtypEffClaimPolP(rem, subst, (n + 1n));
      }
    } else if (al_equal(head(t0), "eff")) {
      if ((al_truthy(pos) && al_truthy(xaGtypEffDefiniteP(t0)))) {
        return true;
      } else {
        return xaGtypEffClaimPolP(rem, subst, (n + 1n));
      }
    } else if (al_equal(head(t0), "fn")) {
      if ((al_truthy(pos) && al_truthy(xaGtypEffDefiniteP(xaGtypFnEff(t0))))) {
        return true;
      } else {
        return xaGtypEffClaimPolP(cons(cons(nth(2n, t0), pos), xaGtypClaimPushPol(nth(1n, t0), al_bool((!al_truthy(pos))), rem)), subst, (n + 1n));
      }
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      if ((al_truthy(pos) && al_truthy(xaGtypNomClaimP(t0, subst)))) {
        return true;
      } else {
        const lits = xaNthSafe(3n, t0);
        return xaGtypEffClaimPolP(xaGtypClaimPushG(nth(1n, t0), nth(2n, t0), pos, 0n, subst, (pairp(lits) ? xaGtypClaimPushPol(lits, pos, rem) : rem)), subst, (n + 1n));
      }
    } else if (al_equal(head(t0), "tp")) {
      if ((al_truthy(pos) && al_truthy(xaGtypTpMarkedP(nth(1n, t0), subst)))) {
        return true;
      } else {
        return xaGtypEffClaimPolP(rem, subst, (n + 1n));
      }
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypEffClaimPolP((pairp(lits) ? xaGtypClaimPushPol(lits, pos, rem) : rem), subst, (n + 1n));
    } else if ((al_equal(head(t0), "or") || al_equal(head(t0), "values"))) {
      return xaGtypEffClaimPolP(xaGtypClaimPushPol(nth(1n, t0), pos, rem), subst, (n + 1n));
    } else if (al_equal(head(t0), "?")) {
      return xaGtypEffClaimPolP(cons(cons(nth(1n, t0), pos), rem), subst, (n + 1n));
    } else if (al_equal(head(t0), "u")) {
      return xaGtypEffClaimPolP(cons(cons(nth(1n, t0), pos), cons(cons(nth(2n, t0), pos), rem)), subst, (n + 1n));
    } else if (al_equal(head(t0), "vn")) {
      return xaGtypEffClaimPolP(cons(cons(nth(2n, t0), pos), rem), subst, (n + 1n));
    } else {
      return xaGtypEffClaimPolP(rem, subst, (n + 1n));
    }
  }
}

/**
 * True when an unknown actual (`any`, or the bare `fn` / container name standing for every instance) may NOT be
 * cast to expected type `t2` because `t2` makes a definite effect claim (`xa-gtyp-eff-claim-p`).
 */
export function xaGtypEffCastBadP(t2: unknown, subst: unknown): unknown {
  return ((!(t2 === null)) ? ((!(al_equal(t2, "__err__"))) ? xaGtypClaimBotP([t2], subst) : null) : null);
}

/**
 * True when a type in `ts` makes a definite effect claim (`xa-gtyp-eff-claim-p`) or holds a bottom slot `"__err__"` in
 * a POSITIVE position (bound unification variables followed): a bottom slot claims its values never exist, which no
 * unknown or wider value satisfies, so every guard keeping a claiming type against `any` must keep bottom out too.
 */
export function xaGtypClaimBotP(ts: unknown, subst: unknown): unknown {
  return al_or(
    xaGtypEffClaimP(ts, subst, 0n),
    () => xaGtypBotPosLoop(xaGtypClaimPushPol(ts, true, null), subst, 0n, null)
  );
}

/**
 * Worker of `xa-gtyp-claim-bot-p` over `(type . positive-p)` items (a function type's parameters flip polarity, the
 * top-level bottom of an item counts only below the root), true on a positive `"__err__"` below the root.
 */
export function xaGtypBotPosLoop(stk: unknown, subst: unknown, n: unknown, seen: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const it = head(stk);
    const raw = head(it);
    const pos = tail(it);
    const mk = (
      (pairp(raw) && al_equal(head(raw), "uv") && pairp(tail(raw)))
        ? (al_str(xaGtypUvKey(nth(1n, raw))) + (al_truthy(pos) ? "+" : "-"))
        : null
    );
    const t0 = (((!(mk === null)) && (!(xaSbHasP(mk, seen) === null))) ? null : xaGtypDeref(raw, subst));
    const seen_2 = ((mk === null) ? seen : xaAvlPut(mk, true, seen));
    const rem = tail(stk);
    if ((n > (4n * xaGtypSizeLim()))) {
      return true;
    } else if ((pairp(t0) === null)) {
      if ((al_truthy(pos) && al_equal(t0, "__err__") && (n > 0n))) {
        return true;
      } else {
        return xaGtypBotPosLoop(rem, subst, (n + 1n), seen_2);
      }
    } else if (al_equal(head(t0), "fn")) {
      return xaGtypBotPosLoop(cons(cons(nth(2n, t0), pos), xaGtypClaimPushPol(nth(1n, t0), al_bool((!al_truthy(pos))), rem)), subst, (n + 1n), seen_2);
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      const lits = xaNthSafe(3n, t0);
      return xaGtypBotPosLoop(xaGtypClaimPushG(nth(1n, t0), nth(2n, t0), pos, 0n, subst, (pairp(lits) ? xaGtypClaimPushPol(lits, pos, rem) : rem)), subst, (n + 1n), seen_2);
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypBotPosLoop((pairp(lits) ? xaGtypClaimPushPol(lits, pos, rem) : rem), subst, (n + 1n), seen_2);
    } else if ((al_equal(head(t0), "or") || al_equal(head(t0), "values"))) {
      return xaGtypBotPosLoop(xaGtypClaimPushPol(nth(1n, t0), pos, rem), subst, (n + 1n), seen_2);
    } else if (al_equal(head(t0), "?")) {
      return xaGtypBotPosLoop(cons(cons(nth(1n, t0), pos), rem), subst, (n + 1n), seen_2);
    } else if (al_equal(head(t0), "u")) {
      return xaGtypBotPosLoop(cons(cons(nth(1n, t0), pos), cons(cons(nth(2n, t0), pos), rem)), subst, (n + 1n), seen_2);
    } else if (al_equal(head(t0), "vn")) {
      return xaGtypBotPosLoop(cons(cons(nth(2n, t0), pos), rem), subst, (n + 1n), seen_2);
    } else {
      return xaGtypBotPosLoop(rem, subst, (n + 1n), seen_2);
    }
  }
}

/**
 * True when unification variable key `key` is RIGID in `subst`: its binding was fixed by a receiver (it flowed into a
 * type holding bottom), so its bottom slots must stay empty and are never refilled.
 */
export function xaGtypRigidKeyP(key: unknown, subst: unknown): unknown {
  const rs = subst.get(" ?rigid");
  return (al_bool((!(rs === null))) && al_bool((!(xaSbHasP(key, rs) === null))));
}

/** `subst` with unification variable key `key` marked rigid (`xa-gtyp-rigid-key-p`). */
export function xaGtypRigidMark(key: unknown, subst: unknown): unknown {
  return xaAvlPut(" ?rigid", xaAvlPut(key, true, subst.get(" ?rigid")), subst);
}

/**
 * The binding key of the chain end of the raw term `r` when `r` is a bound, non-rigid unification variable whose binding
 * holds bottom (`xa-gtyp-has-bot-p`), else nil: such a FLEXIBLE binding only ever took values in, so a further value
 * refills its bottom slots (`xa-gtyp-bot-fill`).
 */
export function xaGtypFlexBotKey(r: unknown, subst: unknown): unknown {
  if ((pairp(r) &&
    al_equal(head(r), "uv") &&
    pairp(tail(r)) &&
    (!(subst.get(xaGtypUvKey(nth(1n, r))) === null)))) {
    const key = xaGtypUvKey(nth(1n, xaGtypUvChainEnd(r, subst)));
    if (((xaGtypRigidKeyP(key, subst) === null) && al_truthy(xaGtypHasBotP(subst.get(key), subst)))) {
      return key;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when an invariant or contravariant argument of `("g"/"m" name args)` claims in either polarity, so a branch join or bare `let` annotation must keep that contract. */
export function xaGtypEffEraseArgsBadP(name: unknown, mode: unknown, args: unknown, idx: unknown, subst: unknown): unknown {
  if ((pairp(args) === null)) {
    return null;
  } else {
    const m = xaGtypInvModeAt(name, mode, idx, subst);
    if (((al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) &&
      al_truthy(xaGtypEffClaimEitherP(head(args), subst)))) {
      return true;
    } else {
      return xaGtypEffEraseArgsBadP(name, mode, tail(args), (idx + 1n), subst);
    }
  }
}

/**
 * Wrapper testing whether collapsing `t1` (`("g"/"m" name args)`) to a bare type string discards an invariant or
 * contravariant definite effect claim.
 */
export function xaGtypEffEraseBadP(t1: unknown, subst: unknown): unknown {
  return (
    pairp(t1)
      ? (
        (al_equal(head(t1), "g") || al_equal(head(t1), "m"))
          ? xaGtypEffEraseArgsBadP(nth(1n, t1), xaGtypInvMode(nth(1n, t1)), nth(2n, t1), 0n, subst)
          : null
      )
      : null
  );
}

/**
 * Binds every unbound unification variable inside expected type `t2` to `any` when an unknown actual meets it,
 * as when `(g x)` passes an `any` to the open parameter of `(lambda (y) y)`, or `(pick x r)` of
 * `(def (pick A) ((xs (list A)) (d A)) -> A ...)` an `any` or bare-`list` `x`. A variable that absorbed an unknown
 * value is `any` from then on, exactly as one meeting a heterogeneous slot is: binding it later to `(Router !pure)`
 * (here through `d`) would let every value it types, the unknown one included, pass for a pure router. A variable
 * already bound is left alone, except that a flexible binding holding bottom (`xa-gtyp-flex-bot-key`) has its bottom
 * slots refilled with `any`: `(pick (None) x)` with an unknown `x` is an `(Opt any)`, never an `(Opt __err__)`.
 */
export function xaGtypAbsorbUnkDeep(t2: unknown, subst: unknown): unknown {
  return xaGtypAbsorbDeepLoop([t2], subst, 0n);
}

/** Worker of `xa-gtyp-absorb-unk-deep` over a worklist of type terms (bounded by 4x `xa-gtyp-size-lim` nodes). */
export function xaGtypAbsorbDeepLoop(stk: unknown, subst: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return subst;
  } else {
    const _c = xaGtypSizeChk(n, (4n * xaGtypSizeLim()));
    const fk = xaGtypFlexBotKey(head(stk), subst);
    const subst_2 = (
      (fk === null)
        ? subst
        : xaAvlPut(fk, xaGtypResolveEval(xaGtypBotFill(null, subst.get(fk), subst), subst, null), subst)
    );
    const t0 = xaGtypDeref(head(stk), subst_2);
    const rem = tail(stk);
    if ((pairp(t0) === null)) {
      return xaGtypAbsorbDeepLoop(rem, subst_2, (n + 1n));
    } else if (al_equal(head(t0), "uv")) {
      return xaGtypAbsorbDeepLoop(rem, xaAvlPut(xaGtypUvKey(nth(1n, t0)), null, subst_2), (n + 1n));
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      const lits = xaNthSafe(3n, t0);
      return xaGtypAbsorbDeepLoop(xaRevPrepend(nth(2n, t0), (pairp(lits) ? xaRevPrepend(lits, rem) : rem)), subst_2, (n + 1n));
    } else if (al_equal(head(t0), "fn")) {
      return xaGtypAbsorbDeepLoop(cons(nth(2n, t0), xaRevPrepend(nth(1n, t0), rem)), subst_2, (n + 1n));
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypAbsorbDeepLoop((pairp(lits) ? xaRevPrepend(lits, rem) : rem), subst_2, (n + 1n));
    } else if ((al_equal(head(t0), "or") || al_equal(head(t0), "values"))) {
      return xaGtypAbsorbDeepLoop(xaRevPrepend(nth(1n, t0), rem), subst_2, (n + 1n));
    } else if (al_equal(head(t0), "?")) {
      return xaGtypAbsorbDeepLoop(cons(nth(1n, t0), rem), subst_2, (n + 1n));
    } else if (al_equal(head(t0), "u")) {
      return xaGtypAbsorbDeepLoop(cons(nth(1n, t0), cons(nth(2n, t0), rem)), subst_2, (n + 1n));
    } else if (al_equal(head(t0), "vn")) {
      return xaGtypAbsorbDeepLoop(cons(nth(2n, t0), rem), subst_2, (n + 1n));
    } else {
      return xaGtypAbsorbDeepLoop(rem, subst_2, (n + 1n));
    }
  }
}

/**
 * Name of the user nominal a resolved term refers to: the `"struct:<name>"` string a struct or ADT evaluates to
 * (`"data:"` / `"adt:"` too) or the head of a `("g" name args)` application; else nil.
 */
export function xaGtypClaimNomName(t0: unknown): unknown {
  if (stringp(t0)) {
    const n = al_len(t0);
    if (((n > 7n) && al_truthy(stringEqAt(t0, 0n, "struct:")))) {
      return al_sub(t0, 7n, n);
    } else if (((n > 5n) && al_truthy(stringEqAt(t0, 0n, "data:")))) {
      return al_sub(t0, 5n, n);
    } else if (((n > 4n) && al_truthy(stringEqAt(t0, 0n, "adt:")))) {
      return al_sub(t0, 4n, n);
    } else {
      return null;
    }
  } else if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m")) && stringp(nth(1n, t0)))) {
    return nth(1n, t0);
  } else {
    return null;
  }
}

/**
 * True when the user nominal `t0` names is in the effect-claim table `xa-gtyp-init-dyn` seeds into `subst` under
 * `" ?eclaims"` (`xa-gtyp-claim-noms`): one of its declared fields, such as the `r` of
 * `(struct Holder2 (r (Router !pure)))`, makes a definite effect claim no type argument of it covers.
 */
export function xaGtypNomClaimP(t0: unknown, subst: unknown): unknown {
  const tbl = ((subst === null) ? null : subst.get(" ?eclaims"));
  return (
    (!(tbl === null))
      ? (() => {
        const nm = xaGtypClaimNomName(t0);
        return (al_bool((!(nm === null))) && al_bool((!(tbl.get(nm) === null))));
      })()
      : null
  );
}

/**
 * True when rigid type parameter `nm` is marked effect-carrying in `subst` (`" ?efftp"`, seeded by `xa-gtyp-init-dyn`
 * for the generic re-check `xa-gtyp-eff-tp-recheck` runs once a call instantiates it with a claiming type).
 */
export function xaGtypTpMarkedP(nm: unknown, subst: unknown): unknown {
  const ms = ((subst === null) ? null : subst.get(" ?efftp"));
  return ((!(ms === null)) ? xaSbHasP(nm, ms) : null);
}

/** Joins two field-use variances in the lattice `'none < ('cov, 'contra) < 'inv` (`'invt`, invariant for type parameters but effect-transparent, normalizes to `'inv` at the parameter). */
export function xaGtypVarJoin(v1: unknown, v2: unknown): unknown {
  if (al_eq(v1, sym("none"))) {
    return v2;
  } else if (al_eq(v2, sym("none"))) {
    return v1;
  } else if (al_eq(v1, v2)) {
    return v1;
  } else {
    return sym("inv");
  }
}

/** Composes an enclosing polarity `outer` with a nested parameter variance `inner` (`contra * contra = cov`). */
export function xaGtypVarCompose(outer: unknown, inner: unknown): unknown {
  if ((al_eq(outer, sym("none")) || al_eq(inner, sym("none")))) {
    return sym("none");
  } else if ((al_eq(outer, sym("inv")) ||
    al_eq(inner, sym("inv")) ||
    al_eq(outer, sym("invt")) ||
    al_eq(inner, sym("invt")))) {
    return sym("inv");
  } else if (al_eq(outer, sym("cov"))) {
    return inner;
  } else if (al_eq(inner, sym("cov"))) {
    return outer;
  } else {
    return sym("cov");
  }
}

/** Builds a list of `n` `'none` entries as the initial variance vector for a generic struct or ADT. */
export function xaGtypTvarInitList(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaGtypTvarInitList((n - 1n), cons(sym("none"), acc));
  }
}

/**
 * Collects `(name tparams raw-fields)` records for every generic `" ?typmeta:<name>"` in `st0` and seeds
 * `tbl` with all-`'none` variance lists, returning `(decls . tbl)`.
 */
export function xaGtypTvarDecls(keys: unknown, st0: unknown, decls: unknown, tbl: unknown): unknown {
  if ((keys === null)) {
    return cons(decls, tbl);
  } else {
    const k = head(keys);
    if ((stringp(k) && (al_len(k) > 10n) && al_truthy(stringEqAt(k, 0n, " ?typmeta:")))) {
      const tm = st0.get(k);
      const ntp = nth(0n, tm);
      if ((numberp(ntp) && (ntp > 0n))) {
        const nm = al_sub(k, 10n, al_len(k));
        const tps = nth(1n, tm);
        const raws = (al_truthy(xaNthSafe(3n, tm)) ? xaDataVarsRawTypes(nth(2n, tm), null) : nth(2n, tm));
        return xaGtypTvarDecls(tail(keys), st0, cons([nm, tps, raws], decls), xaAvlPut(nm, xaGtypTvarInitList(xaListLen(tps), null), tbl));
      } else {
        return xaGtypTvarDecls(tail(keys), st0, decls, tbl);
      }
    } else {
      return xaGtypTvarDecls(tail(keys), st0, decls, tbl);
    }
  }
}

/** Seeds a per-declaration parameter->variance AVL map from formal names `tps` and their current variances `vs`. */
export function xaGtypTvarVmapSeed(tps: unknown, vs: unknown, acc: unknown): unknown {
  if (((tps === null) || (vs === null))) {
    return acc;
  } else {
    return xaGtypTvarVmapSeed(tail(tps), tail(vs), xaAvlPut(head(tps), head(vs), acc));
  }
}

/** Reads back the ordered variance list for `tps` from `vmap`. */
export function xaGtypTvarVmapRead(tps: unknown, vmap: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    const hit = xaAvlGet(head(tps), vmap);
    return xaGtypTvarVmapRead(tail(tps), vmap, cons(((hit === null) ? sym("inv") : tail(hit)), acc));
  }
}

/** Pushes each raw type expression in `xs` onto worklist `rem` with polarity `pol` (skipping `'none`). */
export function xaGtypTvarPushPol(xs: unknown, pol: unknown, rem: unknown): unknown {
  if (((pairp(xs) === null) || al_eq(pol, sym("none")))) {
    return rem;
  } else {
    return xaGtypTvarPushPol(tail(xs), pol, cons(cons(head(xs), pol), rem));
  }
}

/**
 * Pushes arguments `args` of a user generic application using its current parameter variances `vs` composed
 * with `pol`, skipping positions whose composed variance is `'none`.
 */
export function xaGtypTvarPushNom(args: unknown, vs: unknown, pol: unknown, rem: unknown): unknown {
  if (((pairp(args) === null) || (pairp(vs) === null))) {
    return rem;
  } else {
    const p1 = xaGtypVarCompose(pol, head(vs));
    return xaGtypTvarPushNom(tail(args), tail(vs), pol, (al_eq(p1, sym("none")) ? rem : cons(cons(head(args), p1), rem)));
  }
}

/** Marks every parameter in `tps` as `'inv` (fail-closed fallback on worklist budget exhaustion). */
export function xaGtypTvarAllInv(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    return xaGtypTvarAllInv(tail(tps), xaAvlPut(head(tps), sym("inv"), acc));
  }
}

/**
 * Explicit-stack walk over `(raw-type . polarity)` items updating `vmap` for one generic struct or ADT under
 * the current module variance table `tbl`. Builtin `pid` and mutable `!vec`/`!map` force `'inv`, `fn` params
 * flip polarity, immutable containers preserve polarity, and unknown nominals or budget overflow fail closed.
 */
export function xaGtypTvarWalk(stk: unknown, tps: unknown, tbl: unknown, vmap: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return vmap;
  } else if ((n > (4n * xaGtypSizeLim()))) {
    return xaGtypTvarAllInv(tps, null);
  } else {
    const it = head(stk);
    const x = head(it);
    const pol = tail(it);
    const rem = tail(stk);
    if (((x === null) || al_eq(pol, sym("none")))) {
      return xaGtypTvarWalk(rem, tps, tbl, vmap, (n + 1n));
    } else if (symbolp(x)) {
      const low = stringDowncase(al_str(x));
      const hit = xaAvlGet(low, vmap);
      return xaGtypTvarWalk(rem, tps, tbl, (
        (hit === null)
          ? vmap
          : xaAvlPut(low, xaGtypVarJoin(tail(hit), (al_eq(pol, sym("invt")) ? sym("inv") : pol)), vmap)
      ), (n + 1n));
    } else if ((pairp(x) === null)) {
      return xaGtypTvarWalk(rem, tps, tbl, vmap, (n + 1n));
    } else if (al_truthy(xaEffListTargP(x))) {
      return xaGtypTvarWalk(xaGtypTvarPushPol(x, pol, rem), tps, tbl, vmap, (n + 1n));
    } else if ((al_truthy(xaProperListP(x)) && symbolp(head(x)))) {
      const hs = stringDowncase(al_str(head(x)));
      const args = tail(x);
      if (al_equal(hs, "fn")) {
        const fps = xaNthSafe(0n, args);
        const fret = xaNthSafe(1n, args);
        const feff = xaNthSafe(2n, args);
        const r1 = ((feff === null) ? rem : cons(cons(feff, (al_eq(pol, sym("invt")) ? sym("cov") : pol)), rem));
        const r2 = cons(cons(fret, pol), r1);
        const r3 = (
          al_truthy(xaProperListP(fps))
            ? xaGtypTvarPushPol(fps, xaGtypVarCompose(pol, sym("contra")), r2)
            : r2
        );
        return xaGtypTvarWalk(r3, tps, tbl, vmap, (n + 1n));
      } else if (al_truthy(xaStrIn(hs, "pid", "!vec", "!map"))) {
        return xaGtypTvarWalk(xaGtypTvarPushPol(args, sym("inv"), rem), tps, tbl, vmap, (n + 1n));
      } else if (al_truthy(xaStrIn(hs, "pair", "tuple", "future"))) {
        return xaGtypTvarWalk(xaGtypTvarPushPol(args, sym("invt"), rem), tps, tbl, vmap, (n + 1n));
      } else if (al_equal(hs, "map")) {
        return xaGtypTvarWalk(xaGtypTvarPushMap(args, pol, rem), tps, tbl, vmap, (n + 1n));
      } else if (al_truthy(xaStrIn(hs, "vec", "list", "pvec", "?", "or", "values"))) {
        return xaGtypTvarWalk(xaGtypTvarPushPol(args, pol, rem), tps, tbl, vmap, (n + 1n));
      } else if (al_equal(hs, "struct")) {
        return xaGtypTvarWalk(rem, tps, tbl, vmap, (n + 1n));
      } else {
        const hit = xaAvlGet(hs, tbl);
        if (((!(hit === null)) && al_equal(xaListLen(tail(hit)), xaListLen(args)))) {
          return xaGtypTvarWalk(xaGtypTvarPushNom(args, tail(hit), pol, rem), tps, tbl, vmap, (n + 1n));
        } else {
          return xaGtypTvarWalk(xaGtypTvarPushPol(args, sym("inv"), rem), tps, tbl, vmap, (n + 1n));
        }
      }
    } else {
      return xaGtypTvarWalk(cons(cons(head(x), sym("inv")), cons(cons(tail(x), sym("inv")), rem)), tps, tbl, vmap, (n + 1n));
    }
  }
}

/** One fixpoint pass over all generic struct/ADT declarations `decls`, returning `(changed-p . updated-tbl)`. */
export function xaGtypTvarPass(decls: unknown, tbl: unknown, changed: unknown): unknown {
  if ((decls === null)) {
    return cons(changed, tbl);
  } else {
    const d = head(decls);
    const nm = nth(0n, d);
    const tps = nth(1n, d);
    const raws = nth(2n, d);
    const old = tail(xaAvlGet(nm, tbl));
    const vmap0 = xaGtypTvarVmapSeed(tps, old, null);
    const vmap1 = xaGtypTvarWalk(xaGtypTvarPushPol(raws, sym("cov"), null), tps, tbl, vmap0, 0n);
    const cur = xaGtypTvarVmapRead(tps, vmap1, null);
    if (al_equal(cur, old)) {
      return xaGtypTvarPass(tail(decls), tbl, changed);
    } else {
      return xaGtypTvarPass(tail(decls), xaAvlPut(nm, cur, tbl), true);
    }
  }
}

/**
 * Iterates `xa-gtyp-tvar-pass` to a least fixpoint over the height-2 variance lattice (cycle-safe on recursive
 * and mutually recursive generic structs and ADTs).
 */
export function xaGtypTvarFix(decls: unknown, tbl: unknown): unknown {
  const r = xaGtypTvarPass(decls, tbl, null);
  if (al_truthy(head(r))) {
    return xaGtypTvarFix(decls, tail(r));
  } else {
    return tail(r);
  }
}

/**
 * Computes the field-use variance table (`name -> (v0 v1 ...)`) for all generic structs and ADTs in `st0`,
 * or `nil` when none exist.
 */
export function xaGtypTvarNoms(keys: unknown, st0: unknown): unknown {
  const dt = xaGtypTvarDecls(keys, st0, null, null);
  if ((head(dt) === null)) {
    return null;
  } else {
    return xaGtypTvarFix(head(dt), tail(dt));
  }
}

/** Returns `st0` with its generic struct/ADT field-use variance table stored under `" ?tvar"` when non-empty. */
export function xaGtypWithTvarNoms(keys: unknown, st0: unknown): unknown {
  const tbl = xaGtypTvarNoms(keys, st0);
  if ((tbl === null)) {
    return st0;
  } else {
    return mapPut(st0, " ?tvar", tbl);
  }
}

/**
 * `st0` with the effect-claim table of its user nominals (`xa-gtyp-claim-noms` over its `keys`) under
 * `" ?eclaims"` when one qualifies.
 */
export function xaGtypWithClaimNoms(keys: unknown, st0: unknown): unknown {
  const tbl = xaGtypClaimNoms(keys, st0);
  if ((tbl === null)) {
    return st0;
  } else {
    return mapPut(st0, " ?eclaims", tbl);
  }
}

/**
 * Effect-claim table (`name -> t`) of the user nominals recorded in `st0`, or nil when none qualifies: a struct or
 * ADT whose declared field types make a definite effect claim by themselves (`xa-gtyp-eff-claim-p` with its own
 * type parameters rigid and its effect parameters standing for `!dyn`, which its type arguments cover), directly
 * or through a field of another qualifying nominal; iterated to a fixpoint over the finite set of declarations.
 */
export function xaGtypClaimNoms(keys: unknown, st0: unknown): unknown {
  const decls = xaGtypClaimDecls(keys, st0, null);
  const tvtbl = xaSbGetVal(" ?tvar", st0);
  if ((decls === null)) {
    return null;
  } else {
    return xaGtypClaimFix(decls, null, tvtbl);
  }
}

/**
 * `(name . field-types)` for every user nominal recorded under `" ?typmeta:<name>"` among `keys` of `st0` (an
 * ADT's variants flattened), its field types evaluated with `xa-gtyp-claim-tmap`.
 */
export function xaGtypClaimDecls(keys: unknown, st0: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    if ((stringp(k) && (al_len(k) > 10n) && al_truthy(stringEqAt(k, 0n, " ?typmeta:")))) {
      const tm = st0.get(k);
      const raws = (al_truthy(xaNthSafe(3n, tm)) ? xaDataVarsRawTypes(nth(2n, tm), null) : nth(2n, tm));
      const fts = xaGtypRawList(raws, xaGtypClaimTmap(nth(1n, tm), null), st0, null);
      return xaGtypClaimDecls(tail(keys), st0, ((fts === null) ? acc : cons(cons(al_sub(k, 10n, al_len(k)), fts), acc)));
    } else {
      return xaGtypClaimDecls(tail(keys), st0, acc);
    }
  }
}

/**
 * Type-parameter map of `xa-gtyp-claim-decls`: a type parameter stays a rigid `("tp" name)` and an effect
 * parameter `"!e"` reads as `!dyn`, so only the claims a declaration pins itself count.
 */
export function xaGtypClaimTmap(tps: unknown, acc: unknown): unknown {
  if ((pairp(tps) === null)) {
    return acc;
  } else if ((stringp(head(tps)) && (al_len(head(tps)) > 1n) && al_equal(al_at(head(tps), 0n), 33n))) {
    return xaGtypClaimTmap(tail(tps), xaAvlPut(head(tps), ["eff", 256n, null], acc));
  } else if (stringp(head(tps))) {
    return xaGtypClaimTmap(tail(tps), xaAvlPut(head(tps), ["tp", head(tps)], acc));
  } else {
    return xaGtypClaimTmap(tail(tps), acc);
  }
}

/**
 * Fixpoint of `xa-gtyp-claim-noms`: each pass moves every pending declaration whose fields claim under `tbl` into
 * it, and a pass that moves none ends the iteration, so it runs at most one pass per declaration.
 */
export function xaGtypClaimFix(decls: unknown, tbl: unknown, tvtbl: unknown): unknown {
  const r = xaGtypClaimPass(decls, tbl, tvtbl, null, null);
  if (al_truthy(nth(0n, r))) {
    return xaGtypClaimFix(nth(2n, r), nth(1n, r), tvtbl);
  } else {
    return tbl;
  }
}

/** One pass of `xa-gtyp-claim-fix`, returning `(moved-p tbl pending)`. */
export function xaGtypClaimPass(decls: unknown, tbl: unknown, tvtbl: unknown, moved: unknown, pend: unknown): unknown {
  if ((decls === null)) {
    return [moved, tbl, pend];
  } else {
    const d = head(decls);
    const s0 = xaAvlPut(" ?eclaims", tbl, ((tvtbl === null) ? null : xaAvlPut(" ?tvar", tvtbl, null)));
    if (al_truthy(xaGtypEffClaimP(tail(d), s0, 0n))) {
      return xaGtypClaimPass(tail(decls), xaAvlPut(head(d), true, tbl), tvtbl, true, pend);
    } else {
      return xaGtypClaimPass(tail(decls), tbl, tvtbl, moved, cons(d, pend));
    }
  }
}

/**
 * Type parameters among `tps` that a generic instantiation `tmap` binds (under `subst`) to a type making a definite
 * effect claim.
 */
export function xaGtypEffTpBound(tps: unknown, tmap: unknown, subst: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    const hit = xaAvlGet(head(tps), tmap);
    const hot = (
      (!(hit === null))
        ? ((!(tail(hit) === null)) ? xaGtypEffClaimP([tail(hit)], subst, 0n) : null)
        : null
    );
    return xaGtypEffTpBound(tail(tps), tmap, subst, (al_truthy(hot) ? cons(head(tps), acc) : acc));
  }
}

/**
 * Type parameters among `tps` through which a value can flow from the generic back to its caller, judged on the
 * generic's raw signature `ghit` (`(params . ret)`): those occurring in the result type, in a parameter of a
 * function-typed parameter, or anywhere inside a user nominal or `pid` (whose variance is not tracked). A generic
 * declaring no result type returns the type inferred for its body, `grhit` from `grtbl` (`xa-gtyp-inf-ret-tp-out-p`).
 * A parameter met only in plain argument positions such as `(xs (list A))` only receives values, so the body, which
 * sees it rigid, can never hand a forged one to code trusting its instantiation.
 */
export function xaGtypTpOutFilter(tps: unknown, ghit: unknown, grhit: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else if (((ghit === null) ||
    al_truthy(xaGtypRawTpOutP(head(tps), cons(cons(tail(ghit), sym("pos")), xaGtypRawPolPush(head(ghit), sym("neg"), null)), 0n)) ||
    ((tail(ghit) === null) && al_truthy(xaGtypInfRetTpOutP(head(tps), grhit))))) {
    return xaGtypTpOutFilter(tail(tps), ghit, grhit, cons(head(tps), acc));
  } else {
    return xaGtypTpOutFilter(tail(tps), ghit, grhit, acc);
  }
}

/**
 * True when type parameter `nm` of a generic declaring no result type can flow back through the result inferred for
 * its body, `grhit` (rigid parameters read `("tp" nm)`): it occurs there at a positive or invariant position
 * (`xa-gtyp-res-tp-out-p`), or the inferred result is missing (`any`) or widened (`xa-gtyp-widened-p`), which fails
 * closed. `(def (sneak A) ((x A) (y any)) (mv-let ((r A)) y r))` returns its rigid `A` while declaring nothing.
 */
export function xaGtypInfRetTpOutP(nm: unknown, grhit: unknown): unknown {
  return (
    (grhit === null)
      ? true
      : al_or(xaGtypWidenedP(grhit), () => xaGtypResTpOutP(nm, [cons(grhit, sym("pos"))], 0n))
  );
}

/**
 * `xa-gtyp-raw-tp-out-p` over resolved type terms: true when the rigid parameter `("tp" nm)` occurs at a positive or
 * invariant position of the `(term . polarity)` worklist `stk`. A function type flips the polarity of its parameters,
 * the builtin immutable containers keep it, any other application (a user nominal, `pid`) is invariant, and an
 * unknown form or a budget past 4x `xa-gtyp-size-lim` answers true (fails closed). An unbound variable of an inferred
 * result is generalized at every call (`xa-gtyp-fresh-uvs-eval`), so it never carries the parameter.
 */
export function xaGtypResTpOutP(nm: unknown, stk: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((n > (4n * xaGtypSizeLim()))) {
    return true;
  } else {
    const it = head(stk);
    const x = head(it);
    const pol = tail(it);
    const rem = tail(stk);
    if ((pairp(x) === null)) {
      return xaGtypResTpOutP(nm, rem, (n + 1n));
    } else if (al_equal(head(x), "tp")) {
      if (((!(al_eq(pol, sym("neg")))) && al_equal(nth(1n, x), nm))) {
        return true;
      } else {
        return xaGtypResTpOutP(nm, rem, (n + 1n));
      }
    } else if (al_truthy(xaStrIn(head(x), "uv", "eff"))) {
      return xaGtypResTpOutP(nm, rem, (n + 1n));
    } else if (al_equal(head(x), "fn")) {
      return xaGtypResTpOutP(nm, cons(cons(nth(2n, x), pol), xaGtypRawPolPush(nth(1n, x), xaGtypRawPolFlip(pol), rem)), (n + 1n));
    } else if ((al_equal(head(x), "g") || al_equal(head(x), "m"))) {
      const lits = xaNthSafe(3n, x);
      const p1 = (
        al_truthy(xaStrIn(nth(1n, x), "list", "vec", "pvec", "pair", "tuple", "map", "future"))
          ? pol
          : sym("both")
      );
      return xaGtypResTpOutP(nm, xaGtypRawPolPush(nth(2n, x), p1, (pairp(lits) ? xaGtypRawPolPush(lits, p1, rem) : rem)), (n + 1n));
    } else if (al_equal(head(x), "h")) {
      const lits = xaNthSafe(2n, x);
      return xaGtypResTpOutP(nm, (pairp(lits) ? xaGtypRawPolPush(lits, pol, rem) : rem), (n + 1n));
    } else if ((al_equal(head(x), "or") || al_equal(head(x), "values"))) {
      return xaGtypResTpOutP(nm, xaGtypRawPolPush(nth(1n, x), pol, rem), (n + 1n));
    } else if (al_equal(head(x), "?")) {
      return xaGtypResTpOutP(nm, cons(cons(nth(1n, x), pol), rem), (n + 1n));
    } else if (al_equal(head(x), "u")) {
      return xaGtypResTpOutP(nm, cons(cons(nth(1n, x), pol), cons(cons(nth(2n, x), pol), rem)), (n + 1n));
    } else if (al_equal(head(x), "vn")) {
      return xaGtypResTpOutP(nm, cons(cons(nth(2n, x), pol), rem), (n + 1n));
    } else {
      return true;
    }
  }
}

/** Pushes each raw type of `xs` with polarity `pol` (`'pos`, `'neg` or `'both`) onto `rem`. */
export function xaGtypRawPolPush(xs: unknown, pol: unknown, rem: unknown): unknown {
  if ((pairp(xs) === null)) {
    return rem;
  } else {
    return xaGtypRawPolPush(tail(xs), pol, cons(cons(head(xs), pol), rem));
  }
}

/** Flips a raw-type polarity across a function parameter (`'both` stays). */
export function xaGtypRawPolFlip(pol: unknown): unknown {
  if (al_eq(pol, sym("pos"))) {
    return sym("neg");
  } else if (al_eq(pol, sym("neg"))) {
    return sym("pos");
  } else {
    return sym("both");
  }
}

/**
 * True when type parameter `nm` occurs at a positive or invariant position of the `(raw-type . polarity)`
 * worklist `stk`; a budget past 4x `xa-gtyp-size-lim` answers true (fails closed).
 */
export function xaGtypRawTpOutP(nm: unknown, stk: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((n > (4n * xaGtypSizeLim()))) {
    return true;
  } else {
    const it = head(stk);
    const x = head(it);
    const pol = tail(it);
    const rem = tail(stk);
    if (symbolp(x)) {
      if (((!(x === null)) && (!(al_eq(pol, sym("neg")))) && al_equal(stringDowncase(al_str(x)), nm))) {
        return true;
      } else {
        return xaGtypRawTpOutP(nm, rem, (n + 1n));
      }
    } else if (((pairp(x) === null) || (xaProperListP(x) === null))) {
      return xaGtypRawTpOutP(nm, rem, (n + 1n));
    } else if ((symbolp(head(x)) && al_equal(stringDowncase(al_str(head(x))), "fn"))) {
      const ps = xaNthSafe(1n, x);
      return xaGtypRawTpOutP(nm, cons(
        cons(xaNthSafe(2n, x), pol),
        (al_truthy(xaProperListP(ps)) ? xaGtypRawPolPush(ps, xaGtypRawPolFlip(pol), rem) : rem)
      ), (n + 1n));
    } else if ((symbolp(head(x)) &&
      al_truthy(xaStrIn(
        stringDowncase(al_str(head(x))),
        "list",
        "vec",
        "pvec",
        "pair",
        "tuple",
        "?",
        "or",
        "values",
        "map",
        "future"
      )))) {
      return xaGtypRawTpOutP(nm, xaGtypRawPolPush(tail(x), pol, rem), (n + 1n));
    } else {
      return xaGtypRawTpOutP(nm, xaGtypRawPolPush(x, sym("both"), rem), (n + 1n));
    }
  }
}

/** True when every type-parameter name in `tps` is in AVL set `done`. */
export function xaGtypStrListInAvlP(tps: unknown, done: unknown): unknown {
  if ((tps === null)) {
    return true;
  } else if (((done === null) || (xaSbHasP(head(tps), done) === null))) {
    return null;
  } else {
    return xaGtypStrListInAvlP(tail(tps), done);
  }
}

/**
 * Re-runs the generic checker over the body `frec` of `fn` with the type parameters in AVL set `tpavl` marked as
 * claiming (`" ?efftp"`, seeded into the substitution by `xa-gtyp-init-dyn`), so a body casting an unknown value into
 * one of them is refused. A generic declaring no result type is checked against the result inferred for its body
 * (`grtbl`, its variables renamed apart by `xa-gtyp-fresh-uvs-eval`) unless that result is missing or widened. The set
 * is also kept as `" ?efftp-active:<fn>"`, so polymorphic recursion re-checks only when it marks a further parameter
 * (at most `|tps|` nested re-checks per function). Returns the sandbox work clock `w`, advanced by the re-check when
 * `state` has a budget.
 */
export function xaGtypEffTpRecheck(fn: unknown, frec: unknown, ghit: unknown, tpavl: unknown, state: unknown, w: unknown): unknown {
  const st0a = al_vec_ref(state, 3n);
  const funs = al_vec_ref(state, 1n);
  const grtbl = al_vec_ref(state, 5n);
  const wlim = al_vec_ref(state, 8n);
  const st0 = xaSbPut(" ?efftp", tpavl, xaSbPut((" ?efftp-active:" + fn), tpavl, st0a));
  const rawps = head(ghit);
  const fntps = xaSbGetVal((" ?gfntp:" + fn), st0);
  const sktmap = xaGtypRetOnlyTmap(fn, rawps, st0, ((fntps === null) ? null : xaGtypSkolemTmap(fntps, null)));
  const ptypes = xaRestFixPtypes(fn, st0, xaGtypRawList(rawps, sktmap, st0, null));
  const dyni = xaGtypInitDyn(st0, wlim, w);
  const gret = ((tail(ghit) === null) ? xaSbGetVal(fn, grtbl) : null);
  const gfr = (
    ((gret === null) || al_truthy(xaGtypWidenedP(gret)))
      ? null
      : xaGtypFreshUvsEval(gret, null, null, null, tail(dyni))
  );
  const ret = ((!(tail(ghit) === null)) ? xaGtypRawEval(tail(ghit), sktmap, st0, null) : ((gfr === null) ? null : nth(0n, gfr)));
  const env0 = xaGtypEnvBindParams(nth(2n, frec), ptypes, cons(null, null));
  const msets = xaSbGetVal(" ?gtyp-msets", st0);
  const st = xaGtypMakeState(fn, funs, al_vec_ref(state, 2n), st0, ((msets === null) ? null : msets.get(fn)), grtbl, null, sktmap, wlim);
  const dyn0 = xaGtypChkLoop(xaGtypChkPushSeq(nth(3n, frec), env0, ret, null), st, ((gfr === null) ? dyni : cons(head(dyni), nth(2n, gfr))));
  const dyn = xaGtypEffTpDrain(st, dyn0);
  if ((wlim === null)) {
    return w;
  } else {
    return tail(dyn);
  }
}

/**
 * At an instantiation `tmap` of generic module function `hn` with type parameters `tps`, re-checks the body
 * (`xa-gtyp-eff-tp-recheck`) for the parameters a value can flow back through (`xa-gtyp-tp-out-filter`) that the
 * instantiation binds to a claiming type (`xa-gtyp-eff-tp-bound`), unless all of them are already active for `hn`. A
 * body the module does not hold, as for a generic imported from a separately compiled unit, cannot be re-checked,
 * so such an instantiation is refused (fail closed). Skipped while return types are inferred. Returns `dyn`, its
 * work clock advanced in a sandbox.
 */
export function xaGtypEffTpChkCall(hn: unknown, tps: unknown, tmap: unknown, state: unknown, dyn: unknown): unknown {
  if (((tps === null) || (!(al_vec_ref(state, 6n) === null)))) {
    return dyn;
  } else {
    const st0 = al_vec_ref(state, 3n);
    const ghit = xaSbGetVal((" ?gfn:" + hn), st0);
    const grhit = (((ghit === null) || (!(tail(ghit) === null))) ? null : xaSbGetVal(hn, al_vec_ref(state, 5n)));
    const bound = (
      (ghit === null)
        ? null
        : xaGtypEffTpBound(xaGtypTpOutFilter(tps, ghit, grhit, null), tmap, head(dyn), null)
    );
    const funs = al_vec_ref(state, 1n);
    const frec = ((funs === null) ? null : funs.get(hn));
    if ((bound === null)) {
      return dyn;
    } else if (((frec === null) || (nth(3n, frec) === null))) {
      throw new Error(("Capability error in " + (al_vec_ref(state, 0n) + (": generic " + (hn + (" is defined in a separately compiled unit, so its body cannot be re-checked for the " + "effect-carrying instantiation of its type parameters; compile the units together"))))));
    } else {
      const prev = xaSbGetVal((" ?efftp-active:" + hn), st0);
      if (al_truthy(xaGtypStrListInAvlP(bound, prev))) {
        return dyn;
      } else {
        const w = xaGtypEffTpRecheck(hn, frec, ghit, xaStrListToAvl(bound, prev), state, tail(dyn));
        if ((al_vec_ref(state, 8n) === null)) {
          return dyn;
        } else {
          return cons(head(dyn), w);
        }
      }
    }
  }
}

/**
 * `dyn` with an instantiation `tmap` of generic `nm` (type parameters `tps`), a direct call or a first-class
 * reference, recorded under `" ?efftp-refs"` in its substitution, so `xa-gtyp-eff-tp-drain` re-checks the body
 * against the bindings the instantiation has once the enclosing body is fully unified: `(funcall sneak r1 r2)`
 * binds `A` only after the reference is typed, and an empty `(vec)` argument may be bound to `(vec (Router !pure))`
 * by a later use.
 */
export function xaGtypEffTpNoteRef(nm: unknown, tps: unknown, tmap: unknown, state: unknown, dyn: unknown): unknown {
  if (((tps === null) || (!(al_vec_ref(state, 6n) === null)))) {
    return dyn;
  } else {
    const s0 = head(dyn);
    const old = ((s0 === null) ? null : s0.get(" ?efftp-refs"));
    return cons(xaAvlPut(" ?efftp-refs", cons([nm, tps, tmap], old), s0), tail(dyn));
  }
}

/**
 * Re-checks every generic instantiation recorded in `dyn` (`xa-gtyp-eff-tp-note-ref`: direct calls and first-class
 * references) against the bindings it has at the end of the enclosing body.
 */
export function xaGtypEffTpDrain(state: unknown, dyn: unknown): unknown {
  const refs = ((head(dyn) === null) ? null : head(dyn).get(" ?efftp-refs"));
  if (((refs === null) || (!(al_vec_ref(state, 6n) === null)))) {
    return dyn;
  } else {
    return xaGtypEffTpDrainLoop(refs, state, dyn);
  }
}

/** Worker of `xa-gtyp-eff-tp-drain`. */
export function xaGtypEffTpDrainLoop(refs: unknown, state: unknown, dyn: unknown): unknown {
  if ((refs === null)) {
    return dyn;
  } else {
    const r = head(refs);
    return xaGtypEffTpDrainLoop(tail(refs), state, xaGtypEffTpChkCall(nth(0n, r), nth(1n, r), nth(2n, r), state, dyn));
  }
}

/**
 * The recorded generic references among `refs` whose instantiation shares a variable of a `let`-polymorphic
 * binding (an unbound variable with id >= `bgid`, at any depth: `xa-gtyp-has-uv-ge-deep-p`), which
 * `xa-gtyp-bind-val-type` keeps with the binding.
 */
export function xaGtypEffRefsGe(refs: unknown, bgid: unknown, subst: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return acc;
  } else {
    const r = head(refs);
    return xaGtypEffRefsGe(tail(refs), bgid, subst, (
      al_truthy(xaGtypHasUvGeDeepP(xaGtypTmapVals(nth(1n, r), nth(2n, r), null), bgid, subst, 0n))
        ? cons(r, acc)
        : acc
    ));
  }
}

/**
 * `xa-gtyp-has-uv-ge-p` over every constructor that can hold a variable, the literal element types of `"g"` and
 * `"h"` terms and the element of a length-indexed vector (`(sneak (vec x x) z)` binds `A` to `("vn" "vec" x 2)`)
 * included: true when a term of `stk` holds an unbound variable with id >= `min_gid`. A budget past 4x
 * `xa-gtyp-size-lim` nodes answers true (fails closed).
 */
export function xaGtypHasUvGeDeepP(stk: unknown, min_gid: unknown, subst: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const t0 = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((n > (4n * xaGtypSizeLim()))) {
      return true;
    } else if ((pairp(t0) === null)) {
      return xaGtypHasUvGeDeepP(rem, min_gid, subst, (n + 1n));
    } else if (al_equal(head(t0), "uv")) {
      if ((nth(1n, t0) >= min_gid)) {
        return true;
      } else {
        return xaGtypHasUvGeDeepP(rem, min_gid, subst, (n + 1n));
      }
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      const lits = xaNthSafe(3n, t0);
      return xaGtypHasUvGeDeepP(xaRevPrepend(nth(2n, t0), (pairp(lits) ? xaRevPrepend(lits, rem) : rem)), min_gid, subst, (n + 1n));
    } else if (al_equal(head(t0), "fn")) {
      return xaGtypHasUvGeDeepP(cons(nth(2n, t0), xaRevPrepend(nth(1n, t0), rem)), min_gid, subst, (n + 1n));
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypHasUvGeDeepP((pairp(lits) ? xaRevPrepend(lits, rem) : rem), min_gid, subst, (n + 1n));
    } else if ((al_equal(head(t0), "or") || al_equal(head(t0), "values"))) {
      return xaGtypHasUvGeDeepP(xaRevPrepend(nth(1n, t0), rem), min_gid, subst, (n + 1n));
    } else if (al_equal(head(t0), "?")) {
      return xaGtypHasUvGeDeepP(cons(nth(1n, t0), rem), min_gid, subst, (n + 1n));
    } else if (al_equal(head(t0), "u")) {
      return xaGtypHasUvGeDeepP(cons(nth(1n, t0), cons(nth(2n, t0), rem)), min_gid, subst, (n + 1n));
    } else if (al_equal(head(t0), "vn")) {
      return xaGtypHasUvGeDeepP(cons(nth(2n, t0), rem), min_gid, subst, (n + 1n));
    } else {
      return xaGtypHasUvGeDeepP(rem, min_gid, subst, (n + 1n));
    }
  }
}

/** Values of `tmap` for the names `tps`. */
export function xaGtypTmapVals(tps: unknown, tmap: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    const h = xaAvlGet(head(tps), tmap);
    return xaGtypTmapVals(tail(tps), tmap, ((h === null) ? acc : cons(tail(h), acc)));
  }
}

/**
 * Re-records the generic references `refs` a `let`-polymorphic binding kept for one use of it, renaming their
 * instantiation variables through `uvmap` to the use's fresh copies.
 */
export function xaGtypEffRemapRefs(refs: unknown, uvmap: unknown, subst: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return acc;
  } else {
    const r = head(refs);
    const tps = nth(1n, r);
    const ntmap = xaGtypEffRemapTmap(tps, nth(2n, r), uvmap, subst, null);
    return xaGtypEffRemapRefs(tail(refs), uvmap, subst, cons([nth(0n, r), tps, ntmap], acc));
  }
}

/**
 * Renames each type parameter's binding in `tmap` through `uvmap` (keys are printed variable ids) at any depth
 * (`xa-gtyp-uv-rename`): `(sneak (list x) z)` in a `let`-polymorphic lambda binds `A` to `("g" "list" (x))`, whose
 * `x` must become the use's fresh copy too, or the use's bindings never reach the re-check.
 */
export function xaGtypEffRemapTmap(tps: unknown, tmap: unknown, uvmap: unknown, subst: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    const k = head(tps);
    const h = xaAvlGet(k, tmap);
    const nv = ((h === null) ? null : xaGtypUvRename(tail(h), uvmap, subst));
    return xaGtypEffRemapTmap(tail(tps), tmap, uvmap, subst, xaAvlPut(k, nv, acc));
  }
}

/**
 * Type `t0`, resolved under `subst`, with every unbound unification variable that `uvmap` renames (keys are printed
 * variable ids) replaced by its copy wherever it occurs: the renamings are added to `subst` as bindings of the old
 * variables (`xa-gtyp-uv-ren-subst`), which `xa-gtyp-resolve-eval` then substitutes through every constructor.
 */
export function xaGtypUvRename(t0: unknown, uvmap: unknown, subst: unknown): unknown {
  if ((t0 === null)) {
    return null;
  } else {
    return xaGtypResolveEval(t0, xaGtypUvRenSubst([t0], uvmap, subst, subst, 0n), null);
  }
}

/**
 * `ren` (initially `subst`) extended with a binding of each unbound variable reachable from the terms of `stk`
 * under `subst` that `uvmap` renames, to its copy (bounded by 4x `xa-gtyp-size-lim` visited nodes).
 */
export function xaGtypUvRenSubst(stk: unknown, uvmap: unknown, subst: unknown, ren: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return ren;
  } else {
    const _c = xaGtypSizeChk(n, (4n * xaGtypSizeLim()));
    const t0 = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((pairp(t0) === null)) {
      return xaGtypUvRenSubst(rem, uvmap, subst, ren, (n + 1n));
    } else if (al_equal(head(t0), "uv")) {
      const uh = xaAvlGet(al_str(nth(1n, t0)), uvmap);
      return xaGtypUvRenSubst(rem, uvmap, subst, ((uh === null) ? ren : xaAvlPut(xaGtypUvKey(nth(1n, t0)), tail(uh), ren)), (n + 1n));
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      const lits = xaNthSafe(3n, t0);
      return xaGtypUvRenSubst(xaRevPrepend(nth(2n, t0), (pairp(lits) ? xaRevPrepend(lits, rem) : rem)), uvmap, subst, ren, (n + 1n));
    } else if (al_equal(head(t0), "fn")) {
      return xaGtypUvRenSubst(cons(nth(2n, t0), xaRevPrepend(nth(1n, t0), rem)), uvmap, subst, ren, (n + 1n));
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypUvRenSubst((pairp(lits) ? xaRevPrepend(lits, rem) : rem), uvmap, subst, ren, (n + 1n));
    } else if ((al_equal(head(t0), "or") || al_equal(head(t0), "values"))) {
      return xaGtypUvRenSubst(xaRevPrepend(nth(1n, t0), rem), uvmap, subst, ren, (n + 1n));
    } else if (al_equal(head(t0), "?")) {
      return xaGtypUvRenSubst(cons(nth(1n, t0), rem), uvmap, subst, ren, (n + 1n));
    } else if (al_equal(head(t0), "u")) {
      return xaGtypUvRenSubst(cons(nth(1n, t0), cons(nth(2n, t0), rem)), uvmap, subst, ren, (n + 1n));
    } else if (al_equal(head(t0), "vn")) {
      return xaGtypUvRenSubst(cons(nth(2n, t0), rem), uvmap, subst, ren, (n + 1n));
    } else {
      return xaGtypUvRenSubst(rem, uvmap, subst, ren, (n + 1n));
    }
  }
}

/**
 * Pushes `(src . target_i)` pairs for every expected slot in `ys`, so one actual element type is checked
 * against each slot of a wider expected tuple (`(vec T N)` widening to an N-slot tuple).
 */
export function xaGtypPushOneToAll(src: unknown, ys: unknown, stk: unknown): unknown {
  if ((ys === null)) {
    return stk;
  } else {
    return xaGtypPushOneToAll(src, tail(ys), cons(cons(src, head(ys)), stk));
  }
}

/** Pushes `(elem_i . target)` pairs for every element of `xs` onto constraint stack `stk` (used for tuple-to-vec checks). */
export function xaGtypPushAllToOne(xs: unknown, target: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaGtypPushAllToOne(tail(xs), target, cons(cons(head(xs), target), stk));
  }
}

/** Recognizes a rigid type parameter proven to be a vector in the current branch. */
export function xaGtypVecTpP(tp: unknown): unknown {
  return (pairp(tp) && (al_equal(head(tp), "tp") && al_equal(xaNthSafe(2n, tp), "vec")));
}

/** Tests if a type requires only the outer vector kind and makes no claim about its elements. */
export function xaGtypVecAnyP(tp: unknown, subst: unknown): unknown {
  return (
    al_equal(tp, "vec") ||
    (
      pairp(tp) &&
      (
        al_equal(head(tp), "g") &&
        (al_equal(nth(1n, tp), "vec") && al_bool((xaGtypDeref(head(nth(2n, tp)), subst) === null)))
      )
    )
  );
}

/**
 * Reports whether a type term contains any flow-refined rigid parameter `("tp" name "vec")` or a
 * heterogeneous list type that records its element types.
 */
export function xaGtypHasVecTpP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const t0 = head(stk);
    const rem = tail(stk);
    if ((!pairp(t0))) {
      return xaGtypHasVecTpP(rem);
    } else if (al_truthy(xaGtypVecTpP(t0))) {
      return true;
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      const s1 = xaRevPrepend(nth(2n, t0), rem);
      const lits = xaNthSafe(3n, t0);
      const s2 = (pairp(lits) ? xaRevPrepend(lits, s1) : s1);
      return xaGtypHasVecTpP(s2);
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      if ((pairp(lits) === null)) {
        return xaGtypHasVecTpP(rem);
      } else if (al_equal(nth(1n, t0), "list")) {
        return true;
      } else {
        return xaGtypHasVecTpP(xaRevPrepend(lits, rem));
      }
    } else if (al_equal(head(t0), "values")) {
      return xaGtypHasVecTpP(xaRevPrepend(nth(1n, t0), rem));
    } else if (al_equal(head(t0), "or")) {
      return xaGtypHasVecTpP(xaRevPrepend(nth(1n, t0), rem));
    } else if (al_equal(head(t0), "?")) {
      return xaGtypHasVecTpP(cons(nth(1n, t0), rem));
    } else if (al_equal(head(t0), "fn")) {
      return xaGtypHasVecTpP(cons(nth(2n, t0), xaRevPrepend(nth(1n, t0), rem)));
    } else if (al_equal(head(t0), "u")) {
      return xaGtypHasVecTpP(cons(nth(1n, t0), cons(nth(2n, t0), rem)));
    } else if (al_equal(head(t0), "vn")) {
      return xaGtypHasVecTpP(cons(nth(2n, t0), rem));
    } else {
      return xaGtypHasVecTpP(rem);
    }
  }
}

/**
 * Explicit-stack worker replacing every `("tp" name "vec")` with `("tp" name)` inside a compound type term and
 * dropping the recorded element types of heterogeneous lists, preserving `"fn"` effect annotations, `"?"` /
 * `"values"` flags, and `"g"` / `"h"` vector literal slot lists.
 */
export function xaGtypStripVecTpEv(t0: unknown, kstk: unknown): unknown {
  if ((!pairp(t0))) {
    return xaGtypStripVecTpCont(t0, kstk);
  } else if (al_truthy(xaGtypVecTpP(t0))) {
    return xaGtypStripVecTpCont(["tp", nth(1n, t0)], kstk);
  } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
    const as = nth(2n, t0);
    const lits = xaNthSafe(3n, t0);
    if ((as === null)) {
      if (pairp(lits)) {
        return xaGtypStripVecTpEv(head(lits), cons([7n, head(t0), nth(1n, t0), null, null, tail(lits)], kstk));
      } else {
        return xaGtypStripVecTpCont(t0, kstk);
      }
    } else {
      return xaGtypStripVecTpEv(head(as), cons([0n, head(t0), nth(1n, t0), null, tail(as), lits], kstk));
    }
  } else if ((al_equal(head(t0), "h") && al_equal(nth(1n, t0), "list"))) {
    return xaGtypStripVecTpCont(["h", "list"], kstk);
  } else if ((al_equal(head(t0), "h") && pairp(xaNthSafe(2n, t0)))) {
    const lits = nth(2n, t0);
    return xaGtypStripVecTpEv(head(lits), cons([8n, nth(1n, t0), null, tail(lits)], kstk));
  } else if ((al_equal(head(t0), "values") && pairp(nth(1n, t0)))) {
    const ts = nth(1n, t0);
    const expl = xaNthSafe(2n, t0);
    return xaGtypStripVecTpEv(head(ts), cons([5n, null, tail(ts), expl], kstk));
  } else if (al_truthy(xaGtypOrP(t0))) {
    const ms = nth(1n, t0);
    return xaGtypStripVecTpEv(head(ms), cons([9n, null, tail(ms)], kstk));
  } else if (al_equal(head(t0), "?")) {
    return xaGtypStripVecTpEv(nth(1n, t0), cons([6n, xaNthSafe(2n, t0)], kstk));
  } else if (al_equal(head(t0), "fn")) {
    const ps = nth(1n, t0);
    const rt = nth(2n, t0);
    const feff = xaGtypFnEff(t0);
    if ((ps === null)) {
      return xaGtypStripVecTpEv(rt, cons([2n, null, feff], kstk));
    } else {
      return xaGtypStripVecTpEv(head(ps), cons([1n, null, tail(ps), rt, feff], kstk));
    }
  } else if (al_equal(head(t0), "u")) {
    return xaGtypStripVecTpEv(nth(1n, t0), cons([3n, nth(2n, t0)], kstk));
  } else if (al_equal(head(t0), "vn")) {
    return xaGtypStripVecTpEv(nth(2n, t0), cons([10n, nth(1n, t0), nth(3n, t0), xaNthSafe(4n, t0)], kstk));
  } else {
    return xaGtypStripVecTpCont(t0, kstk);
  }
}

/** Continuation dispatcher for `xa-gtyp-strip-vec-tp-ev`. */
export function xaGtypStripVecTpCont(val: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(3n, fr));
      const rest = nth(4n, fr);
      const lits = nth(5n, fr);
      if ((rest === null)) {
        const rargs = reverse(ndone);
        if (pairp(lits)) {
          return xaGtypStripVecTpEv(head(lits), cons([7n, nth(1n, fr), nth(2n, fr), rargs, null, tail(lits)], rem));
        } else if ((!(lits === null))) {
          return xaGtypStripVecTpCont([nth(1n, fr), nth(2n, fr), rargs, lits], rem);
        } else {
          return xaGtypStripVecTpCont([nth(1n, fr), nth(2n, fr), rargs], rem);
        }
      } else {
        return xaGtypStripVecTpEv(head(rest), cons([0n, nth(1n, fr), nth(2n, fr), ndone, tail(rest), lits], rem));
      }
    } else if (al_equal(kind, 1n)) {
      const ndone = cons(val, nth(1n, fr));
      const rest = nth(2n, fr);
      if ((rest === null)) {
        return xaGtypStripVecTpEv(nth(3n, fr), cons([2n, reverse(ndone), nth(4n, fr)], rem));
      } else {
        return xaGtypStripVecTpEv(head(rest), cons([1n, ndone, tail(rest), nth(3n, fr), nth(4n, fr)], rem));
      }
    } else if (al_equal(kind, 2n)) {
      return xaGtypStripVecTpCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), rem);
    } else if (al_equal(kind, 3n)) {
      return xaGtypStripVecTpEv(nth(1n, fr), cons([4n, val], rem));
    } else if (al_equal(kind, 4n)) {
      return xaGtypStripVecTpCont(["u", nth(1n, fr), val], rem);
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const rest = nth(2n, fr);
      const expl = nth(3n, fr);
      if ((rest === null)) {
        return xaGtypStripVecTpCont((al_truthy(expl) ? ["values", reverse(ndone), true] : ["values", reverse(ndone)]), rem);
      } else {
        return xaGtypStripVecTpEv(head(rest), cons([5n, ndone, tail(rest), expl], rem));
      }
    } else if (al_equal(kind, 6n)) {
      return xaGtypStripVecTpCont(xaGtypMkOptK(val, nth(1n, fr)), rem);
    } else if (al_equal(kind, 7n)) {
      const ndone = cons(val, nth(4n, fr));
      const rest = nth(5n, fr);
      if ((rest === null)) {
        return xaGtypStripVecTpCont([nth(1n, fr), nth(2n, fr), nth(3n, fr), reverse(ndone)], rem);
      } else {
        return xaGtypStripVecTpEv(head(rest), cons([7n, nth(1n, fr), nth(2n, fr), nth(3n, fr), ndone, tail(rest)], rem));
      }
    } else if (al_equal(kind, 9n)) {
      const ndone = cons(val, nth(1n, fr));
      const rest = nth(2n, fr);
      if ((rest === null)) {
        return xaGtypStripVecTpCont(xaGtypMkOr(reverse(ndone)), rem);
      } else {
        return xaGtypStripVecTpEv(head(rest), cons([9n, ndone, tail(rest)], rem));
      }
    } else if (al_equal(kind, 10n)) {
      return xaGtypStripVecTpCont(xaGtypMkVnK(nth(1n, fr), val, nth(2n, fr), nth(3n, fr)), rem);
    } else {
      const ndone = cons(val, nth(2n, fr));
      const rest = nth(3n, fr);
      if ((rest === null)) {
        return xaGtypStripVecTpCont(["h", nth(1n, fr), reverse(ndone)], rem);
      } else {
        return xaGtypStripVecTpEv(head(rest), cons([8n, nth(1n, fr), ndone, tail(rest)], rem));
      }
    }
  }
}

/**
 * Strips flow-sensitive `"vec"` refinements from rigid `"tp"` parameters before storing into `subst` or containers,
 * together with the element types a heterogeneous list literal records: a type variable or container slot
 * may later hold other lists, which those element types would not cover.
 */
export function xaGtypStripVecTp(tp: unknown): unknown {
  if ((!pairp(tp))) {
    return tp;
  } else if ((al_equal(head(tp), "h") && al_equal(nth(1n, tp), "list"))) {
    if ((tail(tail(tp)) === null)) {
      return tp;
    } else {
      return ["h", "list"];
    }
  } else if (al_truthy(xaGtypVecTpP(tp))) {
    return ["tp", nth(1n, tp)];
  } else if (al_truthy(xaGtypHasVecTpP([tp]))) {
    return xaGtypStripVecTpEv(tp, null);
  } else {
    return tp;
  }
}

/**
 * Unifies a length-indexed vector term against its partner, enforcing the one-way widening of the feature:
 * `(vec T N)` flows into `(vec T)` / `vec` / an N-element tuple (and a packed `(f64-vec N)` into `f64-vec`),
 * an exactly N-element vector literal flows into `(vec T N)`, and every other pairing (reverse widening or a
 * mismatched length) is rejected so a length index is never invented or silently dropped.
 */
export function xaGtypUnifyVn(t1: unknown, t2: unknown, rem: unknown, subst: unknown, n: unknown): unknown {
  if ((al_truthy(xaGtypVnP(t1)) && al_truthy(xaGtypVnP(t2)))) {
    if ((al_equal(nth(1n, t1), nth(1n, t2)) && al_equal(nth(3n, t1), nth(3n, t2)))) {
      if (al_truthy(xaGtypCovArgOkP(nth(2n, t1), nth(2n, t2), subst))) {
        return xaGtypUnifyLoopN(cons(cons(nth(2n, t1), nth(2n, t2)), rem), subst, n);
      } else {
        return cons(null, subst);
      }
    } else {
      return cons(null, subst);
    }
  } else if (al_truthy(xaGtypVnP(t1))) {
    if (al_equal(t2, nth(1n, t1))) {
      return xaGtypUnifyLoopN(rem, subst, n);
    } else if ((al_equal(nth(1n, t1), "vec") &&
      pairp(t2) &&
      al_equal(head(t2), "g") &&
      al_equal(nth(1n, t2), "vec") &&
      al_equal(xaListLen(nth(2n, t2)), 1n))) {
      if (al_truthy(xaGtypCovArgOkP(nth(2n, t1), head(nth(2n, t2)), subst))) {
        return xaGtypUnifyLoopN(cons(cons(nth(2n, t1), head(nth(2n, t2))), rem), subst, n);
      } else {
        return cons(null, subst);
      }
    } else if ((al_equal(nth(1n, t1), "vec") &&
      pairp(t2) &&
      al_equal(head(t2), "g") &&
      al_equal(nth(1n, t2), "tuple") &&
      al_equal(xaListLen(nth(2n, t2)), nth(3n, t1)))) {
      return xaGtypUnifyLoopN(xaGtypPushOneToAll(nth(2n, t1), nth(2n, t2), rem), subst, n);
    } else {
      return cons(null, subst);
    }
  } else if ((al_equal(nth(1n, t2), "vec") === null)) {
    return cons(null, subst);
  } else if ((pairp(t1) &&
    al_equal(head(t1), "h") &&
    al_equal(nth(1n, t1), "vec") &&
    al_equal(xaListLen(xaNthSafe(2n, t1)), nth(3n, t2)))) {
    return xaGtypUnifyLoopN(xaGtypPushAllToOne(xaNthSafe(2n, t1), nth(2n, t2), rem), subst, n);
  } else if ((pairp(t1) &&
    al_equal(head(t1), "g") &&
    al_equal(nth(1n, t1), "tuple") &&
    al_equal(xaListLen(nth(2n, t1)), nth(3n, t2)))) {
    return xaGtypUnifyLoopN(xaGtypPushAllToOne(nth(2n, t1), nth(2n, t2), rem), subst, n);
  } else if ((pairp(t1) &&
    al_equal(head(t1), "g") &&
    al_equal(nth(1n, t1), "vec") &&
    al_equal(xaListLen(nth(2n, t1)), 1n) &&
    al_equal(xaGtypVecLitLen(t1), nth(3n, t2)))) {
    if (al_truthy(xaGtypCovArgOkP(head(nth(2n, t1)), nth(2n, t2), subst))) {
      return xaGtypUnifyLoopN(cons(cons(head(nth(2n, t1)), nth(2n, t2)), rem), subst, n);
    } else {
      return cons(null, subst);
    }
  } else {
    return cons(null, subst);
  }
}

/**
 * Statically known element count of an inferred `(vec ...)` literal term (`'empty` marks the zero-element
 * literal), or `nil` when the term carries no literal element list.
 */
export function xaGtypVecLitLen(t0: unknown): unknown {
  const lits = xaNthSafe(3n, t0);
  if (pairp(lits)) {
    return xaListLen(lits);
  } else if (al_eq(lits, sym("empty"))) {
    return 0n;
  } else {
    return null;
  }
}

/**
 * Explicit-stack HM + gradual + subtyping unifier (`car` = actual, `cdr` = expected) supporting `any`, `"nil"`,
 * nullable `"?"`, `"values"`, `"tuple"`, `"future"`, `"fn"` sub-effecting, `"uv"`, `"tp"`, structs, and `"h"`.
 */
export function xaGtypUnifyLoop(stk: unknown, subst: unknown): unknown {
  return xaGtypUnifyLoopN(stk, subst, 0n);
}

/**
 * Worker of `xa-gtyp-unify-loop` threading the processed-pair count `n` (bounded by 4x `xa-gtyp-size-lim`); a uv
 * unified with a heterogeneous slot `"__het__"` binds to `any`, so the marker never escapes as a type. Gradual
 * `any`, bare `fn` and bare container names stay compatible with everything except a definite effect claim. A bound
 * uv whose binding has a bottom slot is rebound once a pair puts a type against that slot (`xa-gtyp-bot-rebind-p`), and
 * a heterogeneous vector literal type's recorded slots take in only matching slots (`xa-gtyp-unify-het-slots`).
 */
export function xaGtypUnifyLoopN(stk: unknown, subst: unknown, n0: unknown): unknown {
  if ((stk === null)) {
    return cons(true, subst);
  } else {
    const pr = head(stk);
    const rem = tail(stk);
    const n = (n0 + 1n);
    const _c = xaGtypSizeChk(n, (4n * xaGtypSizeLim()));
    const t1 = xaGtypDeref(head(pr), subst);
    const t2 = xaGtypDeref(tail(pr), subst);
    if (al_eq(t1, sym("xa-gtyp-inv-recheck"))) {
      if (al_truthy(xaGtypInvArgsClaimOkP(nth(0n, t2), nth(1n, t2), nth(2n, t2), nth(3n, t2), subst))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else {
        return cons(null, subst);
      }
    } else if (al_eq(t1, sym("xa-gtyp-bot-rebind"))) {
      const key = xaGtypUvKey(nth(1n, t2));
      const nb = xaGtypResolveEval(xaGtypBotNarrow(nth(2n, t2), nth(3n, t2), subst), subst, null);
      const s1 = xaAvlPut(key, nb, subst);
      return xaGtypUnifyLoopN(rem, (al_truthy(xaGtypHasBotP(nb, s1)) ? xaGtypRigidMark(key, s1) : s1), n);
    } else if (((!(al_equal(t1, "__err__"))) &&
      (!(pairp(t1) && al_equal(head(t1), "uv"))) &&
      (!(xaGtypFlexBotKey(tail(pr), subst) === null)) &&
      (xaGtypOccursP(nth(1n, xaGtypUvChainEnd(tail(pr), subst)), [t1], subst) === null))) {
      const key = xaGtypFlexBotKey(tail(pr), subst);
      const nb = xaGtypResolveEval(xaGtypBotFill(t1, t2, subst), subst, null);
      return xaGtypUnifyLoopN(cons(cons(t1, nb), rem), xaAvlPut(key, nb, subst), n);
    } else if ((pairp(tail(pr)) &&
      al_equal(head(tail(pr)), "uv") &&
      al_truthy(xaGtypRigidRawP(tail(pr), subst)) &&
      al_truthy(xaGtypBotSinkBadP(t1, t2, subst)))) {
      return cons(null, subst);
    } else if (al_truthy(xaGtypBotRebindP(head(pr), t2, t1, subst))) {
      return xaGtypUnifyLoopN(cons(cons(t1, t2), xaGtypBotRebindPush(pr, t1, t2, subst, rem)), subst, n);
    } else if (al_eq(t1, sym("xa-gtyp-eff-cov"))) {
      return xaGtypUnifyEffCov(t2, rem, subst, n);
    } else if (((t1 === null) &&
      (!(t2 === null)) &&
      (!(pairp(t2) && al_equal(head(t2), "eff"))) &&
      al_truthy(xaGtypEffCastBadP(t2, xaGtypAbsorbUnkDeep(tail(pr), subst))))) {
      return cons(null, subst);
    } else if (((t2 === null) &&
      pairp(t1) &&
      al_equal(head(t1), "eff") &&
      (xaGtypEvarsHasEuvP(nth(2n, t1)) === null))) {
      return cons(null, subst);
    } else if (((t2 === null) && al_truthy(xaGtypEffClaimNegP(t1, subst)))) {
      return cons(null, subst);
    } else if (((t1 === null) && pairp(t2) && (!(al_equal(head(t2), "eff"))))) {
      return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(tail(pr), subst), n);
    } else if ((al_equal(t2, "__err__") && pairp(t1) && al_equal(head(t1), "uv"))) {
      return xaGtypUnifyLoopN(rem, xaAvlPut(xaGtypUvKey(nth(1n, t1)), "__err__", subst), n);
    } else if (((t1 === null) || (t2 === null) || al_equal(t1, "__err__") || al_equal(t2, "__err__"))) {
      return xaGtypUnifyLoopN(rem, subst, n);
    } else if ((pairp(t1) && al_equal(head(t1), "uv"))) {
      if ((pairp(t2) && al_equal(head(t2), "uv") && al_equal(nth(1n, t1), nth(1n, t2)))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else if (al_equal(t2, "__het__")) {
        return xaGtypUnifyLoopN(rem, xaAvlPut(xaGtypUvKey(nth(1n, t1)), null, subst), n);
      } else if (al_truthy(xaGtypOccursP(nth(1n, t1), [t2], subst))) {
        return cons(null, subst);
      } else {
        const s1 = xaAvlPut(xaGtypUvKey(nth(1n, t1)), xaGtypStripVecTp(t2), subst);
        return xaGtypUnifyLoopN(rem, (al_truthy(xaGtypHasBotP(t2, subst)) ? xaGtypRigidMark(xaGtypUvKey(nth(1n, t1)), s1) : s1), n);
      }
    } else if ((pairp(t2) && al_equal(head(t2), "uv"))) {
      if (al_equal(t1, "__het__")) {
        return xaGtypUnifyLoopN(rem, xaAvlPut(xaGtypUvKey(nth(1n, t2)), null, subst), n);
      } else if (al_truthy(xaGtypOccursP(nth(1n, t2), [t1], subst))) {
        return cons(null, subst);
      } else {
        return xaGtypUnifyLoopN(rem, xaAvlPut(xaGtypUvKey(nth(1n, t2)), xaGtypStripVecTp(t1), subst), n);
      }
    } else if (al_equal(t1, "nil")) {
      if ((al_equal(t2, "nil") || al_equal(t2, "bool") || al_equal(t2, "list"))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else if ((pairp(t2) && al_equal(head(t2), "?"))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else if ((pairp(t2) &&
        (al_equal(head(t2), "g") || al_equal(head(t2), "h")) &&
        al_equal(nth(1n, t2), "list"))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else if ((pairp(t2) && al_equal(head(t2), "u"))) {
        return xaGtypUnifyLoopN(cons(cons(t1, nth(1n, t2)), cons(cons(t1, nth(2n, t2)), rem)), subst, n);
      } else if (al_truthy(xaGtypOrP(t2))) {
        if (al_truthy(xaGtypOrNilOkP(nth(1n, t2)))) {
          return xaGtypUnifyLoopN(rem, subst, n);
        } else {
          return cons(null, subst);
        }
      } else {
        return cons(null, subst);
      }
    } else if (al_equal(t2, "nil")) {
      return cons(null, subst);
    } else if ((pairp(t2) && al_equal(head(t2), "?"))) {
      if ((pairp(t1) && al_equal(head(t1), "?"))) {
        return xaGtypUnifyLoopN(cons(cons(nth(1n, t1), nth(1n, t2)), rem), subst, n);
      } else {
        return xaGtypUnifyLoopN(cons(cons(t1, nth(1n, t2)), rem), subst, n);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "?"))) {
      return cons(null, subst);
    } else if (al_truthy(xaGtypOrP(t1))) {
      if (al_truthy(xaGtypOrP(t2))) {
        const r = xaGtypUnifyOrAll(nth(1n, t1), nth(1n, t2), subst, n);
        if (al_truthy(head(r))) {
          return xaGtypUnifyLoopN(rem, tail(r), n);
        } else {
          return cons(null, subst);
        }
      } else {
        const r = xaGtypUnifyOrEvery(nth(1n, t1), t2, subst, n);
        if (al_truthy(head(r))) {
          return xaGtypUnifyLoopN(rem, tail(r), n);
        } else {
          return cons(null, subst);
        }
      }
    } else if (al_truthy(xaGtypOrP(t2))) {
      const r = xaGtypUnifyOrSome(t1, nth(1n, t2), subst, n);
      if (al_truthy(head(r))) {
        return xaGtypUnifyLoopN(rem, tail(r), n);
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "eff") && pairp(t2) && al_equal(head(t2), "eff"))) {
      if ((al_truthy(xaGtypEffSubP(t1, t2)) && al_truthy(xaGtypEffSubP(t2, t1)))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else {
        return cons(null, subst);
      }
    } else if (((pairp(t1) && al_equal(head(t1), "eff")) || (pairp(t2) && al_equal(head(t2), "eff")))) {
      return cons(null, subst);
    } else if ((al_truthy(xaGtypVnP(t1)) || al_truthy(xaGtypVnP(t2)))) {
      const r = xaGtypUnifyVn(t1, t2, rem, subst, n);
      if (al_truthy(head(r))) {
        return r;
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "values") && pairp(t2) && al_equal(head(t2), "values"))) {
      if (al_equal(xaListLen(nth(1n, t1)), xaListLen(nth(1n, t2)))) {
        return xaGtypUnifyLoopN(xaGtypPushPairs(nth(1n, t1), nth(1n, t2), rem), subst, n);
      } else {
        return cons(null, subst);
      }
    } else if (((pairp(t1) && al_equal(head(t1), "values")) || (pairp(t2) && al_equal(head(t2), "values")))) {
      return cons(null, subst);
    } else if ((stringp(t1) && stringp(t2))) {
      if (al_equal(t1, t2)) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else if (al_truthy(xaGtypNumWidenOkP(t1, t2))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else if ((al_equal(t1, "vec") && al_truthy(xaTypIsStructP(t2)) && al_truthy(xaGtypNomClaimP(t2, subst)))) {
        return cons(null, subst);
      } else if (((al_truthy(xaTypIsStructP(t1)) && al_equal(t2, "vec")) ||
        (al_truthy(xaTypIsStructP(t2)) && al_equal(t1, "vec")) ||
        (al_equal(t1, "list") && al_equal(t2, "pair")) ||
        (al_equal(t1, "pair") && al_equal(t2, "list")))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "h") && pairp(t2) && al_equal(head(t2), "h"))) {
      if ((al_equal(nth(1n, t1), nth(1n, t2)) === null)) {
        return cons(null, subst);
      } else if (al_truthy(xaGtypHetVecSlotsP(t2))) {
        return xaGtypUnifyHetSlots(xaNthSafe(2n, t1), t2, rem, subst, n);
      } else if ((xaGtypHetListElemsP(t2) === null)) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else if (al_truthy(xaGtypHetListElemsP(t1))) {
        const r = xaGtypUnifyOrAll(nth(2n, t1), nth(2n, t2), subst, n);
        if (al_truthy(head(r))) {
          return xaGtypUnifyLoopN(rem, tail(r), n);
        } else {
          return cons(null, subst);
        }
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "h") && stringp(t2))) {
      if (al_truthy(xaGtypHetCompatStrP(t1, t2))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else {
        return cons(null, subst);
      }
    } else if ((stringp(t1) && pairp(t2) && al_equal(head(t2), "h"))) {
      if ((xaGtypHetCompatStrP(t2, t1) === null)) {
        return cons(null, subst);
      } else if (al_truthy(xaGtypHetVecSlotsP(t2))) {
        return xaGtypUnifyHetSlots(null, t2, rem, subst, n);
      } else {
        return xaGtypUnifyLoopN(rem, subst, n);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "h") && pairp(t2) && al_equal(head(t2), "g"))) {
      if ((al_equal(nth(1n, t1), "vec") && al_equal(nth(1n, t2), "tuple"))) {
        const lits = xaNthSafe(2n, t1);
        const es = nth(2n, t2);
        if ((pairp(lits) && al_equal(xaListLen(lits), xaListLen(es)))) {
          return xaGtypUnifyLoopN(xaGtypPushPairs(lits, es, rem), subst, n);
        } else {
          return cons(null, subst);
        }
      } else if (al_truthy(xaGtypHetOrElemP(t1, t2, subst))) {
        return xaGtypUnifyLoopN(xaGtypPushAllToOne(nth(2n, t1), head(nth(2n, t2)), rem), subst, n);
      } else if (al_truthy(xaGtypHetCompatGP(t1, t2, subst))) {
        if (pairp(xaNthSafe(3n, t2))) {
          return xaGtypUnifyLitSlots(xaNthSafe(2n, t1), nth(3n, t2), t2, rem, subst, n);
        } else {
          return xaGtypUnifyLoopN(rem, subst, n);
        }
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "g") && pairp(t2) && al_equal(head(t2), "h"))) {
      if ((xaGtypHetCompatGP(t2, t1, subst) === null)) {
        return cons(null, subst);
      } else if (al_truthy(xaGtypHetVecSlotsP(t2))) {
        return xaGtypUnifyHetSlots(xaNthSafe(3n, t1), t2, rem, subst, n);
      } else {
        return xaGtypUnifyLoopN(rem, subst, n);
      }
    } else if ((pairp(t1) && (al_equal(head(t1), "g") || al_equal(head(t1), "m")) && stringp(t2))) {
      if (al_truthy(xaGtypGradualCompatP(t1, t2))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else {
        return cons(null, subst);
      }
    } else if ((stringp(t1) && pairp(t2) && (al_equal(head(t2), "g") || al_equal(head(t2), "m")))) {
      if ((al_truthy(xaGtypGradualCompatP(t2, t1)) && (xaGtypEffCastBadP(t2, subst) === null))) {
        return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(t2, subst), n);
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "u"))) {
      return xaGtypUnifyLoopN(cons(cons(nth(1n, t1), t2), cons(cons(nth(2n, t1), t2), rem)), subst, n);
    } else if ((pairp(t2) && al_equal(head(t2), "u"))) {
      return xaGtypUnifyLoopN(cons(cons(t1, nth(1n, t2)), cons(cons(t1, nth(2n, t2)), rem)), subst, n);
    } else if ((pairp(t1) && al_equal(head(t1), "fn") && al_equal(t2, "fn"))) {
      if (al_truthy(xaGtypEffClaimNegP(t1, subst))) {
        return cons(null, subst);
      } else {
        return xaGtypUnifyLoopN(rem, subst, n);
      }
    } else if ((al_equal(t1, "fn") && pairp(t2) && al_equal(head(t2), "fn"))) {
      if (al_truthy(xaGtypEffCastBadP(t2, subst))) {
        return cons(null, subst);
      } else {
        return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(t2, subst), n);
      }
    } else if ((pairp(t1) && al_equal(head(t1), "fn") && pairp(t2) && al_equal(head(t2), "fn"))) {
      if ((al_equal(xaListLen(nth(1n, t1)), xaListLen(nth(1n, t2))) &&
        al_truthy(xaGtypEffSubP(xaGtypFnEff(t1), xaGtypFnEff(t2))) &&
        (xaGtypBotSinksBadP(nth(1n, t2), nth(1n, t1), subst) === null))) {
        return xaGtypUnifyLoopN(cons(cons(nth(2n, t1), nth(2n, t2)), xaGtypPushPairs(nth(1n, t2), nth(1n, t1), rem)), subst, n);
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(t1) && pairp(t2) && al_equal(head(t1), "tp") && al_equal(head(t2), "tp"))) {
      if (al_equal(nth(1n, t1), nth(1n, t2))) {
        return xaGtypUnifyLoopN(rem, subst, n);
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(t1) &&
      pairp(t2) &&
      (al_equal(head(t1), "g") || al_equal(head(t1), "m")) &&
      (al_equal(head(t2), "g") || al_equal(head(t2), "m")))) {
      if ((al_equal(nth(1n, t1), nth(1n, t2)) && al_equal(xaListLen(nth(2n, t1)), xaListLen(nth(2n, t2))))) {
        const mode = xaGtypInvMode(nth(1n, t1));
        if (al_truthy(xaGtypInvArgsClaimOkP(nth(1n, t1), mode, nth(2n, t1), nth(2n, t2), subst))) {
          if (pairp(xaNthSafe(3n, t2))) {
            return xaGtypUnifyLitSlots(xaNthSafe(3n, t1), nth(3n, t2), t2, xaGtypPushGArgs(nth(1n, t1), mode, nth(2n, t1), nth(2n, t2), subst, 0n, xaGtypInvRecheckPush(nth(1n, t1), mode, nth(2n, t1), nth(2n, t2), subst, rem)), subst, n);
          } else {
            return xaGtypUnifyLoopN(xaGtypPushGArgs(nth(1n, t1), mode, nth(2n, t1), nth(2n, t2), subst, 0n, xaGtypInvRecheckPush(nth(1n, t1), mode, nth(2n, t1), nth(2n, t2), subst, rem)), subst, n);
          }
        } else {
          return cons(null, subst);
        }
      } else if ((al_equal(nth(1n, t1), "vec") && al_equal(nth(1n, t2), "tuple"))) {
        const lits = xaNthSafe(3n, t1);
        const es = nth(2n, t2);
        if ((pairp(lits) && al_equal(xaListLen(lits), xaListLen(es)))) {
          return xaGtypUnifyLoopN(xaGtypPushPairs(lits, es, rem), subst, n);
        } else {
          return cons(null, subst);
        }
      } else if ((al_equal(nth(1n, t1), "tuple") &&
        al_equal(nth(1n, t2), "vec") &&
        al_equal(xaListLen(nth(2n, t2)), 1n))) {
        return xaGtypUnifyLoopN(xaGtypPushAllToOne(nth(2n, t1), head(nth(2n, t2)), rem), subst, n);
      } else if ((al_equal(nth(1n, t1), "list") &&
        al_equal(xaListLen(nth(2n, t1)), 1n) &&
        al_equal(nth(1n, t2), "pair") &&
        al_equal(xaListLen(nth(2n, t2)), 2n))) {
        return xaGtypUnifyLoopN(cons(cons(nth(0n, nth(2n, t1)), nth(0n, nth(2n, t2))), cons(cons(t1, nth(1n, nth(2n, t2))), rem)), subst, n);
      } else if ((al_equal(nth(1n, t2), "list") &&
        al_equal(xaListLen(nth(2n, t2)), 1n) &&
        al_equal(nth(1n, t1), "pair") &&
        al_equal(xaListLen(nth(2n, t1)), 2n))) {
        return xaGtypUnifyLoopN(cons(cons(nth(0n, nth(2n, t1)), nth(0n, nth(2n, t2))), cons(cons(nth(1n, nth(2n, t1)), t2), rem)), subst, n);
      } else {
        return cons(null, subst);
      }
    } else {
      return cons(null, subst);
    }
  }
}

/**
 * Wave-T11 covariant-effect arm of `xa-gtyp-unify-loop-n`: a definite effect pair passes when the actual set is a
 * subset of the expected one, and anything else falls back to the invariant unify path.
 */
export function xaGtypUnifyEffCov(t2: unknown, rem: unknown, subst: unknown, n: unknown): unknown {
  const ea = xaGtypDeref(head(t2), subst);
  const eb = xaGtypDeref(tail(t2), subst);
  if ((pairp(ea) && al_equal(head(ea), "eff") && pairp(eb) && al_equal(head(eb), "eff"))) {
    if (al_truthy(xaGtypEffSubP(ea, eb))) {
      return xaGtypUnifyLoopN(rem, subst, n);
    } else {
      return cons(null, subst);
    }
  } else {
    return xaGtypUnifyLoopN(cons(cons(ea, eb), rem), subst, n);
  }
}

/**
 * Unifies an actual vector whose literal slot types are `ls1` (nil when unknown) against the heterogeneous vector
 * literal type `t2`, whose recorded slots a tuple check reads as exact claims: equal-length slots pair up, other
 * recorded slots fail, and unknown slots pass only when no slot of `t2` makes a definite effect claim
 * (`xa-gtyp-eff-cast-bad-p`), binding `t2`'s open variables to `any` like any other unknown actual.
 */
export function xaGtypUnifyHetSlots(ls1: unknown, t2: unknown, rem: unknown, subst: unknown, n: unknown): unknown {
  if ((pairp(ls1) && al_equal(xaListLen(ls1), xaListLen(nth(2n, t2))))) {
    return xaGtypUnifyLoopN(xaGtypPushPairs(ls1, nth(2n, t2), rem), subst, n);
  } else if (pairp(ls1)) {
    return cons(null, subst);
  } else if (al_truthy(xaGtypEffCastBadP(t2, subst))) {
    return cons(null, subst);
  } else {
    return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(t2, subst), n);
  }
}

/**
 * Unifies the recorded literal slot types `ls1` of an actual vector (nil when unknown) against the recorded slots `ls2`
 * of an expected `("g" "vec" (E) ls2)` term `t2` (exact per-slot claims a tuple check reads): equal-length slots pair
 * up, other recorded slots fail, and unknown slots pass only when no slot makes a claim (`xa-gtyp-claim-bot-p`).
 */
export function xaGtypUnifyLitSlots(ls1: unknown, ls2: unknown, t2: unknown, rem: unknown, subst: unknown, n: unknown): unknown {
  if ((pairp(ls1) && al_equal(xaListLen(ls1), xaListLen(ls2)))) {
    return xaGtypUnifyLoopN(xaGtypPushPairs(ls1, ls2, rem), subst, n);
  } else if (pairp(ls1)) {
    return cons(null, subst);
  } else if (al_truthy(xaGtypClaimBotP(ls2, subst))) {
    return cons(null, subst);
  } else {
    return xaGtypUnifyLoopN(rem, xaGtypAbsorbUnkDeep(t2, subst), n);
  }
}

/** True when the raw term `r` is a bound unification variable whose chain end is rigid (`xa-gtyp-rigid-key-p`). */
export function xaGtypRigidRawP(r: unknown, subst: unknown): unknown {
  return (
    (!(subst.get(xaGtypUvKey(nth(1n, r))) === null))
      ? xaGtypRigidKeyP(xaGtypUvKey(nth(1n, xaGtypUvChainEnd(r, subst))), subst)
      : null
  );
}

/**
 * True when a value of type `a` flowing into a receiver of type `e` would put a value into one of `e`'s bottom slots:
 * a `"__err__"` receiver slot met by anything but bottom or an open variable (which binds to it), followed through
 * matching constructors, with a function's parameters flowing back the other way. Such a receiver is RIGID (a
 * function's parameter, a rigid binding): its body or users assumed the slot empty, so the value must be refused.
 * Never inside a bottom-flag probe (`" ?probe"`, `xa-gtyp-probe-body`), whose parameters are bottom by construction.
 */
export function xaGtypBotSinkBadP(a: unknown, e: unknown, subst: unknown): unknown {
  return ((subst.get(" ?probe") === null) ? xaGtypBotSinkLoop([cons(a, e)], subst, 0n, null) : null);
}

/** True when some argument type of `as` would put a value into a bottom slot of the matching receiver type in `es`. */
export function xaGtypBotSinksBadP(as: unknown, es: unknown, subst: unknown): unknown {
  if (((pairp(as) === null) || (pairp(es) === null))) {
    return null;
  } else if (al_truthy(xaGtypBotSinkBadP(head(as), head(es), subst))) {
    return true;
  } else {
    return xaGtypBotSinksBadP(tail(as), tail(es), subst);
  }
}

/**
 * Worker of `xa-gtyp-bot-sink-bad-p` over `(source . receiver)` pairs aligned structurally; mismatched shapes stop the
 * walk there (the unifier itself decides whether they fit).
 */
export function xaGtypBotSinkLoop(stk: unknown, subst: unknown, n: unknown, seen: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const ra = head(head(stk));
    const re = tail(head(stk));
    const mk = (
      ((pairp(ra) && al_equal(head(ra), "uv")) || (pairp(re) && al_equal(head(re), "uv")))
        ? (al_str((pairp(ra) ? nth(1n, ra) : ra)) + ("|" + al_str((pairp(re) ? nth(1n, re) : re))))
        : null
    );
    const dup = (al_bool((!(mk === null))) && al_bool((!(xaSbHasP(mk, seen) === null))));
    const seen_2 = ((mk === null) ? seen : xaAvlPut(mk, true, seen));
    const a = (al_truthy(dup) ? null : xaGtypDeref(ra, subst));
    const e = (al_truthy(dup) ? "__ok__" : xaGtypDeref(re, subst));
    const rem = tail(stk);
    if ((n > (4n * xaGtypSizeLim()))) {
      return true;
    } else if (al_truthy(dup)) {
      return xaGtypBotSinkLoop(rem, subst, (n + 1n), seen_2);
    } else if (al_equal(e, "__err__")) {
      if ((al_equal(a, "__err__") || (pairp(a) && al_equal(head(a), "uv")))) {
        return xaGtypBotSinkLoop(rem, subst, (n + 1n), seen_2);
      } else {
        return true;
      }
    } else if ((pairp(e) &&
      ((a === null) || (stringp(a) && (!(al_equal(a, "nil"))) && (!(al_equal(a, "__err__"))))) &&
      al_truthy(xaGtypBotPosLoop([cons(e, true)], subst, 1n, null)))) {
      return true;
    } else if (((pairp(a) === null) || (pairp(e) === null))) {
      return xaGtypBotSinkLoop(rem, subst, (n + 1n), seen_2);
    } else if (al_equal(head(e), "?")) {
      return xaGtypBotSinkLoop(cons(cons((al_equal(head(a), "?") ? nth(1n, a) : a), nth(1n, e)), rem), subst, (n + 1n), seen_2);
    } else if (((al_equal(head(a), "g") || al_equal(head(a), "m")) &&
      (al_equal(head(e), "g") || al_equal(head(e), "m")) &&
      al_equal(nth(1n, a), nth(1n, e)) &&
      al_equal(xaListLen(nth(2n, a)), xaListLen(nth(2n, e))))) {
      const la = xaNthSafe(3n, a);
      const le = xaNthSafe(3n, e);
      const r1 = (
        (pairp(la) && pairp(le) && al_equal(xaListLen(la), xaListLen(le)))
          ? xaGtypPushPairs(la, le, rem)
          : rem
      );
      return xaGtypBotSinkLoop(xaGtypPushGArgs(nth(1n, a), xaGtypInvMode(nth(1n, a)), nth(2n, a), nth(2n, e), subst, 0n, r1), subst, (n + 1n), seen_2);
    } else if ((al_equal(head(a), "fn") &&
      al_equal(head(e), "fn") &&
      al_equal(xaListLen(nth(1n, a)), xaListLen(nth(1n, e))))) {
      return xaGtypBotSinkLoop(cons(cons(nth(2n, a), nth(2n, e)), xaGtypPushPairs(nth(1n, e), nth(1n, a), rem)), subst, (n + 1n), seen_2);
    } else if ((al_equal(head(a), "values") &&
      al_equal(head(e), "values") &&
      al_equal(xaListLen(nth(1n, a)), xaListLen(nth(1n, e))))) {
      return xaGtypBotSinkLoop(xaGtypPushPairs(nth(1n, a), nth(1n, e), rem), subst, (n + 1n), seen_2);
    } else if ((al_truthy(xaGtypVnP(a)) && al_truthy(xaGtypVnP(e)))) {
      return xaGtypBotSinkLoop(cons(cons(nth(2n, a), nth(2n, e)), rem), subst, (n + 1n), seen_2);
    } else if ((al_equal(head(a), "h") &&
      al_equal(head(e), "h") &&
      pairp(xaNthSafe(2n, a)) &&
      pairp(xaNthSafe(2n, e)) &&
      al_equal(xaListLen(nth(2n, a)), xaListLen(nth(2n, e))))) {
      return xaGtypBotSinkLoop(xaGtypPushPairs(nth(2n, a), nth(2n, e), rem), subst, (n + 1n), seen_2);
    } else {
      return xaGtypBotSinkLoop(rem, subst, (n + 1n), seen_2);
    }
  }
}

/**
 * Tries to unify actual type `t1` against each member of a closed union until one succeeds, returning
 * `(ok . subst)`; failed attempts never leak their bindings because `subst` is persistent, and the shared
 * step count `n` bounds the search.
 */
export function xaGtypUnifyOrSome(t1: unknown, ms: unknown, subst: unknown, n: unknown): unknown {
  if ((ms === null)) {
    return cons(null, subst);
  } else {
    const _c = xaGtypSizeChk(n, (4n * xaGtypSizeLim()));
    const r = xaGtypUnifyLoopN([cons(t1, head(ms))], subst, n);
    if (al_truthy(head(r))) {
      return r;
    } else {
      return xaGtypUnifyOrSome(t1, tail(ms), subst, (n + 1n));
    }
  }
}

/** Checks that every member of an actual closed union is accepted by some member of the expected union. */
export function xaGtypUnifyOrAll(ss: unknown, ms: unknown, subst: unknown, n: unknown): unknown {
  if ((ss === null)) {
    return cons(true, subst);
  } else {
    const r = xaGtypUnifyOrSome(head(ss), ms, subst, n);
    if (al_truthy(head(r))) {
      return xaGtypUnifyOrAll(tail(ss), ms, tail(r), (n + 1n));
    } else {
      return cons(null, subst);
    }
  }
}

/** Upcasts a closed union to one non-union expected type: sound only when every member satisfies it. */
export function xaGtypUnifyOrEvery(ss: unknown, tk: unknown, subst: unknown, n: unknown): unknown {
  if ((ss === null)) {
    return cons(true, subst);
  } else {
    const _c = xaGtypSizeChk(n, (4n * xaGtypSizeLim()));
    const r = xaGtypUnifyLoopN([cons(head(ss), tk)], subst, n);
    if (al_truthy(head(r))) {
      return xaGtypUnifyOrEvery(tail(ss), tk, tail(r), (n + 1n));
    } else {
      return cons(null, subst);
    }
  }
}

/**
 * Tests whether every member of `as` also appears in `bs` (closed unions compare as member sets, so
 * source order never matters).
 */
export function xaGtypOrSubsetP(as: unknown, bs: unknown): unknown {
  if ((as === null)) {
    return true;
  } else if (al_truthy(xaGtypOrMemberP(head(as), bs))) {
    return xaGtypOrSubsetP(tail(as), bs);
  } else {
    return null;
  }
}

/** Set equality of two closed-union member lists. */
export function xaGtypOrSetEqP(as: unknown, bs: unknown): unknown {
  return (al_equal(xaListLen(as), xaListLen(bs)) ? xaGtypOrSubsetP(as, bs) : null);
}

/**
 * Tests for an unbound unification variable left by `xa-gtyp-deref`: inference may still bind it to any
 * type, a closed union included.
 */
export function xaGtypOpenUvP(d: unknown): unknown {
  return (pairp(d) && al_equal(head(d), "uv"));
}

/**
 * Initial `(subst . next-uid)` state for one generic-checker run in module table `st0` (the uid starts at `w` under a
 * sandbox work budget `wlim`, else at 1). `subst` starts out holding `st0` itself under `" ?st0"`, so unifier guards
 * (`xa-gtyp-eff-opaque-p`) can resolve nominal struct/ADT field types without extra threading, plus the nominal
 * effect-claim table (`" ?eclaims"`) and the type parameters a generic re-check marks (`" ?efftp"`), both read by
 * `xa-gtyp-eff-claim-p`. Unification variable ids are fixnums, so the string keys never meet a binding.
 */
export function xaGtypInitDyn(st0: unknown, wlim: unknown, w: unknown): unknown {
  const gid = ((wlim === null) ? 1n : w);
  if ((st0 === null)) {
    return cons(null, gid);
  } else {
    const cl = xaSbGetVal(" ?eclaims", st0);
    const tv = xaSbGetVal(" ?tvar", st0);
    const mk = xaSbGetVal(" ?efftp", st0);
    const ec = xaSbGetVal(" ?effcov", st0);
    const s1 = xaAvlPut(" ?st0", st0, null);
    const s2 = ((cl === null) ? s1 : xaAvlPut(" ?eclaims", cl, s1));
    const s3 = ((tv === null) ? s2 : xaAvlPut(" ?tvar", tv, s2));
    const s4 = ((ec === null) ? s3 : xaAvlPut(" ?effcov", ec, s3));
    return cons(((mk === null) ? s4 : xaAvlPut(" ?efftp", mk, s4)), gid);
  }
}

/**
 * True when the substitution `subst` of a generic-checker run (`xa-gtyp-init-dyn`) belongs to a `--strict-types`
 * compile (`" ?strict_tc"` in the module table it holds under `" ?st0"`).
 */
export function xaGtypSubstStrictP(subst: unknown): unknown {
  const st0 = xaSbGetVal(" ?st0", subst);
  return (al_bool((!(st0 === null))) && al_bool((!(xaSbGetVal(" ?strict_tc", st0) === null))));
}

/**
 * True when string atom `s` is a known scalar or bare container name carrying no hidden effect parameter or
 * function type (`"fn"` and `"__het__"` are excluded, and unknown atoms fail closed).
 */
export function xaGtypEffOpaqueAtomOkP(s: unknown): unknown {
  return al_or(
    xaStrIn(s, "i64", "f64", "f32", "i32", "u8", "bool", "str", "sym", "nil", "slice", "pid"),
    () => al_or(
      xaStrIn(s, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec"),
      () => xaStrIn(s, "vec", "list", "pvec", "map", "pair", "tuple", "future", "__err__")
    )
  );
}

/** Builtin generic container constructors whose type arguments alone determine effect opacity. */
export function xaGtypEffOpaqueBuiltinGP(nm: unknown): unknown {
  return xaStrIn(nm, "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future");
}

/** True when a nominal type's formal parameter list `tps` declares any effect parameter (leading `!`). */
export function xaGtypTparamsHasEffP(tps: unknown): unknown {
  if ((tps === null)) {
    return null;
  } else if ((stringp(head(tps)) && (al_len(head(tps)) > 0n) && al_equal(al_at(head(tps), 0n), 33n))) {
    return true;
  } else {
    return xaGtypTparamsHasEffP(tail(tps));
  }
}

/**
 * Maps every non-effect formal type parameter in `tps` to the effect-free scalar `"i64"` so expanding a generic
 * nominal type's body checks only concrete types introduced by its declaration (its actual type arguments are
 * checked directly on the worklist).
 */
export function xaGtypEffOpaqueTmap(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return acc;
  } else {
    return xaGtypEffOpaqueTmap(tail(tps), xaAvlPut(head(tps), "i64", acc));
  }
}

/**
 * Resolves nominal struct/ADT `nm` through `st0`'s `" ?typmeta:"` table for `xa-gtyp-eff-opaque-p`, skipping
 * already-visited names (`seen`) to terminate on recursive declarations, failing closed on missing metadata,
 * effect-parameterized headers, or unapplied generics, and returning `(opaque . (rem . seen))`.
 */
export function xaGtypEffOpaqueNomExpand(nm: unknown, targs: unknown, hasArgs: unknown, rem: unknown, st0: unknown, seen: unknown): unknown {
  if (al_truthy(xaSbHasP(nm, seen))) {
    return cons(null, cons(rem, seen));
  } else {
    const tm = ((st0 === null) ? null : xaSbGetVal((" ?typmeta:" + nm), st0));
    if ((tm === null)) {
      return cons(true, null);
    } else if (((hasArgs === null) && (nth(0n, tm) > 0n))) {
      return cons(true, null);
    } else if (al_truthy(xaGtypTparamsHasEffP(nth(1n, tm)))) {
      return cons(true, null);
    } else if ((al_truthy(hasArgs) && (xaListLen(targs) < nth(0n, tm)))) {
      return cons(true, null);
    } else {
      const tmap = (al_truthy(hasArgs) ? xaGtypEffOpaqueTmap(nth(1n, tm), null) : null);
      const rawts = (al_truthy(nth(3n, tm)) ? xaDataVarsRawTypes(nth(2n, tm), null) : nth(2n, tm));
      const ftys = xaGtypRawList(rawts, tmap, st0, null);
      const seen1 = xaSbPut(nm, true, seen);
      return cons(null, cons(xaRevPrepend(ftys, rem), seen1));
    }
  }
}

/**
 * Explicit-stack structural test whether a type term may carry an effect that runtime guards cannot see: a
 * function type (bare `"fn"` or `("fn" ...)`), an effect argument (`(Router !io)` and `(Router !pure)` share one
 * runtime layout), a type/unification variable, or a nominal `struct`/`data` type whose declared fields/payloads
 * transitively reach one (resolved via `st0` with cycle detection `seen`). Walks type-AST constructors explicitly
 * (never raw cons tails) and fails closed on unknown forms or budget exhaustion, so closed-union checking stays
 * member-order-independent and blocks monomorphic struct/ADT wrappers holding effect-parameterized values.
 */
export function xaGtypEffOpaqueP(stk: unknown, subst: unknown, st0: unknown, seen: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const t0 = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((n > (4n * xaGtypSizeLim()))) {
      return true;
    } else if ((t0 === null)) {
      return xaGtypEffOpaqueP(rem, subst, st0, seen, (n + 1n));
    } else if (stringp(t0)) {
      if (al_truthy(xaGtypEffOpaqueAtomOkP(t0))) {
        return xaGtypEffOpaqueP(rem, subst, st0, seen, (n + 1n));
      } else if (al_truthy(xaTypIsStructP(t0))) {
        const er = xaGtypEffOpaqueNomExpand(al_sub(t0, 7n, al_len(t0)), null, null, rem, st0, seen);
        if (al_truthy(head(er))) {
          return true;
        } else {
          return xaGtypEffOpaqueP(head(tail(er)), subst, st0, tail(tail(er)), (n + 1n));
        }
      } else {
        return true;
      }
    } else if ((pairp(t0) === null)) {
      return true;
    } else if (al_truthy(xaStrIn(head(t0), "eff", "tp", "uv", "fn", "poly"))) {
      return true;
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      const nm = nth(1n, t0);
      const targs = nth(2n, t0);
      const lits = xaNthSafe(3n, t0);
      const s1 = xaRevPrepend(targs, (pairp(lits) ? xaRevPrepend(lits, rem) : rem));
      if (al_truthy(xaGtypEffOpaqueBuiltinGP(nm))) {
        return xaGtypEffOpaqueP(s1, subst, st0, seen, (n + 1n));
      } else {
        const er = xaGtypEffOpaqueNomExpand(nm, targs, true, s1, st0, seen);
        if (al_truthy(head(er))) {
          return true;
        } else {
          return xaGtypEffOpaqueP(head(tail(er)), subst, st0, tail(tail(er)), (n + 1n));
        }
      }
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      if (pairp(lits)) {
        return xaGtypEffOpaqueP(xaRevPrepend(lits, rem), subst, st0, seen, (n + 1n));
      } else {
        return true;
      }
    } else if ((al_equal(head(t0), "or") || al_equal(head(t0), "values"))) {
      return xaGtypEffOpaqueP(xaRevPrepend(nth(1n, t0), rem), subst, st0, seen, (n + 1n));
    } else if (al_equal(head(t0), "?")) {
      return xaGtypEffOpaqueP(cons(nth(1n, t0), rem), subst, st0, seen, (n + 1n));
    } else if (al_equal(head(t0), "u")) {
      return xaGtypEffOpaqueP(cons(nth(1n, t0), cons(nth(2n, t0), rem)), subst, st0, seen, (n + 1n));
    } else if (al_equal(head(t0), "vn")) {
      return xaGtypEffOpaqueP(cons(nth(2n, t0), rem), subst, st0, seen, (n + 1n));
    } else {
      return true;
    }
  }
}

/**
 * Gradual `any` (the unifier's `nil`) or an earlier `__err__` against a closed union in a container argument: `any`
 * is consistent with every type, a union included, exactly as `(pair sym i64)` meets `(pair sym any)`, unless the
 * union holds an effect-opaque member (`xa-gtyp-eff-opaque-p`), which keeps the closed-union guard.
 */
export function xaGtypGradualUnionOkP(da: unknown, db: unknown, subst: unknown): unknown {
  const st0 = xaSbGetVal(" ?st0", subst);
  if ((((da === null) || al_equal(da, "__err__")) && al_truthy(xaGtypOrP(db)))) {
    return al_bool((xaGtypEffOpaqueP([db], subst, st0, null, 0n) === null));
  } else if ((((db === null) || al_equal(db, "__err__")) && al_truthy(xaGtypOrP(da)))) {
    return al_bool((xaGtypEffOpaqueP([da], subst, st0, null, 0n) === null));
  } else {
    return null;
  }
}

/**
 * Invariance guard for a container's type argument: a closed union may only meet an identical union
 * there, because `(map (or i64 str) V)` and `(map i64 V)` must stay distinct types. An open type variable
 * is the exception: `(get m 1)` instantiates `(map K V)`, and binding `K` to the union itself keeps both
 * sides identical, so union-keyed containers reach every generic builtin and user generic. Gradual `any`
 * meets an effect-free union in either direction (`xa-gtyp-gradual-union-ok-p`).
 */
export function xaGtypInvArgOkP(a: unknown, b: unknown, subst: unknown): unknown {
  const da = xaGtypDeref(a, subst);
  const db = xaGtypDeref(b, subst);
  if ((al_truthy(xaGtypOpenUvP(da)) || al_truthy(xaGtypOpenUvP(db)))) {
    return true;
  } else if (al_truthy(xaGtypGradualUnionOkP(da, db, subst))) {
    return true;
  } else if ((al_truthy(xaGtypOrP(da)) && al_truthy(xaGtypOrP(db)))) {
    return xaGtypOrSetEqP(nth(1n, da), nth(1n, db));
  } else if (al_truthy(xaGtypOrP(da))) {
    return null;
  } else if (al_truthy(xaGtypOrP(db))) {
    return null;
  } else {
    return true;
  }
}

/**
 * Element-position guard for the covariant containers `(list T)`, `(vec T)`, `(pvec T)` and `(map K V)` values:
 * a narrower actual element may flow into a wider closed union or a nullable `(? T)` whose inner type accepts it,
 * an open type variable binds to an actual union element, and an effect-free union element also flows into gradual
 * `any` (`xa-gtyp-gradual-union-ok-p`), while narrowing into a smaller union or concrete non-union element stays rejected.
 */
export function xaGtypCovArgOkP(a: unknown, b: unknown, subst: unknown): unknown {
  const da = xaGtypDeref(a, subst);
  const db = xaGtypDeref(b, subst);
  if (al_truthy(xaGtypGradualUnionOkP(da, db, subst))) {
    return true;
  } else if ((pairp(db) && al_equal(head(db), "?"))) {
    return xaGtypCovArgOkP(da, nth(1n, db), subst);
  } else if ((al_truthy(xaGtypOrP(da)) && al_truthy(xaGtypOrP(db)))) {
    return xaGtypOrSubsetP(nth(1n, da), nth(1n, db));
  } else if ((al_truthy(xaGtypOrP(da)) && (xaGtypOpenUvP(db) === null))) {
    return null;
  } else {
    return true;
  }
}

/**
 * Order-insensitive equality of two optional effect terms (`nil` or `("eff" mask evars)`), used by invariant
 * container comparison (`(pid ...)`) so `(!e1 !e2)` and `(!e2 !e1)` denote the same effect set.
 */
export function xaGtypEffEqP(e1: unknown, e2: unknown): unknown {
  if (((e1 === null) && (e2 === null))) {
    return true;
  } else if (((e1 === null) || (e2 === null))) {
    return null;
  } else {
    return (al_truthy(xaGtypEffSubP(e1, e2)) ? xaGtypEffSubP(e2, e1) : null);
  }
}

/**
 * Explicit-stack structural equality for invariant container arguments: `(pid M)` admits exactly one `M`,
 * so every compound (`(? T)`, `(fn ...)` with its effects, `(tuple ...)`, `(vec ...)`, `(pair ...)`,
 * `(list ...)`, `(map ...)`, `(or ...)`, `(pid ...)`, `(future ...)`, structs and ADTs) is compared
 * recursively instead of unifying with a wider or nullable partner. Gradual `any`, `__err__` and unbound
 * `("uv" ...)` slots stay open so inference can still bind them.
 */
export function xaGtypInvEqLoop(stk: unknown, subst: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const pr = head(stk);
    const rem = tail(stk);
    const a = xaGtypDeref(head(pr), subst);
    const b = xaGtypDeref(tail(pr), subst);
    if (((a === null) || (b === null))) {
      return xaGtypInvEqLoop(rem, subst);
    } else if ((al_equal(a, "__err__") || al_equal(b, "__err__"))) {
      return xaGtypInvEqLoop(rem, subst);
    } else if (((pairp(a) && al_equal(head(a), "uv")) || (pairp(b) && al_equal(head(b), "uv")))) {
      return xaGtypInvEqLoop(rem, subst);
    } else if ((stringp(a) && stringp(b))) {
      if (al_equal(a, b)) {
        return xaGtypInvEqLoop(rem, subst);
      } else {
        return null;
      }
    } else if (((pairp(a) === null) || (pairp(b) === null))) {
      if (al_equal(a, b)) {
        return xaGtypInvEqLoop(rem, subst);
      } else {
        return null;
      }
    } else if ((al_equal(head(a), head(b)) === null)) {
      return null;
    } else if (al_truthy(xaGtypOrP(a))) {
      if ((al_truthy(xaGtypOrP(b)) && al_truthy(xaGtypOrSetEqP(nth(1n, a), nth(1n, b))))) {
        return xaGtypInvEqLoop(rem, subst);
      } else {
        return null;
      }
    } else if (al_equal(head(a), "?")) {
      return xaGtypInvEqLoop(cons(cons(nth(1n, a), nth(1n, b)), rem), subst);
    } else if (al_equal(head(a), "u")) {
      return xaGtypInvEqLoop(cons(cons(nth(1n, a), nth(1n, b)), cons(cons(nth(2n, a), nth(2n, b)), rem)), subst);
    } else if (al_equal(head(a), "tp")) {
      if (al_equal(nth(1n, a), nth(1n, b))) {
        return xaGtypInvEqLoop(rem, subst);
      } else {
        return null;
      }
    } else if (al_equal(head(a), "eff")) {
      if (al_truthy(xaGtypEffEqP(a, b))) {
        return xaGtypInvEqLoop(rem, subst);
      } else {
        return null;
      }
    } else if (al_equal(head(a), "fn")) {
      if ((al_equal(xaListLen(nth(1n, a)), xaListLen(nth(1n, b))) &&
        al_truthy(xaGtypEffEqP(xaGtypFnEff(a), xaGtypFnEff(b))))) {
        return xaGtypInvEqLoop(xaGtypPushPairs(nth(1n, a), nth(1n, b), cons(cons(nth(2n, a), nth(2n, b)), rem)), subst);
      } else {
        return null;
      }
    } else if (al_equal(head(a), "values")) {
      if (al_equal(xaListLen(nth(1n, a)), xaListLen(nth(1n, b)))) {
        return xaGtypInvEqLoop(xaGtypPushPairs(nth(1n, a), nth(1n, b), rem), subst);
      } else {
        return null;
      }
    } else if (al_equal(head(a), "vn")) {
      if ((al_equal(nth(1n, a), nth(1n, b)) && al_equal(nth(3n, a), nth(3n, b)))) {
        return xaGtypInvEqLoop(cons(cons(nth(2n, a), nth(2n, b)), rem), subst);
      } else {
        return null;
      }
    } else if ((al_equal(head(a), "g") || al_equal(head(a), "m"))) {
      if ((al_equal(nth(1n, a), nth(1n, b)) && al_equal(xaListLen(nth(2n, a)), xaListLen(nth(2n, b))))) {
        return xaGtypInvEqLoop(xaGtypPushPairs(nth(2n, a), nth(2n, b), rem), subst);
      } else {
        return null;
      }
    } else if (al_equal(a, b)) {
      return xaGtypInvEqLoop(rem, subst);
    } else {
      return null;
    }
  }
}

/** True when `tps` declares at least one effect parameter (a `"!e"` entry). */
export function xaGtypHasEffparamP(tps: unknown): unknown {
  if ((pairp(tps) === null)) {
    return null;
  } else if ((stringp(head(tps)) && (al_len(head(tps)) > 1n) && (al_at(head(tps), 0n) === 33n))) {
    return true;
  } else {
    return xaGtypHasEffparamP(tail(tps));
  }
}

/**
 * `(name tps raw-field-types)` for every user nominal in `st0` declaring an effect parameter, an ADT's
 * variant field types flattened, forming the input of the variance fixpoint.
 */
export function xaGtypEffvarDecls(keys: unknown, st0: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    if ((stringp(k) && (al_len(k) > 10n) && al_truthy(stringEqAt(k, 0n, " ?typmeta:")))) {
      const tm = st0.get(k);
      return xaGtypEffvarDecls(tail(keys), st0, (
        al_truthy(xaGtypHasEffparamP(nth(1n, tm)))
          ? cons(
            [
              al_sub(k, 10n, al_len(k)),
              nth(1n, tm),
              (al_truthy(xaNthSafe(3n, tm)) ? xaDataVarsRawTypes(nth(2n, tm), null) : nth(2n, tm))
            ],
            acc
          )
          : acc
      ));
    } else {
      return xaGtypEffvarDecls(tail(keys), st0, acc);
    }
  }
}

/** Flips the polarity of a stored function's parameter position; an invariant position stays invariant. */
export function xaGtypEvFlip(pol: unknown): unknown {
  if (al_eq(pol, sym("pos"))) {
    return sym("neg");
  } else if (al_eq(pol, sym("neg"))) {
    return sym("pos");
  } else {
    return sym("inv");
  }
}

/** Pushes every member of `xs` onto the variance walk stack at polarity `pol`. */
export function xaGtypEvPush(xs: unknown, pol: unknown, rem: unknown): unknown {
  if ((pairp(xs) === null)) {
    return rem;
  } else {
    return xaGtypEvPush(tail(xs), pol, cons(cons(head(xs), pol), rem));
  }
}

/**
 * Pushes a nominal application's type arguments at the polarity its own variance entry allows: a covariant
 * effect slot keeps `pol`, every other slot is invariant.
 */
export function xaGtypEvPushNom(args: unknown, flags: unknown, pol: unknown, rem: unknown): unknown {
  if ((pairp(args) === null)) {
    return rem;
  } else {
    return xaGtypEvPushNom(tail(args), (pairp(flags) ? tail(flags) : null), pol, cons(cons(head(args), ((pairp(flags) && al_truthy(head(flags))) ? pol : sym("inv"))), rem));
  }
}

/**
 * Explicit-stack walk of one declaration's raw field types collecting, into AVL set `bad`, every effect
 * parameter occurring at a non-covariant position.
 */
export function xaGtypEvScan(stk: unknown, tbl: unknown, bad: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return bad;
  } else {
    const _c = xaGtypSizeChk(n, (4n * xaGtypSizeLim()));
    const it = head(stk);
    const x = head(it);
    const pol = tail(it);
    const rem = tail(stk);
    const n1 = (n + 1n);
    if (symbolp(x)) {
      const sy = ((x === null) ? "" : stringDowncase(al_str(x)));
      return xaGtypEvScan(rem, tbl, (
        ((al_len(sy) > 1n) && (al_at(sy, 0n) === 33n) && (al_eq(pol, sym("pos")) === null))
          ? xaSbPut(sy, true, bad)
          : bad
      ), n1);
    } else if (((pairp(x) === null) || (xaProperListP(x) === null))) {
      return xaGtypEvScan(rem, tbl, bad, n1);
    } else if (al_truthy(xaEffListTargP(x))) {
      return xaGtypEvScan(xaGtypEvPush(x, pol, rem), tbl, bad, n1);
    } else if ((symbolp(head(x)) === null)) {
      return xaGtypEvScan(xaGtypEvPush(x, sym("inv"), rem), tbl, bad, n1);
    } else {
      const hs = stringDowncase(al_str(head(x)));
      const hit = xaAvlGet(stringDowncase(al_str(head(x))), tbl);
      if (al_equal(hs, "fn")) {
        const ps = xaNthSafe(1n, x);
        return xaGtypEvScan(xaGtypEvPush(tail(tail(x)), pol, (al_truthy(xaProperListP(ps)) ? xaGtypEvPush(ps, xaGtypEvFlip(pol), rem) : rem)), tbl, bad, n1);
      } else if (al_truthy(xaStrIn(hs, "list", "vec", "pvec", "pair", "tuple", "?", "or", "values", "future"))) {
        return xaGtypEvScan(xaGtypEvPush(tail(x), pol, rem), tbl, bad, n1);
      } else if (al_equal(hs, "map")) {
        return xaGtypEvScan(xaGtypEvPush(tail(tail(x)), pol, xaGtypEvPush([xaNthSafe(1n, x)], sym("inv"), rem)), tbl, bad, n1);
      } else if ((!(hit === null))) {
        return xaGtypEvScan(xaGtypEvPushNom(tail(x), tail(hit), pol, rem), tbl, bad, n1);
      } else {
        return xaGtypEvScan(xaGtypEvPush(tail(x), sym("inv"), rem), tbl, bad, n1);
      }
    }
  }
}

/**
 * Variance flags for one declaration: an effect parameter is covariant (`t`) unless `bad` holds its name,
 * and every value type parameter stays invariant (`nil`).
 */
export function xaGtypEvFlags(tps: unknown, bad: unknown, acc: unknown): unknown {
  if ((pairp(tps) === null)) {
    return reverse(acc);
  } else {
    return xaGtypEvFlags(tail(tps), bad, cons(
      (
        stringp(head(tps)) &&
        (
          al_bool((al_len(head(tps)) > 1n)) &&
          (
            al_bool((al_at(head(tps), 0n) === 33n)) &&
            al_bool((xaSbHasP(stringDowncase(head(tps)), bad) === null))
          )
        )
      ),
      acc
    ));
  }
}

/** One fixpoint pass rescanning every declaration under the current table; returns `(changed . tbl)`. */
export function xaGtypEvPass(decls: unknown, tbl: unknown, changed: unknown): unknown {
  if ((decls === null)) {
    return cons(changed, tbl);
  } else {
    const d = head(decls);
    const nm = nth(0n, d);
    const nf = xaGtypEvFlags(nth(1n, d), xaGtypEvScan(xaGtypEvPush(nth(2n, d), sym("pos"), null), tbl, null, 0n), null);
    const old = xaAvlGet(nm, tbl);
    if (al_equal(tail(old), nf)) {
      return xaGtypEvPass(tail(decls), tbl, changed);
    } else {
      return xaGtypEvPass(tail(decls), xaAvlPut(nm, nf, tbl), true);
    }
  }
}

/**
 * Greatest fixpoint of the variance table: each changing pass demotes at least one covariant effect parameter, so `rounds`
 * (one per declared effect parameter, plus the confirming pass) suffices; an exhausted budget fails closed with an empty, all-invariant table.
 */
export function xaGtypEvFix(decls: unknown, tbl: unknown, rounds: unknown): unknown {
  if ((rounds <= 0n)) {
    return null;
  } else {
    const r = xaGtypEvPass(decls, tbl, null);
    if (al_truthy(head(r))) {
      return xaGtypEvFix(decls, tail(r), al_wrap((rounds - 1n)));
    } else {
      return tail(r);
    }
  }
}

/** Seeds every declaration's effect parameters as covariant before the fixpoint demotes them. */
export function xaGtypEvSeed(decls: unknown, tbl: unknown): unknown {
  if ((decls === null)) {
    return tbl;
  } else {
    return xaGtypEvSeed(tail(decls), xaAvlPut(nth(0n, head(decls)), xaGtypEvFlags(nth(1n, head(decls)), null, null), tbl));
  }
}

/**
 * Effect-parameter variance table for every user nominal in `st0`, keyed by the lowercase declaration name
 * and holding one flag per declared type parameter (`t` marks a covariant effect parameter).
 */
export function xaGtypEffvarTbl(keys: unknown, st0: unknown): unknown {
  if ((st0 === null)) {
    return null;
  } else {
    const decls = xaGtypEffvarDecls(keys, st0, null);
    if ((decls === null)) {
      return null;
    } else {
      return xaGtypEvFix(decls, xaGtypEvSeed(decls, null), (xaGtypEvNparams(decls, 0n) + 1n));
    }
  }
}

/**
 * True when type-argument position `idx` of user nominal `nm` is an effect parameter proven covariant, so a
 * narrower effect set may flow into it and two branches may union there.
 */
export function xaGtypEffCovAtP(nm: unknown, idx: unknown, subst: unknown): unknown {
  const tbl = xaSbGetVal(" ?effcov", subst);
  if ((tbl === null)) {
    return null;
  } else {
    const hit = xaAvlGet(nm, tbl);
    return (al_bool((!(hit === null))) && al_bool((!(xaNthSafe(idx, tail(hit)) === null))));
  }
}

/**
 * Replaces each covariant effect argument of nominal `name` with the union of both branches' effects, so the
 * element-wise branch join widens `(Route !pure)` and `(Route !io)` to `(Route !io)`; every other position
 * keeps the value from `xs`.
 */
export function xaGtypJoinEvArgs(name: unknown, xs: unknown, ys: unknown, idx: unknown, subst: unknown, acc: unknown): unknown {
  if (((xs === null) || (ys === null))) {
    return reverse(acc);
  } else {
    const da = xaGtypDeref(head(xs), subst);
    const db = xaGtypDeref(head(ys), subst);
    return xaGtypJoinEvArgs(name, tail(xs), tail(ys), (idx + 1n), subst, cons(
      (
        (al_truthy(xaGtypEffCovAtP(name, idx, subst)) &&
          pairp(da) &&
          al_equal(head(da), "eff") &&
          pairp(db) &&
          al_equal(head(db), "eff"))
          ? xaGtypJoinEff(da, db)
          : head(xs)
      ),
      acc
    ));
  }
}

/**
 * Variance of a container's type arguments: `strict` structural equality for `(pid M)` message protocols,
 * `cov` for immutable `list`/`vec`/`pvec` elements, and the closed-union guard for every other container.
 */
export function xaGtypInvMode(name: unknown): unknown {
  if (al_equal(name, "pid")) {
    return sym("strict");
  } else if ((al_equal(name, "list") || al_equal(name, "vec") || al_equal(name, "pvec"))) {
    return sym("cov");
  } else {
    return sym("inv");
  }
}

/**
 * Variance mode of one type-argument position: `pid` `'strict`, immutable `list`/`vec`/`pvec` and a `map` value
 * `'cov`, every other builtin `'inv` (read like `'strict` by `xa-gtyp-claim-any-args-bad-p`), a user generic its
 * `" ?tvar"` variance.
 */
export function xaGtypInvModeAt(name: unknown, mode: unknown, idx: unknown, subst: unknown): unknown {
  if (al_equal(name, "pid")) {
    return sym("strict");
  } else if (al_truthy(xaStrIn(name, "list", "vec", "pvec"))) {
    return sym("cov");
  } else if (al_equal(name, "map")) {
    if (al_equal(idx, 1n)) {
      return sym("cov");
    } else {
      return sym("inv");
    }
  } else if (al_truthy(xaStrIn(name, "pair", "tuple", "future"))) {
    return sym("inv");
  } else {
    const tvtbl = ((subst === null) ? null : xaSbGetVal(" ?tvar", subst));
    if ((tvtbl === null)) {
      return mode;
    } else {
      const vs = xaSbGetVal(name, tvtbl);
      if ((vs === null)) {
        return mode;
      } else {
        const v = xaNthSafe(idx, vs);
        if (al_eq(v, sym("inv"))) {
          return sym("strict");
        } else if (al_eq(v, sym("contra"))) {
          return sym("contra");
        } else if (al_eq(v, sym("cov"))) {
          return sym("cov");
        } else if (al_eq(v, sym("none"))) {
          return sym("inv");
        } else {
          return sym("strict");
        }
      }
    }
  }
}

/** Applies the variance `mode` to one container or nominal type-argument position. */
export function xaGtypInvArgModeOkP(mode: unknown, a: unknown, b: unknown, subst: unknown): unknown {
  if (al_eq(mode, sym("strict"))) {
    return xaGtypInvEqLoop([cons(a, b)], subst);
  } else if (al_eq(mode, sym("contra"))) {
    return xaGtypCovArgOkP(b, a, subst);
  } else if (al_eq(mode, sym("cov"))) {
    return xaGtypCovArgOkP(a, b, subst);
  } else {
    return xaGtypInvArgOkP(a, b, subst);
  }
}

/** Applies the container or nominal's per-position variance across two parallel type-argument lists. */
export function xaGtypInvArgsOkP(name: unknown, mode: unknown, as: unknown, bs: unknown, subst: unknown, idx: unknown): unknown {
  if (((as === null) || (bs === null))) {
    return true;
  } else if (al_truthy(xaGtypInvArgModeOkP(xaGtypInvModeAt(name, mode, idx, subst), head(as), head(bs), subst))) {
    return xaGtypInvArgsOkP(name, mode, tail(as), tail(bs), subst, (idx + 1n));
  } else {
    return null;
  }
}

/**
 * Tail-recursively pushes unification pairs for two matching `("g"/"m" name args)` applications honoring
 * per-position variance: `'cov`/`'inv` push `(a . b)`, `'contra` pushes `(b . a)`, and `'strict` pushes
 * both `(a . b)` and `(b . a)` so invariant positions also reject effect-claiming casts to `any`. Nominal
 * `("eff" ...)` arguments keep `(a . b)` because `xa-gtyp-unify-loop-n` already enforces exact effect equality
 * while allowing generated struct constructors (`(Sink any)` -> `(Sink !e)`) to typecheck.
 */
export function xaGtypPushGArgs(name: unknown, mode: unknown, as: unknown, bs: unknown, subst: unknown, idx: unknown, rem: unknown): unknown {
  if (((as === null) || (bs === null))) {
    return rem;
  } else {
    const m = xaGtypInvModeAt(name, mode, idx, subst);
    const a = head(as);
    const b = head(bs);
    const ad = xaGtypDeref(a, subst);
    const bd = xaGtypDeref(b, subst);
    const effp = ((pairp(ad) && al_equal(head(ad), "eff")) || (pairp(bd) && al_equal(head(bd), "eff")));
    const rem1 = (al_truthy(effp) ? (
      al_truthy(xaGtypEffCovAtP(name, idx, subst))
        ? cons(cons(sym("xa-gtyp-eff-cov"), cons(a, b)), rem)
        : cons(cons(a, b), rem)
    ) : (al_eq(m, sym("strict")) ? cons(cons(a, b), cons(cons(b, a), rem)) : (al_eq(m, sym("contra")) ? cons(cons(b, a), rem) : cons(cons(a, b), rem))));
    return xaGtypPushGArgs(name, mode, tail(as), tail(bs), subst, (idx + 1n), rem1);
  }
}

/**
 * True when any position of `name` requires a post-unification variance re-check (`'strict` always, because
 * `xa-gtyp-inv-eq-loop` skips nested open variables; `'inv`/`'contra` when either top-level argument is open).
 */
export function xaGtypNeedsRecheckP(name: unknown, mode: unknown, as: unknown, bs: unknown, subst: unknown, idx: unknown): unknown {
  if (((as === null) || (bs === null))) {
    return null;
  } else {
    const m = xaGtypInvModeAt(name, mode, idx, subst);
    if (al_eq(m, sym("strict"))) {
      return true;
    } else if (((al_eq(m, sym("inv")) || al_eq(m, sym("contra"))) &&
      (al_truthy(xaGtypOpenUvP(xaGtypDeref(head(as), subst))) ||
        al_truthy(xaGtypOpenUvP(xaGtypDeref(head(bs), subst)))))) {
      return true;
    } else {
      return xaGtypNeedsRecheckP(name, mode, tail(as), tail(bs), subst, (idx + 1n));
    }
  }
}

/**
 * Queues a re-check of an invariant or contravariant container/nominal's arguments under the live substitution,
 * below the argument pairs so it runs after them.
 */
export function xaGtypInvRecheckPush(name: unknown, mode: unknown, as: unknown, bs: unknown, subst: unknown, rem: unknown): unknown {
  if (al_truthy(xaGtypNeedsRecheckP(name, mode, as, bs, subst, 0n))) {
    return cons(cons(sym("xa-gtyp-inv-recheck"), [name, mode, as, bs]), rem);
  } else {
    return rem;
  }
}

/** Tests whether any type in `ts` dereferences to an unbound unification variable. */
export function xaGtypAnyOpenUvP(ts: unknown, subst: unknown): unknown {
  if ((ts === null)) {
    return null;
  } else if (al_truthy(xaGtypOpenUvP(xaGtypDeref(head(ts), subst)))) {
    return true;
  } else {
    return xaGtypAnyOpenUvP(tail(ts), subst);
  }
}

/**
 * True when any invariant (`'strict`) or contravariant (`'contra`) argument position of two same-head generic
 * applications disagrees structurally (or pairs gradual `any` with an effect-claiming type), excluding nominal
 * `("eff" ...)` arguments so `xa-gtyp-join-eval` keeps raising the direct invariant-effect error on them.
 */
export function xaGtypArgsSplitP(name: unknown, mode: unknown, as: unknown, bs: unknown, subst: unknown, idx: unknown): unknown {
  if (((as === null) || (bs === null))) {
    return null;
  } else {
    const m = xaGtypInvModeAt(name, mode, idx, subst);
    const a = xaGtypDeref(head(as), subst);
    const b = xaGtypDeref(head(bs), subst);
    const effp = (pairp(a) && (al_equal(head(a), "eff") && (pairp(b) && al_equal(head(b), "eff"))));
    if (((al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) &&
      (effp === null) &&
      ((xaGtypInvEqLoop([cons(a, b)], subst) === null) ||
        al_truthy(xaGtypAnyClaimPairBadP([cons(a, b)], subst, 0n))))) {
      return true;
    } else {
      return xaGtypArgsSplitP(name, mode, tail(as), tail(bs), subst, (idx + 1n));
    }
  }
}

/**
 * True when a join meets two same-head `(pid M)` or invariant/contravariant user generic values whose
 * invariant/contravariant arguments differ. An element-wise join would widen a protocol or sink input, so
 * branch and container joins keep both as the closed union `(or d1 d2)` instead.
 */
export function xaGtypPidSplitP(d1: unknown, d2: unknown, subst: unknown): unknown {
  return (
    pairp(d1)
      ? (
        pairp(d2)
          ? (
            al_equal(head(d1), "g")
              ? (
                al_equal(head(d2), "g")
                  ? (
                    al_equal(nth(1n, d1), nth(1n, d2))
                      ? (
                        al_equal(xaListLen(nth(2n, d1)), xaListLen(nth(2n, d2)))
                          ? xaGtypArgsSplitP(nth(1n, d1), xaGtypInvMode(nth(1n, d1)), nth(2n, d1), nth(2n, d2), subst, 0n)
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
 * Unifies two generic type terms (`t1` actual against `t2` expected) against `(subst . next-uid)` and returns `(ok . updated-dyn)`;
 * an unknown actual fails only against a positively claiming expected type, an unknown expected type only against a negatively claiming actual, and an unknown actual binds the open expected variables to `any`.
 */
export function xaGtypUnifyOne(t1: unknown, t2: unknown, dyn: unknown): unknown {
  if (((t1 === null) && al_truthy(xaGtypEffCastBadP(t2, xaGtypAbsorbUnkDeep(t2, head(dyn)))))) {
    return cons(null, dyn);
  } else if ((t1 === null)) {
    return cons(true, cons(xaGtypAbsorbUnkDeep(t2, head(dyn)), tail(dyn)));
  } else if (((t2 === null) && al_truthy(xaGtypEffClaimNegP(t1, head(dyn))))) {
    return cons(null, dyn);
  } else if (((t2 === null) ||
    al_equal(t1, "__err__") ||
    al_equal(t2, "__err__") ||
    (stringp(t1) && al_equal(t1, t2)))) {
    return cons(true, dyn);
  } else {
    const res = xaGtypUnifyLoop([cons(t1, t2)], head(dyn));
    return cons(head(res), cons(tail(res), tail(dyn)));
  }
}

/**
 * Directionally checks that actual type `ta` satisfies expected type `tk`: allows a `vecp`-refined rigid
 * parameter `("tp" a "vec")` to upcast to `"vec"`, `(vec any)`, or `(? vec)` without unifying in reverse.
 */
export function xaGtypCompatOne(ta: unknown, tk: unknown, dyn: unknown): unknown {
  const subst = head(dyn);
  const da = xaGtypDeref(ta, subst);
  const dk = xaGtypDeref(tk, subst);
  const dk0 = ((pairp(dk) && al_equal(head(dk), "?")) ? xaGtypDeref(nth(1n, dk), subst) : dk);
  if ((al_truthy(xaGtypVecTpP(da)) && al_truthy(xaGtypVecAnyP(dk0, subst)))) {
    return cons(true, dyn);
  } else {
    return xaGtypUnifyOne(ta, tk, dyn);
  }
}

/**
 * Explicit-stack test whether the bottom type `"__err__"` occurs anywhere in the type term `t0` as written (bound
 * unification variables are not followed), visiting at most 4x `xa-gtyp-size-lim` cons cells (past that, `t`).
 */
export function xaGtypLitBotP(t0: unknown): unknown {
  return xaGtypLitBotLoop([t0], 0n);
}

/** Worker of `xa-gtyp-lit-bot-p` walking every cons cell of the pending terms `stk`. */
export function xaGtypLitBotLoop(stk: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((n > (4n * xaGtypSizeLim()))) {
    return true;
  } else if (pairp(head(stk))) {
    return xaGtypLitBotLoop(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), (n + 1n));
  } else if (al_equal(head(stk), "__err__")) {
    return true;
  } else {
    return xaGtypLitBotLoop(tail(stk), (n + 1n));
  }
}

/**
 * Explicit-stack test whether the bottom type `"__err__"` occurs anywhere in the type term `t0`, also inside the
 * bindings `subst` gives its unification variables (bounded like `xa-gtyp-lit-bot-p`).
 */
export function xaGtypHasBotP(t0: unknown, subst: unknown): unknown {
  return xaGtypHasBotLoop([t0], subst, 0n, null);
}

/**
 * Worker of `xa-gtyp-has-bot-p`; a bound `("uv" id)` cell also queues the binding it dereferences to, once per variable
 * (`seen`), so a binding shared through an exponential DAG of variables is walked a single time.
 */
export function xaGtypHasBotLoop(stk: unknown, subst: unknown, n: unknown, seen: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((n > (4n * xaGtypSizeLim()))) {
    return true;
  } else if (pairp(head(stk))) {
    const x = head(stk);
    const s1 = cons(head(x), cons(tail(x), tail(stk)));
    const uvp = (al_equal(head(x), "uv") && pairp(tail(x)));
    const key = (al_truthy(uvp) ? xaGtypUvKey(nth(1n, x)) : null);
    if ((al_truthy(uvp) && (!(xaSbHasP(key, seen) === null)))) {
      return xaGtypHasBotLoop(tail(stk), subst, (n + 1n), seen);
    } else if (al_truthy(uvp)) {
      const d = xaGtypDeref(x, subst);
      return xaGtypHasBotLoop(((pairp(d) && al_equal(head(d), "uv")) ? tail(stk) : cons(d, tail(stk))), subst, (n + 1n), xaAvlPut(key, true, seen));
    } else {
      return xaGtypHasBotLoop(s1, subst, (n + 1n), seen);
    }
  } else if (al_equal(head(stk), "__err__")) {
    return true;
  } else {
    return xaGtypHasBotLoop(tail(stk), subst, (n + 1n), seen);
  }
}

/**
 * Bottom-filling retention for a check that accepted actual `a` into the expected or accumulated type `e`. The unifier
 * lets a bottom slot (`"__err__"`: a phantom `None` payload, a provably empty list) accept any value, so a check that
 * keeps `e` keeps it with each bottom slot replaced by `a`'s matching slot; otherwise `car`, `Some-v` and friends
 * would read a concrete (say `!io`-carrying) value back as bottom, which every type accepts. Slots `a` does not line
 * up with become gradual `any`, and function parameters keep `e`'s (contravariant) types.
 */
export function xaGtypBotFill(a: unknown, e: unknown, subst: unknown): unknown {
  return xaGtypBotFillEv(a, e, subst, null, 0n, null);
}

/**
 * Constraint form of `xa-gtyp-bot-fill` for a value of type `e` (a bound variable's binding) that flowed into `a`: each
 * bottom slot takes `a`'s matching slot, so later values for the variable must also fit it, while slots `a` leaves
 * unknown or unaligned stay bottom, as `a` constrains nothing there.
 */
export function xaGtypBotNarrow(a: unknown, e: unknown, subst: unknown): unknown {
  return xaGtypBotFillEv(a, e, subst, null, 0n, true);
}

/**
 * Worker of `xa-gtyp-bot-fill` / `xa-gtyp-bot-narrow` (`cm`) over the continuation stack `kstk`, counting visited nodes
 * in `n`.
 */
export function xaGtypBotFillEv(a: unknown, e: unknown, subst: unknown, kstk: unknown, n: unknown, cm: unknown): unknown {
  const n1 = (n + 1n);
  const _c = xaGtypSizeChk(n1, (4n * xaGtypSizeLim()));
  const de = xaGtypDeref(e, subst);
  const d0 = xaGtypDeref(a, subst);
  const da = (al_equal(d0, "__het__") ? null : d0);
  if (al_equal(de, "__err__")) {
    return xaGtypBotFillCont(((al_truthy(cm) && (da === null)) ? "__err__" : da), subst, kstk, n1, cm);
  } else if (((!pairp(de)) || (xaGtypHasBotP(de, subst) === null))) {
    return xaGtypBotFillCont(de, subst, kstk, n1, cm);
  } else if ((al_equal(head(de), "g") || al_equal(head(de), "m"))) {
    const args = nth(2n, de);
    const dh = xaGtypBotFillSameHead(de, da, subst);
    const as = xaGtypBotFillAlign(de, dh, subst);
    if ((!pairp(args))) {
      return xaGtypBotFillCont([head(de), nth(1n, de), args], subst, kstk, n1, cm);
    } else if ((al_truthy(cm) && (as === null) && (!(da === null)))) {
      return xaGtypBotFillCont((pairp(dh) ? dh : da), subst, kstk, n1, cm);
    } else {
      return xaGtypBotFillEv(head(as), head(args), subst, cons(
        [
          0n,
          head(de),
          nth(1n, de),
          null,
          tail(as),
          tail(args),
          xaNthSafe(3n, de),
          xaGtypBotFillAlits(de, dh)
        ],
        kstk
      ), n1, cm);
    }
  } else if (al_equal(head(de), "?")) {
    return xaGtypBotFillEv(((pairp(da) && al_equal(head(da), "?")) ? nth(1n, da) : (al_equal(da, "nil") ? "__err__" : da)), nth(1n, de), subst, cons([1n, xaNthSafe(2n, de)], kstk), n1, cm);
  } else if (al_equal(head(de), "fn")) {
    return xaGtypBotFillEv((
      (pairp(da) &&
        al_equal(head(da), "fn") &&
        al_equal(xaListLen(nth(1n, da)), xaListLen(nth(1n, de))))
        ? nth(2n, da)
        : null
    ), nth(2n, de), subst, cons([2n, nth(1n, de), xaGtypFnEff(de)], kstk), n1, cm);
  } else if ((al_equal(head(de), "values") && pairp(nth(1n, de)))) {
    const ts = nth(1n, de);
    const as = (
      (pairp(da) &&
        al_equal(head(da), "values") &&
        al_equal(xaListLen(nth(1n, da)), xaListLen(nth(1n, de))))
        ? nth(1n, da)
        : null
    );
    return xaGtypBotFillEv(head(as), head(ts), subst, cons([3n, null, tail(as), tail(ts), xaNthSafe(2n, de)], kstk), n1, cm);
  } else if (al_truthy(xaGtypVnP(de))) {
    return xaGtypBotFillEv(((al_truthy(xaGtypVnP(da)) && al_equal(nth(1n, da), nth(1n, de))) ? nth(2n, da) : ((pairp(da) &&
      al_equal(head(da), "g") &&
      al_equal(nth(1n, da), "vec") &&
      al_equal(xaListLen(nth(2n, da)), 1n)) ? head(nth(2n, da)) : null)), nth(2n, de), subst, cons([4n, nth(1n, de), nth(3n, de), xaNthSafe(4n, de)], kstk), n1, cm);
  } else if ((al_equal(head(de), "h") && pairp(xaNthSafe(2n, de)))) {
    const ls = nth(2n, de);
    const as = xaGtypBotFillHlits(de, da);
    if (pairp(as)) {
      return xaGtypBotFillEv(head(as), head(ls), subst, cons([5n, nth(1n, de), null, tail(as), tail(ls)], kstk), n1, cm);
    } else if ((al_truthy(cm) && (!(da === null)))) {
      return xaGtypBotFillCont(da, subst, kstk, n1, cm);
    } else {
      return xaGtypBotFillCont((al_truthy(cm) ? de : ["h", nth(1n, de)]), subst, kstk, n1, cm);
    }
  } else if ((al_truthy(cm) && (!(da === null)))) {
    return xaGtypBotFillCont(da, subst, kstk, n1, cm);
  } else {
    return xaGtypBotFillCont((al_truthy(cm) ? de : null), subst, kstk, n1, cm);
  }
}

/**
 * Continuation step of `xa-gtyp-bot-fill-ev` rebuilding `"g"`/`"m"` (arguments, then vector literal slots, which are
 * dropped when they hold bottom and `a` has no matching slots, unless `cm`), `"?"`, `"fn"`, `"values"`, `"vn"` and `"h"`
 * terms.
 */
export function xaGtypBotFillCont(val: unknown, subst: unknown, kstk: unknown, n: unknown, cm: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(3n, fr));
      const as = nth(4n, fr);
      const es = nth(5n, fr);
      const lits = nth(6n, fr);
      const alits = nth(7n, fr);
      if (pairp(es)) {
        return xaGtypBotFillEv(head(as), head(es), subst, cons([0n, nth(1n, fr), nth(2n, fr), ndone, tail(as), tail(es), lits, alits], rem), n, cm);
      } else if ((lits === null)) {
        return xaGtypBotFillCont([nth(1n, fr), nth(2n, fr), reverse(ndone)], subst, rem, n, cm);
      } else if (((!pairp(lits)) || (xaGtypHasBotP(lits, subst) === null))) {
        return xaGtypBotFillCont([nth(1n, fr), nth(2n, fr), reverse(ndone), lits], subst, rem, n, cm);
      } else if (pairp(alits)) {
        return xaGtypBotFillEv(head(alits), head(lits), subst, cons([6n, nth(1n, fr), nth(2n, fr), reverse(ndone), null, tail(alits), tail(lits)], rem), n, cm);
      } else if (al_truthy(cm)) {
        return xaGtypBotFillCont([nth(1n, fr), nth(2n, fr), reverse(ndone), lits], subst, rem, n, cm);
      } else {
        return xaGtypBotFillCont([nth(1n, fr), nth(2n, fr), reverse(ndone)], subst, rem, n, cm);
      }
    } else if (al_equal(kind, 1n)) {
      return xaGtypBotFillCont(xaGtypMkOptK(val, nth(1n, fr)), subst, rem, n, cm);
    } else if (al_equal(kind, 2n)) {
      return xaGtypBotFillCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), subst, rem, n, cm);
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const as = nth(2n, fr);
      const es = nth(3n, fr);
      const expl = nth(4n, fr);
      if (pairp(es)) {
        return xaGtypBotFillEv(head(as), head(es), subst, cons([3n, ndone, tail(as), tail(es), expl], rem), n, cm);
      } else {
        return xaGtypBotFillCont((al_truthy(expl) ? ["values", reverse(ndone), true] : ["values", reverse(ndone)]), subst, rem, n, cm);
      }
    } else if (al_equal(kind, 4n)) {
      return xaGtypBotFillCont(xaGtypMkVnK(nth(1n, fr), val, nth(2n, fr), nth(3n, fr)), subst, rem, n, cm);
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(2n, fr));
      const as = nth(3n, fr);
      const es = nth(4n, fr);
      if (pairp(es)) {
        return xaGtypBotFillEv(head(as), head(es), subst, cons([5n, nth(1n, fr), ndone, tail(as), tail(es)], rem), n, cm);
      } else {
        return xaGtypBotFillCont(["h", nth(1n, fr), reverse(ndone)], subst, rem, n, cm);
      }
    } else {
      const ndone = cons(val, nth(4n, fr));
      const as = nth(5n, fr);
      const es = nth(6n, fr);
      if (pairp(es)) {
        return xaGtypBotFillEv(head(as), head(es), subst, cons([6n, nth(1n, fr), nth(2n, fr), nth(3n, fr), ndone, tail(as), tail(es)], rem), n, cm);
      } else {
        return xaGtypBotFillCont([nth(1n, fr), nth(2n, fr), nth(3n, fr), reverse(ndone)], subst, rem, n, cm);
      }
    }
  }
}

/**
 * Slot types of actual `da` lined up with the type arguments of the `"g"`/`"m"` term `de` for `xa-gtyp-bot-fill`: the
 * same constructor's arguments, the head of a one-cell `(pair A nil)` for a list element, a list's element and the
 * list itself for a pair, or a vector literal's slots for a tuple; nil (every slot unknown) otherwise.
 */
export function xaGtypBotFillAlign(de: unknown, da: unknown, subst: unknown): unknown {
  const args = nth(2n, de);
  const nm = nth(1n, de);
  if ((!pairp(da))) {
    return null;
  } else if (((al_equal(head(da), "g") || al_equal(head(da), "m")) &&
    al_equal(nth(1n, da), nm) &&
    al_equal(xaListLen(nth(2n, da)), xaListLen(args)))) {
    return nth(2n, da);
  } else if ((al_equal(nm, "list") &&
    al_equal(xaListLen(args), 1n) &&
    al_equal(head(da), "g") &&
    al_equal(nth(1n, da), "pair") &&
    al_equal(xaListLen(nth(2n, da)), 2n) &&
    al_equal(xaGtypDeref(nth(1n, nth(2n, da)), subst), "nil"))) {
    return [nth(0n, nth(2n, da))];
  } else if ((al_equal(nm, "pair") &&
    al_equal(xaListLen(args), 2n) &&
    al_equal(head(da), "g") &&
    al_equal(nth(1n, da), "list") &&
    al_equal(xaListLen(nth(2n, da)), 1n))) {
    return [head(nth(2n, da)), da];
  } else if ((al_equal(nm, "tuple") &&
    al_equal(head(da), "g") &&
    al_equal(nth(1n, da), "vec") &&
    pairp(xaNthSafe(3n, da)) &&
    al_equal(xaListLen(nth(3n, da)), xaListLen(args)))) {
    return nth(3n, da);
  } else if ((al_equal(nm, "tuple") &&
    al_equal(head(da), "h") &&
    al_equal(nth(1n, da), "vec") &&
    pairp(xaNthSafe(2n, da)) &&
    al_equal(xaListLen(nth(2n, da)), xaListLen(args)))) {
    return nth(2n, da);
  } else {
    return null;
  }
}

/**
 * The part of the other side `da` that lines up with the `"g"`/`"m"` term `de` in `xa-gtyp-bot-fill-ev`: the payload of a
 * nullable `(? T)`, the only closed-union member with `de`'s constructor and name (nil when none or several), or `da`.
 */
export function xaGtypBotFillSameHead(de: unknown, da: unknown, subst: unknown): unknown {
  if ((pairp(da) && al_equal(head(da), "?"))) {
    return xaGtypBotFillSameHead(de, xaGtypDeref(nth(1n, da), subst), subst);
  } else if (al_truthy(xaGtypOrP(da))) {
    return xaGtypBotFillOrMember(de, nth(1n, da), subst, null);
  } else {
    return da;
  }
}

/**
 * The only member of the closed union `ms` sharing the constructor and name of the `"g"`/`"m"` term `de` (the one met so
 * far is `found`), else nil.
 */
export function xaGtypBotFillOrMember(de: unknown, ms: unknown, subst: unknown, found: unknown): unknown {
  if ((ms === null)) {
    return found;
  } else {
    const m = xaGtypDeref(head(ms), subst);
    if ((!(pairp(m) &&
      (al_equal(head(m), "g") || al_equal(head(m), "m")) &&
      al_equal(nth(1n, m), nth(1n, de))))) {
      return xaGtypBotFillOrMember(de, tail(ms), subst, found);
    } else if ((found === null)) {
      return xaGtypBotFillOrMember(de, tail(ms), subst, m);
    } else {
      return null;
    }
  }
}

/** Literal slot types of actual `da` lined up with the literal slot list of the `"g"`/`"m"` vector term `de`, else nil. */
export function xaGtypBotFillAlits(de: unknown, da: unknown): unknown {
  const ls = xaNthSafe(3n, de);
  if (((!pairp(ls)) || (!pairp(da)))) {
    return null;
  } else if (((al_equal(head(da), "g") || al_equal(head(da), "m")) &&
    pairp(xaNthSafe(3n, da)) &&
    al_equal(xaListLen(nth(3n, da)), xaListLen(ls)))) {
    return nth(3n, da);
  } else if ((al_equal(head(da), "h") &&
    al_equal(nth(1n, da), nth(1n, de)) &&
    pairp(xaNthSafe(2n, da)) &&
    al_equal(xaListLen(nth(2n, da)), xaListLen(ls)))) {
    return nth(2n, da);
  } else {
    return null;
  }
}

/**
 * Slot types of actual `da` lined up with the recorded slots of the heterogeneous vector term `de`, else nil (a
 * heterogeneous list records a set of distinct element types, which has no slots to line up).
 */
export function xaGtypBotFillHlits(de: unknown, da: unknown): unknown {
  const ls = nth(2n, de);
  if (((!(al_equal(nth(1n, de), "vec"))) || (!pairp(da)))) {
    return null;
  } else if ((al_equal(head(da), "h") &&
    al_equal(nth(1n, da), "vec") &&
    pairp(xaNthSafe(2n, da)) &&
    al_equal(xaListLen(nth(2n, da)), xaListLen(ls)))) {
    return nth(2n, da);
  } else if (((al_equal(head(da), "g") || al_equal(head(da), "m")) &&
    al_equal(nth(1n, da), "vec") &&
    pairp(xaNthSafe(3n, da)) &&
    al_equal(xaListLen(nth(3n, da)), xaListLen(ls)))) {
    return nth(3n, da);
  } else if ((al_equal(head(da), "g") &&
    al_equal(nth(1n, da), "tuple") &&
    al_equal(xaListLen(nth(2n, da)), xaListLen(ls)))) {
    return nth(2n, da);
  } else {
    return null;
  }
}

/**
 * The expected type a container update checks its value `ta` against: the element, slot, key or value type `tk` with
 * its bottom slots filled from `ta` (`xa-gtyp-bot-keep`, `any` for an unknown value), since the update keeps that
 * filled type; `tk` itself when it holds no bottom.
 */
export function xaGtypBotExp(ta: unknown, tk: unknown, subst: unknown): unknown {
  if (al_truthy(xaGtypHasBotP(tk, subst))) {
    return xaGtypBotKeep(ta, tk, subst);
  } else {
    return tk;
  }
}

/**
 * The type a check keeps after accepting actual `ta` into the expected or accumulated type `tk`: `tk` resolved, with
 * its bottom slots filled from `ta` (`xa-gtyp-bot-fill`) when it has any.
 */
export function xaGtypBotKeep(ta: unknown, tk: unknown, subst: unknown): unknown {
  const rk = xaGtypResolveEval(tk, subst, null);
  if (al_truthy(xaGtypLitBotP(rk))) {
    return xaGtypResolveEval(xaGtypBotFill(ta, rk, subst), subst, null);
  } else {
    return rk;
  }
}

/**
 * Tuple slot types after `vec-set`/`put` stores a value of type `tval` at slot `ridx` (at every slot when `ridx` is
 * nil, a non-constant index): each such slot keeps its type with bottom slots filled from `tval` (`xa-gtyp-bot-keep`).
 */
export function xaGtypBotKeepSlots(ts: unknown, tval: unknown, ridx: unknown, i: unknown, subst: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return reverse(acc);
  } else {
    return xaGtypBotKeepSlots(tail(ts), tval, ridx, (i + 1n), subst, cons(
      (((ridx === null) || al_equal(i, ridx)) ? xaGtypBotKeep(tval, head(ts), subst) : head(ts)),
      acc
    ));
  }
}

/**
 * The last unification variable on the binding chain from the bound variable term `tp`: the one bound to a term that
 * is not itself a bound variable, whose binding every alias on the chain shares.
 */
export function xaGtypUvChainEnd(tp: unknown, subst: unknown): unknown {
  const v = subst.get(xaGtypUvKey(nth(1n, tp)));
  if ((pairp(v) &&
    al_equal(head(v), "uv") &&
    pairp(tail(v)) &&
    (!(subst.get(xaGtypUvKey(nth(1n, v))) === null)))) {
    return xaGtypUvChainEnd(v, subst);
  } else {
    return tp;
  }
}

/**
 * True when the raw ACTUAL term `r` of a unifier pair is a bound, non-rigid unification variable whose binding `tb`
 * holds bottom (`xa-gtyp-has-bot-p`) and its values flow into a known receiver `to` (neither `any`, bottom,
 * `"__het__"` nor an open variable): the variable is then narrowed to the receiver's slot types once the pair unifies
 * (`xa-gtyp-bot-rebind-push`), so a later value cannot refill a slot a receiver already constrained.
 */
export function xaGtypBotRebindP(r: unknown, to_2: unknown, tb: unknown, subst: unknown): unknown {
  return (
    pairp(r)
      ? (
        al_equal(head(r), "uv")
          ? (
            pairp(tail(r))
              ? (
                (!(subst.get(xaGtypUvKey(nth(1n, r))) === null))
                  ? (
                    (xaGtypRigidRawP(r, subst) === null)
                      ? (
                        (!(to_2 === null))
                          ? (
                            (!(al_equal(to_2, "__err__")))
                              ? (
                                (!(al_equal(to_2, "__het__")))
                                  ? (
                                    (!(pairp(to_2) && al_equal(head(to_2), "uv")))
                                      ? ((!(pairp(tb) && al_equal(head(tb), "uv"))) ? xaGtypHasBotP(tb, subst) : null)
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

/**
 * Queues the `'xa-gtyp-bot-rebind` marker below a pair (it runs once the pair unified) narrowing the actual-side
 * variable of `(car pr)` to the receiver `t2` (`xa-gtyp-bot-narrow`), so `(app (None) pf (Some r))` of
 * `(def (app A) ((x A) (f (fn (A) i64)) (y A)) ...)` cannot hand an `!io` router to a `pf` typed for `!pure` ones.
 */
export function xaGtypBotRebindPush(pr: unknown, t1: unknown, t2: unknown, subst: unknown, rem: unknown): unknown {
  return cons(
    cons(
      sym("xa-gtyp-bot-rebind"),
      [sym("bot"), nth(1n, xaGtypUvChainEnd(head(pr), subst)), t2, t1, true]
    ),
    rem
  );
}

/**
 * True when `h` is a heterogeneous vector literal type recording its per-slot types, which a tuple check reads as
 * exact slot claims (so an h-vec may only take in vectors whose slots satisfy them).
 */
export function xaGtypHetVecSlotsP(h: unknown): unknown {
  return (
    pairp(h) &&
    (al_equal(head(h), "h") && (al_equal(nth(1n, h), "vec") && pairp(xaNthSafe(2n, h))))
  );
}

/** Joins two optional function effect annotations (`nil` if either is unconstrained, else bitwise union of caps and union of evars). */
export function xaGtypJoinEff(e1: unknown, e2: unknown): unknown {
  if (((e1 === null) || (e2 === null))) {
    return null;
  } else {
    return ["eff", (nth(1n, e1) | nth(1n, e2)), xaFncapUnionCaps(nth(2n, e1), nth(2n, e2))];
  }
}

/**
 * Joins `"nil"` with a dereferenced type `t0`: preserves `nil`/`bool`/`list`/`(? T)`, widens 1-element
 * `("g" "pair" (A "nil"))` to `(list A)`, and produces `(? T)` under `--strict-types` or gradual `any` otherwise.
 */
export function xaGtypJoinNilWith(t0: unknown, strictP: unknown): unknown {
  if ((al_equal(t0, "nil") || al_equal(t0, "bool") || al_equal(t0, "list"))) {
    return t0;
  } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
    return t0;
  } else if ((pairp(t0) &&
    (al_equal(head(t0), "g") || al_equal(head(t0), "h")) &&
    al_equal(nth(1n, t0), "list"))) {
    return t0;
  } else if ((pairp(t0) &&
    al_equal(head(t0), "g") &&
    al_equal(nth(1n, t0), "pair") &&
    al_equal(nth(1n, nth(2n, t0)), "nil"))) {
    return ["g", "list", [nth(0n, nth(2n, t0))]];
  } else if (al_truthy(strictP)) {
    return xaGtypMkOpt(t0);
  } else {
    return null;
  }
}

/**
 * Reports whether parameter type `ta` is a definite subtype of `tb`, so a contravariant parameter meet can keep the
 * stricter side: a non-empty `(pair A (list A))` under `(list A)`, bare `pair` under `list`, and `T` under `(? T)`.
 */
export function xaGtypParamSubP(ta: unknown, tb: unknown, subst: unknown): unknown {
  const da = xaGtypDeref(ta, subst);
  const db = xaGtypDeref(tb, subst);
  if (((da === null) || (db === null))) {
    return null;
  } else if ((pairp(db) && al_equal(head(db), "?"))) {
    return al_equal(xaGtypResolveEval(da, subst, null), xaGtypResolveEval(nth(1n, db), subst, null));
  } else if ((pairp(da) &&
    al_equal(head(da), "g") &&
    al_equal(nth(1n, da), "pair") &&
    al_equal(xaListLen(nth(2n, da)), 2n) &&
    pairp(db) &&
    al_equal(head(db), "g") &&
    al_equal(nth(1n, db), "list") &&
    al_equal(xaListLen(nth(2n, db)), 1n))) {
    return (
      al_equal(xaGtypResolveEval(nth(0n, nth(2n, da)), subst, null), xaGtypResolveEval(head(nth(2n, db)), subst, null)) &&
      al_equal(xaGtypResolveEval(nth(1n, nth(2n, da)), subst, null), xaGtypResolveEval(db, subst, null))
    );
  } else if ((al_equal(da, "pair") && al_equal(db, "list"))) {
    return true;
  } else {
    return null;
  }
}

/**
 * Contravariant meet of a `(list E)` parameter with a non-empty `(pair A B)` one, in either order, as `(type . dyn)`:
 * the pair side when it fits the list side (its head into `E` and its tail into `(list E)`, `xa-gtyp-unify-one`),
 * so every argument it admits suits both functions; nil for other shapes or when it does not fit, leaving the
 * general unification of `xa-gtyp-meet-param-list`. Keeping the pair side unchecked would let
 * `(if c f1 f2)` of `f1 ((xs (list (Router !pure))))` and `f2 ((p (pair (Router !io) (list (Router !io)))))` take an
 * `!io` router for `f1`, or a `(pair str (list str))` for a `(list i64)`.
 */
export function xaGtypMeetListPair(da: unknown, db: unknown, dyn: unknown): unknown {
  if (al_truthy(xaGtypListPairShapesP(da, db))) {
    return xaGtypMeetPairFit(db, da, dyn);
  } else if (al_truthy(xaGtypListPairShapesP(db, da))) {
    return xaGtypMeetPairFit(da, db, dyn);
  } else {
    return null;
  }
}

/** True when `dl` is a `("g" "list" (E))` term and `dp` a `("g" "pair" (A B))` term. */
export function xaGtypListPairShapesP(dl: unknown, dp: unknown): unknown {
  return (
    pairp(dl) &&
    (
      al_equal(head(dl), "g") &&
      (
        al_equal(nth(1n, dl), "list") &&
        (
          al_equal(xaListLen(nth(2n, dl)), 1n) &&
          (
            pairp(dp) &&
            (
              al_equal(head(dp), "g") &&
              (al_equal(nth(1n, dp), "pair") && al_equal(xaListLen(nth(2n, dp)), 2n))
            )
          )
        )
      )
    )
  );
}

/** `(dp . dyn)`, `dp` resolved, when the pair parameter type `dp` unifies into the list parameter type `dl`, else nil. */
export function xaGtypMeetPairFit(dp: unknown, dl: unknown, dyn: unknown): unknown {
  const ur = xaGtypUnifyOne(dp, dl, dyn);
  if (al_truthy(head(ur))) {
    return cons(xaGtypResolveEval(dp, head(tail(ur)), null), tail(ur));
  } else {
    return null;
  }
}

/** Computes the contravariant parameter meet of two function parameter lists for branch joins, returning `(params . dyn)` or `nil` when incompatible. */
export function xaGtypMeetParamList(p1: unknown, p2: unknown, dyn: unknown, acc: unknown): unknown {
  if ((p1 === null)) {
    return cons(reverse(acc), dyn);
  } else {
    const subst = head(dyn);
    const da = xaGtypDeref(head(p1), subst);
    const db = xaGtypDeref(head(p2), subst);
    const lp = xaGtypMeetListPair(da, db, dyn);
    if (al_equal(da, db)) {
      return xaGtypMeetParamList(tail(p1), tail(p2), dyn, cons(da, acc));
    } else if ((da === null)) {
      return xaGtypMeetParamList(tail(p1), tail(p2), dyn, cons(db, acc));
    } else if ((db === null)) {
      return xaGtypMeetParamList(tail(p1), tail(p2), dyn, cons(da, acc));
    } else if (al_truthy(xaGtypParamSubP(da, db, subst))) {
      return xaGtypMeetParamList(tail(p1), tail(p2), dyn, cons(da, acc));
    } else if (al_truthy(xaGtypParamSubP(db, da, subst))) {
      return xaGtypMeetParamList(tail(p1), tail(p2), dyn, cons(db, acc));
    } else if ((stringp(da) &&
      pairp(db) &&
      (al_equal(head(db), "g") || al_equal(head(db), "m")) &&
      al_truthy(xaGtypGradualCompatP(db, da)))) {
      return xaGtypMeetParamList(tail(p1), tail(p2), dyn, cons(db, acc));
    } else if ((stringp(db) &&
      pairp(da) &&
      (al_equal(head(da), "g") || al_equal(head(da), "m")) &&
      al_truthy(xaGtypGradualCompatP(da, db)))) {
      return xaGtypMeetParamList(tail(p1), tail(p2), dyn, cons(da, acc));
    } else if ((!(lp === null))) {
      return xaGtypMeetParamList(tail(p1), tail(p2), tail(lp), cons(head(lp), acc));
    } else {
      const u1 = xaGtypUnifyOne(da, db, dyn);
      if (al_truthy(head(u1))) {
        const dyn1 = tail(u1);
        return xaGtypMeetParamList(tail(p1), tail(p2), dyn1, cons(xaGtypResolveEval(da, head(dyn1), null), acc));
      } else {
        const u2 = xaGtypUnifyOne(db, da, dyn);
        if (al_truthy(head(u2))) {
          const dyn1 = tail(u2);
          return xaGtypMeetParamList(tail(p1), tail(p2), dyn1, cons(xaGtypResolveEval(db, head(dyn1), null), acc));
        } else {
          return null;
        }
      }
    }
  }
}

/** Unindexed widening of a length-indexed vector term, used when a branch join cannot keep the length. */
export function xaGtypVnWide(d: unknown): unknown {
  if (al_equal(nth(1n, d), "vec")) {
    return ["g", "vec", [nth(2n, d)]];
  } else {
    return nth(1n, d);
  }
}

/**
 * Joins a length-indexed vector with another type. The join never invents an element type: equal kind,
 * element and length keep the index; a differing length keeps the element and drops the index; a differing
 * element drops to the bare vector kind (which claims nothing about elements) or to gradual `any`.
 */
export function xaGtypJoinVn(d1: unknown, d2: unknown, subst: unknown): unknown {
  if ((al_truthy(xaGtypVnP(d1)) && al_truthy(xaGtypVnP(d2)))) {
    if ((al_equal(nth(1n, d1), nth(1n, d2)) === null)) {
      return null;
    } else if ((al_equal(nth(2n, d1), nth(2n, d2)) === null)) {
      if (al_equal(nth(1n, d1), "vec")) {
        return null;
      } else {
        return nth(1n, d1);
      }
    } else if (al_equal(nth(3n, d1), nth(3n, d2))) {
      return xaGtypMkVnK(
        nth(1n, d1),
        nth(2n, d1),
        nth(3n, d1),
        al_or(xaNthSafe(4n, d1), () => xaNthSafe(4n, d2))
      );
    } else {
      return xaGtypVnWide(d1);
    }
  } else if (al_truthy(xaGtypVnP(d1))) {
    return xaGtypJoinVnOne(d1, d2, subst);
  } else {
    return xaGtypJoinVnOne(d2, d1, subst);
  }
}

/**
 * Element term of a non-indexed vector partner (`(vec T)`), or the marker `'none` when the partner claims
 * nothing about its elements, so a join can tell "unknown element" from "different element".
 */
export function xaGtypJoinVnOtherElem(dother: unknown): unknown {
  if ((pairp(dother) &&
    al_equal(head(dother), "g") &&
    al_equal(nth(1n, dother), "vec") &&
    al_equal(xaListLen(nth(2n, dother)), 1n))) {
    return head(nth(2n, dother));
  } else {
    return sym("none");
  }
}

/**
 * Joins a length-indexed vector `dv` with a non-indexed partner. A bare vector kind claims nothing at all,
 * so the gradual join keeps `dv`'s element and length as an INFERRED index (static index rejection stays
 * off, the runtime guard stays on), unless that element makes a definite effect claim (`xa-gtyp-eff-claim-p`
 * under `subst`): the bare branch's unknown elements would then pass for `(Router !pure)`, so the join drops to
 * the bare kind. A `(vec T)` partner with the same element keeps that element and drops only the length;
 * anything else falls back to the common kind, which claims nothing about elements.
 */
export function xaGtypJoinVnOne(dv: unknown, dother: unknown, subst: unknown): unknown {
  const oe = xaGtypJoinVnOtherElem(dother);
  if ((al_equal(dother, nth(1n, dv)) &&
    al_equal(dother, "vec") &&
    al_truthy(xaGtypClaimBotP([["?", nth(2n, dv)]], subst)))) {
    return "vec";
  } else if (al_equal(dother, nth(1n, dv))) {
    return xaGtypMkVnK(nth(1n, dv), nth(2n, dv), nth(3n, dv), sym("inf"));
  } else if ((al_equal(nth(1n, dv), "vec") && (!(al_eq(oe, sym("none")))) && al_equal(oe, nth(2n, dv)))) {
    return dother;
  } else if ((al_equal(nth(1n, dv), "vec") &&
    pairp(dother) &&
    al_equal(head(dother), "g") &&
    al_equal(nth(1n, dother), "vec"))) {
    return "vec";
  } else if ((al_equal(nth(1n, dv), "vec") &&
    pairp(dother) &&
    al_equal(head(dother), "h") &&
    al_equal(nth(1n, dother), "vec"))) {
    return "vec";
  } else {
    return null;
  }
}

/**
 * Drops the length index from a vector term, leaving the unindexed shape the sequence builtins match on,
 * so a term whose length was merely INFERRED (`(i64-vec-from-list (list 1 2))`) is still accepted wherever
 * its unindexed kind is; non-indexed terms pass through untouched.
 */
export function xaGtypVnUnindex(t0: unknown): unknown {
  if (al_truthy(xaGtypVnP(t0))) {
    return xaGtypVnWide(t0);
  } else {
    return t0;
  }
}

/**
 * Explicit-stack gradual join of two types (bounded by 4x `xa-gtyp-size-lim` visited nodes): widens `(any, T)` to `any`,
 * preserves explicit `(? T)`, joins `"nil"` via `xa-gtyp-join-nil-with`, joins `"values"`, `"g"`, `"fn"` and same-length
 * heterogeneous vector literal slots element-wise, unifies `"uv"`s, rejects two differing nominal effect arguments outright
 * (invariant), splits differing `(pid M)` to a closed union (`xa-gtyp-pid-split-p`), merges heterogeneous list literal
 * element types (`xa-gtyp-het-list-join`), and otherwise keeps the side the other unifies into, bottom-filled.
 */
export function xaGtypJoinEval(t1: unknown, t2: unknown, kstk: unknown, dyn: unknown, n: unknown, strictP: unknown): unknown {
  const n1 = (n + 1n);
  const _c = xaGtypSizeChk(n1, (4n * xaGtypSizeLim()));
  const subst = head(dyn);
  const d1 = xaGtypDeref(t1, subst);
  const d2 = xaGtypDeref(t2, subst);
  if (al_equal(d1, "__err__")) {
    return xaGtypJoinCont(d2, kstk, dyn, n1, strictP);
  } else if (al_equal(d2, "__err__")) {
    return xaGtypJoinCont(d1, kstk, dyn, n1, strictP);
  } else if (((d1 === null) && pairp(d2) && al_equal(head(d2), "eff"))) {
    return xaGtypJoinCont(d2, kstk, dyn, n1, strictP);
  } else if (((d2 === null) && pairp(d1) && al_equal(head(d1), "eff"))) {
    return xaGtypJoinCont(d1, kstk, dyn, n1, strictP);
  } else if (((d1 === null) || (d2 === null))) {
    return xaGtypJoinCont(xaGtypJoinAnyClaim(d1, d2, subst), kstk, dyn, n1, strictP);
  } else if (al_equal(d1, "nil")) {
    return xaGtypJoinCont(xaGtypJoinNilWith(d2, strictP), kstk, dyn, n1, strictP);
  } else if (al_equal(d2, "nil")) {
    return xaGtypJoinCont(xaGtypJoinNilWith(d1, strictP), kstk, dyn, n1, strictP);
  } else if ((pairp(d1) && al_equal(head(d1), "?") && pairp(d2) && al_equal(head(d2), "?"))) {
    return xaGtypJoinEval(nth(1n, d1), nth(1n, d2), cons([4n, (al_truthy(xaNthSafe(2n, d1)) ? xaNthSafe(2n, d2) : null)], kstk), dyn, n1, strictP);
  } else if ((pairp(d1) && al_equal(head(d1), "?"))) {
    return xaGtypJoinEval(nth(1n, d1), d2, cons([4n, xaNthSafe(2n, d1)], kstk), dyn, n1, strictP);
  } else if ((pairp(d2) && al_equal(head(d2), "?"))) {
    return xaGtypJoinEval(d1, nth(1n, d2), cons([4n, xaNthSafe(2n, d2)], kstk), dyn, n1, strictP);
  } else if ((pairp(d1) && al_equal(head(d1), "values") && pairp(d2) && al_equal(head(d2), "values"))) {
    const a1 = nth(1n, d1);
    const a2 = nth(1n, d2);
    const expl = (al_bool((!(xaNthSafe(2n, d1) === null))) || al_bool((!(xaNthSafe(2n, d2) === null))));
    if (((a1 === null) && (a2 === null))) {
      return xaGtypJoinCont((al_truthy(expl) ? ["values", null, true] : ["values", null]), kstk, dyn, n1, strictP);
    } else if ((pairp(a1) && al_equal(xaListLen(a1), xaListLen(a2)))) {
      return xaGtypJoinEval(head(a1), head(a2), cons([3n, null, tail(a1), tail(a2), expl], kstk), dyn, n1, strictP);
    } else {
      return xaGtypJoinCont(null, kstk, dyn, n1, strictP);
    }
  } else if (((pairp(d1) && al_equal(head(d1), "values")) || (pairp(d2) && al_equal(head(d2), "values")))) {
    return xaGtypJoinCont(null, kstk, dyn, n1, strictP);
  } else if (((pairp(d1) && al_equal(head(d1), "uv")) || (pairp(d2) && al_equal(head(d2), "uv")))) {
    const ur = xaGtypUnifyOne(d1, d2, dyn);
    if (al_truthy(head(ur))) {
      return xaGtypJoinCont(xaGtypResolveEval(d1, head(tail(ur)), null), kstk, tail(ur), n1, strictP);
    } else {
      return xaGtypJoinCont(null, kstk, dyn, n1, strictP);
    }
  } else if ((pairp(d1) && al_equal(head(d1), "eff") && pairp(d2) && al_equal(head(d2), "eff"))) {
    if (al_equal(xaGtypFmtEff(d1), xaGtypFmtEff(d2))) {
      return xaGtypJoinCont(d1, kstk, dyn, n1, strictP);
    } else {
      throw new Error(("Type error: branches disagree on the invariant effect argument " + (xaGtypFmtEff(d1) + (" vs " + xaGtypFmtEff(d2)))));
    }
  } else if ((al_truthy(xaGtypOrP(d1)) || al_truthy(xaGtypOrP(d2)))) {
    return xaGtypJoinCont(xaGtypMkOr([d1, d2]), kstk, dyn, n1, strictP);
  } else if ((al_truthy(xaGtypVnP(d1)) || al_truthy(xaGtypVnP(d2)))) {
    return xaGtypJoinCont(xaGtypJoinVn(d1, d2, subst), kstk, dyn, n1, strictP);
  } else if ((stringp(d1) && stringp(d2))) {
    const s1 = xaGtypNormBase(d1);
    const s2 = xaGtypNormBase(d2);
    return xaGtypJoinCont((al_equal(s1, s2) ? s1 : ((!(xaGtypNumJoinBase(s1, s2) === null)) ? xaGtypNumJoinBase(s1, s2) : (((al_equal(s1, "pair") && al_equal(s2, "list")) ||
      (al_equal(s2, "pair") && al_equal(s1, "list"))) ? "list" : (((al_equal(s1, "vec") && al_truthy(xaTypIsStructP(s2))) ||
      (al_equal(s2, "vec") && al_truthy(xaTypIsStructP(s1)))) ? "vec" : null)))), kstk, dyn, n1, strictP);
  } else if ((pairp(d1) && pairp(d2) && al_equal(head(d1), "tp") && al_equal(head(d2), "tp"))) {
    return xaGtypJoinCont(((!(al_equal(nth(1n, d1), nth(1n, d2)))) ? null : ((al_truthy(xaGtypVecTpP(d1)) && al_truthy(xaGtypVecTpP(d2))) ? d1 : ["tp", nth(1n, d1)])), kstk, dyn, n1, strictP);
  } else if (((al_truthy(xaGtypVecTpP(d1)) && al_truthy(xaGtypVecAnyP(d2, subst))) ||
    (al_truthy(xaGtypVecTpP(d2)) && al_truthy(xaGtypVecAnyP(d1, subst))))) {
    return xaGtypJoinCont("vec", kstk, dyn, n1, strictP);
  } else if (al_truthy(xaGtypPidSplitP(d1, d2, subst))) {
    return xaGtypJoinCont(xaGtypMkOr([d1, d2]), kstk, dyn, n1, strictP);
  } else if ((pairp(d1) &&
    pairp(d2) &&
    al_equal(head(d1), "g") &&
    al_equal(head(d2), "g") &&
    al_equal(nth(1n, d1), nth(1n, d2)) &&
    al_equal(xaListLen(nth(2n, d1)), xaListLen(nth(2n, d2))) &&
    pairp(nth(2n, d1)))) {
    const a1 = xaGtypJoinEvArgs(nth(1n, d1), nth(2n, d1), nth(2n, d2), 0n, subst, null);
    const a2 = xaGtypJoinEvArgs(nth(1n, d1), nth(2n, d2), nth(2n, d1), 0n, subst, null);
    return xaGtypJoinEval(head(a1), head(a2), cons([0n, nth(1n, d1), null, tail(a1), tail(a2)], kstk), dyn, n1, strictP);
  } else if ((pairp(d1) &&
    pairp(d2) &&
    al_equal(head(d1), "g") &&
    al_equal(head(d2), "g") &&
    al_equal(nth(1n, d1), "list") &&
    al_equal(xaListLen(nth(2n, d1)), 1n) &&
    al_equal(nth(1n, d2), "pair") &&
    al_equal(xaListLen(nth(2n, d2)), 2n))) {
    return xaGtypJoinEval(["g", "pair", [head(nth(2n, d1)), d1]], d2, kstk, dyn, n1, strictP);
  } else if ((pairp(d1) &&
    pairp(d2) &&
    al_equal(head(d1), "g") &&
    al_equal(head(d2), "g") &&
    al_equal(nth(1n, d1), "pair") &&
    al_equal(xaListLen(nth(2n, d1)), 2n) &&
    al_equal(nth(1n, d2), "list") &&
    al_equal(xaListLen(nth(2n, d2)), 1n))) {
    return xaGtypJoinEval(d1, ["g", "pair", [head(nth(2n, d2)), d2]], kstk, dyn, n1, strictP);
  } else if ((pairp(d1) &&
    pairp(d2) &&
    al_equal(head(d1), "fn") &&
    al_equal(head(d2), "fn") &&
    al_equal(xaListLen(nth(1n, d1)), xaListLen(nth(1n, d2))))) {
    const p1 = nth(1n, d1);
    const p2 = nth(1n, d2);
    const je = xaGtypJoinEff(xaGtypFnEff(d1), xaGtypFnEff(d2));
    const mp = xaGtypMeetParamList(p1, p2, dyn, null);
    if ((!(mp === null))) {
      return xaGtypJoinEval(nth(2n, d1), nth(2n, d2), cons([2n, head(mp), je], kstk), tail(mp), n1, strictP);
    } else if (al_truthy(xaGtypSubstStrictP(subst))) {
      throw new Error(("Strict type error: branches join function types " + (xaGtypFmtEval(d1, subst, null) + (" and " + (xaGtypFmtEval(d2, subst, null) + " whose parameter types admit no common argument")))));
    } else {
      return xaGtypJoinCont("fn", kstk, dyn, n1, strictP);
    }
  } else if ((stringp(d2) &&
    pairp(d1) &&
    (al_equal(head(d1), "g") || al_equal(head(d1), "m")) &&
    al_truthy(xaGtypGradualCompatP(d1, d2)))) {
    return xaGtypJoinCont((al_truthy(xaGtypEffEraseBadP(d1, subst)) ? xaGtypMkOr([d1, xaGtypNormBase(d2)]) : (((!(strictP === null)) &&
      al_eq(xaGtypInvMode(nth(1n, d1)), sym("strict")) &&
      (xaGtypClaimBotP([d1], subst) === null)) ? d1 : xaGtypNormBase(d2))), kstk, dyn, n1, strictP);
  } else if ((stringp(d1) &&
    pairp(d2) &&
    (al_equal(head(d2), "g") || al_equal(head(d2), "m")) &&
    al_truthy(xaGtypGradualCompatP(d2, d1)))) {
    return xaGtypJoinCont((al_truthy(xaGtypEffEraseBadP(d2, subst)) ? xaGtypMkOr([xaGtypNormBase(d1), d2]) : (((!(strictP === null)) &&
      al_eq(xaGtypInvMode(nth(1n, d2)), sym("strict")) &&
      (xaGtypClaimBotP([d2], subst) === null)) ? d2 : xaGtypNormBase(d1))), kstk, dyn, n1, strictP);
  } else if ((stringp(d2) && pairp(d1) && al_equal(head(d1), "h") && al_truthy(xaGtypHetCompatStrP(d1, d2)))) {
    return xaGtypJoinCont(xaGtypNormBase(d2), kstk, dyn, n1, strictP);
  } else if ((stringp(d1) && pairp(d2) && al_equal(head(d2), "h") && al_truthy(xaGtypHetCompatStrP(d2, d1)))) {
    return xaGtypJoinCont(xaGtypNormBase(d1), kstk, dyn, n1, strictP);
  } else if ((pairp(d1) &&
    pairp(d2) &&
    al_equal(head(d1), "h") &&
    (al_equal(head(d2), "g") || al_equal(head(d2), "m")) &&
    al_truthy(xaGtypHetCompatGP(d1, d2, head(dyn))))) {
    return xaGtypJoinCont(d2, kstk, dyn, n1, strictP);
  } else if ((pairp(d1) &&
    pairp(d2) &&
    al_equal(head(d2), "h") &&
    (al_equal(head(d1), "g") || al_equal(head(d1), "m")) &&
    al_truthy(xaGtypHetCompatGP(d2, d1, head(dyn))))) {
    return xaGtypJoinCont(d1, kstk, dyn, n1, strictP);
  } else if ((pairp(d1) &&
    pairp(d2) &&
    al_equal(head(d1), "h") &&
    al_equal(head(d2), "h") &&
    al_equal(nth(1n, d1), "list") &&
    al_equal(nth(1n, d2), "list"))) {
    return xaGtypJoinCont(xaGtypHetListJoin(d1, d2, subst), kstk, dyn, n1, strictP);
  } else if ((al_truthy(xaGtypHetVecSlotsP(d1)) &&
    al_truthy(xaGtypHetVecSlotsP(d2)) &&
    al_equal(xaListLen(nth(2n, d1)), xaListLen(nth(2n, d2))))) {
    const l1 = nth(2n, d1);
    const l2 = nth(2n, d2);
    return xaGtypJoinEval(head(l1), head(l2), cons([5n, null, tail(l1), tail(l2)], kstk), dyn, n1, strictP);
  } else {
    const ur = xaGtypUnifyOne(d1, d2, dyn);
    if (al_truthy(head(ur))) {
      return xaGtypJoinCont(xaGtypBotKeep(d1, d2, head(tail(ur))), kstk, tail(ur), n1, strictP);
    } else {
      const ur2 = xaGtypUnifyOne(d2, d1, dyn);
      if (al_truthy(head(ur2))) {
        return xaGtypJoinCont(xaGtypBotKeep(d2, d1, head(tail(ur2))), kstk, tail(ur2), n1, strictP);
      } else {
        return xaGtypJoinCont(null, kstk, dyn, n1, strictP);
      }
    }
  }
}

/**
 * Continuation step of `xa-gtyp-join-eval` rebuilding joined `"g"`, `"fn"`, `"values"`, heterogeneous vector and `"?"` type
 * terms while threading node count `n`.
 */
export function xaGtypJoinCont(val: unknown, kstk: unknown, dyn: unknown, n: unknown, strictP: unknown): unknown {
  if ((kstk === null)) {
    return cons(val, dyn);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(2n, fr));
      const r1 = nth(3n, fr);
      const r2 = nth(4n, fr);
      if ((r1 === null)) {
        return xaGtypJoinCont(["g", nth(1n, fr), reverse(ndone)], rem, dyn, n, strictP);
      } else {
        return xaGtypJoinEval(head(r1), head(r2), cons([0n, nth(1n, fr), ndone, tail(r1), tail(r2)], rem), dyn, n, strictP);
      }
    } else if (al_equal(kind, 1n)) {
      const ndone = cons(val, nth(1n, fr));
      const r1 = nth(2n, fr);
      const r2 = nth(3n, fr);
      if ((r1 === null)) {
        return xaGtypJoinEval(nth(4n, fr), nth(5n, fr), cons([2n, reverse(ndone), nth(6n, fr)], rem), dyn, n, strictP);
      } else {
        return xaGtypJoinEval(head(r1), head(r2), cons([1n, ndone, tail(r1), tail(r2), nth(4n, fr), nth(5n, fr), nth(6n, fr)], rem), dyn, n, strictP);
      }
    } else if (al_equal(kind, 2n)) {
      return xaGtypJoinCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), rem, dyn, n, strictP);
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const r1 = nth(2n, fr);
      const r2 = nth(3n, fr);
      const expl = nth(4n, fr);
      if ((r1 === null)) {
        return xaGtypJoinCont((al_truthy(expl) ? ["values", reverse(ndone), true] : ["values", reverse(ndone)]), rem, dyn, n, strictP);
      } else {
        return xaGtypJoinEval(head(r1), head(r2), cons([3n, ndone, tail(r1), tail(r2), expl], rem), dyn, n, strictP);
      }
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const r1 = nth(2n, fr);
      const r2 = nth(3n, fr);
      if ((r1 === null)) {
        return xaGtypJoinCont(["h", "vec", reverse(ndone)], rem, dyn, n, strictP);
      } else {
        return xaGtypJoinEval(head(r1), head(r2), cons([5n, ndone, tail(r1), tail(r2)], rem), dyn, n, strictP);
      }
    } else {
      return xaGtypJoinCont(xaGtypMkOptK(val, nth(1n, fr)), rem, dyn, n, strictP);
    }
  }
}

/** Joins two branch types during generic inference: ignores `"__err__"`, unifies UVs, and widens gradual mismatches. */
export function xaGtypJoin2(t1: unknown, t2: unknown, dyn: unknown): unknown {
  return xaGtypJoinEval(t1, t2, null, dyn, 0n, null);
}

/** Joins two branch types with explicit strictness flag `strict-p` (`t` promotes `"nil"` + `T` to `(? T)`). */
export function xaGtypJoin2Strict(t1: unknown, t2: unknown, dyn: unknown, strictP: unknown): unknown {
  return xaGtypJoinEval(t1, t2, null, dyn, 0n, strictP);
}

/** Rebinds a local and replaces its variant/alias facts while advancing the binding version. */
export function xaGtypEnvRebind(vn: unknown, tp: unknown, alias: unknown, env: unknown): unknown {
  const tm = xaAvlPut(vn, tp, head(env));
  const vt0 = tail(env);
  const vkey = (" ?ver:" + vn);
  const ver = xaSbGetVal(vkey, vt0);
  const nver = ((al_truthy(ver) || al_truthy(xaSbHasP(vkey, vt0))) ? (ver + 1n) : 1n);
  const vt1 = xaAvlPut(vn, null, vt0);
  return cons(tm, mapPut(mapPut(vt1, (" ?al:" + vn), alias), vkey, nver));
}

/** Updates a variable's generic type and invalidates variant facts or aliases from its old binding. */
export function xaGtypEnvPut(vn: unknown, tp: unknown, env: unknown): unknown {
  return xaGtypEnvRebind(vn, tp, null, env);
}

/** Binds `vn` to `tp` and records a version-checked immutable alias to `rhs` when `rhs` is an unmutated local symbol. */
export function xaGtypEnvPutAlias(vn: unknown, tp: unknown, rhs: unknown, evalenv: unknown, mset: unknown, cenv: unknown): unknown {
  const alias = (
    (symbolp(rhs) && (!(rhs === null)) && (xaSbHasP(vn, mset) === null))
      ? (() => {
        const rnm = al_str(rhs);
        if (((!(al_equal(rnm, vn))) &&
          (xaSbHasP(rnm, mset) === null) &&
          al_truthy(xaSbHasP(rnm, head(evalenv))))) {
          const evh = xaSbGet((" ?ver:" + rnm), tail(evalenv));
          return cons(rnm, ((evh === null) ? 0n : tail(evh)));
        } else {
          return null;
        }
      })()
      : null
  );
  return xaGtypEnvRebind(vn, tp, alias, cenv);
}

/** Propagates an ADT variant refinement along version-checked immutable `let` aliases (e.g., `match` scrutinee temps). */
export function xaGtypRefineAliasChain(cur: unknown, rt: unknown, vfields: unknown, env1: unknown, vt1: unknown, steps: unknown): unknown {
  const env2 = ((rt === null) ? env1 : xaAvlPut(cur, rt, env1));
  const vt2 = xaAvlPut(cur, vfields, vt1);
  const ahit = ((steps <= 0n) ? null : xaAvlGet((" ?al:" + cur), vt2));
  if (((ahit === null) || (tail(ahit) === null))) {
    return cons(env2, vt2);
  } else {
    const tgt = head(tail(ahit));
    const ever = tail(tail(ahit));
    const vh = xaAvlGet((" ?ver:" + tgt), vt2);
    const aver = ((vh === null) ? 0n : tail(vh));
    if (al_equal(aver, ever)) {
      return xaGtypRefineAliasChain(tgt, rt, vfields, env2, vt2, (steps - 1n));
    } else {
      return cons(env2, vt2);
    }
  }
}

/** Binds formal parameters to their instantiated generic types in the local generic type environment. */
export function xaGtypEnvBindParams(params: unknown, ptypes: unknown, env: unknown): unknown {
  if ((params === null)) {
    return env;
  } else {
    const tp = ((ptypes === null) ? null : head(ptypes));
    const rp = ((ptypes === null) ? null : tail(ptypes));
    return xaGtypEnvBindParams(tail(params), rp, xaGtypEnvPut(al_str(head(params)), tp, env));
  }
}

/** Tests whether union member `m` is an instance of the ADT `dstr` (`"struct:<name>"`) a variant tag belongs to. */
export function xaGtypAdtOfTagP(m: unknown, dstr: unknown): unknown {
  return (
    (stringp(m) && al_equal(m, dstr)) ||
    (pairp(m) && (al_equal(head(m), "g") && al_equal(("struct:" + nth(1n, m)), dstr)))
  );
}

/**
 * Tests whether a closed-union member other than the matched ADT can never pass that ADT's `match` discriminant
 * test (a vector holding the variant's tag fixnum in slot 0): non-vectors fail `vecp`, a struct keeps a header symbol
 * in slot 0, and another ADT's variants carry other tags. A plain vector or tuple may hold that fixnum and a `pvec` is
 * opaque to the test's flat-vector reads (rejected on it), so they (or a member of unknown kind) block narrowing.
 */
export function xaGtypAdtTagOtherSafeP(m: unknown): unknown {
  const k = xaGtypMemberKind(m);
  return (al_bool((!(k === null))) && al_bool((!(al_truthy(xaStrIn(k, "vec", "tuple", "pvec"))))));
}

/**
 * Scans a closed union's members for the single instance of ADT `dstr`, returning it when every other member
 * is safe per `xa-gtyp-adt-tag-other-safe-p`, else nil.
 */
export function xaGtypAdtTagMemberLoop(ms: unknown, dstr: unknown, subst: unknown, hit: unknown): unknown {
  if ((ms === null)) {
    return hit;
  } else {
    const m = xaGtypDeref(head(ms), subst);
    if (al_truthy(xaGtypAdtOfTagP(m, dstr))) {
      if ((hit === null)) {
        return xaGtypAdtTagMemberLoop(tail(ms), dstr, subst, m);
      } else {
        return null;
      }
    } else if (al_truthy(xaGtypAdtTagOtherSafeP(m))) {
      return xaGtypAdtTagMemberLoop(tail(ms), dstr, subst, hit);
    } else {
      return null;
    }
  }
}

/**
 * Member of a closed-union or nullable scrutinee type `vt` that a passed discriminant test for variant tag
 * `tagk` proves the value has (`(? (Opt i64))` or `(or (Opt i64) str)` -> `(Opt i64)`), or nil when `vt`
 * is neither or the tag cannot single one member out soundly.
 */
export function xaGtypAdtTagMember(vt: unknown, tagk: unknown, st0: unknown, subst: unknown): unknown {
  const dstr = xaSbGetVal(("datatag:" + al_str(tagk)), st0);
  const isopt = (pairp(vt) && al_equal(head(vt), "?"));
  const inner = (al_truthy(isopt) ? xaGtypDeref(nth(1n, vt), subst) : vt);
  if ((!stringp(dstr))) {
    return null;
  } else if (al_truthy(xaGtypOrP(inner))) {
    return xaGtypAdtTagMemberLoop(nth(1n, inner), dstr, subst, null);
  } else if ((al_truthy(isopt) && al_truthy(xaGtypAdtOfTagP(inner, dstr)))) {
    return inner;
  } else {
    return null;
  }
}

/**
 * Refines a generic or concrete ADT variable's per-field types in `env` for discriminant `tagk` via `__xa_data_meta`.
 * A nullable or closed-union variable is first narrowed to the ADT member the passed tag test proves.
 */
export function xaGtypRefineAdtVar(vnm: unknown, tagk: unknown, env0: unknown, state: unknown, dyn: unknown): unknown {
  const vhit = xaAvlGet(vnm, head(env0));
  if ((vhit === null)) {
    return env0;
  } else {
    const vt0 = xaGtypDeref(tail(vhit), head(dyn));
    const um = xaGtypAdtTagMember(vt0, tagk, al_vec_ref(state, 3n), head(dyn));
    const vt = ((um === null) ? vt0 : um);
    const env = ((um === null) ? env0 : xaGtypEnvPut(vnm, um, env0));
    if (((pairp(vt) && al_equal(head(vt), "g")) || (stringp(vt) && al_truthy(xaTypIsStructP(vt))))) {
      const isgen = (pairp(vt) && al_equal(head(vt), "g"));
      const tname = (al_truthy(isgen) ? nth(1n, vt) : al_sub(vt, 7n, al_len(vt)));
      const targs = (al_truthy(isgen) ? nth(2n, vt) : null);
      const st0 = al_vec_ref(state, 3n);
      const dthit = xaSbGetVal(("datatag:" + al_str(tagk)), st0);
      if (((!(dthit === null)) && al_equal(dthit, ("struct:" + tname)))) {
        const dhit = xaSbGetVal(("data:" + tname), st0);
        const tm = xaSbGetVal((" ?typmeta:" + tname), st0);
        if (((!(dhit === null)) && (!(tm === null)))) {
          const base = head(dhit);
          const idx = (tagk - base);
          const tparams = nth(1n, tm);
          const rawvars = nth(2n, tm);
          if (((idx >= 0n) && (idx < xaListLen(rawvars)))) {
            const rawfields = tail(nth(idx, rawvars));
            const tmap = (al_truthy(isgen) ? xaGtypBindTmap(tparams, targs, null) : null);
            const vfields = xaGtypRawList(rawfields, tmap, st0, null);
            const rt = (
              al_truthy(isgen)
                ? (() => {
                  const vtmap = xaGtypVariantTmap(tparams, rawfields, tmap);
                  const ntargs = xaGtypUvsFromTmap(tparams, vtmap, null);
                  return ["g", tname, ntargs];
                })()
                : null
            );
            return xaGtypRefineAliasChain(vnm, rt, vfields, head(env), tail(env), 16n);
          } else {
            return env;
          }
        } else {
          return env;
        }
      } else {
        return env;
      }
    } else {
      return env;
    }
  }
}

/**
 * Verifies a builtin operator symbol in a refinement guard is unshadowed (either a `__xa_b_` alias or absent
 * from lexical `env` and module `funs`).
 */
export function xaGtypUnshadowedBiP(rawHn: unknown, env: unknown, state: unknown): unknown {
  return al_or(
    xaBiAliasP(rawHn),
    () => (
      al_bool((xaAvlGet(rawHn, head(env)) === null)) &&
      al_bool((xaSbGet(rawHn, al_vec_ref(state, 1n)) === null))
    )
  );
}

/** Extracts `(var-name . tag-int)` from an unshadowed ADT discriminant equality test `(eq|fx=|= (vec-ref v 0) k)`. */
export function xaGtypTagEqPair(condexpr: unknown, env: unknown, state: unknown): unknown {
  if ((pairp(condexpr) && symbolp(head(condexpr)) && al_equal(xaListLen(tail(condexpr)), 2n))) {
    const rhn = al_str(head(condexpr));
    const hn = xaBiName(rhn);
    if (((al_equal(hn, "eq") || al_equal(hn, "fx=") || al_equal(hn, "=")) &&
      al_truthy(xaGtypUnshadowedBiP(rhn, env, state)))) {
      const a = nth(1n, condexpr);
      const b = nth(2n, condexpr);
      if ((pairp(a) &&
        symbolp(head(a)) &&
        al_equal(xaBiName(al_str(head(a))), "vec-ref") &&
        al_truthy(xaGtypUnshadowedBiP(al_str(head(a)), env, state)) &&
        al_equal(xaListLen(tail(a)), 2n) &&
        symbolp(nth(1n, a)) &&
        al_equal(nth(2n, a), 0n) &&
        numberp(b))) {
        return cons(al_str(nth(1n, a)), b);
      } else if ((pairp(b) &&
        symbolp(head(b)) &&
        al_equal(xaBiName(al_str(head(b))), "vec-ref") &&
        al_truthy(xaGtypUnshadowedBiP(al_str(head(b)), env, state)) &&
        al_equal(xaListLen(tail(b)), 2n) &&
        symbolp(nth(1n, b)) &&
        al_equal(nth(2n, b), 0n) &&
        numberp(a))) {
        return cons(al_str(nth(1n, b)), a);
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

/** Tests whether a type is a function type with at least one parameter (never a valid `xa-try` thunk). */
export function xaGtypFnArityPosP(tp: unknown, dyn: unknown): unknown {
  const d = xaGtypDeref(tp, head(dyn));
  return (pairp(d) && (al_equal(head(d), "fn") && (pairp(tail(d)) && pairp(nth(1n, d)))));
}

/**
 * A call head still names the builtin (no local binding or module function shadows it), so a type test through it
 * may narrow its argument.
 */
export function xaGtypBuiltinHeadP(hs: unknown, env: unknown, state: unknown): unknown {
  return (
    al_bool((xaSbHasP(hs, head(env)) === null)) &&
    al_bool((xaSbHasP(hs, al_vec_ref(state, 1n)) === null))
  );
}

/**
 * Maps a canonical union member type to the runtime kind name predicate narrowing reasons about, or `nil`
 * when the member's runtime kind is not statically known (rigid type parameters, unification variables).
 */
export function xaGtypMemberKind(m: unknown): unknown {
  if (stringp(m)) {
    if (al_truthy(xaTypIsStructP(m))) {
      return "struct";
    } else {
      return m;
    }
  } else if ((pairp(m) === null)) {
    return null;
  } else if (al_equal(head(m), "fn")) {
    return "fn";
  } else if (al_equal(head(m), "vn")) {
    return nth(1n, m);
  } else if ((al_equal(head(m), "g") || al_equal(head(m), "m") || al_equal(head(m), "h"))) {
    const c = nth(1n, m);
    if (al_truthy(xaStrIn(c, "list", "vec", "pvec", "map", "pair", "future", "pid", "tuple"))) {
      return c;
    } else {
      return "struct";
    }
  } else {
    return null;
  }
}

/**
 * Tests whether 1-arg builtin predicate `bn` is GUARANTEED true for every value of runtime kind `k`; the
 * conservative gaps (`numberp` vs `f64`, `fixnump` vs a 61..64-bit `allowbig` `i64`, `symbolp` vs `bool`, `pairp`
 * vs a `list`/`pair` that may be the empty list, `vecp` vs `pvec`, `__xa_plain_vec_p` vs raw `f64`/`i64` structs)
 * are what keeps false-branch union narrowing sound.
 */
export function xaGtypPredKindMustP(bn: unknown, k: unknown): unknown {
  if ((k === null)) {
    return null;
  } else if (al_equal(bn, "stringp")) {
    return al_equal(k, "str");
  } else if (al_equal(bn, "f64p")) {
    return al_equal(k, "f64");
  } else if (al_equal(bn, "numberp")) {
    return (al_equal(k, "i64") || al_equal(k, "int"));
  } else if (al_equal(bn, "integerp")) {
    return (al_equal(k, "i64") || al_equal(k, "int"));
  } else if (al_equal(bn, "symbolp")) {
    return al_equal(k, "sym");
  } else if (al_equal(bn, "slicep")) {
    return al_equal(k, "slice");
  } else if (al_equal(bn, "strbufp")) {
    return al_equal(k, "strbuf");
  } else if (al_equal(bn, "pidp")) {
    return al_equal(k, "pid");
  } else if (al_equal(bn, "pairp")) {
    return null;
  } else if (al_equal(bn, "mapp")) {
    return al_equal(k, "map");
  } else if (al_equal(bn, "pvecp")) {
    return al_equal(k, "pvec");
  } else if (al_equal(bn, "functionp")) {
    return al_equal(k, "fn");
  } else if (al_equal(bn, "futurep")) {
    return al_equal(k, "future");
  } else if (al_equal(bn, "vecp")) {
    return xaStrIn(k, "vec", "tuple", "struct");
  } else if (al_equal(bn, "__xa_plain_vec_p")) {
    return xaStrIn(k, "vec", "tuple");
  } else if (al_truthy(xaStrIn(bn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp"))) {
    return al_equal(k, al_sub(bn, 0n, (al_len(bn) - 1n)));
  } else {
    return null;
  }
}

/** Tests whether 1-arg builtin predicate `bn` CAN hold for some value of runtime kind `k` (unknown kinds always can). */
export function xaGtypPredKindMayP(bn: unknown, k: unknown): unknown {
  if ((k === null)) {
    return true;
  } else if (al_equal(bn, "numberp")) {
    return xaStrIn(k, "i64", "int", "num", "f64");
  } else if (al_equal(bn, "integerp")) {
    return xaStrIn(k, "i64", "int", "num");
  } else if (al_equal(bn, "fixnump")) {
    return xaStrIn(k, "i64", "int", "num");
  } else if (al_equal(bn, "f64p")) {
    return (al_equal(k, "f64") || al_equal(k, "num"));
  } else if (al_equal(bn, "symbolp")) {
    return (al_equal(k, "sym") || al_equal(k, "bool"));
  } else if (al_equal(bn, "pairp")) {
    return (al_equal(k, "pair") || al_equal(k, "list"));
  } else if ((al_equal(bn, "vecp") || al_equal(bn, "__xa_plain_vec_p"))) {
    return xaStrIn(k, "vec", "tuple", "struct", "pvec");
  } else {
    return xaGtypPredKindMustP(bn, k);
  }
}

/** Keeps every union member whose runtime kind can satisfy `bn` (the true-branch partition). */
export function xaGtypOrFilterMay(bn: unknown, ms: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    return xaGtypOrFilterMay(bn, tail(ms), (al_truthy(xaGtypPredKindMayP(bn, xaGtypMemberKind(head(ms)))) ? cons(head(ms), acc) : acc));
  }
}

/** Keeps every union member for which `bn` is not guaranteed true (the sound false-branch partition). */
export function xaGtypOrFilterKeep(bn: unknown, ms: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    return xaGtypOrFilterKeep(bn, tail(ms), (al_truthy(xaGtypPredKindMustP(bn, xaGtypMemberKind(head(ms)))) ? acc : cons(head(ms), acc)));
  }
}

/**
 * Narrows a closed-union local through a 1-arg builtin predicate, returning `(t . narrowed)` or `nil` when
 * the branch learns nothing; `isopt` re-adds `"nil"` on the false branch because no such predicate holds for `nil`.
 */
export function xaGtypNarrowOrPred(bn: unknown, ms: unknown, isopt: unknown, truth: unknown): unknown {
  if (al_truthy(truth)) {
    const sel = xaGtypOrFilterMay(bn, ms, null);
    if ((sel === null)) {
      return null;
    } else {
      return cons(true, xaGtypMkOr(sel));
    }
  } else {
    const sel = xaGtypOrFilterKeep(bn, ms, null);
    if (al_equal(xaListLen(sel), xaListLen(ms))) {
      return null;
    } else if (((sel === null) && (isopt === null))) {
      return null;
    } else {
      return cons(true, xaGtypMkOr((al_truthy(isopt) ? cons("nil", sel) : sel)));
    }
  }
}

/** Tests whether a union member is exactly the concrete or generic struct/ADT named `base`. */
export function xaGtypSpMemberMustP(base: unknown, m: unknown): unknown {
  return (
    al_equal(m, ("struct:" + base)) ||
    (pairp(m) && (al_equal(head(m), "g") && al_equal(nth(1n, m), base)))
  );
}

/**
 * Tests whether a union member could be the struct/ADT named `base`: an exact match, an unknown runtime
 * kind, or (for a BOXED struct only) an anonymous vector-shaped member. A boxed struct is a tagged
 * vector, so a `(vec ...)` / `(tuple ...)` member can carry the same length and tag slot and must survive
 * the true-branch partition; an unboxed raw all-`i64` / all-`f64` struct is told apart precisely at
 * runtime and keeps the sharper narrowing.
 */
export function xaGtypSpMemberMayP(base: unknown, m: unknown, boxed: unknown): unknown {
  const k = xaGtypMemberKind(m);
  return al_or(
    xaGtypSpMemberMustP(base, m),
    () => (
      al_bool((k === null)) ||
      (al_bool((!(boxed === null))) && (al_equal(k, "vec") || al_equal(k, "tuple")))
    )
  );
}

/**
 * Reports whether the struct/ADT named `base` is BOXED (a tagged vector) rather than an unboxed raw
 * all-`i64` / all-`f64` struct; unknown names stay boxed, the conservative answer.
 */
export function xaGtypStructBoxedP(base: unknown, st0: unknown): unknown {
  const srec = xaSbGetVal(("struct:" + base), st0);
  if (((srec === null) || (numberp(head(srec)) === null))) {
    return true;
  } else {
    const isgen = al_bool((!(xaSbGetVal((" ?gstruct:" + base), st0) === null)));
    const isf64 = ((isgen === null) ? xaTypAllF64FieldsP(tail(srec)) : null);
    const isi64 = ((isgen === null) ? ((isf64 === null) ? xaTypAllI64FieldsP(tail(srec)) : null) : null);
    return (al_bool((isf64 === null)) && al_bool((isi64 === null)));
  }
}

/** True-branch partition of a union under a `<Struct>-p` / `<Data>-p` predicate. */
export function xaGtypOrFilterSpMay(base: unknown, ms: unknown, boxed: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    return xaGtypOrFilterSpMay(base, tail(ms), boxed, (al_truthy(xaGtypSpMemberMayP(base, head(ms), boxed)) ? cons(head(ms), acc) : acc));
  }
}

/** False-branch partition of a union under a `<Struct>-p` / `<Data>-p` predicate. */
export function xaGtypOrFilterSpKeep(base: unknown, ms: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    return xaGtypOrFilterSpKeep(base, tail(ms), (al_truthy(xaGtypSpMemberMustP(base, head(ms))) ? acc : cons(head(ms), acc)));
  }
}

/**
 * Narrows a closed-union local through a compiler-generated struct/ADT predicate; `boxed` says whether
 * the struct is a tagged vector, which decides if anonymous vector-shaped members survive the true branch.
 */
export function xaGtypNarrowOrSp(base: unknown, ms: unknown, isopt: unknown, truth: unknown, boxed: unknown): unknown {
  if (al_truthy(truth)) {
    const sel = xaGtypOrFilterSpMay(base, ms, boxed, null);
    if ((sel === null)) {
      return null;
    } else {
      return cons(true, xaGtypMkOr(sel));
    }
  } else {
    const sel = xaGtypOrFilterSpKeep(base, ms, null);
    if (al_equal(xaListLen(sel), xaListLen(ms))) {
      return null;
    } else if (((sel === null) && (isopt === null))) {
      return null;
    } else {
      return cons(true, xaGtypMkOr((al_truthy(isopt) ? cons("nil", sel) : sel)));
    }
  }
}

/**
 * Narrows a local's generic type under a genuine `<Struct>-p` / `<Data>-p` test, covering nullable and closed-union
 * locals; `strict` additionally requires the positive narrowing to be admissible (unknown, `vec`, `__err__`, a
 * unification variable, or already that struct/ADT), as source-level `<base>-p` tests demand, while the
 * compiler-generated raw-struct tests narrow unconditionally. `boxed` marks a tagged-vector layout,
 * which an anonymous `(vec ...)` / `(tuple ...)` union member can impersonate. A struct/ADT whose declared fields
 * make a definite effect claim (`xa-gtyp-nom-claim-p` under `subst`) is never narrowed INTO: the predicate checks
 * only the tag and length, so a forged `(vec '__struct_holder2 io-router)` would pass for a pure one.
 */
export function xaGtypNarrowStructType(base: unknown, cur: unknown, truth: unknown, strict: unknown, boxed: unknown, subst: unknown): unknown {
  const isopt = (pairp(cur) && al_equal(head(cur), "?"));
  const inner = (al_truthy(isopt) ? nth(1n, cur) : cur);
  if (al_truthy(xaGtypOrP(inner))) {
    return xaGtypNarrowOrSp(base, nth(1n, inner), isopt, truth, boxed);
  } else if (al_truthy(truth)) {
    if (al_truthy(xaGtypSpMemberMustP(base, inner))) {
      return cons(true, inner);
    } else if (al_truthy(xaGtypNomClaimP(("struct:" + base), subst))) {
      return null;
    } else if (((strict === null) ||
      (inner === null) ||
      al_equal(inner, "vec") ||
      al_equal(inner, "__err__") ||
      (pairp(inner) && (al_equal(head(inner), "uv") || al_equal(head(inner), "u"))))) {
      return cons(true, ("struct:" + base));
    } else {
      return null;
    }
  } else if ((al_truthy(isopt) && al_truthy(xaGtypSpMemberMustP(base, inner)))) {
    return cons(true, "nil");
  } else {
    return null;
  }
}

/** Reports whether `inner` is unknown (`any`/`uv`/`u`/`__err__`) or already equal to `target` for safe positive narrowing. */
export function xaGtypNarrowScalarOkP(inner: unknown, target: unknown): unknown {
  return (
    al_bool((inner === null)) ||
    (
      al_equal(inner, target) ||
      (
        al_equal(inner, "__err__") ||
        (pairp(inner) && (al_equal(head(inner), "uv") || al_equal(head(inner), "u")))
      )
    )
  );
}

/**
 * Tests whether 1-arg builtin predicate `bn` is exactly the kind test of a length-indexed vector term, so
 * narrowing keeps the length index instead of collapsing to the unindexed kind.
 */
export function xaGtypVnPredMatchP(bn: unknown, inner: unknown): unknown {
  return (
    al_truthy(xaGtypVnP(inner))
      ? (
        al_equal(bn, (nth(1n, inner) + "p")) ||
        (al_equal(nth(1n, inner), "vec") && al_equal(bn, "__xa_plain_vec_p"))
      )
      : null
  );
}

/**
 * Names the 1-argument builtins `xa-gtyp-narrow-pred-type` actually narrows on. Every other builtin
 * (`len`, `f64-vec-len`, `vec-len`, ...) only reads its argument, so a truthy result says nothing about
 * the argument's type and must never narrow it (least of all to the bottom type `"__err__"`).
 */
export function xaGtypNarrowPredBnP(bn: unknown): unknown {
  return (
    al_equal(bn, "strbufp")
      ? true
      : al_or(
        xaStrIn(bn, "stringp", "f64p", "numberp", "integerp", "fixnump", "symbolp", "slicep", "pidp"),
        () => al_or(
          xaStrIn(bn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp"),
          () => al_or(
            xaStrIn(bn, "pvecp", "mapp", "pairp", "functionp", "futurep"),
            () => xaStrIn(bn, "vecp", "__xa_plain_vec_p")
          )
        )
      )
  );
}

/**
 * Narrows a local variable's type `cur` when a 1-arg builtin predicate `bn` holds (`truth=t`) or fails (`truth=nil` on `(? T)`
 * or a closed union), refining rigid `("tp" a)` to `("tp" a "vec")` under positive `vecp` (through a nullable `(? ("tp" a))`
 * too) and leaving all other rigid type parameters unchanged. A builtin that is not a type predicate narrows nothing.
 */
export function xaGtypNarrowPredType(bn: unknown, cur: unknown, truth: unknown): unknown {
  const isopt = (pairp(cur) && al_equal(head(cur), "?"));
  const inner = (al_truthy(isopt) ? nth(1n, cur) : cur);
  if ((xaGtypNarrowPredBnP(bn) === null)) {
    return null;
  } else if (al_truthy(xaGtypOrP(inner))) {
    return xaGtypNarrowOrPred(bn, nth(1n, inner), isopt, truth);
  } else if ((pairp(inner) && al_equal(head(inner), "tp"))) {
    if ((al_truthy(truth) && al_equal(bn, "vecp"))) {
      return cons(true, ["tp", nth(1n, inner), "vec"]);
    } else {
      return null;
    }
  } else if ((truth === null)) {
    if ((al_truthy(isopt) &&
      ((al_equal(bn, "stringp") && al_equal(inner, "str")) ||
        (al_equal(bn, "f64p") && al_equal(inner, "f64")) ||
        (al_equal(bn, "numberp") && (al_equal(inner, "i64") || al_equal(inner, "int"))) ||
        (al_equal(bn, "integerp") && (al_equal(inner, "i64") || al_equal(inner, "int"))) ||
        (al_equal(bn, "fixnump") && al_equal(inner, "i64")) ||
        (al_equal(bn, "symbolp") && al_equal(inner, "sym")) ||
        (al_equal(bn, "slicep") && al_equal(inner, "slice")) ||
        (al_equal(bn, "strbufp") && al_equal(inner, "strbuf")) ||
        (al_equal(bn, "pidp") &&
          (al_equal(inner, "pid") ||
            (pairp(inner) && al_equal(head(inner), "g") && al_equal(nth(1n, inner), "pid")))) ||
        al_truthy(xaGtypVnPredMatchP(bn, inner)) ||
        (al_equal(bn, "i64-vecp") && al_equal(inner, "i64-vec")) ||
        (al_equal(bn, "f64-vecp") && al_equal(inner, "f64-vec")) ||
        (al_equal(bn, "f32-vecp") && al_equal(inner, "f32-vec")) ||
        (al_equal(bn, "i32-vecp") && al_equal(inner, "i32-vec")) ||
        (al_equal(bn, "u8-vecp") && al_equal(inner, "u8-vec")) ||
        (al_equal(bn, "pvecp") &&
          (al_equal(inner, "pvec") ||
            (pairp(inner) && al_equal(head(inner), "g") && al_equal(nth(1n, inner), "pvec")))) ||
        (al_equal(bn, "mapp") &&
          (al_equal(inner, "map") ||
            (pairp(inner) &&
              (al_equal(head(inner), "g") || al_equal(head(inner), "m")) &&
              al_equal(nth(1n, inner), "map")))) ||
        (al_equal(bn, "pairp") &&
          (al_equal(inner, "pair") ||
            (pairp(inner) && al_equal(head(inner), "g") && al_equal(nth(1n, inner), "pair")))) ||
        (al_equal(bn, "functionp") &&
          (al_equal(inner, "fn") || (pairp(inner) && al_equal(head(inner), "fn")))) ||
        (al_equal(bn, "futurep") &&
          (al_equal(inner, "future") ||
            (pairp(inner) && al_equal(head(inner), "g") && al_equal(nth(1n, inner), "future")))) ||
        (al_equal(bn, "vecp") &&
          (al_equal(inner, "vec") ||
            (stringp(inner) && al_truthy(xaTypIsStructP(inner))) ||
            (pairp(inner) && al_equal(head(inner), "h") && al_equal(nth(1n, inner), "vec")) ||
            (pairp(inner) &&
              al_equal(head(inner), "g") &&
              (!(al_truthy(xaStrIn(nth(1n, inner), "list", "pair", "map", "pvec", "future", "pid")))))))))) {
      return cons(true, "nil");
    } else {
      return null;
    }
  } else if (al_truthy(xaGtypVnP(inner))) {
    if (al_truthy(xaGtypVnPredMatchP(bn, inner))) {
      return cons(true, inner);
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "stringp")) {
    if (al_truthy(xaGtypNarrowScalarOkP(inner, "str"))) {
      return cons(true, "str");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "f64p")) {
    if ((al_equal(inner, "num") || al_truthy(xaGtypNarrowScalarOkP(inner, "f64")))) {
      return cons(true, "f64");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "numberp")) {
    if (al_truthy(xaStrIn(inner, "i64", "int", "num", "f64"))) {
      return cons(true, inner);
    } else {
      return null;
    }
  } else if (al_equal(bn, "integerp")) {
    if (al_equal(inner, "i64")) {
      return cons(true, "i64");
    } else if ((al_equal(inner, "int") || al_equal(inner, "num"))) {
      return cons(true, "int");
    } else if (al_truthy(xaGtypNarrowScalarOkP(inner, "int"))) {
      return cons(true, "int");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "fixnump")) {
    if ((al_truthy(xaStrIn(inner, "i64", "int", "num")) ||
      al_truthy(xaGtypNarrowScalarOkP(inner, "i64")))) {
      return cons(true, "i64");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "symbolp")) {
    if ((al_equal(inner, "bool") || al_equal(inner, "nil"))) {
      return null;
    } else if (al_truthy(xaGtypNarrowScalarOkP(inner, "sym"))) {
      return cons(true, "sym");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "slicep")) {
    if (al_truthy(xaGtypNarrowScalarOkP(inner, "slice"))) {
      return cons(true, "slice");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "strbufp")) {
    if (al_truthy(xaGtypNarrowScalarOkP(inner, "strbuf"))) {
      return cons(true, "strbuf");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "pidp")) {
    if ((pairp(inner) && al_equal(head(inner), "g") && al_equal(nth(1n, inner), "pid"))) {
      return cons(true, inner);
    } else if (al_truthy(xaGtypNarrowScalarOkP(inner, "pid"))) {
      return cons(true, "pid");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "i64-vecp")) {
    if (al_truthy(xaGtypNarrowScalarOkP(inner, "i64-vec"))) {
      return cons(true, "i64-vec");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "f64-vecp")) {
    if (al_truthy(xaGtypNarrowScalarOkP(inner, "f64-vec"))) {
      return cons(true, "f64-vec");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "f32-vecp")) {
    if (al_truthy(xaGtypNarrowScalarOkP(inner, "f32-vec"))) {
      return cons(true, "f32-vec");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "i32-vecp")) {
    if (al_truthy(xaGtypNarrowScalarOkP(inner, "i32-vec"))) {
      return cons(true, "i32-vec");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "u8-vecp")) {
    if (al_truthy(xaGtypNarrowScalarOkP(inner, "u8-vec"))) {
      return cons(true, "u8-vec");
    } else {
      return cons(true, "__err__");
    }
  } else if (al_equal(bn, "pvecp")) {
    if ((al_equal(inner, "pvec") ||
      (pairp(inner) && al_equal(head(inner), "g") && al_equal(nth(1n, inner), "pvec")))) {
      return cons(true, inner);
    } else {
      return cons(true, "pvec");
    }
  } else if (al_equal(bn, "mapp")) {
    if ((al_equal(inner, "map") ||
      (pairp(inner) &&
        (al_equal(head(inner), "g") || al_equal(head(inner), "m")) &&
        al_equal(nth(1n, inner), "map")))) {
      return cons(true, inner);
    } else {
      return cons(true, "map");
    }
  } else if (al_equal(bn, "pairp")) {
    if ((al_equal(inner, "pair") ||
      al_equal(inner, "list") ||
      (pairp(inner) &&
        (al_equal(head(inner), "g") || al_equal(head(inner), "h")) &&
        (al_equal(nth(1n, inner), "pair") || al_equal(nth(1n, inner), "list"))))) {
      return cons(true, inner);
    } else {
      return cons(true, "pair");
    }
  } else if (al_equal(bn, "functionp")) {
    if ((al_equal(inner, "fn") || (pairp(inner) && al_equal(head(inner), "fn")))) {
      return cons(true, inner);
    } else {
      return cons(true, "fn");
    }
  } else if (al_equal(bn, "futurep")) {
    if ((al_equal(inner, "future") ||
      (pairp(inner) && al_equal(head(inner), "g") && al_equal(nth(1n, inner), "future")))) {
      return cons(true, inner);
    } else {
      return cons(true, "future");
    }
  } else if ((al_equal(bn, "vecp") || al_equal(bn, "__xa_plain_vec_p"))) {
    if ((al_equal(inner, "vec") ||
      al_equal(inner, "pvec") ||
      (stringp(inner) && al_truthy(xaTypIsStructP(inner))) ||
      (pairp(inner) && al_equal(head(inner), "h") && al_equal(nth(1n, inner), "vec")) ||
      (pairp(inner) &&
        al_equal(head(inner), "g") &&
        (!(al_truthy(xaStrIn(nth(1n, inner), "list", "pair", "map", "future", "pid"))))))) {
      return cons(true, inner);
    } else {
      return cons(true, "vec");
    }
  } else {
    return null;
  }
}

/** Verifies that top-level `<base>-p` is the unmodified compiler-generated struct or ADT predicate (not a user redef). */
export function xaGtypGenPredP(rhn: unknown, base: unknown, funs: unknown, st0: unknown): unknown {
  const frec = xaSbGetVal(rhn, funs);
  if (((frec === null) ||
    (!(al_equal(nth(1n, frec), 1n))) ||
    (pairp(nth(3n, frec)) === null) ||
    (!(tail(nth(3n, frec)) === null)))) {
    return null;
  } else {
    const b0 = head(nth(3n, frec));
    const srec = xaSbGetVal(("struct:" + base), st0);
    if (((!(srec === null)) && numberp(head(srec)) && (head(srec) >= 0n))) {
      const nf = head(srec);
      const tag = stringToSymbol(("__struct_" + base));
      const isgen = al_bool((!(xaSbGetVal((" ?gstruct:" + base), st0) === null)));
      const isf64 = ((isgen === null) ? xaTypAllF64FieldsP(tail(srec)) : null);
      const isi64 = ((isgen === null) ? ((isf64 === null) ? xaTypAllI64FieldsP(tail(srec)) : null) : null);
      if (al_truthy(isf64)) {
        return al_equal(b0, [sym("__xa_raw_f64_struct_p"), sym("v"), nf, [sym("quote"), tag]]);
      } else if (al_truthy(isi64)) {
        return al_equal(b0, [sym("__xa_raw_i64_struct_p"), sym("v"), nf, [sym("quote"), tag]]);
      } else {
        return (
          pairp(b0)
            ? (
              al_equal(head(b0), sym("and"))
                ? (
                  al_equal(xaListLen(tail(b0)), 2n)
                    ? (() => {
                      const p1 = nth(1n, b0);
                      const p2 = nth(2n, b0);
                      return (
                        pairp(p1)
                          ? (
                            symbolp(head(p1))
                              ? (
                                al_equal(xaListLen(tail(p1)), 1n)
                                  ? (
                                    al_equal(nth(1n, p1), sym("v"))
                                      ? (
                                        (al_equal(al_str(head(p1)), "__xa_plain_vec_p") || al_equal(xaBiName(al_str(head(p1))), "vecp"))
                                          ? (
                                            pairp(p2)
                                              ? (
                                                al_equal(head(p2), sym("and"))
                                                  ? (
                                                    al_equal(xaListLen(tail(p2)), 2n)
                                                      ? (() => {
                                                        const p2a = nth(1n, p2);
                                                        const p2b = nth(2n, p2);
                                                        return (
                                                          pairp(p2a) &&
                                                          (
                                                            symbolp(head(p2a)) &&
                                                            (
                                                              al_equal(xaBiName(al_str(head(p2a))), "fx=") &&
                                                              (
                                                                al_equal(xaListLen(tail(p2a)), 2n) &&
                                                                (
                                                                  al_equal(nth(2n, p2a), (nf + 1n)) &&
                                                                  (
                                                                    pairp(nth(1n, p2a)) &&
                                                                    (
                                                                      symbolp(head(nth(1n, p2a))) &&
                                                                      (
                                                                        al_equal(xaBiName(al_str(head(nth(1n, p2a)))), "vec-len") &&
                                                                        (
                                                                          al_equal(xaListLen(tail(nth(1n, p2a))), 1n) &&
                                                                          (
                                                                            al_equal(nth(1n, nth(1n, p2a)), sym("v")) &&
                                                                            (
                                                                              pairp(p2b) &&
                                                                              (
                                                                                symbolp(head(p2b)) &&
                                                                                (
                                                                                  al_equal(xaBiName(al_str(head(p2b))), "eq") &&
                                                                                  (
                                                                                    al_equal(xaListLen(tail(p2b)), 2n) &&
                                                                                    (
                                                                                      al_equal(nth(2n, p2b), [sym("quote"), tag]) &&
                                                                                      (
                                                                                        pairp(nth(1n, p2b)) &&
                                                                                        (
                                                                                          symbolp(head(nth(1n, p2b))) &&
                                                                                          (
                                                                                            al_equal(xaBiName(al_str(head(nth(1n, p2b)))), "vec-ref") &&
                                                                                            (
                                                                                              al_equal(xaListLen(tail(nth(1n, p2b))), 2n) &&
                                                                                              (al_equal(nth(1n, nth(1n, p2b)), sym("v")) && al_equal(nth(2n, nth(1n, p2b)), 0n))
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
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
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
      }
    } else if (((!(srec === null)) && numberp(head(srec)) && al_equal(head(srec), -1n) && pairp(tail(srec)))) {
      const drec = tail(srec);
      const dbase = head(drec);
      const dhi = (dbase + xaListLen(nth(1n, drec)));
      return al_equal(b0, [
        sym("if"),
        [sym("vecp"), sym("x")],
        [
          sym("if"),
          [sym(">="), [sym("vec-len"), sym("x")], 1n],
          [
            sym("let"),
            [[sym("__dt"), [sym("vec-ref"), sym("x"), 0n]]],
            [
              sym("if"),
              [sym("numberp"), sym("__dt")],
              [sym("if"), [sym(">="), sym("__dt"), dbase], [sym("<"), sym("__dt"), dhi], null],
              null
            ]
          ],
          null
        ],
        null
      ]);
    } else {
      return null;
    }
  }
}

/** Pushes every condition in `xs` paired with polarity `truth` onto narrowing worklist `stk`. */
export function xaGtypNarrowPush(xs: unknown, truth: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaGtypNarrowPush(tail(xs), truth, cons(cons(head(xs), truth), stk));
  }
}

/**
 * Polarity-aware flow-sensitive type narrowing for `if`, `cond`, `and`, `or` handling nullable vars,
 * `(null x)`, `(not c)`, builtin type predicates, genuine `<struct>-p`/`<data>-p` predicates, and ADT tags.
 */
export function xaGtypNarrowEnvLoop(stk: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if ((stk === null)) {
    return env;
  } else {
    const it = head(stk);
    const c = head(it);
    const truth = tail(it);
    const rem = tail(stk);
    const mset = al_vec_ref(state, 4n);
    if ((symbolp(c) && (!(c === null)))) {
      const vnm = al_str(c);
      const hit = (al_truthy(xaSbHasP(vnm, mset)) ? null : xaAvlGet(vnm, head(env)));
      if ((hit === null)) {
        return xaGtypNarrowEnvLoop(rem, env, state, dyn);
      } else {
        const cur = xaGtypDeref(tail(hit), head(dyn));
        if ((pairp(cur) && al_equal(head(cur), "?"))) {
          return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, (al_truthy(truth) ? nth(1n, cur) : "nil"), env), state, dyn);
        } else {
          return xaGtypNarrowEnvLoop(rem, env, state, dyn);
        }
      }
    } else if ((!(pairp(c) && symbolp(head(c))))) {
      return xaGtypNarrowEnvLoop(rem, env, state, dyn);
    } else {
      const hd = head(c);
      const args = tail(c);
      switch (hd) {
        case sym("and"):
        {
          if (al_truthy(truth)) {
            return xaGtypNarrowEnvLoop(xaGtypNarrowPush(reverse(args), true, rem), env, state, dyn);
          } else {
            return xaGtypNarrowEnvLoop(rem, env, state, dyn);
          }
        }
        case sym("or"):
        {
          if ((truth === null)) {
            return xaGtypNarrowEnvLoop(xaGtypNarrowPush(reverse(args), null, rem), env, state, dyn);
          } else if ((pairp(args) && (tail(args) === null))) {
            return xaGtypNarrowEnvLoop(cons(cons(head(args), true), rem), env, state, dyn);
          } else {
            return xaGtypNarrowEnvLoop(rem, env, state, dyn);
          }
        }
        case sym("not"):
        {
          if ((al_truthy(xaGtypUnshadowedBiP("not", env, state)) && pairp(args) && (tail(args) === null))) {
            return xaGtypNarrowEnvLoop(cons(cons(head(args), al_bool((!al_truthy(truth)))), rem), env, state, dyn);
          } else {
            return xaGtypNarrowEnvLoop(rem, env, state, dyn);
          }
        }
        case sym("null"):
        {
          if ((al_truthy(xaGtypUnshadowedBiP("null", env, state)) &&
            pairp(args) &&
            (tail(args) === null) &&
            symbolp(head(args)) &&
            (!(head(args) === null)))) {
            const vnm = al_str(head(args));
            const hit = (al_truthy(xaSbHasP(vnm, mset)) ? null : xaAvlGet(vnm, head(env)));
            if ((hit === null)) {
              return xaGtypNarrowEnvLoop(rem, env, state, dyn);
            } else {
              const cur = xaGtypDeref(tail(hit), head(dyn));
              if ((al_truthy(truth) &&
                ((cur === null) ||
                  al_equal(cur, "nil") ||
                  al_equal(cur, "bool") ||
                  al_equal(cur, "__err__") ||
                  (pairp(cur) &&
                    (al_equal(head(cur), "?") || al_equal(head(cur), "uv") || al_equal(head(cur), "u")))))) {
                return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, "nil", env), state, dyn);
              } else if (((truth === null) && pairp(cur) && al_equal(head(cur), "?"))) {
                return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, nth(1n, cur), env), state, dyn);
              } else {
                return xaGtypNarrowEnvLoop(rem, env, state, dyn);
              }
            }
          } else {
            return xaGtypNarrowEnvLoop(rem, env, state, dyn);
          }
        }
        default:
        {
          const rhn = al_str(hd);
          const bn = xaBiName(rhn);
          if ((al_equal(bn, "not") &&
            al_truthy(xaGtypUnshadowedBiP(rhn, env, state)) &&
            pairp(args) &&
            (tail(args) === null))) {
            return xaGtypNarrowEnvLoop(cons(cons(head(args), al_bool((!al_truthy(truth)))), rem), env, state, dyn);
          } else if ((al_equal(bn, "null") &&
            al_truthy(xaGtypUnshadowedBiP(rhn, env, state)) &&
            pairp(args) &&
            (tail(args) === null) &&
            symbolp(head(args)) &&
            (!(head(args) === null)))) {
            const vnm = al_str(head(args));
            const hit = (al_truthy(xaSbHasP(vnm, mset)) ? null : xaAvlGet(vnm, head(env)));
            if ((hit === null)) {
              return xaGtypNarrowEnvLoop(rem, env, state, dyn);
            } else {
              const cur = xaGtypDeref(tail(hit), head(dyn));
              if ((al_truthy(truth) &&
                ((cur === null) ||
                  al_equal(cur, "nil") ||
                  al_equal(cur, "bool") ||
                  al_equal(cur, "__err__") ||
                  (pairp(cur) &&
                    (al_equal(head(cur), "?") || al_equal(head(cur), "uv") || al_equal(head(cur), "u")))))) {
                return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, "nil", env), state, dyn);
              } else if (((truth === null) && pairp(cur) && al_equal(head(cur), "?"))) {
                return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, nth(1n, cur), env), state, dyn);
              } else {
                return xaGtypNarrowEnvLoop(rem, env, state, dyn);
              }
            }
          } else if ((pairp(args) && (tail(args) === null) && symbolp(head(args)) && (!(head(args) === null)))) {
            const vnm = al_str(head(args));
            const hit = (al_truthy(xaSbHasP(vnm, mset)) ? null : xaAvlGet(vnm, head(env)));
            if ((hit === null)) {
              return xaGtypNarrowEnvLoop(rem, env, state, dyn);
            } else {
              const cur = xaGtypDeref(tail(hit), head(dyn));
              const isStdPvecp = (
                al_equal(rhn, "pvecp") &&
                (
                  al_bool((xaAvlGet("pvecp", head(env)) === null)) &&
                  (
                    al_bool((al_vec_ref(state, 13n) === null)) ||
                    al_bool((xaSbGetVal(" ?user_std:pvecp", al_vec_ref(state, 3n)) === null))
                  )
                )
              );
              const biRes = (
                (al_truthy(xaGtypUnshadowedBiP(rhn, env, state)) || al_truthy(isStdPvecp))
                  ? xaGtypNarrowPredType(bn, cur, truth)
                  : null
              );
              if ((!(biRes === null))) {
                return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, tail(biRes), env), state, dyn);
              } else {
                const rlen = al_len(rhn);
                if ((al_truthy(al_vec_ref(state, 14n)) &&
                  (rlen > 2n) &&
                  (al_at(rhn, al_wrap((rlen - 2n))) === 45n) &&
                  ((al_at(rhn, al_wrap((rlen - 1n))) === 112n) || (al_at(rhn, al_wrap((rlen - 1n))) === 80n)) &&
                  (xaAvlGet(rhn, head(env)) === null))) {
                  const low = stringDowncase(rhn);
                  const st0 = al_vec_ref(state, 3n);
                  const base = al_sub(low, 0n, al_wrap((rlen - 2n)));
                  if (((al_truthy(xaSbHasP(("struct:" + base), st0)) || al_truthy(xaSbHasP(("data:" + base), st0))) &&
                    al_truthy(xaGtypGenPredP(rhn, base, al_vec_ref(state, 1n), st0)))) {
                    const sres = xaGtypNarrowStructType(base, cur, truth, true, xaGtypStructBoxedP(base, st0), head(dyn));
                    if ((sres === null)) {
                      return xaGtypNarrowEnvLoop(rem, env, state, dyn);
                    } else {
                      return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, tail(sres), env), state, dyn);
                    }
                  } else {
                    return xaGtypNarrowEnvLoop(rem, env, state, dyn);
                  }
                } else {
                  return xaGtypNarrowEnvLoop(rem, env, state, dyn);
                }
              }
            }
          } else if ((al_equal(rhn, "__xa_raw_f64_struct_p") || al_equal(rhn, "__xa_raw_i64_struct_p"))) {
            const spr = xaStructMatchTestPair(c);
            if (((spr === null) || al_truthy(xaSbHasP(head(spr), mset)))) {
              return xaGtypNarrowEnvLoop(rem, env, state, dyn);
            } else {
              const vnm = head(spr);
              const base = tail(spr);
              const hit = xaAvlGet(vnm, head(env));
              if ((hit === null)) {
                return xaGtypNarrowEnvLoop(rem, env, state, dyn);
              } else {
                const cur = xaGtypDeref(tail(hit), head(dyn));
                const sres = xaGtypNarrowStructType(base, cur, truth, null, null, head(dyn));
                if ((sres === null)) {
                  return xaGtypNarrowEnvLoop(rem, env, state, dyn);
                } else {
                  return xaGtypNarrowEnvLoop(rem, xaGtypEnvPut(vnm, tail(sres), env), state, dyn);
                }
              }
            }
          } else if ((al_truthy(truth) && al_truthy(al_vec_ref(state, 14n)))) {
            const pr = xaGtypTagEqPair(c, env, state);
            if ((pr === null)) {
              return xaGtypNarrowEnvLoop(rem, env, state, dyn);
            } else {
              return xaGtypNarrowEnvLoop(rem, xaGtypRefineAdtVar(head(pr), tail(pr), env, state, dyn), state, dyn);
            }
          } else {
            return xaGtypNarrowEnvLoop(rem, env, state, dyn);
          }
        }
      }
    }
  }
}

/** Entry point refining `env` along the truthy branch of `condexpr`. */
export function xaGtypIfThenEnv(condexpr: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  return xaGtypNarrowEnvLoop([cons(condexpr, true)], env, state, dyn);
}

/** Entry point refining `env` along the falsy branch of `condexpr` (else-branch of `if`, subsequent `cond` arms, later `or` operands). */
export function xaGtypIfElseEnv(condexpr: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  return xaGtypNarrowEnvLoop([cons(condexpr, null)], env, state, dyn);
}

/**
 * Refines a generic or concrete ADT scrutinee's per-field types inside a `case` arm (supporting unshadowed
 * `(vec-ref v 0)` and `match`-generated `(if _ (__xa_b_vec-ref v 0) -1)` scrutinees with non-negative tag).
 */
export function xaGtypCaseArmEnv(scrut: unknown, cl: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if ((pairp(head(cl)) && (tail(head(cl)) === null) && numberp(head(head(cl))))) {
    const tagk = head(head(cl));
    const isIf = (
      pairp(scrut) &&
      (
        symbolp(head(scrut)) &&
        (al_equal(al_str(head(scrut)), "if") && al_equal(xaListLen(tail(scrut)), 3n))
      )
    );
    const s0 = (
      al_truthy(isIf)
        ? (((tagk >= 0n) && al_equal(nth(3n, scrut), -1n)) ? nth(2n, scrut) : null)
        : scrut
    );
    const rhn = ((pairp(s0) && symbolp(head(s0))) ? al_str(head(s0)) : "");
    const shn = xaBiName(rhn);
    if ((al_equal(shn, "vec-ref") &&
      al_truthy(xaGtypUnshadowedBiP(rhn, env, state)) &&
      al_equal(xaListLen(tail(s0)), 2n) &&
      symbolp(nth(1n, s0)) &&
      al_equal(nth(2n, s0), 0n))) {
      return xaGtypRefineAdtVar(al_str(nth(1n, s0)), tagk, env, state, dyn);
    } else {
      return env;
    }
  } else {
    return env;
  }
}

/** True when any type-argument position `idx .. n-1` of `name` is non-covariant (`'strict`, `'inv`, or `'contra`). */
export function xaGtypHasNoncovPosP(name: unknown, mode: unknown, idx: unknown, n: unknown, subst: unknown): unknown {
  if ((idx >= n)) {
    return null;
  } else if ((!(al_eq(xaGtypInvModeAt(name, mode, idx, subst), sym("cov"))))) {
    return true;
  } else {
    return xaGtypHasNoncovPosP(name, mode, (idx + 1n), n, subst);
  }
}

/**
 * True when expected type `tk` is an invariant/contravariant container/nominal or function type whose
 * argument position may constrain a shared type variable more tightly than an earlier argument.
 */
export function xaGtypInvContainerP(tk: unknown, subst: unknown): unknown {
  const d = xaGtypDeref(tk, subst);
  if ((pairp(d) && (al_equal(head(d), "g") || al_equal(head(d), "m")) && stringp(nth(1n, d)))) {
    return xaGtypHasNoncovPosP(nth(1n, d), xaGtypInvMode(nth(1n, d)), 0n, xaListLen(nth(2n, d)), subst);
  } else if ((pairp(d) && al_equal(head(d), "fn"))) {
    return true;
  } else {
    return null;
  }
}

/**
 * Non-raising pass of `xa-gtyp-chk-arg-pairs`: returns `(-1 . dyn)` when every argument fits its expected
 * type (including effect-claim guards and unknown-value absorption), else `(i . dyn)` for the first failing index.
 */
export function xaGtypArgPairsFit(args: unknown, exps: unknown, dyn: unknown, i: unknown): unknown {
  if (((args === null) || (exps === null))) {
    return cons(-1n, dyn);
  } else {
    const ta = head(args);
    const tk = head(exps);
    if (al_truthy(xaGtypArgSkipP(ta, tk, dyn))) {
      return xaGtypArgPairsFit(tail(args), tail(exps), ((ta === null) ? cons(xaGtypAbsorbUnkDeep(tk, head(dyn)), tail(dyn)) : dyn), (i + 1n));
    } else {
      const ur = xaGtypCompatOne(ta, tk, dyn);
      if (al_truthy(head(ur))) {
        return xaGtypArgPairsFit(tail(args), tail(exps), tail(ur), (i + 1n));
      } else {
        return cons(i, dyn);
      }
    }
  }
}

/** Moves the 0-based element `i` of `xs` to the front while keeping all other elements in their original order. */
export function xaGtypNthFront(i: unknown, xs: unknown): unknown {
  return xaGtypNthFrontLoop(i, xs, null);
}

/** Tail-recursive worker of `xa-gtyp-nth-front`. */
export function xaGtypNthFrontLoop(i: unknown, xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return xaRevPrepend(acc, xs);
  } else if ((i <= 0n)) {
    return cons(head(xs), xaRevPrepend(acc, tail(xs)));
  } else {
    return xaGtypNthFrontLoop((i - 1n), tail(xs), cons(head(xs), acc));
  }
}

/**
 * Unifies actual call argument types against expected parameter types during generic checking. Arguments unify
 * left to right; if a later invariant, contravariant, or function parameter fails to fit a variable already pinned
 * more loosely by an earlier argument (e.g. `(two-s (Sink (? i64)) (Sink i64))`), retries once from the original
 * substitution with that argument unified first, falling back to the original left-to-right diagnostic on failure.
 */
export function xaGtypChkArgPairs(hn: unknown, args: unknown, exps: unknown, state: unknown, dyn: unknown): unknown {
  const r = xaGtypArgPairsFit(args, exps, dyn, 0n);
  if ((head(r) < 0n)) {
    return tail(r);
  } else {
    const r2 = (
      ((head(r) > 0n) && al_truthy(xaGtypInvContainerP(nth(head(r), exps), head(tail(r)))))
        ? xaGtypArgPairsFit(xaGtypNthFront(head(r), args), xaGtypNthFront(head(r), exps), dyn, 0n)
        : r
    );
    if ((head(r2) < 0n)) {
      return tail(r2);
    } else {
      return xaGtypChkArgPairsRaise(hn, args, exps, state, dyn);
    }
  }
}

/**
 * Raising left-to-right pass of `xa-gtyp-chk-arg-pairs`: raises capability errors on function sub-effect
 * mismatches and type errors on all other mismatches.
 */
export function xaGtypChkArgPairsRaise(hn: unknown, args: unknown, exps: unknown, state: unknown, dyn: unknown): unknown {
  if (((args === null) || (exps === null))) {
    return dyn;
  } else {
    const ta = head(args);
    const tk = head(exps);
    if (al_truthy(xaGtypArgSkipP(ta, tk, dyn))) {
      return xaGtypChkArgPairsRaise(hn, tail(args), tail(exps), state, ((ta === null) ? cons(xaGtypAbsorbUnkDeep(tk, head(dyn)), tail(dyn)) : dyn));
    } else {
      const ur = xaGtypCompatOne(ta, tk, dyn);
      if (al_truthy(head(ur))) {
        return xaGtypChkArgPairsRaise(hn, tail(args), tail(exps), state, tail(ur));
      } else {
        const da = xaGtypDeref(ta, head(dyn));
        const dk = xaGtypDeref(tk, head(dyn));
        if ((pairp(da) &&
          al_equal(head(da), "fn") &&
          pairp(dk) &&
          al_equal(head(dk), "fn") &&
          al_equal(xaListLen(nth(1n, da)), xaListLen(nth(1n, dk))) &&
          (!(al_truthy(xaGtypEffSubP(xaGtypFnEff(da), xaGtypFnEff(dk))))))) {
          throw new Error(("Capability error in " + (al_vec_ref(state, 0n) + (": function effect " + (xaGtypFmtEff(xaGtypFnEff(da)) + (" exceeds expected " + xaGtypFmtEff(xaGtypFnEff(dk))))))));
        } else {
          throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected " + (xaGtypFmtEval(tk, head(dyn), null) + (", got " + xaGtypFmtEval(ta, head(dyn), null)))))))));
        }
      }
    }
  }
}

/**
 * Recognizes an unshadowed list/vector literal constructor (`(list ...)`, `(vec ...)`, a quoted proper list or
 * vector, or a `#(...)` literal). The type the checker infers for such an expression lists exactly the element
 * types it is built from, so a heterogeneous one may be checked element by element against its expected type.
 */
export function xaGtypLitCtorExprP(e: unknown, env: unknown, state: unknown): unknown {
  return (
    pairp(e)
      ? (
        al_truthy(xaProperListP(e))
          ? (
            symbolp(head(e))
              ? (
                (!(head(e) === null))
                  ? (() => {
                    const hs = stringDowncase(al_str(head(e)));
                    if ((al_equal(hs, "list") || al_equal(hs, "vec"))) {
                      return xaGtypBuiltinHeadP(hs, env, state);
                    } else if (al_equal(hs, "quote")) {
                      return (pairp(tail(e)) ? (pairp(nth(1n, e)) ? xaProperListP(nth(1n, e)) : null) : null);
                    } else if (al_equal(hs, "__xa_vec_lit")) {
                      return true;
                    } else {
                      return null;
                    }
                  })()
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
 * Checks a heterogeneous literal's element types `es` one by one against the element type `u` of its expected
 * immutable `(list u)` / `(vec u)` container, returning `(ok . dyn)`.
 */
export function xaGtypLitElemsFit(es: unknown, u: unknown, dyn: unknown): unknown {
  if ((es === null)) {
    return cons(true, dyn);
  } else {
    const ur = xaGtypCompatOne(head(es), u, dyn);
    if (al_truthy(head(ur))) {
      return xaGtypLitElemsFit(tail(es), u, tail(ur));
    } else {
      return cons(null, dyn);
    }
  }
}

/**
 * Accepts the list/vector literal `e`, whose inferred heterogeneous type is `ta`, as the expected `(list U)` /
 * `(vec U)` type `tk` of the same constructor when every element fits `U`, so `(list 1 "a")` is a
 * `(list (or i64 str))`. Only a literal qualifies: a bound variable's heterogeneous type may come from a join
 * that kept one branch's element types. Returns `(ok . dyn)`, `ok` nil when the rule does not apply.
 */
export function xaGtypLitFit(e: unknown, ta: unknown, tk: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  const da = xaGtypDeref(ta, head(dyn));
  const dk = xaGtypDeref(tk, head(dyn));
  if ((pairp(da) &&
    al_equal(head(da), "h") &&
    (!(xaGtypHetElems(da) === null)) &&
    pairp(dk) &&
    al_equal(head(dk), "g") &&
    al_equal(nth(1n, da), nth(1n, dk)) &&
    (al_equal(nth(1n, da), "list") ||
      (al_equal(nth(1n, da), "vec") &&
        (!(xaGtypHetDistinct(xaGtypHetElems(da), head(dyn), null, 0n) === null)))) &&
    al_equal(xaListLen(nth(2n, dk)), 1n) &&
    al_truthy(xaGtypLitCtorExprP(e, env, state)))) {
    return xaGtypLitElemsFit(xaGtypHetElems(da), head(nth(2n, dk)), dyn);
  } else {
    return cons(null, dyn);
  }
}

/**
 * Replaces the type of every list/vector literal argument that `xa-gtyp-lit-fit` accepts with its expected type,
 * so the ordinary argument check that follows sees a fitting container, and gives an inline `lambda` argument a
 * provisional result variable (`xa-gtyp-lam-arg-provisional`); returns `(arg-types . dyn)`.
 */
export function xaGtypLitArgs(exprs: unknown, tas: unknown, tks: unknown, env: unknown, state: unknown, dyn: unknown, acc: unknown): unknown {
  if (((pairp(exprs) === null) || (tas === null) || (tks === null))) {
    return cons(xaAppendFast(reverse(acc), tas), dyn);
  } else {
    const fr = xaGtypLitFit(head(exprs), head(tas), head(tks), env, state, dyn);
    if (al_truthy(head(fr))) {
      return xaGtypLitArgs(tail(exprs), tail(tas), tail(tks), env, state, tail(fr), cons(head(tks), acc));
    } else {
      const pr = xaGtypLamArgProvisional(head(exprs), head(tas), head(tks), dyn);
      return xaGtypLitArgs(tail(exprs), tail(tas), tail(tks), env, state, tail(pr), cons(head(pr), acc));
    }
  }
}

/**
 * Gives an inline `lambda` argument `e` without a declared return type, whose body's type is still unknown (`nil`),
 * a fresh result variable while it meets an expected function type `tk` of its arity: `xa-gtyp-refine-lambda-args`
 * re-checks that body against the expected result right after the call's arguments unify, so the provisional `nil`
 * must not absorb the expected result's variables into `any` (`xa-gtyp-absorb-unk-deep`) the way a function value
 * of unknown result type does. Returns `(type . dyn)`.
 */
export function xaGtypLamArgProvisional(e: unknown, ta: unknown, tk: unknown, dyn: unknown): unknown {
  const da = xaGtypDeref(ta, head(dyn));
  const dk = xaGtypUnwrapOpt(tk, head(dyn));
  if ((pairp(e) &&
    symbolp(head(e)) &&
    al_equal(al_str(head(e)), "lambda") &&
    pairp(tail(e)) &&
    pairp(tail(tail(e))) &&
    pairp(da) &&
    al_equal(head(da), "fn") &&
    (nth(2n, da) === null) &&
    pairp(dk) &&
    al_equal(head(dk), "fn") &&
    al_equal(xaListLen(nth(1n, e)), xaListLen(nth(1n, dk))) &&
    (nth(2n, xaParseLambdaHdr(tail(e))) === null))) {
    const gid = tail(dyn);
    return cons(xaGtypMkFn(nth(1n, da), ["uv", gid], xaGtypFnEff(da)), cons(head(dyn), (gid + 1n)));
  } else {
    return cons(ta, dyn);
  }
}

/**
 * Unifies builtin call arguments, skipping unconstrained actuals before consulting the signature table.
 * `symbol-to-string` also accepts the bool and nil singletons alongside symbols.
 */
export function xaGtypChkBiArgs(hn: unknown, argc: unknown, args: unknown, idx: unknown, state: unknown, dyn: unknown): unknown {
  if ((args === null)) {
    return dyn;
  } else {
    const ta = head(args);
    const tk = ((ta === null) ? null : xaGtypNormBase(xaTypBuiltinArgType(hn, argc, idx)));
    if (((tk === null) ||
      (al_equal(hn, "symbol-to-string") &&
        al_equal(argc, 1n) &&
        al_truthy((() => {
          const da = xaGtypDeref(ta, head(dyn));
          return (al_equal(da, "bool") || al_equal(da, "nil"));
        })())))) {
      return xaGtypChkBiArgs(hn, argc, tail(args), (idx + 1n), state, dyn);
    } else {
      const ur = xaGtypCompatOne(ta, tk, dyn);
      if (al_truthy(head(ur))) {
        return xaGtypChkBiArgs(hn, argc, tail(args), (idx + 1n), state, tail(ur));
      } else {
        throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected " + (xaGtypFmtEval(tk, head(dyn), null) + (", got " + xaGtypFmtEval(ta, head(dyn), null)))))))));
      }
    }
  }
}

/** Tests whether a dereferenced type term is any kind of list (`"list"`, `("g" "list" _)`, `("h" "list")`). */
export function xaGtypIsListLikeP(t0: unknown): unknown {
  return (
    al_equal(t0, "list") ||
    (
      pairp(t0) &&
      ((al_equal(head(t0), "g") || al_equal(head(t0), "h")) && al_equal(nth(1n, t0), "list"))
    )
  );
}

/** Tests whether a dereferenced type term is any kind of vector (`"vec"`, `("g" "vec"|"tuple" _)`, `("h" "vec" _)`). */
export function xaGtypIsVecLikeP(t0: unknown): unknown {
  return (
    al_equal(t0, "vec") ||
    (
      (pairp(t0) && (al_equal(head(t0), "h") && al_equal(nth(1n, t0), "vec"))) ||
      (
        pairp(t0) &&
        (al_equal(head(t0), "g") && (al_equal(nth(1n, t0), "vec") || al_equal(nth(1n, t0), "tuple")))
      )
    )
  );
}

/**
 * Joins a non-empty list of element types under `dyn`, promoting `nil` + `T` to `(? T)`, widening mixed
 * list-of-lists / vec-of-vecs to `"list"` / `"vec"`, keeping typed pids of differing protocols apart as their
 * closed union, and returning `"__het__"` on unrelated concrete conflicts. A kept element type has its bottom slots
 * filled from the other (`xa-gtyp-bot-keep`), so `(list (Some r) (None))` stays `(list (Opt R))`.
 */
export function xaGtypJoinListLoop(xs: unknown, acc: unknown, hasany: unknown, dyn: unknown): unknown {
  if ((xs === null)) {
    return cons((al_truthy(hasany) ? null : acc), dyn);
  } else {
    const subst = head(dyn);
    const d1 = xaGtypStripVecTp(xaGtypDeref(acc, subst));
    const d2 = xaGtypStripVecTp(xaGtypDeref(head(xs), subst));
    if (al_equal(d2, "__err__")) {
      return xaGtypJoinListLoop(tail(xs), d1, hasany, dyn);
    } else if (al_equal(d1, "__err__")) {
      return xaGtypJoinListLoop(tail(xs), d2, hasany, dyn);
    } else if ((d2 === null)) {
      return xaGtypJoinListLoop(tail(xs), d1, true, dyn);
    } else if ((d1 === null)) {
      return xaGtypJoinListLoop(tail(xs), d2, true, dyn);
    } else if ((al_equal(d1, "nil") && al_equal(d2, "nil"))) {
      return xaGtypJoinListLoop(tail(xs), "nil", hasany, dyn);
    } else if (al_equal(d1, "nil")) {
      return xaGtypJoinListLoop(tail(xs), xaGtypMkOptK(d2, true), hasany, dyn);
    } else if (al_equal(d2, "nil")) {
      return xaGtypJoinListLoop(tail(xs), xaGtypMkOptK(d1, true), hasany, dyn);
    } else if ((((pairp(d1) && al_equal(head(d1), "uv")) || (pairp(d2) && al_equal(head(d2), "uv"))) &&
      (!(al_equal(d1, d2))))) {
      return xaGtypJoinListLoop(tail(xs), d1, true, dyn);
    } else {
      const ur = xaGtypUnifyOne(d1, d2, dyn);
      if (al_truthy(head(ur))) {
        const dyn1 = tail(ur);
        return xaGtypJoinListLoop(tail(xs), xaGtypBotKeep(d1, d2, head(dyn1)), hasany, dyn1);
      } else {
        const ur2 = xaGtypUnifyOne(d2, d1, dyn);
        if (al_truthy(head(ur2))) {
          const dyn1 = tail(ur2);
          return xaGtypJoinListLoop(tail(xs), xaGtypBotKeep(d2, d1, head(dyn1)), hasany, dyn1);
        } else if ((al_truthy(xaGtypIsListLikeP(d1)) && al_truthy(xaGtypIsListLikeP(d2)))) {
          return xaGtypJoinListLoop(tail(xs), "list", hasany, dyn);
        } else if ((al_truthy(xaGtypIsVecLikeP(d1)) && al_truthy(xaGtypIsVecLikeP(d2)))) {
          return xaGtypJoinListLoop(tail(xs), "vec", hasany, dyn);
        } else if ((al_truthy(xaGtypTypedPidsP(d1)) && al_truthy(xaGtypTypedPidsP(d2)))) {
          return xaGtypJoinListLoop(tail(xs), xaGtypMkOr([d1, d2]), hasany, dyn);
        } else {
          return cons("__het__", dyn);
        }
      }
    }
  }
}

/**
 * Tests whether a dereferenced type is a typed pid `(pid M)`, a closed union of typed pids, or a nullable one
 * (a `nil` element joined first), so a container literal mixing protocols types its elements as their union
 * instead of the gradual heterogeneous `any`.
 */
export function xaGtypTypedPidsP(d: unknown): unknown {
  if (al_truthy(xaGtypOrP(d))) {
    return xaGtypTypedPidAllP(nth(1n, d));
  } else if ((pairp(d) && al_equal(head(d), "?") && pairp(tail(d)))) {
    return xaGtypTypedPidsP(nth(1n, d));
  } else {
    return (pairp(d) && (al_equal(head(d), "g") && al_equal(nth(1n, d), "pid")));
  }
}

/** Tests whether every closed-union member is a typed pid `(pid M)`. */
export function xaGtypTypedPidAllP(ms: unknown): unknown {
  if ((ms === null)) {
    return true;
  } else if ((pairp(head(ms)) && al_equal(head(head(ms)), "g") && al_equal(nth(1n, head(ms)), "pid"))) {
    return xaGtypTypedPidAllP(tail(ms));
  } else {
    return null;
  }
}

/** Entry point joining element types of a container literal into a single element type, `nil`, or `"__het__"`. */
export function xaGtypJoinList(xs: unknown, dyn: unknown): unknown {
  if ((xs === null)) {
    return cons(null, dyn);
  } else {
    const d0 = xaGtypStripVecTp(xaGtypDeref(head(xs), head(dyn)));
    const hasany = al_bool((d0 === null));
    return xaGtypJoinListLoop(tail(xs), d0, hasany, dyn);
  }
}

/**
 * Infers the container type of an untagged `(vec ...)` call from its element types (`("g" "vec" (T) arg_vals)`
 * or `("h" "vec" arg_vals)`), preserving per-slot literal types for fixed-arity `(tuple ...)` checking.
 */
export function xaGtypEvalVecElems(arg_vals: unknown, dyn: unknown): unknown {
  if ((arg_vals === null)) {
    const gid = tail(dyn);
    return cons(["g", "vec", [["uv", gid]], sym("empty")], cons(head(dyn), (gid + 1n)));
  } else {
    const jr = xaGtypJoinList(arg_vals, dyn);
    const jt = head(jr);
    const dyn1 = tail(jr);
    if (al_equal(jt, "__het__")) {
      return cons(["h", "vec", arg_vals], dyn1);
    } else if (al_equal(jt, "__err__")) {
      const gid = tail(dyn1);
      return cons(["g", "vec", [["uv", gid]], arg_vals], cons(head(dyn1), (gid + 1n)));
    } else if ((jt === null)) {
      return cons(["g", "vec", [null], arg_vals], dyn1);
    } else {
      return cons(["g", "vec", [jt], arg_vals], dyn1);
    }
  }
}

/**
 * Replaces any unbound unification variables `("uv" ...)` left after constructor argument unification with
 * `nil` (`any`) while preserving phantom bottom `"__err__"` slots (e.g. `None`) and concrete types.
 */
export function xaGtypEraseUnboundUvs(uvs: unknown, subst: unknown, acc: unknown): unknown {
  if ((uvs === null)) {
    return reverse(acc);
  } else {
    const d = xaGtypDeref(head(uvs), subst);
    return xaGtypEraseUnboundUvs(tail(uvs), subst, cons(((pairp(d) && al_equal(head(d), "uv")) ? null : d), acc));
  }
}

/**
 * Checks element-wise whether a candidate `(vec tag ...)` argument type list statically satisfies expected
 * field types without throwing on mismatch; returns `(ok . updated-dyn)`.
 */
export function xaGtypVecFieldsFitLoop(vals: unknown, exps: unknown, dyn: unknown): unknown {
  if ((vals === null)) {
    return cons(true, dyn);
  } else {
    const subst = head(dyn);
    const da = xaGtypDeref(head(vals), subst);
    const dk = xaGtypDeref(head(exps), subst);
    if (((dk === null) || al_equal(dk, "bool"))) {
      return xaGtypVecFieldsFitLoop(tail(vals), tail(exps), dyn);
    } else if ((pairp(dk) && al_equal(head(dk), "uv"))) {
      if ((da === null)) {
        return xaGtypVecFieldsFitLoop(tail(vals), tail(exps), cons(xaGtypAbsorbUnkDeep(dk, subst), tail(dyn)));
      } else {
        const ur = xaGtypUnifyOne(da, dk, dyn);
        if (al_truthy(head(ur))) {
          return xaGtypVecFieldsFitLoop(tail(vals), tail(exps), tail(ur));
        } else {
          return cons(null, dyn);
        }
      }
    } else if (((da === null) || al_equal(da, "__err__"))) {
      return cons(null, dyn);
    } else if ((stringp(dk) && stringp(da) && (!(al_equal(dk, da))))) {
      return cons(null, dyn);
    } else {
      const ur = xaGtypCompatOne(da, dk, dyn);
      if (al_truthy(head(ur))) {
        return xaGtypVecFieldsFitLoop(tail(vals), tail(exps), tail(ur));
      } else {
        return cons(null, dyn);
      }
    }
  }
}

/** Verifies length parity and element-wise static type fit for a candidate struct/ADT `(vec ...)` call. */
export function xaGtypVecFieldsFitP(vals: unknown, exps: unknown, dyn: unknown): unknown {
  if ((!(al_equal(xaListLen(vals), xaListLen(exps))))) {
    return cons(null, dyn);
  } else {
    return xaGtypVecFieldsFitLoop(vals, exps, dyn);
  }
}

/**
 * Infers struct/ADT/`pvec` types for `(vec tag ...)` and raw struct constructors only when arity, layout,
 * and every element statically fit declared field types; otherwise infers untagged vector element types.
 */
export function xaGtypEvalVec(hn: unknown, args_orig: unknown, arg_vals: unknown, state: unknown, dyn: unknown): unknown {
  const st0 = al_vec_ref(state, 3n);
  const fb = (al_equal(hn, "vec") ? "vec" : null);
  if ((pairp(args_orig) &&
    pairp(head(args_orig)) &&
    symbolp(head(head(args_orig))) &&
    al_equal(al_str(head(head(args_orig))), "quote") &&
    pairp(tail(head(args_orig))) &&
    (tail(tail(head(args_orig))) === null) &&
    symbolp(nth(1n, head(args_orig))))) {
    const qs = stringDowncase(al_str(nth(1n, head(args_orig))));
    if ((al_equal(qs, "__pvec") && al_equal(hn, "vec") && al_equal(xaListLen(args_orig), 5n))) {
      return cons("pvec", dyn);
    } else if (((al_len(qs) >= 10n) && al_equal(al_sub(qs, 0n, 9n), "__struct_"))) {
      const sname = al_sub(qs, 9n, al_len(qs));
      const st = ("struct:" + sname);
      const rec = xaSbGetVal(st, st0);
      const tm = xaSbGetVal((" ?typmeta:" + sname), st0);
      if (((rec === null) || (head(rec) < 0n) || (tm === null))) {
        if (al_equal(hn, "vec")) {
          return xaGtypEvalVecElems(arg_vals, dyn);
        } else {
          return cons(null, dyn);
        }
      } else {
        const nt = nth(0n, tm);
        const isgen = al_bool((nt > 0n));
        const israwf64 = ((isgen === null) ? xaTypAllF64FieldsP(tail(rec)) : null);
        const israwi64 = ((israwf64 === null) ? ((isgen === null) ? xaTypAllI64FieldsP(tail(rec)) : null) : null);
        const repok = (al_equal(hn, "vec") ? (al_bool((israwf64 === null)) && al_bool((israwi64 === null))) : (al_equal(hn, "__xa_raw_f64_struct") ? israwf64 : israwi64));
        if ((repok === null)) {
          if (al_equal(hn, "vec")) {
            return xaGtypEvalVecElems(arg_vals, dyn);
          } else {
            return cons(null, dyn);
          }
        } else if ((isgen === null)) {
          const exps = xaGtypRawList(nth(2n, tm), null, st0, null);
          const fit = xaGtypVecFieldsFitP(tail(arg_vals), exps, dyn);
          if (al_truthy(head(fit))) {
            return cons(st, tail(fit));
          } else if (al_equal(hn, "vec")) {
            return xaGtypEvalVecElems(arg_vals, dyn);
          } else {
            return cons(null, dyn);
          }
        } else {
          const tps = nth(1n, tm);
          const fr = xaGtypFreshFromList(tps, null, tail(dyn));
          const tmap1 = head(fr);
          const dyn1 = cons(head(dyn), tail(fr));
          const uvs = xaGtypUvsFromTmap(tps, xaGtypVariantTmap(tps, nth(2n, tm), tmap1), null);
          const exps = xaGtypRawList(nth(2n, tm), tmap1, st0, null);
          const fit = xaGtypVecFieldsFitP(tail(arg_vals), exps, dyn1);
          if (al_truthy(head(fit))) {
            const dyn2 = tail(fit);
            const euvs = xaGtypEraseUnboundUvs(uvs, head(dyn2), null);
            return cons(xaGtypResolveEval(["g", sname, euvs], head(dyn2), null), dyn2);
          } else if (al_equal(hn, "vec")) {
            return xaGtypEvalVecElems(arg_vals, dyn);
          } else {
            return cons(null, dyn);
          }
        }
      }
    } else {
      if (al_equal(hn, "vec")) {
        return xaGtypEvalVecElems(arg_vals, dyn);
      } else {
        return cons(null, dyn);
      }
    }
  } else if ((al_equal(hn, "vec") && pairp(args_orig) && numberp(head(args_orig)))) {
    const tagk = head(args_orig);
    const dstr = xaSbGetVal(("datatag:" + al_str(tagk)), st0);
    if ((dstr === null)) {
      return xaGtypEvalVecElems(arg_vals, dyn);
    } else {
      const tname = al_sub(dstr, 7n, al_len(dstr));
      const dhit = xaSbGetVal(("data:" + tname), st0);
      const tm = xaSbGetVal((" ?typmeta:" + tname), st0);
      if (((dhit === null) || (tm === null))) {
        return xaGtypEvalVecElems(arg_vals, dyn);
      } else {
        const base = head(dhit);
        const vmeta = nth(1n, dhit);
        const idx = (tagk - base);
        const rawvars = nth(2n, tm);
        if (((idx < 0n) || (idx >= xaListLen(vmeta)) || (idx >= xaListLen(rawvars)))) {
          return xaGtypEvalVecElems(arg_vals, dyn);
        } else {
          const nt = nth(0n, tm);
          if ((nt <= 0n)) {
            const exps = xaGtypRawList(tail(nth(idx, rawvars)), null, st0, null);
            const fit = xaGtypVecFieldsFitP(tail(arg_vals), exps, dyn);
            if (al_truthy(head(fit))) {
              return cons(dstr, tail(fit));
            } else {
              return xaGtypEvalVecElems(arg_vals, dyn);
            }
          } else {
            const tps = nth(1n, tm);
            const fr = xaGtypFreshFromList(tps, null, tail(dyn));
            const tmap1 = head(fr);
            const dyn1 = cons(head(dyn), tail(fr));
            const fields = tail(nth(idx, rawvars));
            const uvs = xaGtypUvsFromTmap(tps, xaGtypVariantTmap(tps, fields, tmap1), null);
            const exps = xaGtypRawList(fields, tmap1, st0, null);
            const fit = xaGtypVecFieldsFitP(tail(arg_vals), exps, dyn1);
            if (al_truthy(head(fit))) {
              const dyn2 = tail(fit);
              const euvs = xaGtypEraseUnboundUvs(uvs, head(dyn2), null);
              return cons(xaGtypResolveEval(["g", tname, euvs], head(dyn2), null), dyn2);
            } else {
              return xaGtypEvalVecElems(arg_vals, dyn);
            }
          }
        }
      }
    }
  } else {
    if (al_equal(hn, "vec")) {
      return xaGtypEvalVecElems(arg_vals, dyn);
    } else {
      return cons(fb, dyn);
    }
  }
}

/**
 * Returns the element type (`"i64"` or `"f64"`) for `at`/`vec-ref` on primitive indexable types
 * (`str`, `slice`, and packed typed vectors), or `nil` otherwise.
 */
export function xaGtypEvalVecrefPrim(t0: unknown, dyn: unknown): unknown {
  if ((stringp(t0) &&
    (al_equal(t0, "str") ||
      al_equal(t0, "slice") ||
      al_equal(t0, "i64-vec") ||
      al_equal(t0, "i32-vec") ||
      al_equal(t0, "u8-vec")))) {
    return cons("i64", dyn);
  } else if ((al_equal(t0, "f64-vec") || al_equal(t0, "f32-vec"))) {
    return cons("f64", dyn);
  } else {
    return cons(null, dyn);
  }
}

/**
 * Widens an inferred map-literal builder `("m" "map" (K V))` on `put`/`map-put`, promoting `nil` + `T` to `(? T)`
 * and marking concrete mismatches as `"__het__"` so heterogeneous option maps remain valid as `map` / `(map K any)`.
 */
export function xaGtypPutInferredMap(margs: unknown, tk: unknown, tv: unknown, dyn: unknown): unknown {
  const mk = nth(0n, margs);
  const mv = nth(1n, margs);
  const rk = (
    al_equal(mk, "__het__")
      ? cons("__het__", dyn)
      : (() => {
        const ur = xaGtypUnifyOne(tk, mk, dyn);
        if (al_truthy(head(ur))) {
          return cons(xaGtypBotKeep(tk, mk, head(tail(ur))), tail(ur));
        } else {
          const jr = xaGtypJoin2Strict(tk, mk, dyn, true);
          if ((head(jr) === null)) {
            return cons("__het__", dyn);
          } else {
            return jr;
          }
        }
      })()
  );
  const nk = head(rk);
  const dyn1 = tail(rk);
  const rv = (
    al_equal(mv, "__het__")
      ? cons("__het__", dyn1)
      : (() => {
        const ur = xaGtypUnifyOne(tv, mv, dyn1);
        if (al_truthy(head(ur))) {
          return cons(xaGtypBotKeep(tv, mv, head(tail(ur))), tail(ur));
        } else {
          const jr = xaGtypJoin2Strict(tv, mv, dyn1, true);
          if ((head(jr) === null)) {
            return cons("__het__", dyn1);
          } else {
            return jr;
          }
        }
      })()
  );
  const nv = head(rv);
  const dyn2 = tail(rv);
  return cons(xaGtypResolveEval(["m", "map", [nk, nv]], head(dyn2), null), dyn2);
}

/** Tests whether a dereferenced type term is bare `"pvec"` or parameterized `("g" "pvec" ...)`. */
export function xaGtypIsPvecTypeP(t0: unknown): unknown {
  return (
    al_equal(t0, "pvec") ||
    (pairp(t0) && (al_equal(head(t0), "g") && al_equal(nth(1n, t0), "pvec")))
  );
}

/** Tests whether a base type string names a packed flat vector (`i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec`). */
export function xaGtypPackedVecStrP(t0: unknown): unknown {
  return (stringp(t0) ? xaStrIn(t0, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec") : null);
}

/** Tests whether a base type string names a non-container scalar type rejected by `vec-set`/`put`. */
export function xaGtypScalarStrP(t0: unknown): unknown {
  return (
    stringp(t0)
      ? xaStrIn(t0, "i64", "f64", "bool", "str", "sym", "slice", "strbuf", "pid", "fn", "future", "nil")
      : null
  );
}

/**
 * Constant index of an indexing call on a DECLARED length-indexed vector; a length merely inferred from a
 * `*-make` call yields `nil` so such a call keeps the runtime trap its `xa-try` callers expect.
 */
export function xaGtypVecnDeclIdx(t0: unknown, args_orig: unknown): unknown {
  if (al_truthy(xaGtypVnInferredP(t0))) {
    return null;
  } else {
    return nth(1n, args_orig);
  }
}

/**
 * Rejects a compile-time constant index that provably traps on a length-indexed vector, accepting the
 * negative-from-the-end form `-N .. -1` exactly as the runtime does.
 */
export function xaGtypChkVecnIdx(hn: unknown, idx: unknown, n: unknown, state: unknown): unknown {
  if ((numberp(idx) && (f64p(idx) === null) && ((idx < (0n - n)) || (idx >= n)))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": index " + (al_str(idx) + (" out of bounds for " + (hn + (" on a length-" + al_str(n) + " vector"))))))));
  } else {
    return true;
  }
}

/**
 * Names the length-indexed vector kind a packed builtin operates on (`"f64-vec-ref"` -> `"f64-vec"`), or
 * `nil` when `hn` is not one of the packed `*-ref` / `*-set` / `*-make` operations at that arity.
 */
export function xaGtypPackedBiKind(hn: unknown, argc: unknown): unknown {
  const n = al_len(hn);
  if ((al_equal(argc, 2n) && (n > 4n) && al_equal(al_sub(hn, (n - 4n), n), "-ref"))) {
    return xaGtypPackedKindOrNil(al_sub(hn, 0n, (n - 4n)));
  } else if ((al_equal(argc, 3n) && (n > 4n) && al_equal(al_sub(hn, (n - 4n), n), "-set"))) {
    return xaGtypPackedKindOrNil(al_sub(hn, 0n, (n - 4n)));
  } else if ((al_equal(argc, 2n) && (n > 5n) && al_equal(al_sub(hn, (n - 5n), n), "-make"))) {
    return xaGtypPackedKindOrNil(al_sub(hn, 0n, (n - 5n)));
  } else {
    return null;
  }
}

/** Returns `k` when it names a packed flat vector kind, else `nil`. */
export function xaGtypPackedKindOrNil(k: unknown): unknown {
  if (al_truthy(xaVecnPackedKindP(k))) {
    return k;
  } else {
    return null;
  }
}

/**
 * Names the packed vector kind CONSTRUCTED by a 1-argument `*-from-list` builtin, which is the only way
 * `f64-vec` values are built, so `(f64-vec N)` stays an inhabitable type rather than a dead annotation.
 */
export function xaGtypPackedFromlistKind(hn: unknown, argc: unknown): unknown {
  const n = al_len(hn);
  if ((al_equal(argc, 1n) && (n > 10n) && al_equal(al_sub(hn, (n - 10n), n), "-from-list"))) {
    return xaGtypPackedKindOrNil(al_sub(hn, 0n, (n - 10n)));
  } else {
    return null;
  }
}

/**
 * Names the packed vector kind of a LENGTH-PRESERVING elementwise builtin (`f64-vec-add`, `f64-vec-mul`,
 * `f64-vec-scale`, `f32-vec-add`, `f32-vec-scale`, `i32-vec-add`), whose result has exactly the length of
 * its first argument; `*-set` keeps its length through `xa-gtyp-eval-packed-vecn`'s 3-argument path.
 */
export function xaGtypPackedKeeplenKind(hn: unknown, argc: unknown): unknown {
  if ((!(al_equal(argc, 2n)))) {
    return null;
  } else if (al_truthy(xaStrIn(hn, "f64-vec-add", "f64-vec-mul", "f64-vec-scale"))) {
    return "f64-vec";
  } else if (al_truthy(xaStrIn(hn, "f32-vec-add", "f32-vec-scale"))) {
    return "f32-vec";
  } else if (al_equal(hn, "i32-vec-add")) {
    return "i32-vec";
  } else {
    return null;
  }
}

/**
 * Reports whether `hn` at arity `argc` is a packed vector operation whose length-indexed behavior
 * `xa-gtyp-eval-packed-vecn` refines (`*-ref` / `*-set` / `*-make`, `*-from-list`, length-preserving ops).
 */
export function xaGtypPackedBiP(hn: unknown, argc: unknown): unknown {
  return (
    al_bool((!(xaGtypPackedBiKind(hn, argc) === null))) ||
    (
      al_bool((!(xaGtypPackedFromlistKind(hn, argc) === null))) ||
      al_bool((!(xaGtypPackedKeeplenKind(hn, argc) === null)))
    )
  );
}

/**
 * Length of a literal list argument (`(list e ...)`, `'(e ...)`, `nil`) written at a call site, or `nil`
 * when the argument is anything else or `list` is shadowed by a local or user definition.
 */
export function xaGtypLitListLen(x: unknown, env: unknown, state: unknown): unknown {
  if ((x === null)) {
    return 0n;
  } else if (al_equal(x, [sym("quote"), null])) {
    return 0n;
  } else if ((pairp(x) === null)) {
    return null;
  } else if ((symbolp(head(x)) && al_equal(al_str(head(x)), "quote") && al_equal(xaListLen(tail(x)), 1n))) {
    const q = nth(1n, x);
    if ((pairp(q) && al_truthy(xaProperListP(q)))) {
      return xaListLen(q);
    } else {
      return null;
    }
  } else if ((symbolp(head(x)) &&
    al_truthy(xaProperListP(x)) &&
    al_equal(xaBiName(al_str(head(x))), "list") &&
    al_truthy(xaGtypUnshadowedBiP(al_str(head(x)), env, state)))) {
    return xaListLen(tail(x));
  } else {
    return null;
  }
}

/**
 * Refines a packed vector builtin on a length-indexed receiver: `*-make` and `*-from-list` with a literal
 * length infer `(f64-vec N)`, an elementwise op keeps its first argument's length, `*-ref` / `*-set` reject
 * a provably out-of-range constant index, and `*-set` keeps the length in its result. Returns `nil` when no
 * length index is involved so the generic path applies.
 */
export function xaGtypEvalPackedVecn(hn: unknown, argc: unknown, args_orig: unknown, arg_vals: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  const vk = xaGtypPackedBiKind(hn, argc);
  if ((vk === null)) {
    return xaGtypEvalPackedVecnExt(hn, argc, args_orig, arg_vals, env, state, dyn);
  } else if (al_equal(argc, 2n)) {
    if (al_equal(al_sub(hn, (al_len(hn) - 5n), al_len(hn)), "-make")) {
      const nlit = head(args_orig);
      const dyn1 = xaGtypChkBiArgs(hn, argc, arg_vals, 0n, state, dyn);
      if (al_truthy(xaVecnLenOkP(nlit))) {
        return cons(xaGtypMkVnK(vk, xaVecnPackedElem(vk), nlit, sym("inf")), dyn1);
      } else {
        return cons(vk, dyn1);
      }
    } else {
      const t0 = xaGtypDeref(head(arg_vals), head(dyn));
      if ((xaGtypVnP(t0) === null)) {
        return null;
      } else {
        const dyn1 = xaGtypChkBiArgs(hn, argc, arg_vals, 0n, state, dyn);
        const _b = xaGtypChkVecnIdx(hn, xaGtypVecnDeclIdx(t0, args_orig), nth(3n, t0), state);
        return cons(xaVecnPackedElem(vk), dyn1);
      }
    }
  } else {
    const t0 = xaGtypDeref(head(arg_vals), head(dyn));
    if ((xaGtypVnP(t0) === null)) {
      return null;
    } else {
      const dyn1 = xaGtypChkBiArgs(hn, argc, arg_vals, 0n, state, dyn);
      const _b = xaGtypChkVecnIdx(hn, xaGtypVecnDeclIdx(t0, args_orig), nth(3n, t0), state);
      return cons(t0, dyn1);
    }
  }
}

/**
 * Length-index refinement of the packed builtins outside the `*-ref` / `*-set` / `*-make` trio: a
 * `*-from-list` of a literal list of length `N` infers `(kind N)`, and an elementwise op inherits the
 * length index of its first argument. Lengths inferred here stay marked `'inf`, so they type-check as
 * `(f64-vec N)` without ever turning a runtime bounds trap into a compile-time rejection.
 */
export function xaGtypEvalPackedVecnExt(hn: unknown, argc: unknown, args_orig: unknown, arg_vals: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  const fk = xaGtypPackedFromlistKind(hn, argc);
  if ((!(fk === null))) {
    const nlit = xaGtypLitListLen(head(args_orig), env, state);
    const dyn1 = xaGtypChkBiArgs(hn, argc, arg_vals, 0n, state, dyn);
    if (((!(nlit === null)) && al_truthy(xaVecnLenOkP(nlit)))) {
      return cons(xaGtypMkVnK(fk, xaVecnPackedElem(fk), nlit, sym("inf")), dyn1);
    } else {
      return cons(fk, dyn1);
    }
  } else {
    const kk = xaGtypPackedKeeplenKind(hn, argc);
    const t0 = xaGtypDeref(head(arg_vals), head(dyn));
    if (((kk === null) || (xaGtypVnP(t0) === null) || (al_equal(nth(1n, t0), kk) === null))) {
      return null;
    } else {
      const dyn1 = xaGtypChkBiArgs(hn, argc, arg_vals, 0n, state, dyn);
      return cons(xaGtypMkVnK(kk, xaVecnPackedElem(kk), nth(3n, t0), sym("inf")), dyn1);
    }
  }
}

/**
 * Explicit-stack test for effect information anywhere inside an instantiated type term: a function type
 * carrying a non-empty effect annotation, or a bare effect argument. Only such a slot needs the precise
 * closed union below; every other slot keeps the gradual `any` the checker already produced, so inference
 * elsewhere is untouched.
 */
export function xaGtypTypeHasEffP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const t0 = head(stk);
    const rem = tail(stk);
    if ((pairp(t0) === null)) {
      return xaGtypTypeHasEffP(rem);
    } else if (al_equal(head(t0), "eff")) {
      return true;
    } else if ((al_equal(head(t0), "fn") && al_truthy(xaGtypEffNonemptyP(xaGtypFnEff(t0))))) {
      return true;
    } else {
      return xaGtypTypeHasEffP(cons(head(t0), cons(tail(t0), rem)));
    }
  }
}

/**
 * Reports whether a parsed `("eff" mask evars)` record constrains anything at all (a capability bit or an
 * effect variable); `!pure` and a missing annotation both constrain nothing.
 */
export function xaGtypEffNonemptyP(ef: unknown): unknown {
  return (pairp(ef) && (al_bool((!(al_equal(nth(1n, ef), 0n)))) || pairp(nth(2n, ef))));
}

/**
 * Slot-`idx` raw field type of every ADT variant, instantiated under `tmap`; `nil` when any variant lacks
 * that slot, because then the read says nothing at all about the value.
 */
export function xaGtypAdtSlotTypes(vars: unknown, idx: unknown, tmap: unknown, st0: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return reverse(acc);
  } else if ((pairp(head(vars)) === null)) {
    return null;
  } else if ((xaListLen(tail(head(vars))) < idx)) {
    return null;
  } else {
    return xaGtypAdtSlotTypes(tail(vars), idx, tmap, st0, cons(xaGtypRawEval(nth((idx - 1n), tail(head(vars))), tmap, st0, null), acc));
  }
}

/**
 * Type of `(at adt idx)` when the variant is not statically known: the closed union of that slot across
 * every variant, so a callback read out of an effect-parameterized ADT keeps its effect instead of
 * decaying to gradual `any` and smuggling the capability past the checker. Slots that carry no effect at
 * all stay `any`, exactly as before, because `match` already refines them far more precisely.
 */
export function xaGtypAdtSlotType(vars: unknown, idx: unknown, tmap: unknown, st0: unknown): unknown {
  const ts = xaGtypAdtSlotTypes(vars, idx, tmap, st0, null);
  if (((ts === null) || (xaGtypTypeHasEffP(ts) === null))) {
    return null;
  } else {
    return xaGtypMkOr(ts);
  }
}

/**
 * Tests whether a dereferenced type can never hold a flat vector, tuple, struct or ADT value (the only values the
 * runtime `vec-len` accepts), so the call is rejected statically; unknown and rigid types stay gradual.
 */
export function xaGtypNonvecKnownP(t0: unknown): unknown {
  if (stringp(t0)) {
    return al_bool((!(al_equal(t0, "vec") ||
      al_equal(t0, "__err__") ||
      al_equal(t0, "__het__") ||
      al_truthy(xaTypIsStructP(t0)))));
  } else if ((pairp(t0) && al_equal(head(t0), "fn"))) {
    return true;
  } else if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m")))) {
    return xaStrIn(nth(1n, t0), "list", "pair", "map", "pvec", "future", "pid");
  } else if ((pairp(t0) && al_equal(head(t0), "h"))) {
    return al_bool((!(al_equal(nth(1n, t0), "vec"))));
  } else if (al_truthy(xaGtypVnP(t0))) {
    return al_bool((!(al_equal(nth(1n, t0), "vec"))));
  } else {
    return null;
  }
}

/**
 * Tests whether a dereferenced type (or a nullable type's payload) is a scalar, function, future or pid, or a closed
 * union with such a member, which the runtime `len` may reject; strings, slices, lists, maps, vectors and packed
 * vectors stay legal.
 */
export function xaGtypNolenKnownP(t0: unknown): unknown {
  if ((pairp(t0) && al_equal(head(t0), "?"))) {
    return xaGtypNolenKnownP(nth(1n, t0));
  } else if (stringp(t0)) {
    return xaStrIn(t0, "i64", "f64", "bool", "sym", "strbuf", "pid", "fn", "future");
  } else if ((pairp(t0) && al_equal(head(t0), "fn"))) {
    return true;
  } else if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m")))) {
    return xaStrIn(nth(1n, t0), "future", "pid");
  } else if (al_truthy(xaGtypOrP(t0))) {
    return xaGtypOrNonLenP(nth(1n, t0));
  } else {
    return null;
  }
}

/**
 * Tests whether a dereferenced type is a scalar, function, future, pid or map, or a closed union with a member the
 * runtime `at` never indexes (see `xa-gtyp-or-non-idx-p`); strings, slices, lists, pairs, vectors and packed
 * vectors stay legal.
 */
export function xaGtypNoidxKnownP(t0: unknown): unknown {
  if (stringp(t0)) {
    return xaStrIn(t0, "i64", "f64", "bool", "sym", "strbuf", "pid", "fn", "future", "map");
  } else if ((pairp(t0) && al_equal(head(t0), "fn"))) {
    return true;
  } else if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m")))) {
    return xaStrIn(nth(1n, t0), "map", "future", "pid");
  } else if (al_truthy(xaGtypOrP(t0))) {
    return xaGtypOrNonIdxP(nth(1n, t0));
  } else {
    return null;
  }
}

/**
 * Tests whether the module runs full generic checking (`--strict-types` or any parameterized annotation), where a
 * builtin argument of a statically known wrong kind is rejected instead of left to the runtime check; untyped
 * modules stay gradual even when inference derives a precise type.
 */
export function xaGtypGenCtxP(state: unknown): unknown {
  return al_bool((!(xaSbHasP(" ?has_gen", al_vec_ref(state, 3n)) === null)));
}

/**
 * Infers element/field types of `vec-ref`/`at`, handling `(tuple T1 ... TN)` constant-index bounds and slot types,
 * rejecting nullable `(? T)` and `pvec` (and non-vec targets on `vec-ref`), plus structs/ADTs/containers.
 */
export function xaGtypEvalVecref(hn: unknown, args_orig: unknown, arg_vals: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  const st0 = al_vec_ref(state, 3n);
  const arg0 = head(args_orig);
  const idx = nth(1n, args_orig);
  const t0 = xaGtypDeref(head(arg_vals), head(dyn));
  if (al_equal(t0, "__err__")) {
    return cons("__err__", dyn);
  } else if (al_truthy(xaGtypIsPvecTypeP(t0))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" does not support pvec (use pvec-ref), got " + xaGtypFmtEval(t0, head(dyn), null)))))));
  } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected non-nullable container, got " + xaGtypFmtEval(t0, head(dyn), null)))))));
  } else if (al_truthy(xaGtypVnP(t0))) {
    if ((al_equal(hn, "vec-ref") && (al_equal(nth(1n, t0), "vec") === null))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-ref expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
      const _b = xaGtypChkVecnIdx(hn, (al_truthy(xaGtypVnInferredP(t0)) ? null : idx), nth(3n, t0), state);
      return cons(xaGtypResolveEval(nth(2n, t0), head(dyn1), null), dyn1);
    }
  } else if ((pairp(t0) && al_equal(head(t0), "g") && al_equal(nth(1n, t0), "tuple"))) {
    const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
    const ts = nth(2n, t0);
    const n = xaListLen(ts);
    if ((numberp(idx) && (!f64p(idx)))) {
      const ridx = ((idx < 0n) ? (n + idx) : idx);
      if (((ridx < 0n) || (ridx >= n))) {
        throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": tuple index " + (al_str(idx) + (" out of bounds for " + (al_str(n) + "-tuple")))))));
      } else {
        return cons(xaGtypResolveEval(nth(ridx, ts), head(dyn1), null), dyn1);
      }
    } else {
      const jr = xaGtypJoinList(ts, dyn1);
      if ((al_equal(head(jr), "__het__") && al_truthy(xaGtypTypeHasEffP(ts)))) {
        return cons(xaGtypMkOr(xaGtypResolveList(ts, head(tail(jr)), null)), tail(jr));
      } else {
        return cons((al_equal(head(jr), "__het__") ? null : head(jr)), tail(jr));
      }
    }
  } else if ((pairp(t0) &&
    al_equal(head(t0), "g") &&
    al_equal(xaListLen(nth(2n, t0)), 1n) &&
    al_equal(nth(1n, t0), "vec"))) {
    const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
    return cons(xaGtypResolveEval(head(nth(2n, t0)), head(dyn1), null), dyn1);
  } else if ((pairp(t0) &&
    al_equal(head(t0), "g") &&
    al_equal(xaListLen(nth(2n, t0)), 1n) &&
    al_equal(nth(1n, t0), "list"))) {
    if (al_equal(hn, "at")) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
      return cons(xaGtypResolveEval(head(nth(2n, t0)), head(dyn1), null), dyn1);
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-ref expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    }
  } else if ((pairp(t0) && al_equal(head(t0), "h"))) {
    if ((al_equal(nth(1n, t0), "vec") || (al_equal(hn, "at") && al_equal(nth(1n, t0), "list")))) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
      return cons(null, dyn1);
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))))));
    }
  } else if ((al_equal(hn, "at") && al_equal(t0, "nil"))) {
    const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
    return cons("nil", dyn1);
  } else if ((al_equal(t0, "vec") || al_truthy(xaGtypVecTpP(t0)))) {
    const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
    return cons(null, dyn1);
  } else if ((pairp(t0) && al_equal(head(t0), "tp"))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + ((al_equal(hn, "at") ? " expected indexable, got " : " expected vec, got ") + xaGtypFmtEval(t0, head(dyn), null)))))));
  } else if ((al_equal(hn, "at") &&
    ((pairp(t0) && al_equal(head(t0), "fn")) ||
      al_truthy(xaGtypNoLenP(t0)) ||
      (al_truthy(xaGtypOrP(t0)) && al_truthy(xaGtypOrNonLenP(nth(1n, t0)))) ||
      (al_truthy(xaGtypNoidxKnownP(t0)) && al_truthy(xaGtypGenCtxP(state)))))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to at expected str, list, vec, typed vec, or slice, got " + xaGtypFmtEval(t0, head(dyn), null)))));
  } else if ((al_equal(hn, "vec-ref") &&
    ((pairp(t0) && al_equal(head(t0), "fn")) ||
      (pairp(t0) &&
        (al_equal(head(t0), "g") || al_equal(head(t0), "m")) &&
        al_truthy(xaStrIn(nth(1n, t0), "map", "pair", "future", "pid"))) ||
      (al_truthy(xaGtypOrP(t0)) && al_truthy(xaGtypOrNonVecP(nth(1n, t0)))) ||
      (stringp(t0) && (!al_truthy(xaTypIsStructP(t0))))))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-ref expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
  } else if ((numberp(idx) && (idx >= 1n))) {
    const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
    const vhit = ((symbolp(arg0) && (!(tail(env) === null))) ? xaAvlGet(al_str(arg0), tail(env)) : null);
    if (((!(vhit === null)) && (idx <= xaListLen(tail(vhit))))) {
      return cons(nth((idx - 1n), tail(vhit)), dyn1);
    } else if ((pairp(t0) && al_equal(head(t0), "g"))) {
      const tm = xaSbGetVal((" ?typmeta:" + nth(1n, t0)), st0);
      if ((tm === null)) {
        return cons(null, dyn1);
      } else if ((nth(3n, tm) === null)) {
        const rawfields = nth(2n, tm);
        if ((idx <= xaListLen(rawfields))) {
          const tmap = xaGtypBindTmap(nth(1n, tm), nth(2n, t0), null);
          return cons(xaGtypRawEval(nth((idx - 1n), rawfields), tmap, st0, null), dyn1);
        } else {
          return cons(null, dyn1);
        }
      } else {
        const tmap = xaGtypBindTmap(nth(1n, tm), nth(2n, t0), null);
        return cons(xaGtypAdtSlotType(nth(2n, tm), idx, tmap, st0), dyn1);
      }
    } else if ((stringp(t0) && al_truthy(xaTypIsStructP(t0)))) {
      const tm = xaSbGetVal((" ?typmeta:" + al_sub(t0, 7n, al_len(t0))), st0);
      if (((!(tm === null)) && (nth(3n, tm) === null) && (idx <= xaListLen(nth(2n, tm))))) {
        return cons(xaGtypRawEval(nth((idx - 1n), nth(2n, tm)), null, st0, null), dyn1);
      } else {
        return cons(xaGtypNormBase(xaTypStField(t0, idx, st0)), dyn1);
      }
    } else {
      return xaGtypEvalVecrefPrim(t0, dyn1);
    }
  } else {
    const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
    return xaGtypEvalVecrefPrim(t0, dyn1);
  }
}

/**
 * Preserves a nominal struct only for a literal, in-bounds data slot and a value compatible with its field.
 * `vec any` carries no nominal type or field information, including for ADTs whose variant is unknown, and is also
 * the result when the field's type has a bottom slot (a phantom type argument) the stored value may fill.
 */
export function xaGtypEvalVecsetStruct(hn: unknown, tp: unknown, name: unknown, targs: unknown, idx: unknown, tidx: unknown, tval: unknown, state: unknown, dyn: unknown): unknown {
  const st0 = al_vec_ref(state, 3n);
  const tm = xaSbGetVal((" ?typmeta:" + name), st0);
  const dyn1 = xaGtypChkArgPairs(hn, [tidx], ["i64"], state, dyn);
  const wide = ["g", "vec", [null]];
  if (((!(tm === null)) &&
    (nth(3n, tm) === null) &&
    numberp(idx) &&
    al_truthy(xaFixnumFits(idx)) &&
    (idx >= 1n) &&
    (idx <= xaListLen(nth(2n, tm))))) {
    const tmap = xaGtypBindTmap(nth(1n, tm), targs, null);
    const expf = xaGtypRawEval(nth((idx - 1n), nth(2n, tm)), tmap, st0, null);
    if (((!(xaGtypDeref(expf, head(dyn1)) === null)) && (xaGtypDeref(tval, head(dyn1)) === null))) {
      return cons(wide, dyn1);
    } else {
      const dyn2 = xaGtypChkArgPairs(hn, [tval], [expf], state, dyn1);
      return cons(
        (al_truthy(xaGtypHasBotP(expf, head(dyn2))) ? wide : xaGtypResolveEval(tp, head(dyn2), null)),
        dyn2
      );
    }
  } else {
    return cons(wide, dyn1);
  }
}

/**
 * Explicit-stack strict-fit check for variable-index tuple updates: ensures `tval` does not rely on gradual `any` or
 * unparameterized container wildcards (`vec`, `list`, `fn`, `(vec any)`, etc.) to satisfy a more specific slot type.
 */
export function xaGtypSlotStrictFitP(stk: unknown, subst: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const pr = head(stk);
    const rem = tail(stk);
    const a = xaGtypDeref(head(pr), subst);
    const b = xaGtypDeref(tail(pr), subst);
    if (((b === null) || al_equal(b, "__err__") || al_equal(a, "__err__"))) {
      return xaGtypSlotStrictFitP(rem, subst);
    } else if ((a === null)) {
      return null;
    } else if ((pairp(a) && al_equal(head(a), "uv"))) {
      return xaGtypSlotStrictFitP(rem, subst);
    } else if ((pairp(b) && al_equal(head(b), "uv"))) {
      return xaGtypSlotStrictFitP(rem, subst);
    } else if ((pairp(a) && al_equal(head(a), "u"))) {
      return xaGtypSlotStrictFitP(cons(cons(nth(1n, a), b), cons(cons(nth(2n, a), b), rem)), subst);
    } else if ((pairp(b) && al_equal(head(b), "u"))) {
      return xaGtypSlotStrictFitP(cons(cons(a, nth(1n, b)), cons(cons(a, nth(2n, b)), rem)), subst);
    } else if ((pairp(b) && al_equal(head(b), "?"))) {
      if (al_equal(a, "nil")) {
        return xaGtypSlotStrictFitP(rem, subst);
      } else if ((pairp(a) && al_equal(head(a), "?"))) {
        return xaGtypSlotStrictFitP(cons(cons(nth(1n, a), nth(1n, b)), rem), subst);
      } else {
        return xaGtypSlotStrictFitP(cons(cons(a, nth(1n, b)), rem), subst);
      }
    } else if ((pairp(a) && al_equal(head(a), "?"))) {
      return null;
    } else if ((stringp(a) &&
      pairp(b) &&
      (al_equal(head(b), "g") || al_equal(head(b), "m") || al_equal(head(b), "fn")))) {
      if ((al_equal(a, "nil") && al_equal(head(b), "g") && al_equal(nth(1n, b), "list"))) {
        return xaGtypSlotStrictFitP(rem, subst);
      } else if ((al_truthy(xaTypIsStructP(a)) &&
        al_equal(head(b), "g") &&
        al_equal(nth(1n, b), "vec") &&
        al_equal(xaListLen(nth(2n, b)), 1n) &&
        (xaGtypDeref(head(nth(2n, b)), subst) === null))) {
        return xaGtypSlotStrictFitP(rem, subst);
      } else {
        return null;
      }
    } else if ((pairp(a) && al_equal(head(a), "h") && pairp(b) && al_equal(head(b), "g"))) {
      if ((al_equal(nth(1n, a), "vec") && al_equal(nth(1n, b), "tuple"))) {
        const lits = xaNthSafe(2n, a);
        const es = nth(2n, b);
        if ((pairp(lits) && al_equal(xaListLen(lits), xaListLen(es)))) {
          return xaGtypSlotStrictFitP(xaGtypPushPairs(lits, es, rem), subst);
        } else {
          return null;
        }
      } else if ((al_equal(nth(1n, a), nth(1n, b)) &&
        al_equal(xaListLen(nth(2n, b)), 1n) &&
        (xaGtypDeref(head(nth(2n, b)), subst) === null))) {
        return xaGtypSlotStrictFitP(rem, subst);
      } else {
        return null;
      }
    } else if ((pairp(a) && al_equal(head(a), "fn") && pairp(b) && al_equal(head(b), "fn"))) {
      if (al_equal(xaListLen(nth(1n, a)), xaListLen(nth(1n, b)))) {
        return xaGtypSlotStrictFitP(cons(cons(nth(2n, a), nth(2n, b)), xaGtypPushPairs(nth(1n, b), nth(1n, a), rem)), subst);
      } else {
        return null;
      }
    } else if ((pairp(a) &&
      pairp(b) &&
      (al_equal(head(a), "g") || al_equal(head(a), "m")) &&
      (al_equal(head(b), "g") || al_equal(head(b), "m")))) {
      if ((al_equal(nth(1n, a), nth(1n, b)) && al_equal(xaListLen(nth(2n, a)), xaListLen(nth(2n, b))))) {
        return xaGtypSlotStrictFitP(xaGtypPushGArgs(nth(1n, a), xaGtypInvMode(nth(1n, a)), nth(2n, a), nth(2n, b), subst, 0n, rem), subst);
      } else if ((al_equal(nth(1n, a), "vec") && al_equal(nth(1n, b), "tuple"))) {
        const lits = xaNthSafe(3n, a);
        const es = nth(2n, b);
        if ((pairp(lits) && al_equal(xaListLen(lits), xaListLen(es)))) {
          return xaGtypSlotStrictFitP(xaGtypPushPairs(lits, es, rem), subst);
        } else {
          return null;
        }
      } else if ((al_equal(nth(1n, a), "tuple") &&
        al_equal(nth(1n, b), "vec") &&
        al_equal(xaListLen(nth(2n, b)), 1n))) {
        return xaGtypSlotStrictFitP(xaGtypPushAllToOne(nth(2n, a), head(nth(2n, b)), rem), subst);
      } else if ((al_equal(nth(1n, a), "pair") &&
        al_equal(xaListLen(nth(2n, a)), 2n) &&
        al_equal(nth(1n, b), "list") &&
        al_equal(xaListLen(nth(2n, b)), 1n))) {
        return xaGtypSlotStrictFitP(cons(cons(nth(0n, nth(2n, a)), nth(0n, nth(2n, b))), cons(cons(nth(1n, nth(2n, a)), b), rem)), subst);
      } else {
        return null;
      }
    } else {
      return xaGtypSlotStrictFitP(rem, subst);
    }
  }
}

/**
 * Non-constant-index `vec-set`/`put` on a tuple: `(t . dyn')` when the value strictly fits every slot type without
 * gradual wildcard downcasting (so no slot can be silently retyped), else `(nil . dyn)` to widen to `(vec any)`.
 */
export function xaGtypFitsAllSlots(ts: unknown, tval: unknown, dyn: unknown): unknown {
  if ((ts === null)) {
    return cons(true, dyn);
  } else if ((xaGtypSlotStrictFitP([cons(tval, head(ts))], head(dyn)) === null)) {
    return cons(null, dyn);
  } else {
    const ur = xaGtypCompatOne(tval, xaGtypBotExp(tval, head(ts), head(dyn)), dyn);
    if (al_truthy(head(ur))) {
      return xaGtypFitsAllSlots(tail(ts), tval, tail(ur));
    } else {
      return cons(null, dyn);
    }
  }
}

/**
 * Types `vec-set`/`put` updates by collection kind, checking parameterized element types and struct fields; an updated
 * element, slot, key or value type keeps its bottom slots filled from the stored value (`xa-gtyp-bot-keep`).
 */
export function xaGtypEvalVecset(hn: unknown, args_orig: unknown, arg_vals: unknown, state: unknown, dyn: unknown): unknown {
  const t0 = xaGtypDeref(nth(0n, arg_vals), head(dyn));
  const idx = nth(1n, args_orig);
  const t1 = nth(1n, arg_vals);
  const tval = nth(2n, arg_vals);
  if (al_equal(t0, "__err__")) {
    return cons("__err__", dyn);
  } else if (al_truthy(xaGtypIsPvecTypeP(t0))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" does not support pvec (use pvec-set), got " + xaGtypFmtEval(t0, head(dyn), null)))))));
  } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected non-nullable container, got " + xaGtypFmtEval(t0, head(dyn), null)))))));
  } else if (al_truthy(xaGtypVnP(t0))) {
    const dyn1 = xaGtypChkArgPairs(hn, [t1], ["i64"], state, dyn);
    const _b = xaGtypChkVecnIdx(hn, (al_truthy(xaGtypVnInferredP(t0)) ? null : idx), nth(3n, t0), state);
    const dyn2 = xaGtypChkArgPairs(hn, [tval], [xaGtypBotExp(tval, nth(2n, t0), head(dyn1))], state, dyn1);
    if ((al_equal(hn, "vec-set") && (al_equal(nth(1n, t0), "vec") === null))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-set expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else {
      return cons(
        xaGtypResolveEval(xaGtypMkVnK(
          nth(1n, t0),
          xaGtypBotKeep(tval, nth(2n, t0), head(dyn2)),
          nth(3n, t0),
          xaNthSafe(4n, t0)
        ), head(dyn2), null),
        dyn2
      );
    }
  } else if ((pairp(t0) && al_equal(head(t0), "g") && al_equal(nth(1n, t0), "tuple"))) {
    const dyn1 = xaGtypChkArgPairs(hn, [t1], ["i64"], state, dyn);
    const ts = nth(2n, t0);
    const n = xaListLen(ts);
    if ((numberp(idx) && (!f64p(idx)))) {
      const ridx = ((idx < 0n) ? (n + idx) : idx);
      if (((ridx < 0n) || (ridx >= n))) {
        throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": tuple index " + (al_str(idx) + (" out of bounds for " + (al_str(n) + "-tuple")))))));
      } else {
        const dyn2 = xaGtypChkArgPairs(hn, [tval], [xaGtypBotExp(tval, nth(ridx, ts), head(dyn1))], state, dyn1);
        return cons(
          xaGtypResolveEval(["g", "tuple", xaGtypBotKeepSlots(ts, tval, ridx, 0n, head(dyn2), null)], head(dyn2), null),
          dyn2
        );
      }
    } else {
      const fr = xaGtypFitsAllSlots(ts, tval, dyn1);
      if (al_truthy(head(fr))) {
        return cons(
          xaGtypResolveEval(["g", "tuple", xaGtypBotKeepSlots(ts, tval, null, 0n, head(tail(fr)), null)], head(tail(fr)), null),
          tail(fr)
        );
      } else {
        return cons(["g", "vec", [null]], dyn1);
      }
    }
  } else if ((pairp(t0) &&
    al_equal(head(t0), "g") &&
    al_equal(xaListLen(nth(2n, t0)), 1n) &&
    al_equal(nth(1n, t0), "vec"))) {
    const dyn2 = xaGtypChkArgPairs(hn, [t1, tval], ["i64", xaGtypBotExp(tval, head(nth(2n, t0)), head(dyn))], state, dyn);
    return cons(["g", "vec", [xaGtypBotKeep(tval, head(nth(2n, t0)), head(dyn2))]], dyn2);
  } else if ((al_equal(t0, "vec") ||
    al_truthy(xaGtypVecTpP(t0)) ||
    (pairp(t0) && al_equal(head(t0), "h") && al_equal(nth(1n, t0), "vec")))) {
    const dyn2 = xaGtypChkArgPairs(hn, [t1], ["i64"], state, dyn);
    return cons((al_truthy(xaGtypVecTpP(t0)) ? ["g", "vec", [null]] : "vec"), dyn2);
  } else if ((pairp(t0) &&
    al_equal(head(t0), "m") &&
    al_equal(nth(1n, t0), "map") &&
    al_equal(xaListLen(nth(2n, t0)), 2n))) {
    if (al_equal(hn, "put")) {
      return xaGtypPutInferredMap(nth(2n, t0), t1, tval, dyn);
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-set expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    }
  } else if ((pairp(t0) &&
    al_equal(head(t0), "g") &&
    al_equal(nth(1n, t0), "map") &&
    al_equal(xaListLen(nth(2n, t0)), 2n))) {
    if (al_equal(hn, "put")) {
      const dyn2 = xaGtypChkArgPairs(hn, [t1, tval], [
        xaGtypBotExp(t1, nth(0n, nth(2n, t0)), head(dyn)),
        xaGtypBotExp(tval, nth(1n, nth(2n, t0)), head(dyn))
      ], state, dyn);
      return cons(
        [
          "g",
          "map",
          [
            xaGtypBotKeep(t1, nth(0n, nth(2n, t0)), head(dyn2)),
            xaGtypBotKeep(tval, nth(1n, nth(2n, t0)), head(dyn2))
          ]
        ],
        dyn2
      );
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-set expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    }
  } else if (al_equal(t0, "map")) {
    if (al_equal(hn, "put")) {
      return cons("map", dyn);
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + ": argument to vec-set expected vec, got map")));
    }
  } else if ((al_equal(t0, "list") ||
    al_equal(t0, "pair") ||
    (pairp(t0) && al_equal(head(t0), "tp")) ||
    (pairp(t0) && al_equal(head(t0), "fn")) ||
    (pairp(t0) && al_equal(head(t0), "h") && al_equal(nth(1n, t0), "list")) ||
    (pairp(t0) &&
      al_equal(head(t0), "g") &&
      al_truthy(xaStrIn(nth(1n, t0), "list", "pair", "future", "pid"))) ||
    (al_truthy(xaGtypOrP(t0)) && al_truthy(xaGtypOrNonVecP(nth(1n, t0)))) ||
    al_truthy(xaGtypScalarStrP(t0)))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + ((al_equal(hn, "put") ? " expected vec/map/packed-vec, got " : " expected vec, got ") + xaGtypFmtEval(t0, head(dyn), null)))))));
  } else if (al_truthy(xaGtypPackedVecStrP(t0))) {
    if (al_equal(hn, "put")) {
      const el = ((al_equal(t0, "f64-vec") || al_equal(t0, "f32-vec")) ? "f64" : "i64");
      const dyn2 = xaGtypChkArgPairs(hn, [t1, tval], ["i64", el], state, dyn);
      return cons(t0, dyn2);
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-set expected vec, got " + t0))));
    }
  } else if ((pairp(t0) && al_equal(head(t0), "g"))) {
    return xaGtypEvalVecsetStruct(hn, t0, nth(1n, t0), nth(2n, t0), idx, t1, tval, state, dyn);
  } else if (al_truthy(xaTypIsStructP(t0))) {
    return xaGtypEvalVecsetStruct(hn, t0, al_sub(t0, 7n, al_len(t0)), null, idx, t1, tval, state, dyn);
  } else {
    return cons((al_equal(hn, "vec-set") ? "vec" : t0), dyn);
  }
}

/** Maps a non-pair, non-vector quoted atom to its static type tag (`nil` for non-fixnum bignums or unknown atoms). */
export function xaGtypQuoteAtomType(x: unknown): unknown {
  if ((x === null)) {
    return "nil";
  } else if (al_eq(x, true)) {
    return "bool";
  } else if (f64p(x)) {
    return "f64";
  } else if (numberp(x)) {
    return xaGtypIntLitType(x);
  } else if (stringp(x)) {
    return "str";
  } else if (symbolp(x)) {
    return "sym";
  } else {
    return null;
  }
}

/**
 * Single-pass zero-frame type inference for a quoted proper list of atoms; returns `'fallback` if any element is
 * compound (`pairp`/`vecp`) or the list is improper.
 */
export function xaGtypQuoteFlatList(cur: unknown, acc: unknown, hasany: unknown, hds: unknown): unknown {
  if ((cur === null)) {
    if (al_equal(acc, "__het__")) {
      if (al_eq(hds, sym("bad"))) {
        return ["h", "list"];
      } else {
        return ["h", "list", reverse(hds)];
      }
    } else if (al_truthy(hasany)) {
      return "list";
    } else {
      return ["g", "list", [acc]];
    }
  } else if ((!pairp(cur))) {
    return sym("fallback");
  } else {
    const el = head(cur);
    if ((pairp(el) || vecp(el))) {
      return sym("fallback");
    } else {
      const t1 = xaGtypQuoteAtomType(el);
      const nhds = (al_eq(hds, sym("bad")) ? sym("bad") : ((t1 === null) ? sym("bad") : (al_truthy(xaStrInListP(t1, hds)) ? hds : cons(t1, hds))));
      if (al_eq(acc, sym("init"))) {
        return xaGtypQuoteFlatList(tail(cur), t1, al_bool((t1 === null)), nhds);
      } else if (al_equal(acc, "__het__")) {
        return xaGtypQuoteFlatList(tail(cur), "__het__", hasany, nhds);
      } else if ((t1 === null)) {
        return xaGtypQuoteFlatList(tail(cur), acc, true, nhds);
      } else if ((acc === null)) {
        return xaGtypQuoteFlatList(tail(cur), t1, true, nhds);
      } else if (al_equal(acc, t1)) {
        return xaGtypQuoteFlatList(tail(cur), acc, hasany, nhds);
      } else if (al_equal(acc, "nil")) {
        return xaGtypQuoteFlatList(tail(cur), xaGtypMkOptK(t1, true), hasany, nhds);
      } else if (al_equal(t1, "nil")) {
        return xaGtypQuoteFlatList(tail(cur), xaGtypMkOptK(acc, true), hasany, nhds);
      } else if ((pairp(acc) && al_equal(head(acc), "?") && al_equal(nth(1n, acc), t1))) {
        return xaGtypQuoteFlatList(tail(cur), acc, hasany, nhds);
      } else {
        return xaGtypQuoteFlatList(tail(cur), "__het__", hasany, nhds);
      }
    }
  }
}

/** Incrementally tracks distinct closed element types for heterogeneous quoted lists up to `xa-gtyp-or-lim`. */
export function xaGtypQuoteAddHds(val: unknown, subst: unknown, hds: unknown, hn: unknown): unknown {
  if (al_eq(hds, sym("bad"))) {
    return cons(sym("bad"), hn);
  } else {
    const d = ((subst === null) ? val : xaGtypDeref(val, subst));
    if ((d === null)) {
      return cons(sym("bad"), hn);
    } else if (al_truthy(xaGtypOrMemberP(d, hds))) {
      return cons(hds, hn);
    } else if ((hn >= xaGtypOrLim())) {
      return cons(sym("bad"), hn);
    } else if (((!stringp(d)) && (xaGtypHetClosedP([d], subst, 0n) === null))) {
      return cons(sym("bad"), hn);
    } else {
      return cons(cons(d, hds), al_wrap((hn + 1n)));
    }
  }
}

/** One incremental join step matching `xa-gtyp-join-list-loop` for a quoted proper list element; returns `(nacc nhasany ndyn)`. */
export function xaGtypQuoteJoin1(acc: unknown, hasany: unknown, val: unknown, dyn: unknown): unknown {
  const subst = head(dyn);
  const d2 = xaGtypStripVecTp(xaGtypDeref(val, subst));
  if (al_eq(acc, sym("init"))) {
    return [d2, al_bool((d2 === null)), dyn];
  } else if (al_equal(acc, "__het__")) {
    return ["__het__", hasany, dyn];
  } else if (al_equal(d2, "__err__")) {
    return [acc, hasany, dyn];
  } else if (al_equal(acc, "__err__")) {
    return [d2, hasany, dyn];
  } else if ((d2 === null)) {
    return [acc, true, dyn];
  } else if ((acc === null)) {
    return [d2, true, dyn];
  } else {
    const d1 = xaGtypStripVecTp(xaGtypDeref(acc, subst));
    if ((al_equal(d1, "nil") && al_equal(d2, "nil"))) {
      return ["nil", hasany, dyn];
    } else if (al_equal(d1, "nil")) {
      return [xaGtypMkOptK(d2, true), hasany, dyn];
    } else if (al_equal(d2, "nil")) {
      return [xaGtypMkOptK(d1, true), hasany, dyn];
    } else if ((((pairp(d1) && al_equal(head(d1), "uv")) || (pairp(d2) && al_equal(head(d2), "uv"))) &&
      (!(al_equal(d1, d2))))) {
      return [d1, true, dyn];
    } else if (al_equal(d1, d2)) {
      return [d1, hasany, dyn];
    } else {
      const ur = xaGtypUnifyOne(d1, d2, dyn);
      if (al_truthy(head(ur))) {
        const dyn1 = tail(ur);
        return [xaGtypResolveEval(d2, head(dyn1), null), hasany, dyn1];
      } else {
        const ur2 = xaGtypUnifyOne(d2, d1, dyn);
        if (al_truthy(head(ur2))) {
          const dyn1 = tail(ur2);
          return [xaGtypResolveEval(d1, head(dyn1), null), hasany, dyn1];
        } else if ((al_truthy(xaGtypIsListLikeP(d1)) && al_truthy(xaGtypIsListLikeP(d2)))) {
          return ["list", hasany, dyn];
        } else if ((al_truthy(xaGtypIsVecLikeP(d1)) && al_truthy(xaGtypIsVecLikeP(d2)))) {
          return ["vec", hasany, dyn];
        } else if ((al_truthy(xaGtypTypedPidsP(d1)) && al_truthy(xaGtypTypedPidsP(d2)))) {
          return [xaGtypMkOr([d1, d2]), hasany, dyn];
        } else {
          return ["__het__", hasany, dyn];
        }
      }
    }
  }
}

/**
 * Explicit-stack type evaluator for quoted data literals (`'(...)`, `#(...)`, dotted pairs, atoms),
 * inferring parameterized `(list T)`/`(vec T)`/`(pair A B)` or heterogeneous `("h" C)` types with exact vector slots.
 */
export function xaGtypQuoteEval(qv: unknown, kstk: unknown, dyn: unknown): unknown {
  if ((qv === null)) {
    return xaGtypQuoteCont("nil", kstk, dyn);
  } else if (al_eq(qv, true)) {
    return xaGtypQuoteCont("bool", kstk, dyn);
  } else if (f64p(qv)) {
    return xaGtypQuoteCont("f64", kstk, dyn);
  } else if (numberp(qv)) {
    return xaGtypQuoteCont(xaGtypIntLitType(qv), kstk, dyn);
  } else if (stringp(qv)) {
    return xaGtypQuoteCont("str", kstk, dyn);
  } else if (symbolp(qv)) {
    return xaGtypQuoteCont("sym", kstk, dyn);
  } else if (pairp(qv)) {
    if ((symbolp(head(qv)) && al_equal(al_str(head(qv)), "__xa_vec_lit"))) {
      const elems = tail(qv);
      if ((elems === null)) {
        const gid = tail(dyn);
        return xaGtypQuoteCont(["g", "vec", [["uv", gid]], sym("empty")], kstk, cons(head(dyn), (gid + 1n)));
      } else {
        return xaGtypQuoteEval(head(elems), cons([0n, "vec", null, tail(elems)], kstk), dyn);
      }
    } else {
      const flat = xaGtypQuoteFlatList(qv, sym("init"), null, null);
      if ((!(al_eq(flat, sym("fallback"))))) {
        return xaGtypQuoteCont(flat, kstk, dyn);
      } else if (al_truthy(xaProperListP(qv))) {
        return xaGtypQuoteEval(head(qv), cons([3n, sym("init"), null, null, 0n, tail(qv)], kstk), dyn);
      } else {
        return xaGtypQuoteEval(head(qv), cons([1n, tail(qv)], kstk), dyn);
      }
    }
  } else if (vecp(qv)) {
    return xaGtypQuoteCont("vec", kstk, dyn);
  } else {
    return xaGtypQuoteCont(null, kstk, dyn);
  }
}

/**
 * Lazily tracks up to `xa-gtyp-or-lim` distinct element types of a quoted list without calling `xa-gtyp-het-closed-p`
 * until a conflict actually produces `"__het__"`.
 */
export function xaGtypQuoteAddHdsRaw(val: unknown, subst: unknown, hds: unknown, hn: unknown): unknown {
  if (al_eq(hds, sym("bad"))) {
    return cons(sym("bad"), hn);
  } else {
    const d = xaGtypDeref(val, subst);
    if ((d === null)) {
      return cons(sym("bad"), hn);
    } else if (al_truthy(xaGtypOrMemberP(d, hds))) {
      return cons(hds, hn);
    } else if ((hn >= xaGtypOrLim())) {
      return cons(sym("bad"), hn);
    } else {
      return cons(cons(d, hds), al_wrap((hn + 1n)));
    }
  }
}

/** Validates every lazily collected distinct element type with `xa-gtyp-het-closed-p` once a quoted list turns `"__het__"`. */
export function xaGtypQuoteCloseHds(xs: unknown, subst: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((xaGtypHetClosedP([head(xs)], subst, 0n) === null)) {
    return null;
  } else {
    return xaGtypQuoteCloseHds(tail(xs), subst);
  }
}

/** Continuation step for `xa-gtyp-quote-eval` joining quoted list/vector elements and assembling pair types. */
export function xaGtypQuoteCont(val: unknown, kstk: unknown, dyn: unknown): unknown {
  if ((kstk === null)) {
    return cons(val, dyn);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 3n)) {
      const acc = nth(1n, fr);
      const hasany = nth(2n, fr);
      const hds = nth(3n, fr);
      const hn = nth(4n, fr);
      const todo = nth(5n, fr);
      const sval = (
        (al_eq(acc, sym("init")) || al_equal(acc, "__het__") || (val === null))
          ? null
          : xaGtypStripVecTp(val)
      );
      if (((!(sval === null)) && al_equal(sval, acc))) {
        const hr = (
          (al_eq(hds, sym("bad")) || al_truthy(xaGtypOrMemberP(val, hds)))
            ? cons(hds, hn)
            : xaGtypQuoteAddHdsRaw(val, head(dyn), hds, hn)
        );
        const nhds = head(hr);
        const nhn = tail(hr);
        if ((todo === null)) {
          return xaGtypQuoteCont((al_equal(acc, "__err__") ? ["g", "list", [["uv", tail(dyn)]]] : ((al_truthy(hasany) || (acc === null)) ? "list" : ["g", "list", [acc]])), rem, (al_equal(acc, "__err__") ? cons(head(dyn), (tail(dyn) + 1n)) : dyn));
        } else {
          return xaGtypQuoteEval(head(todo), cons([3n, acc, hasany, nhds, nhn, tail(todo)], rem), dyn);
        }
      } else {
        const wasHet = al_equal(acc, "__het__");
        const jr = xaGtypQuoteJoin1(acc, hasany, val, dyn);
        const nacc = nth(0n, jr);
        const nhasany = nth(1n, jr);
        const dyn1 = nth(2n, jr);
        const hr = (
          al_equal(nacc, "__het__")
            ? (() => {
              const h0 = (
                (al_truthy(wasHet) || al_eq(hds, sym("bad")) || al_truthy(xaGtypQuoteCloseHds(hds, head(dyn1))))
                  ? hds
                  : sym("bad")
              );
              return xaGtypQuoteAddHds(val, head(dyn1), h0, hn);
            })()
            : xaGtypQuoteAddHdsRaw(val, head(dyn1), hds, hn)
        );
        const nhds = head(hr);
        const nhn = tail(hr);
        if ((al_equal(nacc, "__het__") && al_eq(nhds, sym("bad")))) {
          return xaGtypQuoteCont(["h", "list"], rem, dyn1);
        } else if ((todo === null)) {
          if (al_equal(nacc, "__het__")) {
            return xaGtypQuoteCont(["h", "list", reverse(nhds)], rem, dyn1);
          } else if (al_equal(nacc, "__err__")) {
            const gid = tail(dyn1);
            return xaGtypQuoteCont(["g", "list", [["uv", gid]]], rem, cons(head(dyn1), (gid + 1n)));
          } else if ((al_truthy(nhasany) || (nacc === null))) {
            return xaGtypQuoteCont("list", rem, dyn1);
          } else {
            return xaGtypQuoteCont(["g", "list", [nacc]], rem, dyn1);
          }
        } else {
          return xaGtypQuoteEval(head(todo), cons([3n, nacc, nhasany, nhds, nhn, tail(todo)], rem), dyn1);
        }
      }
    } else if (al_equal(kind, 0n)) {
      const ctor = nth(1n, fr);
      const ndone = cons(val, nth(2n, fr));
      const todo = nth(3n, fr);
      if ((todo === null)) {
        const elems = reverse(ndone);
        const jr = xaGtypJoinList(elems, dyn);
        const jt = head(jr);
        const dyn1 = tail(jr);
        if (al_equal(jt, "__het__")) {
          return xaGtypQuoteCont((al_equal(ctor, "vec") ? ["h", ctor, elems] : xaGtypMkHetList(elems, head(dyn1))), rem, dyn1);
        } else if (al_equal(jt, "__err__")) {
          const gid = tail(dyn1);
          return xaGtypQuoteCont((al_equal(ctor, "vec") ? ["g", ctor, [["uv", gid]], elems] : ["g", ctor, [["uv", gid]]]), rem, cons(head(dyn1), (gid + 1n)));
        } else if ((jt === null)) {
          return xaGtypQuoteCont((al_equal(ctor, "vec") ? ["g", ctor, [null], elems] : ctor), rem, dyn1);
        } else {
          return xaGtypQuoteCont((al_equal(ctor, "vec") ? ["g", ctor, [jt], elems] : ["g", ctor, [jt]]), rem, dyn1);
        }
      } else {
        return xaGtypQuoteEval(head(todo), cons([0n, ctor, ndone, tail(todo)], rem), dyn);
      }
    } else if (al_equal(kind, 1n)) {
      return xaGtypQuoteEval(nth(1n, fr), cons([2n, val], rem), dyn);
    } else {
      return xaGtypQuoteCont(["g", "pair", [nth(1n, fr), val]], rem, dyn);
    }
  }
}

/** Predicate returning `t` when every element in a raw parameter type list is `nil` (unannotated). */
export function xaGtypAllNilP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!(head(xs) === null))) {
    return null;
  } else {
    return xaGtypAllNilP(tail(xs));
  }
}

/** Tests whether a recorded `" ?gfn:"` raw signature has no declared parameter or return type annotations. */
export function xaGtypRawsigUntypedP(ghit: unknown): unknown {
  return ((ghit === null) ? true : ((tail(ghit) === null) ? xaGtypAllNilP(head(ghit)) : null));
}

/** Erases a freshly allocated unification variable `("uv" gid)` to `nil` (`any`) when it remained unconstrained. */
export function xaGtypOwnUvOrNil(rt: unknown, gid: unknown): unknown {
  if ((pairp(rt) && al_equal(head(rt), "uv") && al_equal(nth(1n, rt), gid))) {
    return null;
  } else {
    return rt;
  }
}

/**
 * Unifies each `append` argument against `("g" "list" (elem-uv))`, returning `(nil . dyn)` on element mismatch
 * or heterogeneous list input.
 */
export function xaGtypEvalAppendLoop(xs: unknown, elemUv: unknown, dyn: unknown): unknown {
  if ((xs === null)) {
    return cons(true, dyn);
  } else {
    const a0 = head(xs);
    const d0 = xaGtypDeref(a0, head(dyn));
    if ((pairp(d0) && al_equal(head(d0), "h"))) {
      return cons(null, dyn);
    } else {
      const ur = xaGtypUnifyOne(a0, ["g", "list", [elemUv]], dyn);
      if (al_truthy(head(ur))) {
        return xaGtypEvalAppendLoop(tail(xs), elemUv, tail(ur));
      } else {
        return cons(null, dyn);
      }
    }
  }
}

/**
 * Infers the result type of `(append ...)`, returning `("g" "list" (T))` when homogeneous, `"list"` if
 * unconstrained, or `("h" "list")` when operand element types conflict.
 */
export function xaGtypEvalAppend(arg_vals: unknown, dyn: unknown): unknown {
  if ((arg_vals === null)) {
    return cons(null, dyn);
  } else {
    const gid = tail(dyn);
    const uv = ["uv", gid];
    const dyn1 = cons(head(dyn), (gid + 1n));
    const res = xaGtypEvalAppendLoop(arg_vals, uv, dyn1);
    if ((head(res) === null)) {
      return cons(["h", "list"], dyn);
    } else {
      const dyn2 = tail(res);
      const rt = xaGtypResolveEval(uv, head(dyn2), null);
      if (((rt === null) || (xaGtypOwnUvOrNil(rt, gid) === null))) {
        return cons("list", dyn2);
      } else {
        return cons(["g", "list", [rt]], dyn2);
      }
    }
  }
}

export function xaGtypNonPairLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const t0 = head(stk);
    const rem = tail(stk);
    if (((t0 === null) ||
      al_equal(t0, "__err__") ||
      al_equal(t0, "nil") ||
      al_equal(t0, "pair") ||
      al_equal(t0, "list"))) {
      return null;
    } else if ((pairp(t0) && al_equal(head(t0), "uv"))) {
      return null;
    } else if ((pairp(t0) && al_equal(head(t0), "?") && pairp(tail(t0)))) {
      return xaGtypNonPairLoop(cons(nth(1n, t0), rem));
    } else if ((pairp(t0) && al_equal(head(t0), "h"))) {
      if ((al_equal(nth(1n, t0), "list") || al_equal(nth(1n, t0), "pair"))) {
        return null;
      } else {
        return xaGtypNonPairLoop(rem);
      }
    } else if ((pairp(t0) && al_equal(head(t0), "g"))) {
      if ((al_equal(nth(1n, t0), "list") || al_equal(nth(1n, t0), "pair"))) {
        return null;
      } else {
        return xaGtypNonPairLoop(rem);
      }
    } else if ((pairp(t0) && al_equal(head(t0), "u"))) {
      return xaGtypNonPairLoop(cons(nth(1n, t0), cons(nth(2n, t0), rem)));
    } else if (al_truthy(xaGtypOrP(t0))) {
      if (al_truthy(xaGtypNonPairAnyP(nth(1n, t0)))) {
        return true;
      } else {
        return xaGtypNonPairLoop(rem);
      }
    } else {
      return xaGtypNonPairLoop(rem);
    }
  }
}

/**
 * Tests whether any member of a closed union is statically known not to be a pair or list, so an
 * un-narrowed union never reaches `car` / `cdr`.
 */
export function xaGtypNonPairAnyP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if (al_truthy(xaGtypNonPairP(head(ms)))) {
    return true;
  } else {
    return xaGtypNonPairAnyP(tail(ms));
  }
}

/** Tests whether a dereferenced generic type term is statically known not to be a pair or list. */
export function xaGtypNonPairP(t0: unknown): unknown {
  return xaGtypNonPairLoop([t0]);
}

/** Unwraps outer `("?" ...)` nullable wrappers through `subst`, returning `(inner . was-opt-p)`. */
export function xaGtypUnwrapOptLoop(t0: unknown, subst: unknown, optp: unknown): unknown {
  const d = xaGtypDeref(t0, subst);
  if ((pairp(d) && al_equal(head(d), "?") && pairp(tail(d)))) {
    return xaGtypUnwrapOptLoop(nth(1n, d), subst, true);
  } else {
    return cons(d, optp);
  }
}

/** Wraps a `car`/`cdr`/`cadr`/`cddr` element type with `nil` when its pair/list receiver was nullable (`optp`). */
export function xaGtypOptRes(res: unknown, optp: unknown, subst: unknown): unknown {
  if (al_truthy(optp)) {
    return xaGtypJoinNilWith(xaGtypDeref(res, subst), true);
  } else {
    return res;
  }
}

/** Tail-recursive explicit-stack helper testing whether any branch of a union/type term is statically non-numeric. */
export function xaGtypNonNumLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const t0 = head(stk);
    const rem = tail(stk);
    if (((t0 === null) ||
      al_equal(t0, "__err__") ||
      al_equal(t0, "i64") ||
      al_equal(t0, "f64") ||
      al_equal(t0, "int") ||
      al_equal(t0, "num"))) {
      return xaGtypNonNumLoop(rem);
    } else if ((pairp(t0) && al_equal(head(t0), "uv"))) {
      return xaGtypNonNumLoop(rem);
    } else if ((pairp(t0) && al_equal(head(t0), "u"))) {
      return xaGtypNonNumLoop(cons(nth(1n, t0), cons(nth(2n, t0), rem)));
    } else if (al_truthy(xaGtypOrP(t0))) {
      if (al_truthy(xaGtypNonNumAllP(nth(1n, t0)))) {
        return true;
      } else {
        return xaGtypNonNumLoop(rem);
      }
    } else {
      return true;
    }
  }
}

/**
 * Tests whether any member of a closed union is statically known to be non-numeric, so an un-narrowed
 * union never reaches an arithmetic builtin.
 */
export function xaGtypNonNumAllP(ms: unknown): unknown {
  if ((ms === null)) {
    return null;
  } else if (al_truthy(xaGtypNonNumP(head(ms)))) {
    return true;
  } else {
    return xaGtypNonNumAllP(tail(ms));
  }
}

/** Tests whether a dereferenced generic type term is statically known to be non-numeric. */
export function xaGtypNonNumP(t0: unknown): unknown {
  return xaGtypNonNumLoop([t0]);
}

/** Rejects any known non-numeric argument (including rigid `"tp"` vars) to `+`/`-`/`*`/`/`/`<`/`<=`/`>`/`>=`. */
export function xaGtypChkNumArgs(hn: unknown, args: unknown, state: unknown, dyn: unknown): unknown {
  if ((args === null)) {
    return dyn;
  } else {
    const t0 = xaGtypDeref(head(args), head(dyn));
    if (al_truthy(xaGtypNonNumP(t0))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected numeric, got " + xaGtypFmtEval(t0, head(dyn), null)))))));
    } else {
      return xaGtypChkNumArgs(hn, tail(args), state, dyn);
    }
  }
}

/**
 * Least upper bound of two numeric scalar result types; `i64` and `f64` keep their legacy `f64` join (f64
 * wins on `+`/`-`/`*`/`/`), while any `int`/`num` operand mixed with `f64` widens to the exact-or-float `num`.
 */
export function xaGtypNumResJoin(a: unknown, b: unknown): unknown {
  if (al_equal(a, b)) {
    return a;
  } else if (al_truthy(xaGtypNumWidenOkP(a, b))) {
    return b;
  } else if (al_truthy(xaGtypNumWidenOkP(b, a))) {
    return a;
  } else if (((al_equal(a, "i64") && al_equal(b, "f64")) || (al_equal(a, "f64") && al_equal(b, "i64")))) {
    return "f64";
  } else {
    return "num";
  }
}

/**
 * Infers the numeric result type by folding `xa-gtyp-num-res-join` over the argument types, starting from the
 * carried accumulator (`"i64"` for an empty argument list); any non-numeric argument makes the result gradual.
 */
export function xaGtypNumResType(args: unknown, subst: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return acc;
  } else {
    const t0 = xaGtypDeref(head(args), subst);
    if (al_truthy(xaGtypNumBaseP(t0))) {
      return xaGtypNumResType(tail(args), subst, xaGtypNumResJoin(acc, t0));
    } else {
      return null;
    }
  }
}

/** Identifies stdlib helpers with built-in polymorphic signatures, avoiding unrelated name comparisons. */
export function xaGtypStdPolyP(hn: unknown): unknown {
  if ((al_len(hn) < 5n)) {
    return null;
  } else {
    switch (al_at(hn, 0n)) {
      case 112n:
      {
        return xaStrIn(hn, "pvec-empty", "pvecp", "pvec-len", "pvec-ref", "pvec-set", "pvec-push", "pvec-get-or");
      }
      case 109n:
      {
        return al_equal(hn, "map-get-or");
      }
      case 103n:
      {
        return al_equal(hn, "get-or");
      }
      case 118n:
      {
        return al_equal(hn, "vec-get-or");
      }
      case 108n:
      {
        return al_equal(hn, "list-head-or");
      }
      case 116n:
      {
        return al_equal(hn, "try-parse-lisp");
      }
      default:
      {
        return null;
      }
    }
  }
}

/**
 * Helper for `*-get-or` / `list-head-or`: checks whether container `t0` had a concrete element type (or was an
 * empty literal `nil` / fresh-uv container) vs a gradual `any`/bare/container-of-`any` whose return stays `any`.
 */
export function xaGtypGetorElemAnyP(t0: unknown, uv: unknown, subst0: unknown, subst1: unknown): unknown {
  const d1 = xaGtypDeref(uv, subst1);
  return (
    pairp(d1) &&
    (
      al_equal(head(d1), "uv") &&
      (
        al_equal(nth(1n, d1), nth(1n, uv)) &&
        (
          al_bool((!(al_equal(t0, "nil")))) &&
          al_bool((!(pairp(t0) &&
            al_equal(head(t0), "g") &&
            pairp(nth(2n, t0)) &&
            al_truthy((() => {
              const e0 = xaGtypDeref(head(nth(2n, t0)), subst0);
              return (pairp(e0) && al_equal(head(e0), "uv"));
            })()))))
        )
      )
    )
  );
}

/**
 * Checks the fallback argument of `*-get-or` / `list-head-or` against container element type `ev`:
 * a `nil` fallback yields nullable `(? ev)` (via `xa-gtyp-join-nil-with`), while any other fallback
 * must unify with `ev` (preserving type-mismatch diagnostics), and the result keeps `ev` with its bottom slots
 * filled from the fallback (`xa-gtyp-bot-keep`), which the call returns when the element is missing.
 */
export function xaGtypChkGetorDef(hn: unknown, tdef: unknown, ev: unknown, ownGid: unknown, state: unknown, dyn: unknown): unknown {
  const ddef = xaGtypDeref(tdef, head(dyn));
  const dev = ((ev === null) ? null : xaGtypDeref(ev, head(dyn)));
  if ((al_equal(ddef, "nil") && (!(dev === null)) && (!(pairp(dev) && al_equal(head(dev), "uv"))))) {
    return cons(xaGtypJoinNilWith(xaGtypResolveEval(dev, head(dyn), null), true), dyn);
  } else {
    const dyn2 = xaGtypChkArgPairs(hn, [tdef], [xaGtypBotExp(tdef, ev, head(dyn))], state, dyn);
    const rt = ((ev === null) ? null : xaGtypBotKeep(tdef, ev, head(dyn2)));
    return cons(((ownGid === null) ? rt : xaGtypOwnUvOrNil(rt, ownGid)), dyn2);
  }
}

/**
 * Types an in-bounds constant-index tuple `vec-get-or` as the exact slot type `tk`: the exact-length tuple guard means
 * the default is never returned, but a non-`nil` default must still be compatible with `tk` (else a type error).
 */
export function xaGtypTupleGetorSlot(hn: unknown, tdef: unknown, tk: unknown, state: unknown, dyn: unknown): unknown {
  if (al_equal(xaGtypDeref(tdef, head(dyn)), "nil")) {
    return cons(xaGtypResolveEval(tk, head(dyn), null), dyn);
  } else {
    const dyn2 = xaGtypChkArgPairs(hn, [tdef], [tk], state, dyn);
    return cons(xaGtypResolveEval(tk, head(dyn2), null), dyn2);
  }
}

/**
 * Polymorphic type inference and checking for embedded stdlib container helpers (`pvec-*`, `*-get-or`,
 * `list-head-or`, `try-parse-lisp`) when not shadowed by user code.
 */
export function xaGtypEvalStdPoly(hn: unknown, argc: unknown, args_orig: unknown, arg_vals: unknown, state: unknown, dyn: unknown): unknown {
  if ((al_equal(hn, "pvec-empty") && al_equal(argc, 0n))) {
    const gid = tail(dyn);
    return cons(["g", "pvec", [["uv", gid]]], cons(head(dyn), (gid + 1n)));
  } else if ((al_equal(hn, "pvecp") && al_equal(argc, 1n))) {
    return cons("bool", dyn);
  } else if ((al_equal(hn, "pvec-len") && al_equal(argc, 1n))) {
    const gid = tail(dyn);
    const uv = ["uv", gid];
    const __th_1 = cons(head(dyn), (gid + 1n));
    const __th_2 = xaGtypChkArgPairs(hn, arg_vals, [["g", "pvec", [uv]]], state, __th_1);
    return cons("i64", __th_2);
  } else if ((al_equal(hn, "pvec-push") && al_equal(argc, 2n))) {
    const gid = tail(dyn);
    const uv = ["uv", gid];
    const pexp = ["g", "pvec", [uv]];
    const dyn1 = cons(head(dyn), (gid + 1n));
    const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [pexp, uv], state, dyn1);
    return cons(xaGtypResolveEval(pexp, head(dyn2), null), dyn2);
  } else if ((al_equal(hn, "pvec-ref") && al_equal(argc, 2n))) {
    const gid = tail(dyn);
    const uv = ["uv", gid];
    const pexp = ["g", "pvec", [uv]];
    const dyn1 = cons(head(dyn), (gid + 1n));
    const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [pexp, "i64"], state, dyn1);
    const rt = xaGtypResolveEval(uv, head(dyn2), null);
    return cons(xaGtypOwnUvOrNil(rt, gid), dyn2);
  } else if ((al_equal(hn, "pvec-set") && al_equal(argc, 3n))) {
    const gid = tail(dyn);
    const uv = ["uv", gid];
    const pexp = ["g", "pvec", [uv]];
    const dyn1 = cons(head(dyn), (gid + 1n));
    const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [pexp, "i64", uv], state, dyn1);
    return cons(xaGtypResolveEval(pexp, head(dyn2), null), dyn2);
  } else if (((al_equal(hn, "map-get-or") || al_equal(hn, "get-or")) && al_equal(argc, 3n))) {
    const tm = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if ((pairp(tm) &&
      (al_equal(head(tm), "m") || al_equal(head(tm), "g")) &&
      al_equal(nth(1n, tm), "map") &&
      al_equal(xaListLen(nth(2n, tm)), 2n))) {
      const mk0 = xaGtypDeref(nth(0n, nth(2n, tm)), head(dyn));
      const mv0 = xaGtypDeref(nth(1n, nth(2n, tm)), head(dyn));
      const ek = (al_equal(mk0, "__het__") ? null : mk0);
      const ev = (al_equal(mv0, "__het__") ? null : mv0);
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], [ek], state, dyn);
      return xaGtypChkGetorDef(hn, nth(2n, arg_vals), ev, null, state, dyn1);
    } else {
      const gid = tail(dyn);
      const uk = ["uv", gid];
      const uv = ["uv", (gid + 1n)];
      const mexp = ["g", "map", [uk, uv]];
      const dyn1 = cons(head(dyn), (gid + 2n));
      const dyn1a = xaGtypChkArgPairs(hn, [nth(0n, arg_vals), nth(1n, arg_vals)], [mexp, uk], state, dyn1);
      if (al_truthy(xaGtypGetorElemAnyP(tm, uv, head(dyn), head(dyn1a)))) {
        return cons(null, dyn1a);
      } else {
        return xaGtypChkGetorDef(hn, nth(2n, arg_vals), uv, (gid + 1n), state, dyn1a);
      }
    }
  } else if ((al_equal(hn, "vec-get-or") && al_equal(argc, 3n))) {
    const t0 = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if ((pairp(t0) && al_equal(head(t0), "g") && al_equal(nth(1n, t0), "tuple"))) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
      const ts = nth(2n, t0);
      const n = xaListLen(ts);
      const idx = nth(1n, args_orig);
      const tdef = nth(2n, arg_vals);
      if ((numberp(idx) && (!f64p(idx)))) {
        const ridx = ((idx < 0n) ? (n + idx) : idx);
        if (((ridx < 0n) || (ridx >= n))) {
          return cons(xaGtypResolveEval(tdef, head(dyn1), null), dyn1);
        } else {
          return xaGtypTupleGetorSlot(hn, tdef, nth(ridx, ts), state, dyn1);
        }
      } else {
        return cons(null, dyn1);
      }
    } else {
      const gid = tail(dyn);
      const uv = ["uv", gid];
      const vexp = ["g", "vec", [uv]];
      const dyn1 = cons(head(dyn), (gid + 1n));
      const dyn1a = xaGtypChkArgPairs(hn, [nth(0n, arg_vals), nth(1n, arg_vals)], [vexp, "i64"], state, dyn1);
      if (al_truthy(xaGtypGetorElemAnyP(t0, uv, head(dyn), head(dyn1a)))) {
        return cons(null, dyn1a);
      } else {
        return xaGtypChkGetorDef(hn, nth(2n, arg_vals), uv, gid, state, dyn1a);
      }
    }
  } else if ((al_equal(hn, "pvec-get-or") && al_equal(argc, 3n))) {
    const t0 = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    const gid = tail(dyn);
    const uv = ["uv", gid];
    const pexp = ["g", "pvec", [uv]];
    const dyn1 = cons(head(dyn), (gid + 1n));
    const dyn1a = xaGtypChkArgPairs(hn, [nth(0n, arg_vals), nth(1n, arg_vals)], [pexp, "i64"], state, dyn1);
    if (al_truthy(xaGtypGetorElemAnyP(t0, uv, head(dyn), head(dyn1a)))) {
      return cons(null, dyn1a);
    } else {
      return xaGtypChkGetorDef(hn, nth(2n, arg_vals), uv, gid, state, dyn1a);
    }
  } else if ((al_equal(hn, "list-head-or") && al_equal(argc, 2n))) {
    const t0 = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if ((pairp(t0) &&
      al_equal(head(t0), "g") &&
      al_equal(nth(1n, t0), "pair") &&
      al_equal(xaListLen(nth(2n, t0)), 2n))) {
      return xaGtypChkGetorDef(hn, nth(1n, arg_vals), nth(0n, nth(2n, t0)), null, state, dyn);
    } else {
      const gid = tail(dyn);
      const uv = ["uv", gid];
      const lexp = ["g", "list", [uv]];
      const dyn1 = cons(head(dyn), (gid + 1n));
      const dyn1a = xaGtypChkArgPairs(hn, [nth(0n, arg_vals)], [lexp], state, dyn1);
      if (al_truthy(xaGtypGetorElemAnyP(t0, uv, head(dyn), head(dyn1a)))) {
        return cons(null, dyn1a);
      } else {
        return xaGtypChkGetorDef(hn, nth(1n, arg_vals), uv, gid, state, dyn1a);
      }
    }
  } else if ((al_equal(hn, "try-parse-lisp") && al_equal(argc, 1n))) {
    const dyn1 = xaGtypChkArgPairs(hn, arg_vals, ["str"], state, dyn);
    return cons("vec", dyn1);
  } else {
    return cons(null, dyn);
  }
}

/** Tests whether an AST expression is a literal empty list (`nil`, `'()`, or `(list)`). */
export function xaGtypLitNilP(e: unknown): unknown {
  return (
    al_bool((e === null)) ||
    (
      (
        pairp(e) &&
        (al_equal(head(e), sym("quote")) && (pairp(tail(e)) && al_bool((nth(1n, e) === null))))
      ) ||
      (pairp(e) && (al_equal(head(e), sym("list")) && al_bool((tail(e) === null))))
    )
  );
}

/** Tests whether every member of a closed union is a pid (bare or typed), so `send` / `monitor` accept it. */
export function xaGtypAllPidP(ms: unknown): unknown {
  if ((ms === null)) {
    return true;
  } else if ((al_equal(head(ms), "pid") ||
    (pairp(head(ms)) && al_equal(head(head(ms)), "g") && al_equal(nth(1n, head(ms)), "pid")))) {
    return xaGtypAllPidP(tail(ms));
  } else {
    return null;
  }
}

/** Checks a sent message against the message type of every typed pid member of a union target. */
export function xaGtypSendOrMsg(ms: unknown, msg: unknown, state: unknown, dyn: unknown): unknown {
  if ((ms === null)) {
    return dyn;
  } else if ((pairp(head(ms)) &&
    al_equal(head(head(ms)), "g") &&
    al_equal(nth(1n, head(ms)), "pid") &&
    al_equal(xaListLen(nth(2n, head(ms))), 1n))) {
    return xaGtypSendOrMsg(tail(ms), msg, state, xaGtypChkArgPairs("send", [msg], [head(nth(2n, head(ms)))], state, dyn));
  } else {
    return xaGtypSendOrMsg(tail(ms), msg, state, dyn);
  }
}

/**
 * Polymorphic type inference and checking for built-in length, list, pair, and map primitives (`vec-len`, `len`,
 * `list`, `cons`, `car`/`cdr`/`cadr`/`cddr`, `nth`/`elt`, `reverse`, `append`, `make-map`/`map-*`); returns `nil` if unhandled.
 */
export function xaGtypEvalBiPoly(hn: unknown, argc: unknown, args_orig: unknown, arg_vals: unknown, state: unknown, dyn: unknown): unknown {
  if ((al_equal(hn, "vec-len") && al_equal(argc, 1n))) {
    const t0 = xaGtypDeref(head(arg_vals), head(dyn));
    if ((pairp(t0) && al_equal(head(t0), "?"))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-len expected non-nullable vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else if (al_truthy(xaGtypIsPvecTypeP(t0))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-len expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else if ((al_truthy(xaGtypNoLenP(t0)) ||
      (al_truthy(xaGtypOrP(t0)) && al_truthy(xaGtypOrNonVecP(nth(1n, t0)))))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-len expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else if ((al_truthy(xaGtypVecTpP(t0)) ||
      al_equal(t0, "__err__") ||
      (pairp(t0) &&
        al_equal(head(t0), "g") &&
        (!(al_truthy(xaStrIn(nth(1n, t0), "list", "pair", "map", "pvec", "future", "pid"))))))) {
      return cons("i64", dyn);
    } else if ((pairp(t0) && al_equal(head(t0), "tp"))) {
      const dyn1 = xaGtypChkArgPairs(hn, arg_vals, ["vec"], state, dyn);
      return cons("i64", dyn1);
    } else if ((al_truthy(xaGtypNonvecKnownP(t0)) && al_truthy(xaGtypGenCtxP(state)))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to vec-len expected vec, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else {
      return cons("i64", dyn);
    }
  } else if ((al_equal(hn, "len") && al_equal(argc, 1n))) {
    const t0 = xaGtypDeref(head(arg_vals), head(dyn));
    if ((al_truthy(xaGtypNoLenP(t0)) ||
      (al_truthy(xaGtypOrP(t0)) && al_truthy(xaGtypOrNonLenP(nth(1n, t0)))) ||
      (al_truthy(xaGtypNolenKnownP(t0)) && al_truthy(xaGtypGenCtxP(state))))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to len expected str, vec, map, slice, or list, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else {
      return cons("i64", dyn);
    }
  } else if ((al_equal(hn, "force") && al_equal(argc, 1n))) {
    const t0 = xaGtypDeref(head(arg_vals), head(dyn));
    if (((t0 === null) || al_equal(t0, "__err__") || al_equal(t0, "future"))) {
      return cons(null, dyn);
    } else if ((pairp(t0) &&
      al_equal(head(t0), "g") &&
      al_equal(nth(1n, t0), "future") &&
      al_equal(xaListLen(nth(2n, t0)), 1n))) {
      return cons(xaGtypResolveEval(head(nth(2n, t0)), head(dyn), null), dyn);
    } else if ((pairp(t0) && al_equal(head(t0), "uv"))) {
      const gid = tail(dyn);
      const uv = ["uv", gid];
      const dyn1 = cons(head(dyn), (gid + 1n));
      const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [["g", "future", [uv]]], state, dyn1);
      return cons(xaGtypResolveEval(uv, head(dyn2), null), dyn2);
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to force expected future, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    }
  } else if ((al_equal(hn, "send") && al_equal(argc, 2n))) {
    const t0 = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if (((t0 === null) || al_equal(t0, "__err__") || al_equal(t0, "pid"))) {
      return cons(null, dyn);
    } else if ((pairp(t0) && al_equal(head(t0), "uv"))) {
      const gid = tail(dyn);
      const uv = ["uv", gid];
      const __th_1 = cons(head(dyn), (gid + 1n));
      const __th_2 = xaGtypChkArgPairs(hn, [nth(0n, arg_vals)], [["g", "pid", [uv]]], state, __th_1);
      const __th_3 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], [uv], state, __th_2);
      return cons(null, __th_3);
    } else if ((pairp(t0) &&
      al_equal(head(t0), "g") &&
      al_equal(nth(1n, t0), "pid") &&
      al_equal(xaListLen(nth(2n, t0)), 1n))) {
      return cons(null, xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], [head(nth(2n, t0))], state, dyn));
    } else if ((al_truthy(xaGtypOrP(t0)) && al_truthy(xaGtypAllPidP(nth(1n, t0))))) {
      return cons(null, xaGtypSendOrMsg(nth(1n, t0), nth(1n, arg_vals), state, dyn));
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to send expected pid, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    }
  } else if ((al_equal(hn, "monitor") && al_equal(argc, 1n))) {
    const t0 = xaGtypDeref(head(arg_vals), head(dyn));
    if (((t0 === null) || al_equal(t0, "__err__") || al_equal(t0, "pid"))) {
      return cons(null, dyn);
    } else if ((pairp(t0) && al_equal(head(t0), "uv"))) {
      return cons(null, dyn);
    } else if ((pairp(t0) && al_equal(head(t0), "g") && al_equal(nth(1n, t0), "pid"))) {
      return cons(null, dyn);
    } else if ((al_truthy(xaGtypOrP(t0)) && al_truthy(xaGtypAllPidP(nth(1n, t0))))) {
      return cons(null, dyn);
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to monitor expected pid, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    }
  } else if (al_equal(hn, "list")) {
    if ((arg_vals === null)) {
      return cons("nil", dyn);
    } else {
      const jr = xaGtypJoinList(arg_vals, dyn);
      const jt = head(jr);
      const dyn1 = tail(jr);
      if (al_equal(jt, "__het__")) {
        return cons(xaGtypMkHetList(arg_vals, head(dyn1)), dyn1);
      } else if (al_equal(jt, "__err__")) {
        const gid = tail(dyn1);
        return cons(["g", "list", [["uv", gid]]], cons(head(dyn1), (gid + 1n)));
      } else if ((jt === null)) {
        return cons("list", dyn1);
      } else {
        return cons(["g", "list", [jt]], dyn1);
      }
    }
  } else if ((al_equal(hn, "cons") && al_equal(argc, 2n))) {
    const ta0 = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    const ta = xaGtypStripVecTp(ta0);
    const tb = xaGtypDeref(nth(1n, arg_vals), head(dyn));
    if ((al_truthy(xaGtypLitNilP(nth(1n, args_orig))) || al_equal(tb, "nil"))) {
      if (((ta === null) || al_equal(ta, "__err__"))) {
        return cons("pair", dyn);
      } else {
        return cons(["g", "pair", [ta, "nil"]], dyn);
      }
    } else if ((pairp(tb) &&
      al_equal(head(tb), "g") &&
      al_equal(nth(1n, tb), "list") &&
      al_equal(xaListLen(nth(2n, tb)), 1n))) {
      const ur = xaGtypCompatOne(ta0, xaGtypBotExp(ta, head(nth(2n, tb)), head(dyn)), dyn);
      if (al_truthy(head(ur))) {
        const dyn1 = tail(ur);
        const rt = xaGtypResolveEval(tb, head(dyn1), null);
        return cons(
          (
            al_truthy(xaGtypLitBotP(rt))
              ? ["g", "list", [xaGtypBotKeep(ta, head(nth(2n, rt)), head(dyn1))]]
              : rt
          ),
          dyn1
        );
      } else {
        return cons(["g", "pair", [ta, tb]], dyn);
      }
    } else {
      return cons(["g", "pair", [ta, tb]], dyn);
    }
  } else if ((al_equal(hn, "car") && al_equal(argc, 1n))) {
    const subst = head(dyn);
    const t0 = xaGtypDeref(head(arg_vals), subst);
    const uw = xaGtypUnwrapOptLoop(t0, subst, null);
    const base = head(uw);
    const optp = tail(uw);
    if (al_equal(base, "nil")) {
      return cons("nil", dyn);
    } else if ((pairp(base) &&
      al_equal(head(base), "g") &&
      al_equal(nth(1n, base), "pair") &&
      al_equal(xaListLen(nth(2n, base)), 2n))) {
      return cons(xaGtypOptRes(nth(0n, nth(2n, base)), optp, subst), dyn);
    } else if ((pairp(base) &&
      al_equal(head(base), "g") &&
      al_equal(nth(1n, base), "list") &&
      al_equal(xaListLen(nth(2n, base)), 1n))) {
      return cons(xaGtypOptRes(nth(0n, nth(2n, base)), optp, subst), dyn);
    } else if ((al_truthy(xaGtypNonPairP(base)) &&
      ((!(xaSbHasP(" ?has_gen", al_vec_ref(state, 3n)) === null)) ||
        (!(xaSbGetVal(al_vec_ref(state, 0n), al_vec_ref(state, 2n)) === null)) ||
        (!(xaSbGetVal((" ?gfn:" + al_vec_ref(state, 0n)), al_vec_ref(state, 3n)) === null))))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to car expected pair/list, got " + xaGtypFmtEval(t0, subst, null)))));
    } else {
      return cons(null, dyn);
    }
  } else if ((al_equal(hn, "cdr") && al_equal(argc, 1n))) {
    const subst = head(dyn);
    const t0 = xaGtypDeref(head(arg_vals), subst);
    const uw = xaGtypUnwrapOptLoop(t0, subst, null);
    const base = head(uw);
    const optp = tail(uw);
    if (al_equal(base, "nil")) {
      return cons("nil", dyn);
    } else if ((pairp(base) &&
      al_equal(head(base), "g") &&
      al_equal(nth(1n, base), "pair") &&
      al_equal(xaListLen(nth(2n, base)), 2n))) {
      return cons(xaGtypOptRes(nth(1n, nth(2n, base)), optp, subst), dyn);
    } else if ((pairp(base) &&
      al_equal(head(base), "g") &&
      al_equal(nth(1n, base), "list") &&
      al_equal(xaListLen(nth(2n, base)), 1n))) {
      return cons(xaGtypOptRes(base, optp, subst), dyn);
    } else if ((al_truthy(xaGtypNonPairP(base)) &&
      ((!(xaSbHasP(" ?has_gen", al_vec_ref(state, 3n)) === null)) ||
        (!(xaSbGetVal(al_vec_ref(state, 0n), al_vec_ref(state, 2n)) === null)) ||
        (!(xaSbGetVal((" ?gfn:" + al_vec_ref(state, 0n)), al_vec_ref(state, 3n)) === null))))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to cdr expected pair/list, got " + xaGtypFmtEval(t0, subst, null)))));
    } else {
      return cons(null, dyn);
    }
  } else if ((al_equal(hn, "cadr") && al_equal(argc, 1n))) {
    const subst = head(dyn);
    const t0 = xaGtypDeref(head(arg_vals), subst);
    const uw = xaGtypUnwrapOptLoop(t0, subst, null);
    const base = head(uw);
    const optp = tail(uw);
    if (al_equal(base, "nil")) {
      return cons("nil", dyn);
    } else if ((pairp(base) &&
      al_equal(head(base), "g") &&
      al_equal(nth(1n, base), "list") &&
      al_equal(xaListLen(nth(2n, base)), 1n))) {
      return cons(xaGtypOptRes(nth(0n, nth(2n, base)), optp, subst), dyn);
    } else if ((pairp(base) &&
      al_equal(head(base), "g") &&
      al_equal(nth(1n, base), "pair") &&
      al_equal(xaListLen(nth(2n, base)), 2n))) {
      const bw = xaGtypUnwrapOptLoop(nth(1n, nth(2n, base)), subst, optp);
      const tb = head(bw);
      const opt2 = tail(bw);
      if (al_equal(tb, "nil")) {
        return cons("nil", dyn);
      } else if ((pairp(tb) &&
        al_equal(head(tb), "g") &&
        al_equal(nth(1n, tb), "pair") &&
        al_equal(xaListLen(nth(2n, tb)), 2n))) {
        return cons(xaGtypOptRes(nth(0n, nth(2n, tb)), opt2, subst), dyn);
      } else if ((pairp(tb) &&
        al_equal(head(tb), "g") &&
        al_equal(nth(1n, tb), "list") &&
        al_equal(xaListLen(nth(2n, tb)), 1n))) {
        return cons(xaGtypOptRes(nth(0n, nth(2n, tb)), opt2, subst), dyn);
      } else if ((al_truthy(xaGtypNonPairP(tb)) &&
        ((!(xaSbHasP(" ?has_gen", al_vec_ref(state, 3n)) === null)) ||
          (!(xaSbGetVal(al_vec_ref(state, 0n), al_vec_ref(state, 2n)) === null)) ||
          (!(xaSbGetVal((" ?gfn:" + al_vec_ref(state, 0n)), al_vec_ref(state, 3n)) === null))))) {
        throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to cadr expected pair/list, got " + xaGtypFmtEval(t0, subst, null)))));
      } else {
        return cons(null, dyn);
      }
    } else if ((al_truthy(xaGtypNonPairP(base)) &&
      ((!(xaSbHasP(" ?has_gen", al_vec_ref(state, 3n)) === null)) ||
        (!(xaSbGetVal(al_vec_ref(state, 0n), al_vec_ref(state, 2n)) === null)) ||
        (!(xaSbGetVal((" ?gfn:" + al_vec_ref(state, 0n)), al_vec_ref(state, 3n)) === null))))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to cadr expected pair/list, got " + xaGtypFmtEval(t0, subst, null)))));
    } else {
      return cons(null, dyn);
    }
  } else if ((al_equal(hn, "cddr") && al_equal(argc, 1n))) {
    const subst = head(dyn);
    const t0 = xaGtypDeref(head(arg_vals), subst);
    const uw = xaGtypUnwrapOptLoop(t0, subst, null);
    const base = head(uw);
    const optp = tail(uw);
    if (al_equal(base, "nil")) {
      return cons("nil", dyn);
    } else if ((pairp(base) &&
      al_equal(head(base), "g") &&
      al_equal(nth(1n, base), "list") &&
      al_equal(xaListLen(nth(2n, base)), 1n))) {
      return cons(xaGtypOptRes(base, optp, subst), dyn);
    } else if ((pairp(base) &&
      al_equal(head(base), "g") &&
      al_equal(nth(1n, base), "pair") &&
      al_equal(xaListLen(nth(2n, base)), 2n))) {
      const bw = xaGtypUnwrapOptLoop(nth(1n, nth(2n, base)), subst, optp);
      const tb = head(bw);
      const opt2 = tail(bw);
      if (al_equal(tb, "nil")) {
        return cons("nil", dyn);
      } else if ((pairp(tb) &&
        al_equal(head(tb), "g") &&
        al_equal(nth(1n, tb), "pair") &&
        al_equal(xaListLen(nth(2n, tb)), 2n))) {
        return cons(xaGtypOptRes(nth(1n, nth(2n, tb)), opt2, subst), dyn);
      } else if ((pairp(tb) &&
        al_equal(head(tb), "g") &&
        al_equal(nth(1n, tb), "list") &&
        al_equal(xaListLen(nth(2n, tb)), 1n))) {
        return cons(xaGtypOptRes(tb, opt2, subst), dyn);
      } else if ((al_truthy(xaGtypNonPairP(tb)) &&
        ((!(xaSbHasP(" ?has_gen", al_vec_ref(state, 3n)) === null)) ||
          (!(xaSbGetVal(al_vec_ref(state, 0n), al_vec_ref(state, 2n)) === null)) ||
          (!(xaSbGetVal((" ?gfn:" + al_vec_ref(state, 0n)), al_vec_ref(state, 3n)) === null))))) {
        throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to cddr expected pair/list, got " + xaGtypFmtEval(t0, subst, null)))));
      } else {
        return cons(null, dyn);
      }
    } else if ((al_truthy(xaGtypNonPairP(base)) &&
      ((!(xaSbHasP(" ?has_gen", al_vec_ref(state, 3n)) === null)) ||
        (!(xaSbGetVal(al_vec_ref(state, 0n), al_vec_ref(state, 2n)) === null)) ||
        (!(xaSbGetVal((" ?gfn:" + al_vec_ref(state, 0n)), al_vec_ref(state, 3n)) === null))))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to cddr expected pair/list, got " + xaGtypFmtEval(t0, subst, null)))));
    } else {
      return cons(null, dyn);
    }
  } else if ((al_equal(hn, "nth") && al_equal(argc, 2n))) {
    const t1 = xaGtypDeref(nth(1n, arg_vals), head(dyn));
    if ((pairp(t1) &&
      al_equal(head(t1), "g") &&
      al_equal(nth(1n, t1), "list") &&
      al_equal(xaListLen(nth(2n, t1)), 1n))) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(0n, arg_vals)], ["i64"], state, dyn);
      return cons(xaGtypResolveEval(head(nth(2n, t1)), head(dyn1), null), dyn1);
    } else if ((pairp(t1) &&
      al_equal(head(t1), "g") &&
      al_equal(nth(1n, t1), "pair") &&
      al_equal(xaListLen(nth(2n, t1)), 2n))) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(0n, arg_vals)], ["i64"], state, dyn);
      const idx = head(args_orig);
      const ta = nth(0n, nth(2n, t1));
      const tb = xaGtypDeref(nth(1n, nth(2n, t1)), head(dyn1));
      if (al_equal(idx, 0n)) {
        return cons(xaGtypResolveEval(ta, head(dyn1), null), dyn1);
      } else if ((numberp(idx) && (!f64p(idx)) && (idx > 0n))) {
        if ((pairp(tb) &&
          al_equal(head(tb), "g") &&
          al_equal(nth(1n, tb), "list") &&
          al_equal(xaListLen(nth(2n, tb)), 1n))) {
          return cons(xaGtypResolveEval(head(nth(2n, tb)), head(dyn1), null), dyn1);
        } else if ((al_equal(idx, 1n) &&
          pairp(tb) &&
          al_equal(head(tb), "g") &&
          al_equal(nth(1n, tb), "pair") &&
          al_equal(xaListLen(nth(2n, tb)), 2n))) {
          return cons(xaGtypResolveEval(nth(0n, nth(2n, tb)), head(dyn1), null), dyn1);
        } else {
          return cons(null, dyn1);
        }
      } else {
        return cons(null, dyn1);
      }
    } else if (al_equal(t1, "nil")) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(0n, arg_vals)], ["i64"], state, dyn);
      return cons("nil", dyn1);
    } else if ((pairp(t1) && al_equal(head(t1), "h") && al_equal(nth(1n, t1), "list"))) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(0n, arg_vals)], ["i64"], state, dyn);
      return cons(null, dyn1);
    } else {
      const gid = tail(dyn);
      const uv = ["uv", gid];
      const dyn1 = cons(head(dyn), (gid + 1n));
      const dyn2 = xaGtypChkArgPairs(hn, arg_vals, ["i64", ["g", "list", [uv]]], state, dyn1);
      const rt = xaGtypResolveEval(uv, head(dyn2), null);
      return cons(xaGtypOwnUvOrNil(rt, gid), dyn2);
    }
  } else if ((al_equal(hn, "elt") && al_equal(argc, 2n))) {
    const t0 = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if ((pairp(t0) &&
      al_equal(head(t0), "g") &&
      al_equal(xaListLen(nth(2n, t0)), 1n) &&
      (al_equal(nth(1n, t0), "list") || al_equal(nth(1n, t0), "vec")))) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
      return cons(xaGtypResolveEval(head(nth(2n, t0)), head(dyn1), null), dyn1);
    } else if ((pairp(t0) &&
      al_equal(head(t0), "h") &&
      (al_equal(nth(1n, t0), "list") || al_equal(nth(1n, t0), "vec")))) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
      return cons(null, dyn1);
    } else if (al_equal(t0, "str")) {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
      return cons("str", dyn1);
    } else if ((pairp(t0) && al_equal(head(t0), "g") && al_equal(nth(1n, t0), "tuple"))) {
      return xaGtypEvalVecref("at", args_orig, arg_vals, cons(null, null), state, dyn);
    } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to elt expected non-nullable sequence, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else if ((al_truthy(xaGtypIsPvecTypeP(t0)) ||
      al_equal(t0, "map") ||
      (al_truthy(xaGtypScalarStrP(t0)) && (!(al_equal(t0, "str"))) && (!(al_equal(t0, "nil")))) ||
      (pairp(t0) && al_equal(head(t0), "fn")) ||
      (pairp(t0) && al_equal(head(t0), "tp") && (!al_truthy(xaGtypVecTpP(t0)))) ||
      (pairp(t0) &&
        (al_equal(head(t0), "g") || al_equal(head(t0), "m")) &&
        (al_equal(nth(1n, t0), "map") || al_equal(nth(1n, t0), "future"))))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to elt expected sequence, got " + xaGtypFmtEval(t0, head(dyn), null)))));
    } else {
      const dyn1 = xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], ["i64"], state, dyn);
      return cons(null, dyn1);
    }
  } else if ((al_equal(hn, "reverse") && al_equal(argc, 1n))) {
    const t0 = xaGtypDeref(head(arg_vals), head(dyn));
    if ((pairp(t0) &&
      al_equal(head(t0), "g") &&
      al_equal(nth(1n, t0), "list") &&
      al_equal(xaListLen(nth(2n, t0)), 1n))) {
      return cons(t0, dyn);
    } else if ((pairp(t0) && al_equal(head(t0), "h") && al_equal(nth(1n, t0), "list"))) {
      return cons(t0, dyn);
    } else {
      return cons(null, dyn);
    }
  } else if (al_equal(hn, "append")) {
    return xaGtypEvalAppend(arg_vals, dyn);
  } else if (((al_equal(hn, "make-map") || al_equal(hn, "map")) && al_equal(argc, 0n))) {
    const gid = tail(dyn);
    return cons(["m", "map", [["uv", gid], ["uv", (gid + 1n)]]], cons(head(dyn), (gid + 2n)));
  } else if ((al_equal(hn, "map-put") && al_equal(argc, 3n))) {
    const tm = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if (((tm === null) || al_equal(tm, "map"))) {
      return cons("map", dyn);
    } else if ((pairp(tm) &&
      al_equal(head(tm), "m") &&
      al_equal(nth(1n, tm), "map") &&
      al_equal(xaListLen(nth(2n, tm)), 2n))) {
      return xaGtypPutInferredMap(nth(2n, tm), nth(1n, arg_vals), nth(2n, arg_vals), dyn);
    } else {
      const gid = tail(dyn);
      const uk = ["uv", gid];
      const uv = ["uv", (gid + 1n)];
      const mexp = ["g", "map", [uk, uv]];
      const dyn1 = cons(head(dyn), (gid + 2n));
      const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [mexp, uk, uv], state, dyn1);
      return cons(xaGtypResolveEval(mexp, head(dyn2), null), dyn2);
    }
  } else if (((al_equal(hn, "map-get") || al_equal(hn, "get")) && al_equal(argc, 2n))) {
    const tm = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if ((pairp(tm) &&
      al_equal(head(tm), "m") &&
      al_equal(nth(1n, tm), "map") &&
      al_equal(xaListLen(nth(2n, tm)), 2n))) {
      const mk0 = xaGtypDeref(nth(0n, nth(2n, tm)), head(dyn));
      const ek = (al_equal(mk0, "__het__") ? null : mk0);
      const dyn1 = xaGtypChkArgPairs(hn, tail(arg_vals), [ek], state, dyn);
      return cons(xaGtypGetClaimVal(nth(1n, nth(2n, tm)), head(dyn1)), dyn1);
    } else {
      const gid = tail(dyn);
      const uk = ["uv", gid];
      const uv = ["uv", (gid + 1n)];
      const mexp = ["g", "map", [uk, uv]];
      const dyn1 = xaGtypChkArgPairs(hn, arg_vals, [mexp, uk], state, cons(head(dyn), (gid + 2n)));
      return cons(xaGtypGetClaimVal(uv, head(dyn1)), dyn1);
    }
  } else if (((al_equal(hn, "map-has") || al_equal(hn, "has")) && al_equal(argc, 2n))) {
    const tm = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if ((pairp(tm) &&
      al_equal(head(tm), "m") &&
      al_equal(nth(1n, tm), "map") &&
      al_equal(xaListLen(nth(2n, tm)), 2n))) {
      const mk0 = xaGtypDeref(nth(0n, nth(2n, tm)), head(dyn));
      const ek = (al_equal(mk0, "__het__") ? null : mk0);
      return cons("bool", xaGtypChkArgPairs(hn, tail(arg_vals), [ek], state, dyn));
    } else {
      const gid = tail(dyn);
      const uk = ["uv", gid];
      const uv = ["uv", (gid + 1n)];
      const mexp = ["g", "map", [uk, uv]];
      const __th_1 = cons(head(dyn), (gid + 2n));
      const __th_2 = xaGtypChkArgPairs(hn, arg_vals, [mexp, uk], state, __th_1);
      return cons("bool", __th_2);
    }
  } else if (((al_equal(hn, "map-del") || al_equal(hn, "del")) && al_equal(argc, 2n))) {
    const tm = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    if (((tm === null) || al_equal(tm, "map"))) {
      return cons("map", dyn);
    } else if ((pairp(tm) &&
      al_equal(head(tm), "m") &&
      al_equal(nth(1n, tm), "map") &&
      al_equal(xaListLen(nth(2n, tm)), 2n))) {
      const mk0 = xaGtypDeref(nth(0n, nth(2n, tm)), head(dyn));
      const ek = (al_equal(mk0, "__het__") ? null : mk0);
      const dyn1 = xaGtypChkArgPairs(hn, tail(arg_vals), [ek], state, dyn);
      return cons(xaGtypResolveEval(tm, head(dyn1), null), dyn1);
    } else {
      const gid = tail(dyn);
      const uk = ["uv", gid];
      const uv = ["uv", (gid + 1n)];
      const mexp = ["g", "map", [uk, uv]];
      const dyn1 = cons(head(dyn), (gid + 2n));
      const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [mexp, uk], state, dyn1);
      return cons(xaGtypResolveEval(mexp, head(dyn2), null), dyn2);
    }
  } else if ((al_equal(hn, "map-keys") && al_equal(argc, 1n))) {
    const gid = tail(dyn);
    const uk = ["uv", gid];
    const uv = ["uv", (gid + 1n)];
    const mexp = ["g", "map", [uk, uv]];
    const dyn1 = cons(head(dyn), (gid + 2n));
    const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [mexp], state, dyn1);
    const rk = xaGtypResolveEval(uk, head(dyn2), null);
    if (((xaGtypOwnUvOrNil(rk, gid) === null) || al_equal(rk, "__het__"))) {
      return cons("list", dyn2);
    } else {
      return cons(["g", "list", [rk]], dyn2);
    }
  } else if ((al_equal(hn, "map-merge") && al_equal(argc, 2n))) {
    const t0 = xaGtypDeref(nth(0n, arg_vals), head(dyn));
    const t1 = xaGtypDeref(nth(1n, arg_vals), head(dyn));
    if (((t0 === null) ||
      al_equal(t0, "__err__") ||
      al_equal(t0, "map") ||
      (t1 === null) ||
      al_equal(t1, "__err__") ||
      al_equal(t1, "map"))) {
      const gid = tail(dyn);
      const m0 = ["g", "map", [["uv", gid], ["uv", (gid + 1n)]]];
      const m1 = ["g", "map", [["uv", (gid + 2n)], ["uv", (gid + 3n)]]];
      const __th_1 = cons(head(dyn), (gid + 4n));
      const __th_2 = xaGtypChkArgPairs(hn, arg_vals, [m0, m1], state, __th_1);
      return cons("map", __th_2);
    } else if ((pairp(t0) &&
      al_equal(head(t0), "m") &&
      al_equal(nth(1n, t0), "map") &&
      pairp(t1) &&
      al_equal(head(t1), "m") &&
      al_equal(nth(1n, t1), "map"))) {
      const a0 = nth(2n, t0);
      const a1 = nth(2n, t1);
      const jk = xaGtypJoin2Strict(nth(0n, a0), nth(0n, a1), dyn, true);
      const nk = ((head(jk) === null) ? "__het__" : head(jk));
      const dyn1 = tail(jk);
      const jv = xaGtypJoin2Strict(nth(1n, a0), nth(1n, a1), dyn1, true);
      const nv = ((head(jv) === null) ? "__het__" : head(jv));
      const dyn2 = tail(jv);
      return cons(xaGtypResolveEval(["m", "map", [nk, nv]], head(dyn2), null), dyn2);
    } else {
      const gid = tail(dyn);
      const uk = ["uv", gid];
      const uv = ["uv", (gid + 1n)];
      const mexp = ["g", "map", [uk, uv]];
      const dyn1 = cons(head(dyn), (gid + 2n));
      const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [mexp, mexp], state, dyn1);
      return cons(xaGtypResolveEval(mexp, head(dyn2), null), dyn2);
    }
  } else if ((al_equal(hn, "map-from-pairs") && al_equal(argc, 1n))) {
    const t0 = xaGtypDeref(head(arg_vals), head(dyn));
    if (((t0 === null) ||
      al_equal(t0, "__err__") ||
      al_equal(t0, "list") ||
      (pairp(t0) && al_equal(head(t0), "h") && al_equal(nth(1n, t0), "list")))) {
      return cons("map", dyn);
    } else {
      const gid = tail(dyn);
      const uk = ["uv", gid];
      const uv = ["uv", (gid + 1n)];
      const pexp = ["g", "list", [["g", "pair", [uk, uv]]]];
      const dyn1 = cons(head(dyn), (gid + 2n));
      const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [pexp], state, dyn1);
      const rk = xaGtypResolveEval(uk, head(dyn2), null);
      const rv = xaGtypResolveEval(uv, head(dyn2), null);
      if (((xaGtypOwnUvOrNil(rk, gid) === null) || (xaGtypOwnUvOrNil(rv, (gid + 1n)) === null))) {
        return cons("map", dyn2);
      } else {
        return cons(["g", "map", [rk, rv]], dyn2);
      }
    }
  } else {
    return null;
  }
}

/** Normalizes a list of gradual base types into generic-unifier base terms. */
export function xaGtypNormList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaGtypNormList(tail(xs), cons(xaGtypNormBase(head(xs)), acc));
  }
}

/** Replaces the slot at index `k` with gradual `(list any)` when the rest parameter carries no annotation. */
export function xaRestFixLoop(ts: unknown, k: unknown, i: unknown, acc: unknown): unknown {
  if ((ts === null)) {
    return reverse(acc);
  } else if ((al_equal(i, k) && (head(ts) === null))) {
    return xaRestFixLoop(tail(ts), k, (i + 1n), cons(["g", "list", [null]], acc));
  } else {
    return xaRestFixLoop(tail(ts), k, (i + 1n), cons(head(ts), acc));
  }
}

/**
 * Types an unannotated `&rest xs` binder as gradual `(list any)` inside the function body, using the
 * rest index recorded at scan time (the compiled parameter list no longer carries the `&rest` marker).
 */
export function xaRestFixPtypes(fname: unknown, st0: unknown, ptypes: unknown): unknown {
  const rhit = (al_truthy(xaRestAnyP(st0)) ? xaSbGet((" ?rest:" + fname), st0) : null);
  if ((rhit === null)) {
    return ptypes;
  } else {
    return xaRestFixLoop(ptypes, tail(rhit), 0n, null);
  }
}

/** Continuation step of `xa-gtyp-fresh-uvs-eval` rebuilding instantiated `"g"`, `"m"`, `"h"`, `"values"`, `"?"`, `"fn"`, and `"u"` terms. */
export function xaGtypFreshUvsCont(val: unknown, tmap: unknown, uvmap: unknown, kstk: unknown, gid: unknown): unknown {
  if ((kstk === null)) {
    return [val, uvmap, gid];
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(3n, fr));
      const todo = nth(4n, fr);
      if ((todo === null)) {
        return xaGtypFreshUvsCont([nth(1n, fr), nth(2n, fr), reverse(ndone)], tmap, uvmap, rem, gid);
      } else {
        return xaGtypFreshUvsEval(head(todo), tmap, uvmap, cons([0n, nth(1n, fr), nth(2n, fr), ndone, tail(todo)], rem), gid);
      }
    } else if (al_equal(kind, 1n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypFreshUvsEval(nth(3n, fr), tmap, uvmap, cons([2n, reverse(ndone), nth(4n, fr)], rem), gid);
      } else {
        return xaGtypFreshUvsEval(head(todo), tmap, uvmap, cons([1n, ndone, tail(todo), nth(3n, fr), nth(4n, fr)], rem), gid);
      }
    } else if (al_equal(kind, 2n)) {
      return xaGtypFreshUvsCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), tmap, uvmap, rem, gid);
    } else if (al_equal(kind, 3n)) {
      return xaGtypFreshUvsEval(nth(1n, fr), tmap, uvmap, cons([4n, val], rem), gid);
    } else if (al_equal(kind, 4n)) {
      return xaGtypFreshUvsCont(["u", nth(1n, fr), val], tmap, uvmap, rem, gid);
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      const expl = nth(3n, fr);
      if ((todo === null)) {
        return xaGtypFreshUvsCont((al_truthy(expl) ? ["values", reverse(ndone), true] : ["values", reverse(ndone)]), tmap, uvmap, rem, gid);
      } else {
        return xaGtypFreshUvsEval(head(todo), tmap, uvmap, cons([5n, ndone, tail(todo), expl], rem), gid);
      }
    } else if (al_equal(kind, 9n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypFreshUvsCont(xaGtypMkOr(reverse(ndone)), tmap, uvmap, rem, gid);
      } else {
        return xaGtypFreshUvsEval(head(todo), tmap, uvmap, cons([9n, ndone, tail(todo)], rem), gid);
      }
    } else if (al_equal(kind, 10n)) {
      return xaGtypFreshUvsCont(xaGtypMkVnK(nth(1n, fr), val, nth(2n, fr), nth(3n, fr)), tmap, uvmap, rem, gid);
    } else {
      return xaGtypFreshUvsCont(xaGtypMkOpt(val), tmap, uvmap, rem, gid);
    }
  }
}

/** Refreshes skolem `"tp"` parameters and `"uv"` variables in an inferred generic/function/nullable/values/union type at each call site. */
export function xaGtypFreshUvsEval(tp: unknown, tmap: unknown, uvmap: unknown, kstk: unknown, gid: unknown): unknown {
  if ((pairp(tp) && al_equal(head(tp), "tp") && (!(tmap === null)))) {
    const th = xaAvlGet(nth(1n, tp), tmap);
    return xaGtypFreshUvsCont(((th === null) ? tp : tail(th)), tmap, uvmap, kstk, gid);
  } else if ((pairp(tp) && al_equal(head(tp), "uv"))) {
    const uk = al_str(nth(1n, tp));
    const uh = xaAvlGet(uk, uvmap);
    if ((!(uh === null))) {
      return xaGtypFreshUvsCont(tail(uh), tmap, uvmap, kstk, gid);
    } else {
      const nv = ["uv", gid];
      return xaGtypFreshUvsCont(nv, tmap, xaAvlPut(uk, nv, uvmap), kstk, (gid + 1n));
    }
  } else if ((pairp(tp) && (al_equal(head(tp), "g") || al_equal(head(tp), "m")) && pairp(nth(2n, tp)))) {
    const args = nth(2n, tp);
    return xaGtypFreshUvsEval(head(args), tmap, uvmap, cons([0n, head(tp), nth(1n, tp), null, tail(args)], kstk), gid);
  } else if ((pairp(tp) && al_equal(head(tp), "values") && pairp(nth(1n, tp)))) {
    const ts = nth(1n, tp);
    return xaGtypFreshUvsEval(head(ts), tmap, uvmap, cons([5n, null, tail(ts), xaNthSafe(2n, tp)], kstk), gid);
  } else if (al_truthy(xaGtypOrP(tp))) {
    const ms = nth(1n, tp);
    return xaGtypFreshUvsEval(head(ms), tmap, uvmap, cons([9n, null, tail(ms)], kstk), gid);
  } else if ((pairp(tp) && al_equal(head(tp), "?"))) {
    return xaGtypFreshUvsEval(nth(1n, tp), tmap, uvmap, cons([6n], kstk), gid);
  } else if ((pairp(tp) && al_equal(head(tp), "fn"))) {
    const fps = nth(1n, tp);
    const fret = nth(2n, tp);
    const feff = xaGtypFnEff(tp);
    if ((fps === null)) {
      return xaGtypFreshUvsEval(fret, tmap, uvmap, cons([2n, null, feff], kstk), gid);
    } else {
      return xaGtypFreshUvsEval(head(fps), tmap, uvmap, cons([1n, null, tail(fps), fret, feff], kstk), gid);
    }
  } else if ((pairp(tp) && al_equal(head(tp), "u"))) {
    return xaGtypFreshUvsEval(nth(1n, tp), tmap, uvmap, cons([3n, nth(2n, tp)], kstk), gid);
  } else if (al_truthy(xaGtypVnP(tp))) {
    return xaGtypFreshUvsEval(nth(2n, tp), tmap, uvmap, cons([10n, nth(1n, tp), nth(3n, tp), xaNthSafe(4n, tp)], kstk), gid);
  } else {
    return xaGtypFreshUvsCont(tp, tmap, uvmap, kstk, gid);
  }
}

/** Continuation step of `xa-gtyp-inst-poly-eval` rebuilding instantiated let-polymorphic terms. */
export function xaGtypInstPolyCont(val: unknown, min_gid: unknown, uvmap: unknown, kstk: unknown, gid: unknown): unknown {
  if ((kstk === null)) {
    return [val, uvmap, gid];
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(3n, fr));
      const todo = nth(4n, fr);
      if ((todo === null)) {
        return xaGtypInstPolyCont([nth(1n, fr), nth(2n, fr), reverse(ndone)], min_gid, uvmap, rem, gid);
      } else {
        return xaGtypInstPolyEval(head(todo), min_gid, uvmap, cons([0n, nth(1n, fr), nth(2n, fr), ndone, tail(todo)], rem), gid);
      }
    } else if (al_equal(kind, 1n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypInstPolyEval(nth(3n, fr), min_gid, uvmap, cons([2n, reverse(ndone), nth(4n, fr)], rem), gid);
      } else {
        return xaGtypInstPolyEval(head(todo), min_gid, uvmap, cons([1n, ndone, tail(todo), nth(3n, fr), nth(4n, fr)], rem), gid);
      }
    } else if (al_equal(kind, 2n)) {
      return xaGtypInstPolyCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), min_gid, uvmap, rem, gid);
    } else if (al_equal(kind, 3n)) {
      return xaGtypInstPolyEval(nth(1n, fr), min_gid, uvmap, cons([4n, val], rem), gid);
    } else if (al_equal(kind, 4n)) {
      return xaGtypInstPolyCont(["u", nth(1n, fr), val], min_gid, uvmap, rem, gid);
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      const expl = nth(3n, fr);
      if ((todo === null)) {
        return xaGtypInstPolyCont((al_truthy(expl) ? ["values", reverse(ndone), true] : ["values", reverse(ndone)]), min_gid, uvmap, rem, gid);
      } else {
        return xaGtypInstPolyEval(head(todo), min_gid, uvmap, cons([5n, ndone, tail(todo), expl], rem), gid);
      }
    } else if (al_equal(kind, 9n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypInstPolyCont(xaGtypMkOr(reverse(ndone)), min_gid, uvmap, rem, gid);
      } else {
        return xaGtypInstPolyEval(head(todo), min_gid, uvmap, cons([9n, ndone, tail(todo)], rem), gid);
      }
    } else if (al_equal(kind, 10n)) {
      return xaGtypInstPolyCont(xaGtypMkVnK(nth(1n, fr), val, nth(2n, fr), nth(3n, fr)), min_gid, uvmap, rem, gid);
    } else {
      return xaGtypInstPolyCont(xaGtypMkOpt(val), min_gid, uvmap, rem, gid);
    }
  }
}

/** Instantiates only lambda-local unification variables (`uid >= min_gid`) of a let-bound polymorphic function type. */
export function xaGtypInstPolyEval(tp: unknown, min_gid: unknown, uvmap: unknown, kstk: unknown, gid: unknown): unknown {
  if ((pairp(tp) && al_equal(head(tp), "uv") && (nth(1n, tp) >= min_gid))) {
    const uk = al_str(nth(1n, tp));
    const uh = xaAvlGet(uk, uvmap);
    if ((!(uh === null))) {
      return xaGtypInstPolyCont(tail(uh), min_gid, uvmap, kstk, gid);
    } else {
      const nv = ["uv", gid];
      return xaGtypInstPolyCont(nv, min_gid, xaAvlPut(uk, nv, uvmap), kstk, (gid + 1n));
    }
  } else if ((pairp(tp) && (al_equal(head(tp), "g") || al_equal(head(tp), "m")) && pairp(nth(2n, tp)))) {
    const args = nth(2n, tp);
    return xaGtypInstPolyEval(head(args), min_gid, uvmap, cons([0n, head(tp), nth(1n, tp), null, tail(args)], kstk), gid);
  } else if ((pairp(tp) && al_equal(head(tp), "values") && pairp(nth(1n, tp)))) {
    const ts = nth(1n, tp);
    return xaGtypInstPolyEval(head(ts), min_gid, uvmap, cons([5n, null, tail(ts), xaNthSafe(2n, tp)], kstk), gid);
  } else if (al_truthy(xaGtypOrP(tp))) {
    const ms = nth(1n, tp);
    return xaGtypInstPolyEval(head(ms), min_gid, uvmap, cons([9n, null, tail(ms)], kstk), gid);
  } else if ((pairp(tp) && al_equal(head(tp), "?"))) {
    return xaGtypInstPolyEval(nth(1n, tp), min_gid, uvmap, cons([6n], kstk), gid);
  } else if ((pairp(tp) && al_equal(head(tp), "fn"))) {
    const fps = nth(1n, tp);
    const fret = nth(2n, tp);
    const feff = xaGtypFnEff(tp);
    if ((fps === null)) {
      return xaGtypInstPolyEval(fret, min_gid, uvmap, cons([2n, null, feff], kstk), gid);
    } else {
      return xaGtypInstPolyEval(head(fps), min_gid, uvmap, cons([1n, null, tail(fps), fret, feff], kstk), gid);
    }
  } else if ((pairp(tp) && al_equal(head(tp), "u"))) {
    return xaGtypInstPolyEval(nth(1n, tp), min_gid, uvmap, cons([3n, nth(2n, tp)], kstk), gid);
  } else if (al_truthy(xaGtypVnP(tp))) {
    return xaGtypInstPolyEval(nth(2n, tp), min_gid, uvmap, cons([10n, nth(1n, tp), nth(3n, tp), xaNthSafe(4n, tp)], kstk), gid);
  } else {
    return xaGtypInstPolyCont(tp, min_gid, uvmap, kstk, gid);
  }
}

/** Checks whether any type term in `stk` contains an unbound unification variable with `uid >= min_gid`. */
export function xaGtypHasUvGeP(stk: unknown, min_gid: unknown, subst: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const t0 = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((pairp(t0) && al_equal(head(t0), "uv"))) {
      if ((nth(1n, t0) >= min_gid)) {
        return true;
      } else {
        return xaGtypHasUvGeP(rem, min_gid, subst);
      }
    } else if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m")))) {
      return xaGtypHasUvGeP(xaRevPrepend(nth(2n, t0), rem), min_gid, subst);
    } else if ((pairp(t0) && al_equal(head(t0), "values"))) {
      return xaGtypHasUvGeP(xaRevPrepend(nth(1n, t0), rem), min_gid, subst);
    } else if (al_truthy(xaGtypOrP(t0))) {
      return xaGtypHasUvGeP(xaRevPrepend(nth(1n, t0), rem), min_gid, subst);
    } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
      return xaGtypHasUvGeP(cons(nth(1n, t0), rem), min_gid, subst);
    } else if ((pairp(t0) && al_equal(head(t0), "fn"))) {
      return xaGtypHasUvGeP(cons(nth(2n, t0), xaRevPrepend(nth(1n, t0), rem)), min_gid, subst);
    } else if ((pairp(t0) && al_equal(head(t0), "u"))) {
      return xaGtypHasUvGeP(cons(nth(1n, t0), cons(nth(2n, t0), rem)), min_gid, subst);
    } else {
      return xaGtypHasUvGeP(rem, min_gid, subst);
    }
  }
}

/**
 * Tests whether the current function being checked has no declared parameter or return type annotations
 * and `--strict-types` is not active (gradual untyped legacy mode).
 */
export function xaGtypCurfnUntypedP(state: unknown): unknown {
  const fn = al_vec_ref(state, 0n);
  return (
    (al_vec_ref(state, 10n) === null)
      ? ((!(al_equal(fn, "<top>"))) ? xaGtypRawsigUntypedP(xaGtypRawSignature(fn, state)) : null)
      : null
  );
}

/** Widens one inferred (non-explicit) `"nil"`, `("?" T 'inf)`, or single-arg container carrying it. */
export function xaGtypWidenInfOptOne(t0: unknown): unknown {
  if (al_equal(t0, "nil")) {
    return null;
  } else if ((pairp(t0) && al_equal(head(t0), "?") && (!(xaNthSafe(2n, t0) === null)))) {
    return null;
  } else if ((pairp(t0) &&
    al_equal(head(t0), "g") &&
    (al_equal(nth(1n, t0), "list") || al_equal(nth(1n, t0), "vec")) &&
    pairp(nth(2n, t0)) &&
    al_truthy((() => {
      const e0 = head(nth(2n, t0));
      return (pairp(e0) && (al_equal(head(e0), "?") && al_bool((!(xaNthSafe(2n, e0) === null)))));
    })()))) {
    return nth(1n, t0);
  } else {
    return t0;
  }
}

/** Maps `xa-gtyp-widen-inf-opt-one` across every slot of an inferred `("values" ts)` list. */
export function xaGtypWidenInfOptList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaGtypWidenInfOptList(tail(xs), cons(xaGtypWidenInfOptOne(head(xs)), acc));
  }
}

/**
 * Widens inferred (non-explicit) `"nil"`, `("?" T 'inf)`, single-arg containers carrying it, and
 * unannotated `("values" ts)` slots for unannotated gradual defs.
 */
export function xaGtypWidenInfOpt(t0: unknown): unknown {
  if ((pairp(t0) && al_equal(head(t0), "values") && (xaNthSafe(2n, t0) === null))) {
    return ["values", xaGtypWidenInfOptList(nth(1n, t0), null)];
  } else {
    return xaGtypWidenInfOptOne(t0);
  }
}

/**
 * Generalizes an unmutated `let`/`let*`-bound `("fn" ...)` carrying local UVs (`uid >= bgid`) into `("poly" bgid fn)`,
 * widening inferred (not explicit) `("?" T 'inf)` bindings only in unannotated `let`s of completely untyped gradual defs.
 */
export function xaGtypBindValType(vn: unknown, val: unknown, bgid: unknown, mset: unknown, subst: unknown, state: unknown): unknown {
  if ((al_equal(val, "__err__") || (!(xaSbHasP(vn, mset) === null)))) {
    return null;
  } else {
    const rval = xaGtypResolveEval(val, subst, null);
    if ((pairp(rval) && al_equal(head(rval), "fn") && al_truthy(xaGtypHasUvGeP([rval], bgid, subst)))) {
      const refs = ((subst === null) ? null : subst.get(" ?efftp-refs"));
      const prefs = ((refs === null) ? null : xaGtypEffRefsGe(refs, bgid, subst, null));
      if ((prefs === null)) {
        return ["poly", bgid, rval];
      } else {
        return ["poly", bgid, rval, prefs];
      }
    } else if (al_truthy(xaGtypCurfnUntypedP(state))) {
      return xaGtypWidenInfOpt(rval);
    } else {
      return rval;
    }
  }
}

/** Instantiates a `("poly" min_gid tp)` local binding on use, or returns a monomorphic binding unchanged. */
export function xaGtypEnvLookupInst(tp: unknown, dyn: unknown): unknown {
  if ((pairp(tp) && al_equal(head(tp), "poly"))) {
    const ir = xaGtypInstPolyEval(nth(2n, tp), nth(1n, tp), null, null, tail(dyn));
    const prefs = xaNthSafe(3n, tp);
    const s0 = head(dyn);
    const s1 = (
      (prefs === null)
        ? s0
        : xaAvlPut(
          " ?efftp-refs",
          xaGtypEffRemapRefs(prefs, nth(1n, ir), s0, ((s0 === null) ? null : s0.get(" ?efftp-refs"))),
          s0
        )
    );
    return cons(nth(0n, ir), cons(s1, nth(2n, ir)));
  } else {
    return cons(tp, dyn);
  }
}

/** Reports whether any type in `xs` derefs to a concrete/rigid type (neither `nil` nor an unbound `"uv"`). */
export function xaGtypAnyConcreteP(xs: unknown, subst: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const d = xaGtypDeref(head(xs), subst);
    if (((!(d === null)) && (!(pairp(d) && al_equal(head(d), "uv"))))) {
      return true;
    } else {
      return xaGtypAnyConcreteP(tail(xs), subst);
    }
  }
}

/** Reports whether a function type `("fn" fps fret)` carries at least one concrete/rigid parameter or return type. */
export function xaGtypFnHasConcreteP(ft: unknown, subst: unknown): unknown {
  return (
    pairp(ft)
      ? (al_equal(head(ft), "fn") ? xaGtypAnyConcreteP(cons(nth(2n, ft), nth(1n, ft)), subst) : null)
      : null
  );
}

/** Checks whether an `ft2` gradual signature `(ptypes . rtype)` has all-0 (completely unannotated) types. */
export function xaGtypFhitUntypedP(fhit: unknown): unknown {
  if ((fhit === null)) {
    return true;
  } else {
    return (al_equal(tail(fhit), 0n) ? xaGtypAllZeroP(head(fhit)) : null);
  }
}

/** Predicate returning `t` when every element in a normalized parameter type list is `0` (`any`). */
export function xaGtypAllZeroP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((!(al_equal(head(xs), 0n)))) {
    return null;
  } else {
    return xaGtypAllZeroP(tail(xs));
  }
}

/** Builds a list of `n` `nil` (`any`) parameter slots for unannotated fixed-arity user functions. */
export function xaGtypMkNils(n: bigint, acc: readonly unknown[]): readonly unknown[] {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaGtypMkNils((n - 1n), cons(null, acc));
  }
}

/** Collects expected normalized parameter types for a fixed-arity builtin used as a first-class value. */
export function xaGtypBiArgTypes(bi: unknown, arity: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx >= arity)) {
    return reverse(acc);
  } else {
    return xaGtypBiArgTypes(bi, arity, (idx + 1n), cons(xaGtypNormBase(xaTypBuiltinArgType(bi, arity, idx)), acc));
  }
}

/** Extracts the primary (first) value type when a multi-value `("values" ts ...)` appears in a single-value position. */
export function xaGtypPrimaryType(val: unknown, subst: unknown): unknown {
  const d = xaGtypDeref(val, subst);
  if ((pairp(d) && al_equal(head(d), "values"))) {
    if (pairp(nth(1n, d))) {
      return head(nth(1n, d));
    } else {
      return "nil";
    }
  } else {
    return val;
  }
}

/** Fast predicate testing whether any argument type in `xs` resolves to a multi-value `("values" ...)` tuple. */
export function xaGtypPrimaryListNeedP(xs: unknown, subst: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const x = head(xs);
    if ((pairp(x) &&
      al_truthy((() => {
        const d = xaGtypDeref(x, subst);
        return (pairp(d) && al_equal(head(d), "values"));
      })()))) {
      return true;
    } else {
      return xaGtypPrimaryListNeedP(tail(xs), subst);
    }
  }
}

/** Applies `xa-gtyp-primary-type` to every element of a call-argument type list, reusing `xs` when none is `"values"`. */
export function xaGtypPrimaryList(xs: unknown, subst: unknown, acc: unknown): unknown {
  if (((acc === null) && (xaGtypPrimaryListNeedP(xs, subst) === null))) {
    return xs;
  } else {
    return xaGtypPrimaryListLoop(xs, subst, acc);
  }
}

/** Rebuilding loop for `xa-gtyp-primary-list` when at least one element resolves to `"values"`. */
export function xaGtypPrimaryListLoop(xs: unknown, subst: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaGtypPrimaryListLoop(tail(xs), subst, cons(xaGtypPrimaryType(head(xs), subst), acc));
  }
}

/** Looks up a module or external `.xao2` function's computed capability effect `("eff" mask efdecl)` from ` ?xfglobs` (` ?xf`/` ?xc`) and ` ?fneffdecl:` in `st0`. */
export function xaGtypFnCapEff(nm: unknown, st0: unknown): unknown {
  if ((st0 === null)) {
    return null;
  } else {
    const globs = xaSbGetVal(" ?xfglobs", st0);
    const hit = ((globs === null) ? null : xaSbGet((" ?xf " + stringDowncase(nm)), globs));
    const efdecl = (al_truthy(xaSbHasP(" ?has_fneffdecl", st0)) ? xaSbGetVal((" ?fneffdecl:" + nm), st0) : null);
    if ((!(hit === null))) {
      return ["eff", tail(hit), efdecl];
    } else {
      const xhit = ((globs === null) ? null : xaFncapExtLookup(nm, globs));
      if ((!(xhit === null))) {
        return ["eff", tail(xhit), efdecl];
      } else if ((!(efdecl === null))) {
        return ["eff", 0n, efdecl];
      } else {
        return null;
      }
    }
  }
}

/** Replaces rigid effect variable names belonging to `fneff` with named `("euv" ev)` placeholders at a polymorphic call site. */
export function xaGtypInstEffVars(evs: unknown, fneff: unknown, acc: unknown): unknown {
  if ((evs === null)) {
    return reverse(acc);
  } else {
    const ev = head(evs);
    return xaGtypInstEffVars(tail(evs), fneff, cons(((stringp(ev) && al_truthy(xaStrInListP(ev, fneff))) ? ["euv", ev] : ev), acc));
  }
}

/** Checks whether any rigid effect variable name in `evs` belongs to `fneff`. */
export function xaGtypEvarsAnyInP(evs: unknown, fneff: unknown): unknown {
  if ((evs === null)) {
    return null;
  } else if ((stringp(head(evs)) && al_truthy(xaStrInListP(head(evs), fneff)))) {
    return true;
  } else {
    return xaGtypEvarsAnyInP(tail(evs), fneff);
  }
}

/**
 * Substitutes each rigid effect variable in `evs` using `emap`. A variable bound to an UNKNOWN effect stands for
 * `!dyn` (bit 256): always for `'ndyn` (an argument of unknown type met it where nothing but this checker
 * accounts for it, such as the nominal `!e` of `(Router !e)`) and, for a nominal effect argument of a TYPE
 * (`nomty`), for `'dyn` too, so an unknown effect never reads back as a definite one a later `(Router !pure)`
 * could claim. An unbound variable (no argument mentions it, or the argument was the `nil` literal) and any
 * other `'dyn` binding (whose callable the capability pass's typed-effect argument checks account for)
 * contribute nothing; when nothing else remains (`open`) the result is `nil`, the unconstrained effect.
 */
export function xaGtypSubstEffVarsLoop(evs: unknown, fneff: unknown, emap: unknown, mask: unknown, outevs: unknown, nomty: unknown, open: unknown): unknown {
  if ((evs === null)) {
    if ((al_truthy(open) && al_equal(mask, 0n) && (outevs === null))) {
      return null;
    } else {
      return ["eff", mask, outevs];
    }
  } else {
    const ev = head(evs);
    if ((stringp(ev) && al_truthy(xaStrInListP(ev, fneff)))) {
      const hit = xaAvlGet(ev, emap);
      const hv = ((hit === null) ? null : tail(hit));
      if ((al_eq(hv, sym("ndyn")) || (al_truthy(nomty) && al_eq(hv, sym("dyn"))))) {
        return xaGtypSubstEffVarsLoop(tail(evs), fneff, emap, (mask | 256n), outevs, nomty, open);
      } else if (((hv === null) || al_eq(hv, sym("dyn")))) {
        return xaGtypSubstEffVarsLoop(tail(evs), fneff, emap, mask, outevs, nomty, true);
      } else {
        return xaGtypSubstEffVarsLoop(tail(evs), fneff, emap, (mask | nth(1n, hv)), xaFncapUnionCaps(nth(2n, hv), outevs), nomty, open);
      }
    } else {
      return xaGtypSubstEffVarsLoop(tail(evs), fneff, emap, mask, ((stringp(ev) && al_truthy(xaStrInListP(ev, outevs))) ? outevs : cons(ev, outevs)), nomty, open);
    }
  }
}

/** Drops the effect variables of `fneff` from `evs`, keeping every other entry in order. */
export function xaGtypEvarsMinus(evs: unknown, fneff: unknown, acc: unknown): unknown {
  if ((evs === null)) {
    return reverse(acc);
  } else if ((stringp(head(evs)) && al_truthy(xaStrInListP(head(evs), fneff)))) {
    return xaGtypEvarsMinus(tail(evs), fneff, acc);
  } else {
    return xaGtypEvarsMinus(tail(evs), fneff, cons(head(evs), acc));
  }
}

/**
 * Rewrites one `("eff" mask evars)` record under `mode`: `'inst` (call-site placeholders), `'erase` (a
 * first-class reference, which no call instantiates), `'subst` (a call's charge via `emap`) or `'substt` (an
 * instantiated TYPE via `emap`). `nomp` marks a nominal effect argument (`!e` of `(Router !e)`) rather than a
 * function type's effect slot: erasing one, or substituting a `'dyn` binding into one, yields `!dyn` instead of
 * the unconstrained `nil`, which would let the value pass for `(Router !pure)` and charge nothing.
 */
export function xaGtypEffSubstOne(ef: unknown, fneff: unknown, emap: unknown, mode: unknown, nomp: unknown): unknown {
  if (((ef === null) || (fneff === null))) {
    return ef;
  } else if (al_eq(mode, sym("inst"))) {
    return ["eff", nth(1n, ef), xaGtypInstEffVars(nth(2n, ef), fneff, null)];
  } else if (al_eq(mode, sym("erase"))) {
    if ((xaGtypEvarsAnyInP(nth(2n, ef), fneff) === null)) {
      return ef;
    } else if (al_truthy(nomp)) {
      return ["eff", (nth(1n, ef) | 256n), xaGtypEvarsMinus(nth(2n, ef), fneff, null)];
    } else {
      return null;
    }
  } else {
    if (al_truthy(xaGtypEvarsAnyInP(nth(2n, ef), fneff))) {
      return xaGtypSubstEffVarsLoop(nth(2n, ef), fneff, emap, nth(1n, ef), null, (al_truthy(nomp) ? al_eq(mode, sym("substt")) : null), null);
    } else {
      return ef;
    }
  }
}

/** Explicit-stack type rewriter instantiating, substituting, or erasing `fneff` effect vars anywhere in `ty`. */
export function xaGtypRwEffEval(ty: unknown, fneff: unknown, emap: unknown, mode: unknown, kstk: unknown): unknown {
  if (((ty === null) || (fneff === null) || (pairp(ty) === null))) {
    return xaGtypRwEffCont(ty, fneff, emap, mode, kstk);
  } else {
    const tg = head(ty);
    if (al_equal(tg, "fn")) {
      const ps = nth(1n, ty);
      const rt = nth(2n, ty);
      const ef = xaGtypEffSubstOne(xaGtypFnEff(ty), fneff, emap, mode, null);
      if ((ps === null)) {
        return xaGtypRwEffEval(rt, fneff, emap, mode, cons([1n, null, ef], kstk));
      } else {
        return xaGtypRwEffEval(head(ps), fneff, emap, mode, cons([0n, null, tail(ps), rt, ef], kstk));
      }
    } else if (al_equal(tg, "?")) {
      return xaGtypRwEffEval(nth(1n, ty), fneff, emap, mode, cons([2n, xaNthSafe(2n, ty)], kstk));
    } else if (al_equal(tg, "values")) {
      const ts = nth(1n, ty);
      const fl = xaNthSafe(2n, ty);
      if ((ts === null)) {
        return xaGtypRwEffCont(ty, fneff, emap, mode, kstk);
      } else {
        return xaGtypRwEffEval(head(ts), fneff, emap, mode, cons([3n, null, tail(ts), fl], kstk));
      }
    } else if ((al_equal(tg, "g") || al_equal(tg, "m"))) {
      const args = nth(2n, ty);
      const lits = xaNthSafe(3n, ty);
      if ((args === null)) {
        return xaGtypRwEffCont(ty, fneff, emap, mode, kstk);
      } else {
        return xaGtypRwEffEval(head(args), fneff, emap, mode, cons([4n, tg, nth(1n, ty), null, tail(args), lits], kstk));
      }
    } else if (al_equal(tg, "or")) {
      const ms = nth(1n, ty);
      if ((pairp(ms) === null)) {
        return xaGtypRwEffCont(ty, fneff, emap, mode, kstk);
      } else {
        return xaGtypRwEffEval(head(ms), fneff, emap, mode, cons([5n, null, tail(ms)], kstk));
      }
    } else if (al_equal(tg, "u")) {
      return xaGtypRwEffEval(nth(1n, ty), fneff, emap, mode, cons([6n, nth(2n, ty)], kstk));
    } else if (al_equal(tg, "eff")) {
      return xaGtypRwEffCont(xaGtypEffSubstOne(ty, fneff, emap, mode, true), fneff, emap, mode, kstk);
    } else if (al_equal(tg, "vn")) {
      return xaGtypRwEffEval(nth(2n, ty), fneff, emap, mode, cons([8n, nth(1n, ty), nth(3n, ty), xaNthSafe(4n, ty)], kstk));
    } else {
      return xaGtypRwEffCont(ty, fneff, emap, mode, kstk);
    }
  }
}

/** Continuation step for `xa-gtyp-rw-eff-eval` rebuilding rewritten function, optional, values, unique, union, and container types. */
export function xaGtypRwEffCont(val: unknown, fneff: unknown, emap: unknown, mode: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const k = head(fr);
    if (al_equal(k, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypRwEffEval(nth(3n, fr), fneff, emap, mode, cons([1n, reverse(ndone), nth(4n, fr)], rem));
      } else {
        return xaGtypRwEffEval(head(todo), fneff, emap, mode, cons([0n, ndone, tail(todo), nth(3n, fr), nth(4n, fr)], rem));
      }
    } else if (al_equal(k, 1n)) {
      return xaGtypRwEffCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), fneff, emap, mode, rem);
    } else if (al_equal(k, 2n)) {
      const inf = nth(1n, fr);
      return xaGtypRwEffCont(((inf === null) ? ["?", val] : ["?", val, inf]), fneff, emap, mode, rem);
    } else if (al_equal(k, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        const fl = nth(3n, fr);
        return xaGtypRwEffCont(((fl === null) ? ["values", reverse(ndone)] : ["values", reverse(ndone), fl]), fneff, emap, mode, rem);
      } else {
        return xaGtypRwEffEval(head(todo), fneff, emap, mode, cons([3n, ndone, tail(todo), nth(3n, fr)], rem));
      }
    } else if (al_equal(k, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaGtypRwEffCont(xaGtypMkOr(reverse(ndone)), fneff, emap, mode, rem);
      } else {
        return xaGtypRwEffEval(head(todo), fneff, emap, mode, cons([5n, ndone, tail(todo)], rem));
      }
    } else if (al_equal(k, 6n)) {
      return xaGtypRwEffEval(nth(1n, fr), fneff, emap, mode, cons([7n, val], rem));
    } else if (al_equal(k, 7n)) {
      return xaGtypRwEffCont(["u", nth(1n, fr), val], fneff, emap, mode, rem);
    } else if (al_equal(k, 8n)) {
      return xaGtypRwEffCont(xaGtypMkVnK(nth(1n, fr), val, nth(2n, fr), nth(3n, fr)), fneff, emap, mode, rem);
    } else {
      const ndone = cons(val, nth(3n, fr));
      const todo = nth(4n, fr);
      if ((todo === null)) {
        const lits = nth(5n, fr);
        return xaGtypRwEffCont((
          (lits === null)
            ? [nth(1n, fr), nth(2n, fr), reverse(ndone)]
            : [nth(1n, fr), nth(2n, fr), reverse(ndone), lits]
        ), fneff, emap, mode, rem);
      } else {
        return xaGtypRwEffEval(head(todo), fneff, emap, mode, cons([4n, nth(1n, fr), nth(2n, fr), ndone, tail(todo), nth(5n, fr)], rem));
      }
    }
  }
}

/** Applies `xa-gtyp-rw-eff-eval` to every type in `pts`. */
export function xaGtypRwEffList(pts: unknown, fneff: unknown, emap: unknown, mode: unknown, acc: unknown): unknown {
  if ((pts === null)) {
    return reverse(acc);
  } else {
    return xaGtypRwEffList(tail(pts), fneff, emap, mode, cons(xaGtypRwEffEval(head(pts), fneff, emap, mode, null), acc));
  }
}

/**
 * Merges an actual effect `aef` (or `'dyn` when `nil`) into `emap` for each effect variable in `pevs` belonging to
 * `fneff`. A non-nil `invp` marks an INVARIANT occurrence (the effect argument of a nominal type such as `(Sink !e)`),
 * where a second, different actual effect is a type error rather than a bitwise union: `(Sink !pure)` and `(Sink !io)`
 * are unrelated types, so one `!e` can never stand for both.
 */
export function xaGtypBindEffEvarsK(pevs: unknown, aef: unknown, fneff: unknown, emap: unknown, invp: unknown): unknown {
  if ((pevs === null)) {
    return emap;
  } else {
    const ev = head(pevs);
    if ((stringp(ev) && al_truthy(xaStrInListP(ev, fneff)))) {
      const hit = xaAvlGet(ev, emap);
      const _ic = xaGtypChkEffInvariant(ev, hit, aef, invp);
      const nval = (((!(hit === null)) && al_eq(tail(hit), sym("ndyn"))) ? sym("ndyn") : ((aef === null) ? sym("dyn") : ((hit === null) ? aef : (al_eq(tail(hit), sym("dyn")) ? sym("dyn") : ["eff", (nth(1n, tail(hit)) | nth(1n, aef)), xaFncapUnionCaps(nth(2n, aef), nth(2n, tail(hit)))]))));
      return xaGtypBindEffEvarsK(tail(pevs), aef, fneff, xaAvlPut(ev, nval, emap), invp);
    } else {
      return xaGtypBindEffEvarsK(tail(pevs), aef, fneff, emap, invp);
    }
  }
}

/**
 * Rejects a second, different effect bound to the same effect variable at an invariant occurrence, comparing
 * effect sets order-insensitively and rejecting a definite non-!dyn effect paired with an unknown/dynamic one.
 */
export function xaGtypChkEffInvariant(ev: unknown, hit: unknown, aef: unknown, invp: unknown): unknown {
  if (((invp === null) || (hit === null) || (aef === null))) {
    return true;
  } else if ((al_eq(tail(hit), sym("dyn")) || al_eq(tail(hit), sym("ndyn")))) {
    if (al_truthy(xaGtypEffDefiniteP(aef))) {
      throw new Error(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both !dyn and " + xaGtypFmtEff(aef)))));
    } else {
      return true;
    }
  } else if ((xaGtypEffEqP(tail(hit), aef) === null)) {
    throw new Error(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both " + (xaGtypFmtEff(tail(hit)) + (" and " + xaGtypFmtEff(aef)))))));
  } else {
    return true;
  }
}

/**
 * Marks each effect variable of `fneff` in `evs` as `'ndyn` in invariant map `imap`, rejecting a conflict with an
 * already-pinned definite non-!dyn invariant effect.
 */
export function xaGtypBindEffInvUnk(evs: unknown, fneff: unknown, imap: unknown): unknown {
  if ((evs === null)) {
    return imap;
  } else {
    const ev = head(evs);
    if ((stringp(ev) && al_truthy(xaStrInListP(ev, fneff)))) {
      const hit = xaAvlGet(ev, imap);
      if (((!(hit === null)) && pairp(tail(hit)) && al_truthy(xaGtypEffDefiniteP(tail(hit))))) {
        throw new Error(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both " + (xaGtypFmtEff(tail(hit)) + " and !dyn")))));
      } else {
        return xaGtypBindEffInvUnk(tail(evs), fneff, xaAvlPut(ev, sym("ndyn"), imap));
      }
    } else {
      return xaGtypBindEffInvUnk(tail(evs), fneff, imap);
    }
  }
}

/**
 * Covariant binding of effect variables, used where a wider effect still accepts a narrower actual one
 * (a callback parameter's own `(fn ... !e)` annotation).
 */
export function xaGtypBindEffEvars(pevs: unknown, aef: unknown, fneff: unknown, emap: unknown): unknown {
  return xaGtypBindEffEvarsK(pevs, aef, fneff, emap, null);
}

/** Pushes parallel `(param-type . actual-type)` pairs onto a worklist `stk`. */
export function xaGtypPushTypePairs(ps: unknown, as: unknown, stk: unknown): unknown {
  if (((ps === null) || (as === null))) {
    return stk;
  } else {
    return xaGtypPushTypePairs(tail(ps), tail(as), cons(cons(head(ps), head(as)), stk));
  }
}

/** Pushes parallel `(list param-type actual-type invp)` items onto the effect-binding worklist `stk`. */
export function xaGtypPushEffPairs(ps: unknown, as: unknown, invp: unknown, stk: unknown): unknown {
  if (((ps === null) || (as === null))) {
    return stk;
  } else {
    return xaGtypPushEffPairs(tail(ps), tail(as), invp, cons([head(ps), head(as), invp], stk));
  }
}

/** Pushes `(list pt at_i invp)` for every actual type in `ats` onto `stk`. */
export function xaGtypPushEffOneToAll(pt: unknown, ats: unknown, invp: unknown, stk: unknown): unknown {
  if ((ats === null)) {
    return stk;
  } else {
    return xaGtypPushEffOneToAll(pt, tail(ats), invp, cons([pt, head(ats), invp], stk));
  }
}

/** Pushes `(list pt_i at invp)` for every parameter type in `pts` onto `stk`. */
export function xaGtypPushEffAllToOne(pts: unknown, at: unknown, invp: unknown, stk: unknown): unknown {
  if ((pts === null)) {
    return stk;
  } else {
    return xaGtypPushEffAllToOne(tail(pts), at, invp, cons([head(pts), at, invp], stk));
  }
}

/**
 * Tests whether a union member has the same head shape as the actual argument type, so only the member
 * that can really be instantiated at this call site contributes effect bindings.
 */
export function xaGtypEffOrShapeP(m: unknown, at: unknown): unknown {
  return (pairp(m) && (pairp(at) && al_equal(head(m), head(at))));
}

/**
 * Pushes the shape-matching members of a closed union onto the effect-binding worklist, carrying `invp`
 * so a union-wrapped callback (`(or (fn (i64) i64 !e) i64)`) still binds `!e` from the actual argument.
 */
export function xaGtypPushEffOr(ms: unknown, at: unknown, invp: unknown, stk: unknown): unknown {
  if ((ms === null)) {
    return stk;
  } else if (al_truthy(xaGtypEffOrShapeP(head(ms), at))) {
    return xaGtypPushEffOr(tail(ms), at, invp, cons([head(ms), at, invp], stk));
  } else {
    return xaGtypPushEffOr(tail(ms), at, invp, stk);
  }
}

/**
 * Pushes the shape-matching cross product of a union parameter's members and a union ACTUAL's members, so
 * `(or (Router !e) i64)` still binds `!e` when the argument is itself the union `(or (Router !io) i64)`.
 */
export function xaGtypPushEffOrOrs(ms: unknown, ats: unknown, invp: unknown, stk: unknown): unknown {
  if ((ats === null)) {
    return stk;
  } else {
    return xaGtypPushEffOrOrs(ms, tail(ats), invp, xaGtypPushEffOr(ms, head(ats), invp, stk));
  }
}

/**
 * Element terms an actual vector-like type offers to one parameter element position: `(vec T)` and
 * `(vec T N)` offer their element, a heterogeneous or tuple term offers each slot, so a cross-tag
 * coercion (`(vec (fn ... !e))` from `(vec (fn ... !io) 2)`) never drops the effect binding.
 */
export function xaGtypEffVecElems(at: unknown): unknown {
  if ((pairp(at) === null)) {
    return null;
  } else if (al_equal(head(at), "vn")) {
    return [nth(2n, at)];
  } else if ((al_equal(head(at), "g") && al_truthy(xaStrIn(nth(1n, at), "vec", "tuple", "list", "pvec")))) {
    return nth(2n, at);
  } else if ((al_equal(head(at), "h") && al_truthy(xaStrIn(nth(1n, at), "vec", "list")))) {
    return nth(2n, at);
  } else {
    return null;
  }
}

/**
 * Tests whether a parameter type tag names a sequence container whose single element position accepts
 * every slot of a differently tagged actual sequence (`(list T)` from a `(pair A B)`, `(vec T)` from a tuple).
 */
export function xaGtypEffSeqTagP(nm: unknown): unknown {
  return xaStrIn(nm, "vec", "list", "pvec", "tuple");
}

/**
 * Marks every effect variable of `fneff` in `evs` as bound to an UNKNOWN effect `val` (`'dyn` or `'ndyn`, see
 * `xa-gtyp-subst-eff-vars-loop`); `'ndyn` absorbs every other binding and `'dyn` absorbs all but `'ndyn`.
 */
export function xaGtypBindEffMark(evs: unknown, fneff: unknown, emap: unknown, val: unknown): unknown {
  if ((evs === null)) {
    return emap;
  } else {
    const ev = head(evs);
    if ((stringp(ev) && al_truthy(xaStrInListP(ev, fneff)))) {
      const hit = xaAvlGet(ev, emap);
      return xaGtypBindEffMark(tail(evs), fneff, (((!(hit === null)) && al_eq(tail(hit), sym("ndyn"))) ? emap : xaAvlPut(ev, val, emap)), val);
    } else {
      return xaGtypBindEffMark(tail(evs), fneff, emap, val);
    }
  }
}

/** Tags every type in `pts` with invariant flag `invp`, prepending `(cons ty invp)` items onto `acc`. */
export function xaGtypTagInvList(pts: unknown, invp: unknown, acc: unknown): unknown {
  if ((pairp(pts) === null)) {
    return acc;
  } else {
    return xaGtypTagInvList(tail(pts), invp, cons(cons(head(pts), invp), acc));
  }
}

/**
 * Tags each type argument of a `("g"/"m" name args)` term with per-position invariance (`'strict` and `'contra`
 * force `t`), prepending `(cons arg ninv)` items onto `acc`.
 */
export function xaGtypTagInvG(name: unknown, mode: unknown, args: unknown, invp: unknown, idx: unknown, subst: unknown, acc: unknown): unknown {
  if ((pairp(args) === null)) {
    return acc;
  } else {
    const m = xaGtypInvModeAt(name, mode, idx, subst);
    const ninv = (al_truthy(invp) ? invp : (al_eq(m, sym("strict")) || al_eq(m, sym("contra"))));
    return xaGtypTagInvG(name, mode, tail(args), invp, (idx + 1n), subst, cons(cons(head(args), ninv), acc));
  }
}

/**
 * Pushes paired `("g"/"m" name args)` parameter and actual types onto `xa-gtyp-bind-eff-work`'s worklist using
 * each argument position's computed variance (`'strict` and `'contra` force `ninv = t`).
 */
export function xaGtypPushEffGPairs(name: unknown, mode: unknown, pts: unknown, ats: unknown, invp: unknown, idx: unknown, subst: unknown, acc: unknown): unknown {
  if (((pairp(pts) === null) || (pairp(ats) === null))) {
    return acc;
  } else {
    const m = xaGtypInvModeAt(name, mode, idx, subst);
    const ninv = (((invp === null) && al_truthy(xaGtypEffCovAtP(name, idx, subst))) ? sym("cov") : ((al_truthy(invp) || al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) ? true : null));
    return xaGtypPushEffGPairs(name, mode, tail(pts), tail(ats), invp, (idx + 1n), subst, cons([head(pts), head(ats), ninv], acc));
  }
}

/**
 * Splits the effect variables a worklist of `(type . invp)` items mentions into `(fnevs . nomevs)`:
 * covariant callback effect slots go to `fnevs`, while nominal effect arguments (`!e` of `(Router !e)`),
 * function parameter types, and anything nested inside an invariant (`'strict`) or contravariant (`'contra`)
 * container/nominal position go to `nomevs`.
 */
export function xaGtypTypeEvarsSplit(stk: unknown, fnevs: unknown, nomevs: unknown, subst: unknown): unknown {
  if ((stk === null)) {
    return cons(fnevs, nomevs);
  } else {
    const it = head(stk);
    const t0 = head(it);
    const invp = tail(it);
    const rem = tail(stk);
    if ((pairp(t0) === null)) {
      return xaGtypTypeEvarsSplit(rem, fnevs, nomevs, subst);
    } else if (al_equal(head(t0), "eff")) {
      return xaGtypTypeEvarsSplit(rem, fnevs, xaFncapUnionCaps(nth(2n, t0), nomevs), subst);
    } else if (al_equal(head(t0), "fn")) {
      const ef = xaGtypFnEff(t0);
      const r1 = cons(cons(nth(2n, t0), invp), xaGtypTagInvList(nth(1n, t0), true, rem));
      if (al_truthy(invp)) {
        return xaGtypTypeEvarsSplit(r1, fnevs, (pairp(ef) ? xaFncapUnionCaps(nth(2n, ef), nomevs) : nomevs), subst);
      } else {
        return xaGtypTypeEvarsSplit(r1, (pairp(ef) ? xaFncapUnionCaps(nth(2n, ef), fnevs) : fnevs), nomevs, subst);
      }
    } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
      const lits = xaNthSafe(3n, t0);
      const nm = nth(1n, t0);
      return xaGtypTypeEvarsSplit(xaGtypTagInvG(nm, xaGtypInvMode(nm), nth(2n, t0), invp, 0n, subst, (pairp(lits) ? xaGtypTagInvList(lits, invp, rem) : rem)), fnevs, nomevs, subst);
    } else if (al_equal(head(t0), "h")) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypTypeEvarsSplit((pairp(lits) ? xaGtypTagInvList(lits, invp, rem) : rem), fnevs, nomevs, subst);
    } else if ((al_equal(head(t0), "or") || al_equal(head(t0), "values"))) {
      return xaGtypTypeEvarsSplit(xaGtypTagInvList(nth(1n, t0), invp, rem), fnevs, nomevs, subst);
    } else if (al_equal(head(t0), "?")) {
      return xaGtypTypeEvarsSplit(cons(cons(nth(1n, t0), invp), rem), fnevs, nomevs, subst);
    } else if (al_equal(head(t0), "u")) {
      return xaGtypTypeEvarsSplit(cons(cons(nth(1n, t0), invp), cons(cons(nth(2n, t0), invp), rem)), fnevs, nomevs, subst);
    } else if (al_equal(head(t0), "vn")) {
      return xaGtypTypeEvarsSplit(cons(cons(nth(2n, t0), invp), rem), fnevs, nomevs, subst);
    } else {
      return xaGtypTypeEvarsSplit(rem, fnevs, nomevs, subst);
    }
  }
}

/**
 * Binds every effect variable of `fneff` mentioned in `pts` (under invariant flag `invp` and substitution `subst`)
 * to an unknown effect, updating `(emap . imap)`: covariant slots mark `'dyn` in `emap`, nominal/invariant/
 * contravariant slots mark `'ndyn` in `imap`.
 */
export function xaGtypBindEffUnknownPair(pts: unknown, invp: unknown, fneff: unknown, subst: unknown, emap: unknown, imap: unknown): unknown {
  const sp = xaGtypTypeEvarsSplit(xaGtypTagInvList(pts, invp, null), null, null, subst);
  return cons(
    xaGtypBindEffMark(head(sp), fneff, emap, sym("dyn")),
    xaGtypBindEffInvUnk(tail(sp), fneff, imap)
  );
}

/**
 * Reconciles invariant (`imap`) and covariant (`emap`) effect bindings for every callee effect parameter:
 * each invariant binding pins the parameter's exact effect, and any covariant binding must be a sub-effect of it.
 */
export function xaGtypReconcileEffMaps(fneff: unknown, emap: unknown, imap: unknown): unknown {
  if ((fneff === null)) {
    return emap;
  } else {
    const ev = head(fneff);
    const ihit = xaAvlGet(ev, imap);
    const chit = xaAvlGet(ev, emap);
    if ((ihit === null)) {
      return xaGtypReconcileEffMaps(tail(fneff), emap, imap);
    } else if ((al_eq(tail(ihit), sym("ndyn")) || al_eq(tail(ihit), sym("dyn")))) {
      const nval = (
        (al_eq(tail(ihit), sym("ndyn")) || ((!(chit === null)) && al_eq(tail(chit), sym("ndyn"))))
          ? sym("ndyn")
          : sym("dyn")
      );
      return xaGtypReconcileEffMaps(tail(fneff), xaAvlPut(ev, nval, emap), imap);
    } else if ((chit === null)) {
      return xaGtypReconcileEffMaps(tail(fneff), xaAvlPut(ev, tail(ihit), emap), imap);
    } else if ((al_eq(tail(chit), sym("dyn")) || al_eq(tail(chit), sym("ndyn")))) {
      if (al_truthy(xaGtypEffDefiniteP(tail(ihit)))) {
        throw new Error(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both " + (xaGtypFmtEff(tail(ihit)) + " and !dyn")))));
      } else {
        return xaGtypReconcileEffMaps(tail(fneff), xaAvlPut(ev, tail(ihit), emap), imap);
      }
    } else if (al_truthy(xaGtypEffSubP(tail(chit), tail(ihit)))) {
      return xaGtypReconcileEffMaps(tail(fneff), xaAvlPut(ev, tail(ihit), emap), imap);
    } else {
      throw new Error(("Type error: effect argument !" + (ev + (" of an invariant type is bound to both " + (xaGtypFmtEff(tail(ihit)) + (" and " + xaGtypFmtEff(tail(chit))))))));
    }
  }
}

/**
 * Effect variables of `fneff` that no raw parameter type in `rawps` mentions: only the return type publishes
 * them, so no argument can bind them.
 */
export function xaGtypRetOnlyEvars(rawps: unknown, fneff: unknown): unknown {
  if ((fneff === null)) {
    return null;
  } else {
    return xaGtypEvarsMinus(fneff, xaFncapRawtEvars(rawps, null), null);
  }
}

/**
 * The `("eff" mask nil)` record of `fn`'s own inferred capabilities when it has return-only effect variables
 * and some capability, else nil. Every callable `fn`'s body builds into its result is charged to `fn`, so those
 * capabilities bound what a callback typed with such a variable can do; a function with none keeps the variable
 * polymorphic, as the phantom effect argument of a generated constructor (`make-Phantom`) needs.
 */
export function xaGtypRetOnlyEff(fn: unknown, rawps: unknown, fneff: unknown, st0: unknown): unknown {
  if ((xaGtypRetOnlyEvars(rawps, fneff) === null)) {
    return null;
  } else {
    const ce = xaGtypFnCapEff(fn, st0);
    const m = (pairp(ce) ? nth(1n, ce) : 0n);
    if ((numberp(m) && (!(al_equal(m, 0n))))) {
      return ["eff", m, null];
    } else {
      return null;
    }
  }
}

/** Binds each effect variable of `evs` the call left unbound in `emap` to `eff`. */
export function xaGtypBindRoLoop(evs: unknown, eff: unknown, emap: unknown): unknown {
  if ((evs === null)) {
    return emap;
  } else if ((!(xaAvlGet(head(evs), emap) === null))) {
    return xaGtypBindRoLoop(tail(evs), eff, emap);
  } else {
    return xaGtypBindRoLoop(tail(evs), eff, xaAvlPut(head(evs), eff, emap));
  }
}

/**
 * Binds the return-only effect variables of a call to `hn` to `hn`'s own capabilities (`xa-gtyp-ret-only-eff`),
 * so `(specs ls)` of `(def (specs !e) ((ls (list i64))) -> (list (ChildSpec sym sym !e)) (!io !actors !e) ...)`
 * reads back as `(list (ChildSpec sym sym (!io !actors)))`, never as a polymorphic result passing for `!pure`.
 */
export function xaGtypBindRetOnly(hn: unknown, rawps: unknown, fneff: unknown, st0: unknown, emap: unknown): unknown {
  const eff = xaGtypRetOnlyEff(hn, rawps, fneff, st0);
  if ((eff === null)) {
    return emap;
  } else {
    return xaGtypBindRoLoop(xaGtypRetOnlyEvars(rawps, fneff), eff, emap);
  }
}

/**
 * Extends the skolem type map of `fn`'s body check so each return-only effect variable reads as `fn`'s own
 * capabilities (`xa-gtyp-ret-only-eff`), exactly what every call site binds it to.
 */
export function xaGtypRetOnlyTmap(fn: unknown, rawps: unknown, st0: unknown, tmap: unknown): unknown {
  const fneff = ((st0 === null) ? null : xaSbGetVal((" ?gfneff:" + fn), st0));
  const eff = xaGtypRetOnlyEff(fn, rawps, fneff, st0);
  if ((eff === null)) {
    return tmap;
  } else {
    return xaGtypRoTmapLoop(xaGtypRetOnlyEvars(rawps, fneff), eff, tmap);
  }
}

/** Maps the effect token `!ev` of each `ev` in `evs` to `eff` in `tmap`. */
export function xaGtypRoTmapLoop(evs: unknown, eff: unknown, tmap: unknown): unknown {
  if ((evs === null)) {
    return tmap;
  } else {
    return xaGtypRoTmapLoop(tail(evs), eff, xaAvlPut(("!" + head(evs)), eff, tmap));
  }
}

/**
 * True when actual type `at` says nothing about the effects the structured parameter type `pt` carries: gradual
 * `any`, an unbound unification variable, the heterogeneous-slot marker, a heterogeneous literal that records no
 * element types, or a bare container name standing for any instance of `pt`. A `(Router !e)` parameter met by
 * such an argument cannot bind `!e`; leaving it unbound would charge nothing for the callbacks inside.
 */
export function xaGtypEffAtUnknownP(pt: unknown, at: unknown): unknown {
  if ((at === null)) {
    return true;
  } else if (al_equal(at, "__het__")) {
    return true;
  } else if (stringp(at)) {
    return ((al_equal(head(pt), "g") || al_equal(head(pt), "m")) ? xaGtypGradualCompatP(pt, at) : null);
  } else if (al_equal(head(at), "uv")) {
    return true;
  } else if (al_equal(head(at), "h")) {
    return al_bool((xaGtypHetElems(at) === null));
  } else {
    return null;
  }
}

/**
 * Explicit-worklist matcher binding callee effect parameters `fneff` from instantiated param types and actual arg
 * types. Each worklist entry carries `(list pt at invp)` so nominal effect arguments and types nested inside a
 * strict invariant container (`(pid M)`) pin exact bindings in `imap`, while covariant callback occurrences collect
 * lower bounds in `emap` checked as sub-effects by `xa-gtyp-reconcile-eff-maps`.
 */
export function xaGtypBindEffWork(stk: unknown, fneff: unknown, subst: unknown, emap: unknown, imap: unknown): unknown {
  if ((stk === null)) {
    return xaGtypReconcileEffMaps(fneff, emap, imap);
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const pt = nth(0n, it);
    const at = xaGtypDeref(nth(1n, it), subst);
    const invp = nth(2n, it);
    if (((pt === null) || (pairp(pt) === null) || al_equal(at, "nil") || al_equal(at, "__err__"))) {
      return xaGtypBindEffWork(rem, fneff, subst, emap, imap);
    } else {
      const tg = head(pt);
      if (((xaStrIn(tg, "eff", "fn", "?", "or") === null) && al_truthy(xaGtypEffAtUnknownP(pt, at)))) {
        const res = xaGtypBindEffUnknownPair([pt], invp, fneff, subst, emap, imap);
        return xaGtypBindEffWork(rem, fneff, subst, head(res), tail(res));
      } else if ((pairp(at) && al_equal(head(at), "u"))) {
        return xaGtypBindEffWork(cons([pt, nth(1n, at), invp], cons([pt, nth(2n, at), invp], rem)), fneff, subst, emap, imap);
      } else if (((!(al_equal(tg, "or"))) && al_truthy(xaGtypOrP(at)))) {
        return xaGtypBindEffWork(xaGtypPushEffOneToAll(pt, nth(1n, at), invp, rem), fneff, subst, emap, imap);
      } else if (((!(al_equal(tg, "?"))) && pairp(at) && al_equal(head(at), "?"))) {
        return xaGtypBindEffWork(cons([pt, nth(1n, at), invp], rem), fneff, subst, emap, imap);
      } else if (al_equal(tg, "fn")) {
        const pef = xaGtypFnEff(pt);
        const atfn = (pairp(at) && al_equal(head(at), "fn"));
        const aef0 = (al_truthy(atfn) ? xaGtypFnEff(at) : null);
        const aef = ((pairp(aef0) && al_truthy(xaGtypEvarsHasEuvP(nth(2n, aef0)))) ? null : aef0);
        const hasp = ((!(pef === null)) ? xaGtypEvarsAnyInP(nth(2n, pef), fneff) : null);
        const emap1 = (
          ((invp === null) && al_truthy(hasp))
            ? xaGtypBindEffEvars(nth(2n, pef), aef, fneff, emap)
            : emap
        );
        const imap1 = (
          ((!(invp === null)) && al_truthy(hasp))
            ? (
              (!(aef === null))
                ? xaGtypBindEffEvarsK(nth(2n, pef), aef, fneff, imap, true)
                : xaGtypBindEffInvUnk(nth(2n, pef), fneff, imap)
            )
            : imap
        );
        if (al_truthy(atfn)) {
          return xaGtypBindEffWork(xaGtypPushEffPairs(nth(1n, pt), nth(1n, at), true, cons([nth(2n, pt), nth(2n, at), invp], rem)), fneff, subst, emap1, imap1);
        } else {
          const r1 = xaGtypBindEffUnknownPair([nth(2n, pt)], invp, fneff, subst, emap1, imap1);
          const r2 = xaGtypBindEffUnknownPair(nth(1n, pt), true, fneff, subst, head(r1), tail(r1));
          return xaGtypBindEffWork(rem, fneff, subst, head(r2), tail(r2));
        }
      } else if (al_equal(tg, "?")) {
        if ((pairp(at) && al_equal(head(at), "?"))) {
          return xaGtypBindEffWork(cons([nth(1n, pt), nth(1n, at), invp], rem), fneff, subst, emap, imap);
        } else if (al_equal(at, "nil")) {
          return xaGtypBindEffWork(rem, fneff, subst, emap, imap);
        } else {
          return xaGtypBindEffWork(cons([nth(1n, pt), at, invp], rem), fneff, subst, emap, imap);
        }
      } else if (((al_equal(tg, "g") || al_equal(tg, "m")) &&
        pairp(at) &&
        (al_equal(head(at), "g") || al_equal(head(at), "m")) &&
        al_equal(nth(1n, pt), nth(1n, at)))) {
        return xaGtypBindEffWork(xaGtypPushEffGPairs(nth(1n, pt), xaGtypInvMode(nth(1n, pt)), nth(2n, pt), nth(2n, at), invp, 0n, subst, rem), fneff, subst, emap, imap);
      } else if ((al_equal(tg, "g") &&
        al_equal(nth(1n, pt), "pair") &&
        al_equal(xaListLen(nth(2n, pt)), 2n) &&
        pairp(at) &&
        (al_equal(head(at), "g") || al_equal(head(at), "h")) &&
        al_equal(nth(1n, at), "list") &&
        pairp(nth(2n, at)))) {
        return xaGtypBindEffWork(cons([nth(0n, nth(2n, pt)), head(nth(2n, at)), invp], cons([nth(1n, nth(2n, pt)), at, invp], rem)), fneff, subst, emap, imap);
      } else if ((al_equal(tg, "g") &&
        al_equal(nth(1n, pt), "list") &&
        al_equal(xaListLen(nth(2n, pt)), 1n) &&
        pairp(at) &&
        al_equal(head(at), "g") &&
        al_equal(nth(1n, at), "pair") &&
        al_equal(xaListLen(nth(2n, at)), 2n))) {
        return xaGtypBindEffWork(cons([head(nth(2n, pt)), nth(0n, nth(2n, at)), invp], cons([pt, nth(1n, nth(2n, at)), invp], rem)), fneff, subst, emap, imap);
      } else if ((al_equal(tg, "g") &&
        al_equal(nth(1n, pt), "tuple") &&
        pairp(nth(2n, pt)) &&
        pairp(xaGtypEffVecElems(at)))) {
        const es = xaGtypEffVecElems(at);
        return xaGtypBindEffWork((
          al_equal(xaListLen(es), xaListLen(nth(2n, pt)))
            ? xaGtypPushEffPairs(nth(2n, pt), es, invp, rem)
            : xaGtypPushEffAllToOne(nth(2n, pt), head(es), invp, rem)
        ), fneff, subst, emap, imap);
      } else if ((al_equal(tg, "g") &&
        al_truthy(xaGtypEffSeqTagP(nth(1n, pt))) &&
        al_equal(xaListLen(nth(2n, pt)), 1n) &&
        pairp(xaGtypEffVecElems(at)))) {
        return xaGtypBindEffWork(xaGtypPushEffOneToAll(head(nth(2n, pt)), xaGtypEffVecElems(at), invp, rem), fneff, subst, emap, imap);
      } else if (al_equal(tg, "or")) {
        const ats = ((pairp(at) && al_equal(head(at), "or")) ? nth(1n, at) : [at]);
        const sel = xaGtypPushEffOrOrs(nth(1n, pt), ats, invp, null);
        return xaGtypBindEffWork(xaRevPrepend(((sel === null) ? xaGtypPushEffAllToOne(nth(1n, pt), at, invp, null) : sel), rem), fneff, subst, emap, imap);
      } else if ((al_equal(tg, "values") && pairp(at) && al_equal(head(at), "values"))) {
        return xaGtypBindEffWork(xaGtypPushEffPairs(nth(1n, pt), nth(1n, at), invp, rem), fneff, subst, emap, imap);
      } else if (al_equal(tg, "vn")) {
        const es = xaGtypEffVecElems(at);
        return xaGtypBindEffWork(((es === null) ? rem : xaGtypPushEffOneToAll(nth(2n, pt), es, invp, rem)), fneff, subst, emap, imap);
      } else if ((al_equal(tg, "eff") && al_eq(invp, sym("cov")))) {
        const defp = (
          pairp(at) &&
          (al_equal(head(at), "eff") && al_bool((xaGtypEvarsHasEuvP(nth(2n, at)) === null)))
        );
        const inp = xaGtypEvarsAnyInP(nth(2n, pt), fneff);
        return xaGtypBindEffWork(rem, fneff, subst, ((al_truthy(defp) && al_truthy(inp)) ? xaGtypBindEffEvars(nth(2n, pt), at, fneff, emap) : emap), (((at === null) || (inp === null)) ? imap : (al_truthy(defp) ? imap : xaGtypBindEffInvUnk(nth(2n, pt), fneff, imap))));
      } else if (al_equal(tg, "eff")) {
        return xaGtypBindEffWork(rem, fneff, subst, emap, (((at === null) || (xaGtypEvarsAnyInP(nth(2n, pt), fneff) === null)) ? imap : ((pairp(at) && al_equal(head(at), "eff") && (xaGtypEvarsHasEuvP(nth(2n, at)) === null)) ? xaGtypBindEffEvarsK(nth(2n, pt), at, fneff, imap, true) : xaGtypBindEffInvUnk(nth(2n, pt), fneff, imap))));
      } else {
        const res = xaGtypBindEffUnknownPair([pt], invp, fneff, subst, emap, imap);
        return xaGtypBindEffWork(rem, fneff, subst, head(res), tail(res));
      }
    }
  }
}

/** Instantiates rigid effect parameters `fneff` inside instantiated callee parameter types `iptypes` at a call site. */
export function xaGtypInstEffPtypes(pts: unknown, fneff: unknown, acc: unknown): unknown {
  return xaGtypRwEffList(pts, fneff, null, sym("inst"), acc);
}

/** Unwraps an optional `("p" min_gid inner)` poly-scheme wrapper when inspecting local function types. */
export function xaGtypUnwrapPoly(vt: unknown): unknown {
  if ((pairp(vt) && al_equal(head(vt), "p"))) {
    return nth(2n, vt);
  } else {
    return vt;
  }
}

/**
 * Analyzes a callable argument executed by a higher-order form (`xa-try`, `spawn`, `pmap*`, `pfold`, `__xa_future`,
 * `__xa_par_run`, `funcall`/`apply`, or an effect-polymorphic callee) inside a lambda body, returning
 * `(list nstk nmask nevs)` or `nil` when the callee is dynamic/unknown (an `extern-c` name is never a builtin).
 */
export function xaGtypLamEffHoArg(targ: unknown, shad: unknown, env: unknown, state: unknown, subst: unknown, rem: unknown, mask: unknown, evs: unknown): unknown {
  if (al_truthy(xaFncapIsInlineLamP(targ))) {
    const lh = xaParseLambdaHdr(tail(targ));
    const nshad = xaSymSetAddList(nth(1n, lh), shad);
    return [xaPushExprsWith(nshad, rem, nth(4n, lh)), mask, evs];
  } else if (symbolp(targ)) {
    const tn = al_str(targ);
    if (al_truthy(xaSbHasP(tn, shad))) {
      return null;
    } else if ((!(xaAvlGet(tn, head(env)) === null))) {
      const vt = xaGtypDeref(xaGtypUnwrapPoly(tail(xaAvlGet(tn, head(env)))), subst);
      if ((pairp(vt) && al_equal(head(vt), "fn") && (!(xaGtypFnEff(vt) === null)))) {
        const ve = xaGtypFnEff(vt);
        if (al_truthy(xaGtypEvarsHasEuvP(nth(2n, ve)))) {
          return null;
        } else {
          return [rem, (mask | nth(1n, ve)), xaFncapUnionCaps(nth(2n, ve), evs)];
        }
      } else {
        return null;
      }
    } else if (al_truthy(xaSbHasP(tn, al_vec_ref(state, 1n)))) {
      if (((!(xaSbGetVal((" ?fneffdecl:" + tn), al_vec_ref(state, 3n)) === null)) ||
        (!(xaFncapCalleeEffParams(tn, al_vec_ref(state, 3n)) === null)))) {
        return null;
      } else {
        const fe = xaGtypFnCapEff(tn, al_vec_ref(state, 3n));
        if ((fe === null)) {
          return null;
        } else {
          return [rem, (mask | nth(1n, fe)), evs];
        }
      }
    } else if (((xaExternCP(tn, al_vec_ref(state, 3n)) === null) && (!(xaBuiltinInfo(xaBiName(tn)) === null)))) {
      const bn = xaBiName(tn);
      const thk = xaFncapHoKind(bn);
      if ((!(thk === null))) {
        return null;
      } else {
        const rc = xaOpRequiredCap(bn);
        return [rem, ((rc === null) ? mask : (mask | xaCapOneMask(rc))), evs];
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Explicit-stack predicate testing whether a raw type mentions an effect var in `efdecl`, either on a nested
 * `(fn ... eff)` annotation or as the effect ARGUMENT of an effect-parameterized nominal type (`(Router !e)`);
 * missing the second form made every lambda that captures such a value look dynamic-effect.
 */
export function xaGtypRawtHasEvarP(stk: unknown, efdecl: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const t0 = head(stk);
    const rem = tail(stk);
    if ((pairp(t0) && al_truthy(xaProperListP(t0)) && symbolp(head(t0)))) {
      const hs = stringDowncase(al_str(head(t0)));
      const as = tail(t0);
      if ((al_equal(hs, "fn") && al_equal(xaListLen(as), 3n) && al_truthy(xaProperListP(nth(0n, as))))) {
        const pe = xaParseFnTypeEff(nth(2n, as), null, null);
        if (((!(pe === null)) && al_truthy(xaFncapAnyInListP(nth(2n, pe), efdecl)))) {
          return true;
        } else {
          return xaGtypRawtHasEvarP(cons(nth(1n, as), xaRevPrepend(nth(0n, as), rem)), efdecl);
        }
      } else if ((al_equal(hs, "fn") && al_equal(xaListLen(as), 2n) && al_truthy(xaProperListP(nth(0n, as))))) {
        return xaGtypRawtHasEvarP(cons(nth(1n, as), xaRevPrepend(nth(0n, as), rem)), efdecl);
      } else if (al_truthy(xaEffListTargP(t0))) {
        return xaGtypRawtHasEvarP(xaRevPrepend(t0, rem), efdecl);
      } else {
        return xaGtypRawtHasEvarP(xaRevPrepend(as, rem), efdecl);
      }
    } else {
      const ev = xaEffTokenName(t0);
      if ((stringp(ev) && al_truthy(xaStrInListP(ev, efdecl)))) {
        return true;
      } else {
        return xaGtypRawtHasEvarP(rem, efdecl);
      }
    }
  }
}

/** Verifies that every declared effect variable in `efdecl` occurs somewhere inside callee raw parameter types `rawps`. */
export function xaGtypRawpsCoverEfdeclP(efdecl: unknown, rawps: unknown): unknown {
  if ((efdecl === null)) {
    return true;
  } else if (al_truthy(xaGtypRawtHasEvarP(rawps, [head(efdecl)]))) {
    return xaGtypRawpsCoverEfdeclP(tail(efdecl), rawps);
  } else {
    return null;
  }
}

/** Pushes `(rawp . elem)` pairs for every element of `xs` onto a poly-arg matching worklist `stk`. */
export function xaGtypLamEffPushOneToAll(rawp: unknown, xs: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaGtypLamEffPushOneToAll(rawp, tail(xs), cons(cons(rawp, head(xs)), stk));
  }
}

/** Pushes all non-tail expressions of a non-empty `progn` onto `rem`, returning `(last-expr . new-rem)`. */
export function xaGtypLamEffPushProgn(xs: unknown, shad: unknown, rem: unknown): unknown {
  if ((tail(xs) === null)) {
    return cons(head(xs), rem);
  } else {
    return xaGtypLamEffPushProgn(tail(xs), shad, cons(cons(head(xs), shad), rem));
  }
}

/**
 * Explicit-stack folder extracting `(mask . evs)` contributed to `efdecl` from `(raw-param-type . var-type)` pairs for
 * local variables passed to top-level or nested (`?`, `list`, `vec`, `pair`, `tuple`, etc.) effect-polymorphic params.
 */
export function xaGtypLamEffTyFold(stk: unknown, efdecl: unknown, subst: unknown, mask: unknown, evs: unknown): unknown {
  if ((stk === null)) {
    return cons(mask, evs);
  } else {
    const pr = head(stk);
    const rem = tail(stk);
    const rawp = head(pr);
    const vt = xaGtypDeref(xaGtypUnwrapPoly(tail(pr)), subst);
    if ((!(al_truthy(xaGtypRawtHasEvarP([rawp], efdecl))))) {
      return xaGtypLamEffTyFold(rem, efdecl, subst, mask, evs);
    } else if ((pairp(vt) && al_equal(head(vt), "u"))) {
      return xaGtypLamEffTyFold(cons(cons(rawp, nth(1n, vt)), cons(cons(rawp, nth(2n, vt)), rem)), efdecl, subst, mask, evs);
    } else if (((!(xaEffTokenName(rawp) === null)) || al_truthy(xaEffListTargP(rawp)))) {
      if ((pairp(vt) && al_equal(head(vt), "eff") && (xaGtypEvarsHasEuvP(nth(2n, vt)) === null))) {
        return xaGtypLamEffTyFold(rem, efdecl, subst, (mask | nth(1n, vt)), xaFncapUnionCaps(nth(2n, vt), evs));
      } else {
        return null;
      }
    } else if ((!(pairp(rawp) && al_truthy(xaProperListP(rawp)) && symbolp(head(rawp))))) {
      return null;
    } else {
      const hs0 = stringDowncase(al_str(head(rawp)));
      const hs = (((al_len(hs0) > 1n) && al_equal(al_at(hs0, 0n), 33n)) ? al_sub(hs0, 1n, al_len(hs0)) : hs0);
      const as = tail(rawp);
      if ((al_equal(hs, "fn") && al_equal(xaListLen(as), 3n) && al_truthy(xaProperListP(nth(0n, as))))) {
        if ((!(pairp(vt) && al_equal(head(vt), "fn")))) {
          return null;
        } else {
          const pe = xaParseFnTypeEff(nth(2n, as), null, null);
          const hasOut = ((!(pe === null)) ? xaFncapAnyInListP(nth(2n, pe), efdecl) : null);
          const hasIn = xaGtypRawtHasEvarP(cons(nth(1n, as), nth(0n, as)), efdecl);
          const ve = xaGtypFnEff(vt);
          if ((al_truthy(hasOut) && ((ve === null) || al_truthy(xaGtypEvarsHasEuvP(nth(2n, ve)))))) {
            return null;
          } else {
            const m1 = (al_truthy(hasOut) ? (mask | nth(1n, ve)) : mask);
            const e1 = (al_truthy(hasOut) ? xaFncapUnionCaps(nth(2n, ve), evs) : evs);
            if (al_truthy(hasIn)) {
              if ((!(al_equal(xaListLen(nth(0n, as)), xaListLen(nth(1n, vt)))))) {
                return null;
              } else {
                return xaGtypLamEffTyFold(cons(cons(nth(1n, as), nth(2n, vt)), xaGtypPushTypePairs(nth(0n, as), nth(1n, vt), rem)), efdecl, subst, m1, e1);
              }
            } else {
              return xaGtypLamEffTyFold(rem, efdecl, subst, m1, e1);
            }
          }
        }
      } else if ((al_equal(hs, "fn") && al_equal(xaListLen(as), 2n) && al_truthy(xaProperListP(nth(0n, as))))) {
        if ((pairp(vt) &&
          al_equal(head(vt), "fn") &&
          al_equal(xaListLen(nth(0n, as)), xaListLen(nth(1n, vt))))) {
          return xaGtypLamEffTyFold(cons(cons(nth(1n, as), nth(2n, vt)), xaGtypPushTypePairs(nth(0n, as), nth(1n, vt), rem)), efdecl, subst, mask, evs);
        } else {
          return null;
        }
      } else if ((al_equal(hs, "?") && al_equal(xaListLen(as), 1n))) {
        if (al_equal(vt, "nil")) {
          return xaGtypLamEffTyFold(rem, efdecl, subst, mask, evs);
        } else if ((pairp(vt) && al_equal(head(vt), "?"))) {
          return xaGtypLamEffTyFold(cons(cons(head(as), nth(1n, vt)), rem), efdecl, subst, mask, evs);
        } else {
          return xaGtypLamEffTyFold(cons(cons(head(as), vt), rem), efdecl, subst, mask, evs);
        }
      } else if ((al_equal(hs, "list") && al_equal(xaListLen(as), 1n) && al_equal(vt, "nil"))) {
        return xaGtypLamEffTyFold(rem, efdecl, subst, mask, evs);
      } else if ((al_equal(hs, "list") &&
        al_equal(xaListLen(as), 1n) &&
        pairp(vt) &&
        al_equal(head(vt), "g") &&
        al_equal(nth(1n, vt), "pair") &&
        al_equal(xaListLen(nth(2n, vt)), 2n))) {
        return xaGtypLamEffTyFold(cons(cons(head(as), nth(0n, nth(2n, vt))), cons(cons(rawp, nth(1n, nth(2n, vt))), rem)), efdecl, subst, mask, evs);
      } else if ((al_equal(hs, "vec") &&
        al_equal(xaListLen(as), 1n) &&
        pairp(vt) &&
        al_equal(head(vt), "g") &&
        al_equal(nth(1n, vt), "tuple"))) {
        return xaGtypLamEffTyFold(xaGtypLamEffPushOneToAll(head(as), nth(2n, vt), rem), efdecl, subst, mask, evs);
      } else if ((al_equal(hs, "tuple") &&
        pairp(vt) &&
        al_equal(head(vt), "g") &&
        al_equal(nth(1n, vt), "vec") &&
        pairp(xaNthSafe(3n, vt)) &&
        al_equal(xaListLen(nth(3n, vt)), xaListLen(as)))) {
        return xaGtypLamEffTyFold(xaGtypPushTypePairs(as, nth(3n, vt), rem), efdecl, subst, mask, evs);
      } else if ((pairp(vt) && al_equal(head(vt), "h") && pairp(xaNthSafe(2n, vt)))) {
        if ((al_equal(hs, nth(1n, vt)) && al_equal(xaListLen(as), 1n))) {
          return xaGtypLamEffTyFold(xaGtypLamEffPushOneToAll(head(as), nth(2n, vt), rem), efdecl, subst, mask, evs);
        } else if ((al_equal(hs, "tuple") &&
          al_equal(nth(1n, vt), "vec") &&
          al_equal(xaListLen(as), xaListLen(nth(2n, vt))))) {
          return xaGtypLamEffTyFold(xaGtypPushTypePairs(as, nth(2n, vt), rem), efdecl, subst, mask, evs);
        } else {
          return null;
        }
      } else if ((pairp(vt) &&
        (al_equal(head(vt), "g") || al_equal(head(vt), "m")) &&
        al_equal(nth(1n, vt), hs) &&
        al_equal(xaListLen(nth(2n, vt)), xaListLen(as)))) {
        return xaGtypLamEffTyFold(xaGtypPushTypePairs(as, nth(2n, vt), rem), efdecl, subst, mask, evs);
      } else {
        return null;
      }
    }
  }
}

/**
 * Explicit-stack worker matching call arguments against effect-polymorphic raw parameter types (including nested
 * `(? (fn ... !e))`, `(list (fn ... !e))`, `(vec ...)`, `(pair ...)`, `(tuple ...)`, and typed local vars).
 */
export function xaGtypLamEffPolyWork(stk: unknown, efdecl: unknown, shad: unknown, env: unknown, state: unknown, subst: unknown, rem: unknown, mask: unknown, evs: unknown): unknown {
  if ((stk === null)) {
    return [rem, mask, evs];
  } else {
    const pr = head(stk);
    const srem = tail(stk);
    const rawp = head(pr);
    const arg = tail(pr);
    if ((!(al_truthy(xaGtypRawtHasEvarP([rawp], efdecl))))) {
      return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, cons(cons(arg, shad), rem), mask, evs);
    } else if ((pairp(arg) &&
      al_truthy(xaProperListP(arg)) &&
      symbolp(head(arg)) &&
      al_equal(al_str(head(arg)), "if") &&
      al_equal(xaListLen(tail(arg)), 3n))) {
      return xaGtypLamEffPolyWork(cons(cons(rawp, nth(2n, arg)), cons(cons(rawp, nth(3n, arg)), srem)), efdecl, shad, env, state, subst, cons(cons(nth(1n, arg), shad), rem), mask, evs);
    } else if ((pairp(arg) &&
      al_truthy(xaProperListP(arg)) &&
      symbolp(head(arg)) &&
      al_equal(al_str(head(arg)), "progn") &&
      pairp(tail(arg)))) {
      const pgr = xaGtypLamEffPushProgn(tail(arg), shad, rem);
      return xaGtypLamEffPolyWork(cons(cons(rawp, head(pgr)), srem), efdecl, shad, env, state, subst, tail(pgr), mask, evs);
    } else if ((!(pairp(rawp) && al_truthy(xaProperListP(rawp)) && symbolp(head(rawp))))) {
      return null;
    } else {
      const hs0 = stringDowncase(al_str(head(rawp)));
      const hs = (((al_len(hs0) > 1n) && al_equal(al_at(hs0, 0n), 33n)) ? al_sub(hs0, 1n, al_len(hs0)) : hs0);
      const as = tail(rawp);
      const lhit = (
        (symbolp(arg) && (!(arg === null)) && (xaSbHasP(al_str(arg), shad) === null))
          ? xaAvlGet(al_str(arg), head(env))
          : null
      );
      if ((al_equal(hs, "fn") && al_equal(xaListLen(as), 3n) && al_truthy(xaProperListP(nth(0n, as))))) {
        if (al_truthy(xaGtypRawtHasEvarP(cons(nth(1n, as), nth(0n, as)), efdecl))) {
          if ((lhit === null)) {
            return null;
          } else {
            const tr = xaGtypLamEffTyFold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
            if ((tr === null)) {
              return null;
            } else {
              return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr));
            }
          }
        } else {
          const r = xaGtypLamEffHoArg(arg, shad, env, state, subst, rem, mask, evs);
          if ((r === null)) {
            return null;
          } else {
            return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, nth(0n, r), nth(1n, r), nth(2n, r));
          }
        }
      } else if ((al_equal(hs, "?") && al_equal(xaListLen(as), 1n))) {
        if (((arg === null) || al_equal(arg, [sym("quote"), null]))) {
          return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, mask, evs);
        } else if ((!(lhit === null))) {
          const tr = xaGtypLamEffTyFold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
          if ((tr === null)) {
            return null;
          } else {
            return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr));
          }
        } else {
          return xaGtypLamEffPolyWork(cons(cons(head(as), arg), srem), efdecl, shad, env, state, subst, rem, mask, evs);
        }
      } else if ((al_equal(hs, "list") && al_equal(xaListLen(as), 1n))) {
        if (((arg === null) || al_equal(arg, [sym("quote"), null]))) {
          return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, mask, evs);
        } else if ((!(lhit === null))) {
          const tr = xaGtypLamEffTyFold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
          if ((tr === null)) {
            return null;
          } else {
            return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr));
          }
        } else if ((pairp(arg) && al_truthy(xaProperListP(arg)) && symbolp(head(arg)))) {
          const ahn = al_str(head(arg));
          const abn = xaBiName(ahn);
          if ((al_truthy(xaSbHasP(ahn, shad)) ||
            al_truthy(xaSbHasP(ahn, al_vec_ref(state, 1n))) ||
            (!(xaAvlGet(ahn, head(env)) === null)) ||
            al_truthy(xaExternCP(ahn, al_vec_ref(state, 3n))))) {
            return null;
          } else if (al_equal(abn, "list")) {
            return xaGtypLamEffPolyWork(xaGtypLamEffPushOneToAll(head(as), tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs);
          } else if ((al_equal(abn, "cons") && al_equal(xaListLen(tail(arg)), 2n))) {
            return xaGtypLamEffPolyWork(cons(cons(head(as), nth(1n, arg)), cons(cons(rawp, nth(2n, arg)), srem)), efdecl, shad, env, state, subst, rem, mask, evs);
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else if ((al_equal(hs, "vec") && al_equal(xaListLen(as), 1n))) {
        if ((!(lhit === null))) {
          const tr = xaGtypLamEffTyFold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
          if ((tr === null)) {
            return null;
          } else {
            return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr));
          }
        } else if ((pairp(arg) && al_truthy(xaProperListP(arg)) && symbolp(head(arg)))) {
          const ahn = al_str(head(arg));
          const abn = xaBiName(ahn);
          if (((xaSbHasP(ahn, shad) === null) &&
            (xaSbHasP(ahn, al_vec_ref(state, 1n)) === null) &&
            (xaAvlGet(ahn, head(env)) === null) &&
            (xaExternCP(ahn, al_vec_ref(state, 3n)) === null) &&
            al_equal(abn, "vec"))) {
            return xaGtypLamEffPolyWork(xaGtypLamEffPushOneToAll(head(as), tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs);
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else if ((al_equal(hs, "pair") && al_equal(xaListLen(as), 2n))) {
        if ((!(lhit === null))) {
          const tr = xaGtypLamEffTyFold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
          if ((tr === null)) {
            return null;
          } else {
            return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr));
          }
        } else if ((pairp(arg) &&
          al_truthy(xaProperListP(arg)) &&
          symbolp(head(arg)) &&
          al_equal(xaListLen(tail(arg)), 2n))) {
          const ahn = al_str(head(arg));
          const abn = xaBiName(ahn);
          if (((xaSbHasP(ahn, shad) === null) &&
            (xaSbHasP(ahn, al_vec_ref(state, 1n)) === null) &&
            (xaAvlGet(ahn, head(env)) === null) &&
            (xaExternCP(ahn, al_vec_ref(state, 3n)) === null) &&
            al_equal(abn, "cons"))) {
            return xaGtypLamEffPolyWork(cons(cons(nth(0n, as), nth(1n, arg)), cons(cons(nth(1n, as), nth(2n, arg)), srem)), efdecl, shad, env, state, subst, rem, mask, evs);
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else if (al_equal(hs, "tuple")) {
        if ((!(lhit === null))) {
          const tr = xaGtypLamEffTyFold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
          if ((tr === null)) {
            return null;
          } else {
            return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr));
          }
        } else if ((pairp(arg) &&
          al_truthy(xaProperListP(arg)) &&
          symbolp(head(arg)) &&
          al_equal(xaListLen(tail(arg)), xaListLen(as)))) {
          const ahn = al_str(head(arg));
          const abn = xaBiName(ahn);
          if (((xaSbHasP(ahn, shad) === null) &&
            (xaSbHasP(ahn, al_vec_ref(state, 1n)) === null) &&
            (xaAvlGet(ahn, head(env)) === null) &&
            (xaExternCP(ahn, al_vec_ref(state, 3n)) === null) &&
            al_equal(abn, "vec"))) {
            return xaGtypLamEffPolyWork(xaGtypPushTypePairs(as, tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs);
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else {
        if ((lhit === null)) {
          return null;
        } else {
          const tr = xaGtypLamEffTyFold([cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
          if ((tr === null)) {
            return null;
          } else {
            return xaGtypLamEffPolyWork(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr));
          }
        }
      }
    }
  }
}

/**
 * Analyzes positional call arguments to an effect-polymorphic callee inside `xa-gtyp-lam-eff-loop`, folding top-level
 * and nested (`?`, `list`, `vec`, `pair`, `tuple`, etc.) effect-variable args into `(mask, evs)` or returning `nil`.
 */
export function xaGtypLamEffPolyArgs(args: unknown, rawps: unknown, efdecl: unknown, shad: unknown, env: unknown, state: unknown, subst: unknown, rem: unknown, mask: unknown, evs: unknown): unknown {
  return xaGtypLamEffPolyWork(xaGtypPushTypePairs(rawps, args, null), efdecl, shad, env, state, subst, rem, mask, evs);
}

/** Scans every thunk inside `(__xa_par_vec ...)` for `xa-gtyp-lam-eff-loop`, returning `nil` if any thunk is dynamic. */
export function xaGtypLamEffParVec(elems: unknown, shad: unknown, env: unknown, state: unknown, subst: unknown, rem: unknown, mask: unknown, evs: unknown): unknown {
  if ((elems === null)) {
    return [rem, mask, evs];
  } else {
    const r = xaGtypLamEffHoArg(head(elems), shad, env, state, subst, rem, mask, evs);
    if ((r === null)) {
      return null;
    } else {
      return xaGtypLamEffParVec(tail(elems), shad, env, state, subst, nth(0n, r), nth(1n, r), nth(2n, r));
    }
  }
}

/** Explicit-stack fast scanner computing `("eff" mask evars)` of a lambda body under `env` and `state` (`nil` if dynamic/unknown). */
export function xaGtypLamEffLoop(stk: unknown, env: unknown, state: unknown, subst: unknown, mask: unknown, evs: unknown): unknown {
  if ((stk === null)) {
    return ["eff", mask, evs];
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = head(it);
    const shad = tail(it);
    if ((pairp(expr) === null)) {
      return xaGtypLamEffLoop(rem, env, state, subst, mask, evs);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return null;
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaGtypLamEffLoop(rem, env, state, subst, mask, evs);
        } else if (al_equal(hn, "let")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return xaGtypLamEffLoop(rem, env, state, subst, mask, evs);
          } else {
            const bnds = head(args);
            const s1 = xaFncapPushLetRhss(bnds, shad, rem);
            const nshad = xaSymSetAddList(xaO2LetBndNames(bnds, null), shad);
            return xaGtypLamEffLoop(xaPushExprsWith(nshad, s1, tail(args)), env, state, subst, mask, evs);
          }
        } else if (al_equal(hn, "let*")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return xaGtypLamEffLoop(rem, env, state, subst, mask, evs);
          } else {
            const lr = xaFncapPushLetstar(head(args), shad, rem);
            return xaGtypLamEffLoop(xaPushExprsWith(head(lr), tail(lr), tail(args)), env, state, subst, mask, evs);
          }
        } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
            return xaGtypLamEffLoop(rem, env, state, subst, mask, evs);
          } else {
            const nshad = xaSymSetAddList(xaPureParamNames(head(args), null), shad);
            const s1 = cons(cons(nth(1n, args), shad), xaPushExprsWith(nshad, rem, tail(tail(args))));
            return xaGtypLamEffLoop(s1, env, state, subst, mask, evs);
          }
        } else if (al_equal(hn, "lambda")) {
          return xaGtypLamEffLoop(rem, env, state, subst, mask, evs);
        } else if (al_equal(hn, "cond")) {
          return xaGtypLamEffLoop(xaFncapPushCond(args, shad, rem), env, state, subst, mask, evs);
        } else if (al_equal(hn, "case")) {
          if ((pairp(args) === null)) {
            return xaGtypLamEffLoop(rem, env, state, subst, mask, evs);
          } else {
            return xaGtypLamEffLoop(cons(cons(head(args), shad), xaFncapPushCase(tail(args), shad, rem)), env, state, subst, mask, evs);
          }
        } else if ((al_equal(hn, "if") ||
          al_equal(hn, "and") ||
          al_equal(hn, "or") ||
          al_equal(hn, "progn") ||
          al_equal(hn, "values") ||
          al_equal(hn, "with-arena") ||
          al_equal(hn, "catch-return") ||
          al_equal(hn, "return-val") ||
          al_equal(hn, "__xa_while"))) {
          return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, mask, evs);
        } else if ((al_equal(hn, "__xa_uniq") || al_equal(hn, "__xa_setq"))) {
          return xaGtypLamEffLoop((pairp(tail(args)) ? cons(cons(nth(1n, args), shad), rem) : rem), env, state, subst, mask, evs);
        } else if (al_truthy(xaSbHasP(hn, shad))) {
          return null;
        } else if ((!(xaAvlGet(hn, head(env)) === null))) {
          const vt = xaGtypDeref(xaGtypUnwrapPoly(tail(xaAvlGet(hn, head(env)))), subst);
          if ((pairp(vt) && al_equal(head(vt), "fn") && (!(xaGtypFnEff(vt) === null)))) {
            const ve = xaGtypFnEff(vt);
            if (al_truthy(xaGtypEvarsHasEuvP(nth(2n, ve)))) {
              return null;
            } else {
              return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, (mask | nth(1n, ve)), xaFncapUnionCaps(nth(2n, ve), evs));
            }
          } else {
            return null;
          }
        } else if (al_truthy(xaSbHasP(hn, al_vec_ref(state, 1n)))) {
          const st0 = al_vec_ref(state, 3n);
          const fe = xaGtypFnCapEff(hn, st0);
          const efdecl = xaSbGetVal((" ?fneffdecl:" + hn), st0);
          if ((fe === null)) {
            return null;
          } else if ((efdecl === null)) {
            return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, (mask | nth(1n, fe)), evs);
          } else {
            const ghit = xaGtypRawSignature(hn, state);
            const rawps = ((ghit === null) ? null : head(ghit));
            if (((ghit === null) ||
              (!(xaListLen(args) === xaListLen(rawps))) ||
              (!(al_truthy(xaGtypRawpsCoverEfdeclP(efdecl, rawps)))))) {
              return null;
            } else {
              const pr = xaGtypLamEffPolyArgs(args, rawps, efdecl, shad, env, state, subst, rem, (mask | nth(1n, fe)), evs);
              if ((pr === null)) {
                return null;
              } else {
                return xaGtypLamEffLoop(nth(0n, pr), env, state, subst, nth(1n, pr), nth(2n, pr));
              }
            }
          }
        } else if (al_truthy(xaExternCP(hn, al_vec_ref(state, 3n)))) {
          return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, (mask | xaCapOneMask("ffi")), evs);
        } else {
          const bn = xaBiName(hn);
          const rc = xaOpCallRequiredCap(bn, args);
          const hk = xaFncapHoKind(bn);
          if (al_equal(hk, 3n)) {
            if ((pairp(args) === null)) {
              return null;
            } else {
              const sr0 = xaPushExprsWith(shad, rem, tail(args));
              const r0 = xaGtypLamEffHoArg(head(args), shad, env, state, subst, sr0, mask, evs);
              if ((r0 === null)) {
                return null;
              } else {
                return xaGtypLamEffLoop(nth(0n, r0), env, state, subst, nth(1n, r0), nth(2n, r0));
              }
            }
          } else if ((!(hk === null))) {
            const hrc = xaFncapHoReq(hk);
            const m0 = ((hrc === null) ? mask : (mask | xaCapOneMask(hrc)));
            if (al_equal(hk, 7n)) {
              if ((pairp(args) &&
                (tail(args) === null) &&
                pairp(head(args)) &&
                symbolp(head(head(args))) &&
                al_equal(al_str(head(head(args))), "__xa_par_vec"))) {
                const pr = xaGtypLamEffParVec(tail(head(args)), shad, env, state, subst, rem, m0, evs);
                if ((pr === null)) {
                  return null;
                } else {
                  return xaGtypLamEffLoop(nth(0n, pr), env, state, subst, nth(1n, pr), nth(2n, pr));
                }
              } else {
                return null;
              }
            } else if (al_equal(hk, 5n)) {
              if ((pairp(args) && pairp(tail(args)))) {
                const sr0 = xaPushExprsWith(shad, rem, tail(tail(args)));
                const r0 = xaGtypLamEffHoArg(head(args), shad, env, state, subst, sr0, m0, evs);
                if ((r0 === null)) {
                  return null;
                } else {
                  const r1 = xaGtypLamEffHoArg(nth(1n, args), shad, env, state, subst, nth(0n, r0), nth(1n, r0), nth(2n, r0));
                  if ((r1 === null)) {
                    return null;
                  } else {
                    return xaGtypLamEffLoop(nth(0n, r1), env, state, subst, nth(1n, r1), nth(2n, r1));
                  }
                }
              } else {
                return null;
              }
            } else {
              if ((pairp(args) === null)) {
                return null;
              } else {
                const sr0 = xaPushExprsWith(shad, rem, tail(args));
                const r0 = xaGtypLamEffHoArg(head(args), shad, env, state, subst, sr0, m0, evs);
                if ((r0 === null)) {
                  return null;
                } else {
                  return xaGtypLamEffLoop(nth(0n, r0), env, state, subst, nth(1n, r0), nth(2n, r0));
                }
              }
            }
          } else if ((!(rc === null))) {
            return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, (mask | xaCapOneMask(rc)), evs);
          } else {
            return xaGtypLamEffLoop(xaPushExprsWith(shad, rem, args), env, state, subst, mask, evs);
          }
        }
      }
    }
  }
}

/** Computes the static capability effect `("eff" mask evars)` of a lambda body (or `nil` if it performs dynamic calls). */
export function xaGtypLamEffBody(body: unknown, env: unknown, state: unknown, subst: unknown): unknown {
  return xaGtypLamEffLoop(xaPushExprsWith(null, null, body), env, state, subst, 0n, null);
}

/** Validates an inline surface type annotation inside a `lambda`/`bind`/`mv-let` against `st0`, function type params, and effect vars. */
export function xaGtypValidateBodyType(rawt: unknown, state: unknown): unknown {
  const curfn = al_vec_ref(state, 0n);
  const st0 = al_vec_ref(state, 3n);
  const fntps = xaSbGetVal((" ?gfntp:" + curfn), st0);
  const tpset = ((fntps === null) ? null : xaStrListToAvl(fntps, null));
  const fneff = xaSbGetVal((" ?gfneff:" + curfn), st0);
  const effset = ((fneff === null) ? null : xaStrListToAvl(fneff, null));
  const _v1 = xaNormTypeValidateLoop([cons(rawt, null)], st0, true, tpset, true);
  return xaValidateFnTypeEffs([rawt], effset);
}

/** `xa-gtyp-validate-body-type` for a `lambda` parameter or `bind`/`mv-let` binder, where `(values ...)` is never valid. */
export function xaGtypValidateBinderType(rawt: unknown, state: unknown): unknown {
  const _vchk = xaChkNotValuesType(rawt);
  return xaGtypValidateBodyType(rawt, state);
}

/**
 * Allocates parameter bindings for a `(lambda rawps ...)`: typed params use their declared types,
 * while untyped params allocate fresh UVs (or raise under `--strict-types` when `check-strict` is set).
 */
export function xaGtypAllocLamParams(rawps: unknown, env: unknown, gid: unknown, acc: unknown, state: unknown, checkStrict: unknown): unknown {
  if ((rawps === null)) {
    return [env, reverse(acc), gid];
  } else {
    const p = head(rawps);
    const st0 = al_vec_ref(state, 3n);
    const strictP = (
      al_truthy(checkStrict)
        ? (al_bool((!(st0 === null))) && al_bool((!(xaSbGetVal(" ?strict_tc", st0) === null))))
        : null
    );
    if (al_truthy(xaRestMarkerP(p))) {
      const _rok = xaChkRestTailType(tail(rawps));
      const rp = (pairp(tail(rawps)) ? head(tail(rawps)) : null);
      if ((rp === null)) {
        return [env, reverse(acc), gid];
      } else if (pairp(rp)) {
        return xaGtypAllocLamParams(tail(rawps), env, gid, acc, state, checkStrict);
      } else {
        const lt = ["g", "list", [null]];
        return xaGtypAllocLamParams(tail(tail(rawps)), xaGtypEnvPut(al_str(rp), lt, env), gid, cons(lt, acc), state, checkStrict);
      }
    } else if (pairp(p)) {
      const nm = al_str(head(p));
      const rawt = nth(1n, p);
      const _v = xaGtypValidateBinderType(rawt, state);
      const pt = xaGtypRawEval(rawt, al_vec_ref(state, 7n), st0, null);
      return xaGtypAllocLamParams(tail(rawps), xaGtypEnvPut(nm, pt, env), gid, cons(pt, acc), state, checkStrict);
    } else {
      const nm = al_str(p);
      if (al_truthy(strictP)) {
        throw new Error(("Strict type error in " + (al_vec_ref(state, 0n) + (": untyped lambda parameter " + nm))));
      } else {
        const uv = ["uv", gid];
        return xaGtypAllocLamParams(tail(rawps), xaGtypEnvPut(nm, uv, env), (gid + 1n), cons(uv, acc), state, checkStrict);
      }
    }
  }
}

/**
 * Binds `lambda` parameters against expected `(fn (fps...) ...)` parameter types, checking explicit annotations
 * contravariantly (`expected <: declared`) and enforcing `--strict-types` when expected param is `any`.
 */
export function xaGtypBindLamExpected(rawps: unknown, fps: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if (((rawps === null) || (fps === null))) {
    return cons(env, dyn);
  } else {
    const p = head(rawps);
    const fp = head(fps);
    const st0 = al_vec_ref(state, 3n);
    const strictP = (al_bool((!(st0 === null))) && al_bool((!(xaSbGetVal(" ?strict_tc", st0) === null))));
    if (al_truthy(xaRestMarkerP(p))) {
      return xaGtypBindLamExpected(tail(rawps), fps, env, state, dyn);
    } else if (pairp(p)) {
      const nm = al_str(head(p));
      const rawt = nth(1n, p);
      const _v = xaGtypValidateBinderType(rawt, state);
      const pt = xaGtypRawEval(rawt, al_vec_ref(state, 7n), st0, null);
      const ur = xaGtypUnifyOne(fp, pt, dyn);
      if (al_truthy(head(ur))) {
        return xaGtypBindLamExpected(tail(rawps), tail(fps), xaGtypEnvPut(nm, pt, env), state, tail(ur));
      } else {
        throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": lambda parameter " + (nm + (" declared " + (xaGtypFmtEval(pt, head(dyn), null) + (" incompatible with expected " + xaGtypFmtEval(fp, head(dyn), null)))))))));
      }
    } else {
      const nm = al_str(p);
      const dfp = xaGtypDeref(fp, head(dyn));
      if ((al_truthy(strictP) && (dfp === null))) {
        throw new Error(("Strict type error in " + (al_vec_ref(state, 0n) + (": untyped lambda parameter " + nm))));
      } else {
        return xaGtypBindLamExpected(tail(rawps), tail(fps), xaGtypEnvPut(nm, fp, env), state, dyn);
      }
    }
  }
}

/**
 * Binds `mv-let`/`bind` variables slot-by-slot against `ts` (`nil` pads extra untyped slots), validating explicit
 * annotations and unifying each annotated slot against its produced type.
 */
export function xaGtypBindMvletSlots(vars: unknown, ts: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if ((vars === null)) {
    return cons(env, dyn);
  } else {
    const v = head(vars);
    const nm = al_str(xaChkBinderName(v));
    const st = (pairp(ts) ? head(ts) : "nil");
    const rts = (pairp(ts) ? tail(ts) : null);
    const st0 = al_vec_ref(state, 3n);
    if (pairp(v)) {
      const rawt = nth(1n, v);
      const _v = xaGtypValidateBinderType(rawt, state);
      const declt = xaGtypRawEval(rawt, al_vec_ref(state, 7n), st0, null);
      if (((declt === null) || al_equal(st, "__err__"))) {
        return xaGtypBindMvletSlots(tail(vars), rts, xaGtypEnvPut(nm, declt, env), state, dyn);
      } else {
        const ur = xaGtypUnifyOne(st, declt, dyn);
        if (al_truthy(head(ur))) {
          const dyn1 = tail(ur);
          return xaGtypBindMvletSlots(tail(vars), rts, xaGtypEnvPut(nm, xaGtypResolveEval(declt, head(dyn1), null), env), state, dyn1);
        } else {
          throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": bind variable " + (nm + (" expected " + (xaGtypFmtEval(declt, head(dyn), null) + (", got " + xaGtypFmtEval(st, head(dyn), null)))))))));
        }
      }
    } else {
      return xaGtypBindMvletSlots(tail(vars), rts, xaGtypEnvPut(nm, (al_equal(st, "__err__") ? null : xaGtypResolveEval(st, head(dyn), null)), env), state, dyn);
    }
  }
}

/**
 * Binds `mv-let`/`bind` variables when the producer type `prod` is unknown (`any`/`"__err__"`/`"uv"`), validating
 * any explicit annotations and binding unannotated variables to `nil`. Effects are erased at runtime, so a binder
 * annotated with a definite effect claim (`(r (Router !pure))`) never accepts a producer of unknown type.
 */
export function xaGtypBindMvletAny(vars: unknown, prod: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if ((vars === null)) {
    return cons(env, dyn);
  } else {
    const v = head(vars);
    const nm = al_str(xaChkBinderName(v));
    const st0 = al_vec_ref(state, 3n);
    if (pairp(v)) {
      const rawt = nth(1n, v);
      const _v = xaGtypValidateBinderType(rawt, state);
      const declt = xaGtypRawEval(rawt, al_vec_ref(state, 7n), st0, null);
      const _c = (
        ((!(al_equal(prod, "__err__"))) && al_truthy(xaGtypEffCastBadP(declt, head(dyn))))
          ? (() => { throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": bind/mv-let binder " + (nm + (" expected " + (xaGtypFmtEval(declt, head(dyn), null) + ", got any"))))))); })()
          : true
      );
      return xaGtypBindMvletAny(tail(vars), prod, xaGtypEnvPut(nm, declt, env), state, dyn);
    } else {
      return xaGtypBindMvletAny(tail(vars), prod, xaGtypEnvPut(nm, null, env), state, dyn);
    }
  }
}

/**
 * Type-checks `mv-let`/`bind` binders against producer type `pt`, enforcing slot arity on typed `bind`, declared
 * `-> (values ...)`, and `--strict-types` while keeping legacy untyped nil-padding semantics intact.
 */
export function xaGtypBindMvlet(vars: unknown, pt: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  const dpt = xaGtypDeref(pt, head(dyn));
  const nvars = xaListLen(vars);
  const hasAnn = xaPureTypedBinderP(vars);
  const st0 = al_vec_ref(state, 3n);
  const strictP = (al_bool((!(st0 === null))) && al_bool((!(xaSbGetVal(" ?strict_tc", st0) === null))));
  if ((pairp(dpt) && al_equal(head(dpt), "values"))) {
    const ts = nth(1n, dpt);
    const nts = xaListLen(ts);
    const expl = al_bool((!(xaNthSafe(2n, dpt) === null)));
    if (((!(al_equal(nvars, nts))) && (al_truthy(hasAnn) || al_truthy(strictP) || al_truthy(expl)))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": bind/mv-let expected " + (al_str(nvars) + (" values, got " + al_str(nts)))))));
    } else {
      return xaGtypBindMvletSlots(vars, ts, env, state, dyn);
    }
  } else if (((dpt === null) || al_equal(dpt, "__err__") || (pairp(dpt) && al_equal(head(dpt), "uv")))) {
    if ((al_equal(nvars, 1n) && pairp(dpt) && al_equal(head(dpt), "uv") && pairp(head(vars)))) {
      return xaGtypBindMvletSlots(vars, [dpt], env, state, dyn);
    } else {
      return xaGtypBindMvletAny(vars, dpt, env, state, dyn);
    }
  } else if (al_equal(nvars, 1n)) {
    return xaGtypBindMvletSlots(vars, [dpt], env, state, dyn);
  } else if ((al_truthy(hasAnn) || al_truthy(strictP))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": bind/mv-let expected " + (al_str(nvars) + (" values, got single value " + xaGtypFmtEval(dpt, head(dyn), null)))))));
  } else {
    return xaGtypBindMvletSlots(vars, [dpt], env, state, dyn);
  }
}

/** Looks up a raw signature without constructing a prefixed string at each call or function reference. */
export function xaGtypRawSignature(nm: unknown, state: unknown): unknown {
  return xaSbGetVal(nm, al_vec_ref(state, 9n));
}

/** Infers a first-class function type `("fn" params ret [eff])` for a top-level function or builtin reference. */
export function xaGtypFnRefType(nm: unknown, state: unknown, dyn: unknown): unknown {
  const funs = al_vec_ref(state, 1n);
  const ft2 = al_vec_ref(state, 2n);
  const st0 = al_vec_ref(state, 3n);
  const grtbl = al_vec_ref(state, 5n);
  const frec = xaSbGetVal(nm, funs);
  const ghit = xaGtypRawSignature(nm, state);
  const fhit = xaSbGetVal(nm, ft2);
  const grhit0 = xaSbGetVal(nm, grtbl);
  const grw = xaGtypWidenedP(grhit0);
  const grhit = (al_truthy(grw) ? null : grhit0);
  const feff = xaGtypFnCapEff(nm, st0);
  if (((!(ghit === null)) && (!al_truthy(xaGtypRawsigUntypedP(ghit))))) {
    const rawps = head(ghit);
    const rawret = tail(ghit);
    const fntps = xaSbGetVal((" ?gfntp:" + nm), st0);
    const fneff = xaSbGetVal((" ?gfneff:" + nm), st0);
    const fr0 = xaGtypFreshFromList(fntps, null, tail(dyn));
    const alltp = xaSbGetVal(" ?all_tparams", st0);
    const fr = xaGtypFreshTmapLoop([rawps, rawret], alltp, head(fr0), tail(fr0));
    const tmap1 = head(fr);
    const gid1 = tail(fr);
    const subst1 = head(xaGtypEffTpNoteRef(nm, xaGtypTmapNames(tmap1), tmap1, state, dyn));
    const iptypes0 = xaGtypRawList(rawps, tmap1, st0, null);
    const iptypes = ((fneff === null) ? iptypes0 : xaGtypInstEffPtypes(iptypes0, fneff, null));
    const feff1 = ((fneff === null) ? feff : xaGtypEffSubstOne(feff, fneff, null, sym("erase"), null));
    if ((!(rawret === null))) {
      const iret0 = xaGtypRawEval(rawret, tmap1, st0, null);
      const iret = ((fneff === null) ? iret0 : xaGtypRwEffEval(iret0, fneff, null, sym("erase"), null));
      return cons(xaGtypMkFn(iptypes, iret, feff1), cons(subst1, gid1));
    } else if ((!(grhit === null))) {
      const ufr = xaGtypFreshUvsEval(grhit, tmap1, null, null, gid1);
      const iret = (
        (fneff === null)
          ? nth(0n, ufr)
          : xaGtypRwEffEval(nth(0n, ufr), fneff, null, sym("erase"), null)
      );
      return cons(xaGtypMkFn(iptypes, iret, feff1), cons(subst1, nth(2n, ufr)));
    } else if (al_truthy(grw)) {
      return cons(xaGtypMkFn(iptypes, null, feff1), cons(subst1, gid1));
    } else {
      const rbase = ((fhit === null) ? null : xaGtypNormBase(tail(fhit)));
      const iret = (al_truthy(xaTypStypesGenericP(rbase, st0)) ? null : rbase);
      return cons(xaGtypMkFn(iptypes, iret, feff1), cons(subst1, gid1));
    }
  } else if (((!(fhit === null)) && (!al_truthy(xaGtypFhitUntypedP(fhit))))) {
    const ptypes = xaGtypNormList(head(fhit), null);
    if ((!(grhit === null))) {
      const ufr = xaGtypFreshUvsEval(grhit, null, null, null, tail(dyn));
      return cons(xaGtypMkFn(ptypes, nth(0n, ufr), feff), cons(head(dyn), nth(2n, ufr)));
    } else if (al_truthy(grw)) {
      return cons(xaGtypMkFn(ptypes, null, feff), dyn);
    } else {
      const rbase = xaGtypNormBase(tail(fhit));
      const iret = (al_truthy(xaTypStypesGenericP(rbase, st0)) ? null : rbase);
      return cons(xaGtypMkFn(ptypes, iret, feff), dyn);
    }
  } else if ((!(frec === null))) {
    if (((!(grhit === null)) && (!(al_equal(grhit, "fn"))))) {
      const ptypes = xaGtypMkNils(nth(1n, frec), null);
      const ufr = xaGtypFreshUvsEval(grhit, null, null, null, tail(dyn));
      return cons(xaGtypMkFn(ptypes, nth(0n, ufr), feff), cons(head(dyn), nth(2n, ufr)));
    } else {
      return cons(xaGtypMkFn(xaGtypMkNils(nth(1n, frec), null), null, feff), dyn);
    }
  } else {
    const bi = xaBiName(nm);
    const binfo = xaBuiltinInfo(bi);
    if ((binfo === null)) {
      return cons(null, dyn);
    } else if ((head(binfo) < 0n)) {
      return cons("fn", dyn);
    } else {
      const ar = head(binfo);
      const ps = xaGtypBiArgTypes(bi, ar, 0n, null);
      const rt = xaGtypNormBase(xaTypBuiltinRet(bi, ar));
      const rc = xaOpRequiredCap(bi);
      const beff = (
        (!(xaFncapHoKind(bi) === null))
          ? null
          : ["eff", ((rc === null) ? 0n : xaCapOneMask(rc)), null]
      );
      return cons(xaGtypMkFn(ps, rt, beff), dyn);
    }
  }
}

/** Verifies that calling a function value with declared effect `feff` is permitted by the enclosing function's declared caps and effect vars. */
export function xaGtypChkCallEffAllowed(callee: unknown, feff: unknown, state: unknown): unknown {
  const curfn = al_vec_ref(state, 0n);
  const st0 = al_vec_ref(state, 3n);
  if (((feff === null) ||
    (st0 === null) ||
    al_equal(curfn, "<top>") ||
    al_truthy(al_vec_ref(state, 6n)))) {
    return true;
  } else {
    const globs = xaSbGetVal(" ?xfglobs", st0);
    const dhit = ((globs === null) ? null : xaSbGet((" ?xd " + stringDowncase(curfn)), globs));
    if ((dhit === null)) {
      return true;
    } else {
      const dmask = tail(dhit);
      if ((!(al_equal((dmask & 256n), 0n)))) {
        return true;
      } else {
        const efdecl = xaSbGetVal((" ?fneffdecl:" + curfn), st0);
        const allowed = ["eff", dmask, efdecl];
        if (al_truthy(xaGtypEffSubP(feff, allowed))) {
          return true;
        } else {
          throw new Error(("Capability error in " + (curfn + (": calling " + (callee + (" requires effect " + (xaGtypFmtEff(feff) + (" not declared on " + curfn))))))));
        }
      }
    }
  }
}

/**
 * Effect parameters of the function being checked. They are rigid inside its body, so a call through a callback
 * typed with one is charged that very variable instead of instantiating it from the call's own arguments (which
 * would let `(funcall (R2-h x) pure-router)` read `x`'s `!e` as `!pure`).
 */
export function xaGtypScopeEvars(state: unknown): unknown {
  const st0 = al_vec_ref(state, 3n);
  if ((st0 === null)) {
    return null;
  } else {
    return xaSbGetVal((" ?gfneff:" + al_vec_ref(state, 0n)), st0);
  }
}

/**
 * Checks a higher-order call (`funcall`, local fn variable, or direct expression call) against a callee type: exact
 * arity for every `("fn" ...)` term, argument types (fitting list/vector literals as direct calls do via
 * `xa-gtyp-lit-args`), effect bounds, and bidirectional checking of literal lambda arguments.
 */
export function xaGtypCallFnType(callee: unknown, ftype: unknown, arg_vals: unknown, args_orig: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  const ft = xaGtypDeref(ftype, head(dyn));
  if (((ft === null) || al_equal(ft, "fn") || al_equal(ft, "__err__"))) {
    const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
    return cons(null, dyn);
  } else if ((pairp(ft) && al_equal(head(ft), "fn"))) {
    const fps = nth(1n, ft);
    const fret = nth(2n, ft);
    const feff = xaGtypFnEff(ft);
    const want = xaListLen(fps);
    const got = xaListLen(arg_vals);
    if ((!(al_equal(want, got)))) {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": call to " + (callee + (" expects " + (al_str(want) + ((al_equal(want, 1n) ? " argument, got " : " arguments, got ") + al_str(got)))))))));
    } else {
      const evs = xaGtypEvarsMinus(((feff === null) ? null : nth(2n, feff)), xaGtypScopeEvars(state), null);
      const hasEv = pairp(evs);
      const fps1 = (al_truthy(hasEv) ? xaGtypInstEffPtypes(fps, evs, null) : fps);
      const la = xaGtypLitArgs(args_orig, arg_vals, fps1, env, state, dyn, null);
      const dyn1 = xaGtypChkArgPairs(callee, head(la), fps1, state, tail(la));
      const _bs = xaGtypChkBotSinks(callee, head(la), fps1, state, dyn1);
      const _sl = xaGtypChkStrictLamArgs(args_orig, fps1, state, dyn1);
      const dyn2 = xaGtypRefineLambdaArgs(callee, args_orig, arg_vals, fps1, env, state, dyn1);
      const emap = (
        al_truthy(hasEv)
          ? xaGtypBindEffWork(xaGtypPushEffPairs(fps, arg_vals, null, null), evs, head(dyn2), null, null)
          : null
      );
      const feff2 = ((emap === null) ? feff : xaGtypEffSubstOne(feff, evs, emap, sym("subst"), null));
      const _efok = xaGtypChkCallEffAllowed(callee, feff2, state);
      const fret2 = ((emap === null) ? fret : xaGtypRwEffEval(fret, evs, emap, sym("substt"), null));
      return cons(xaGtypResolveEval(fret2, head(dyn2), null), dyn2);
    }
  } else if ((pairp(ft) && al_equal(head(ft), "uv"))) {
    const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
    const gid = tail(dyn);
    const ruv = ["uv", gid];
    const dyn1 = cons(head(dyn), (gid + 1n));
    const ur = xaGtypUnifyOne(ft, ["fn", arg_vals, ruv], dyn1);
    if (al_truthy(head(ur))) {
      return cons(xaGtypResolveEval(ruv, head(tail(ur)), null), tail(ur));
    } else {
      return cons(null, dyn1);
    }
  } else {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": cannot call non-function " + (callee + (" of type " + xaGtypFmtEval(ft, head(dyn), null)))))));
  }
}

/** Counts occurrences of an unbound unification variable `uid` across a worklist of type terms. */
export function xaGtypCountUv(uid: unknown, stk: unknown, subst: unknown, cnt: unknown): unknown {
  if ((stk === null)) {
    return cnt;
  } else {
    const t0 = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((pairp(t0) && al_equal(head(t0), "uv"))) {
      return xaGtypCountUv(uid, rem, subst, (al_equal(nth(1n, t0), uid) ? (cnt + 1n) : cnt));
    } else if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m")))) {
      const s1 = xaRevPrepend(nth(2n, t0), rem);
      const lits = xaNthSafe(3n, t0);
      const s2 = (pairp(lits) ? xaRevPrepend(lits, s1) : s1);
      return xaGtypCountUv(uid, s2, subst, cnt);
    } else if ((pairp(t0) && al_equal(head(t0), "h"))) {
      const lits = xaNthSafe(2n, t0);
      return xaGtypCountUv(uid, (pairp(lits) ? xaRevPrepend(lits, rem) : rem), subst, cnt);
    } else if ((pairp(t0) && al_equal(head(t0), "values"))) {
      return xaGtypCountUv(uid, xaRevPrepend(nth(1n, t0), rem), subst, cnt);
    } else if (al_truthy(xaGtypOrP(t0))) {
      return xaGtypCountUv(uid, xaRevPrepend(nth(1n, t0), rem), subst, cnt);
    } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
      return xaGtypCountUv(uid, cons(nth(1n, t0), rem), subst, cnt);
    } else if ((pairp(t0) && al_equal(head(t0), "u"))) {
      return xaGtypCountUv(uid, cons(nth(1n, t0), cons(nth(2n, t0), rem)), subst, cnt);
    } else if ((pairp(t0) && al_equal(head(t0), "fn"))) {
      return xaGtypCountUv(uid, cons(nth(2n, t0), xaRevPrepend(nth(1n, t0), rem)), subst, cnt);
    } else if (al_truthy(xaGtypVnP(t0))) {
      return xaGtypCountUv(uid, cons(nth(2n, t0), rem), subst, cnt);
    } else {
      return xaGtypCountUv(uid, rem, subst, cnt);
    }
  }
}

/** Widens unconstrained, disconnected lambda-parameter UVs (count == 1) to `nil` (`any`) for gradual interop. */
export function xaGtypCleanOrphanUvs(puvs: unknown, rparams: unknown, allterms: unknown, subst: unknown, acc: unknown): unknown {
  if (((puvs === null) || (rparams === null))) {
    return reverse(acc);
  } else {
    const ou = head(puvs);
    const rp = head(rparams);
    if ((pairp(ou) &&
      al_equal(head(ou), "uv") &&
      pairp(rp) &&
      al_equal(head(rp), "uv") &&
      al_equal(nth(1n, ou), nth(1n, rp)) &&
      al_equal(xaGtypCountUv(nth(1n, ou), allterms, subst, 0n), 1n))) {
      return xaGtypCleanOrphanUvs(tail(puvs), tail(rparams), allterms, subst, cons(null, acc));
    } else {
      return xaGtypCleanOrphanUvs(tail(puvs), tail(rparams), allterms, subst, cons(rp, acc));
    }
  }
}

/** Checks whether a `(lambda ...)` expression has any unannotated parameter, returning the first such name or `nil`. */
export function xaGtypFirstUntypedParam(rawps: unknown): unknown {
  if ((rawps === null)) {
    return null;
  } else if (al_truthy(xaRestMarkerP(head(rawps)))) {
    return xaGtypFirstUntypedParam(tail(rawps));
  } else if (symbolp(head(rawps))) {
    return al_str(head(rawps));
  } else {
    return xaGtypFirstUntypedParam(tail(rawps));
  }
}

/** Finds the first unannotated parameter in `rawps` whose corresponding expected type in `fps` is `any` or an unbound UV. */
export function xaGtypFirstUnconcreteParam(rawps: unknown, fps: unknown, subst: unknown): unknown {
  if ((rawps === null)) {
    return null;
  } else if (symbolp(head(rawps))) {
    const ft = (pairp(fps) ? xaGtypDeref(head(fps), subst) : null);
    if (((ft === null) || (pairp(ft) && al_equal(head(ft), "uv")))) {
      return al_str(head(rawps));
    } else {
      return xaGtypFirstUnconcreteParam(tail(rawps), (pairp(fps) ? tail(fps) : null), subst);
    }
  } else {
    return xaGtypFirstUnconcreteParam(tail(rawps), (pairp(fps) ? tail(fps) : null), subst);
  }
}

/** Dereferences `t0` and strips one or more enclosing `("?" ...)` optional wrappers for bidirectional checking. */
export function xaGtypUnwrapOpt(t0: unknown, subst: unknown): unknown {
  const d = xaGtypDeref(t0, subst);
  if ((pairp(d) && al_equal(head(d), "?"))) {
    return xaGtypUnwrapOpt(nth(1n, d), subst);
  } else {
    return d;
  }
}

/**
 * Enforces under `--strict-types` that any inline `(lambda ...)` call argument without concrete `(fn (E ...) R)`
 * expected parameter types cannot omit explicit parameter type annotations.
 */
export function xaGtypChkStrictLamArgs(args_orig: unknown, exps: unknown, state: unknown, dyn: unknown): unknown {
  if (((al_vec_ref(state, 10n) === null) || (args_orig === null))) {
    return true;
  } else {
    const ao = head(args_orig);
    const et = (pairp(exps) ? xaGtypUnwrapOpt(head(exps), head(dyn)) : null);
    const rexp = (pairp(exps) ? tail(exps) : null);
    if ((pairp(ao) && symbolp(head(ao)) && al_equal(al_str(head(ao)), "lambda") && pairp(tail(ao)))) {
      const rawps = nth(1n, ao);
      const bad = (
        (pairp(et) && al_equal(head(et), "fn") && al_equal(xaListLen(rawps), xaListLen(nth(1n, et))))
          ? xaGtypFirstUnconcreteParam(rawps, nth(1n, et), head(dyn))
          : xaGtypFirstUntypedParam(rawps)
      );
      if ((!(bad === null))) {
        throw new Error(("Strict type error in " + (al_vec_ref(state, 0n) + (": untyped lambda parameter " + bad))));
      } else {
        return xaGtypChkStrictLamArgs(tail(args_orig), rexp, state, dyn);
      }
    } else {
      return xaGtypChkStrictLamArgs(tail(args_orig), rexp, state, dyn);
    }
  }
}

/**
 * Unconditionally re-checks literal `(lambda ...)` call arguments against resolved expected parameter and return types
 * (supporting optional typed lambda params and `-> RetType`); also re-checks branch expressions with tail lambdas.
 */
export function xaGtypRefineLambdaArgs(hn: unknown, args_orig: unknown, arg_vals: unknown, exps: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if (((args_orig === null) || (arg_vals === null) || (exps === null))) {
    return dyn;
  } else {
    const ao = head(args_orig);
    const et = (pairp(ao) ? xaGtypUnwrapOpt(head(exps), head(dyn)) : null);
    if ((pairp(et) &&
      al_equal(head(et), "fn") &&
      pairp(ao) &&
      symbolp(head(ao)) &&
      al_equal(al_str(head(ao)), "lambda") &&
      pairp(tail(ao)) &&
      pairp(tail(tail(ao))) &&
      al_equal(xaListLen(nth(1n, ao)), xaListLen(nth(1n, et))))) {
      const lh = xaParseLambdaHdr(tail(ao));
      const rawps = nth(0n, lh);
      const hasret = nth(2n, lh);
      const rawret = nth(3n, lh);
      const lbody = nth(4n, lh);
      const fps = xaGtypResolveList(nth(1n, et), head(dyn), null);
      const fret = xaGtypDeref(nth(2n, et), head(dyn));
      const br = xaGtypBindLamExpected(rawps, fps, env, state, dyn);
      const nenv = head(br);
      const dyn0 = tail(br);
      if (al_truthy(hasret)) {
        const _rv = xaGtypValidateBodyType(rawret, state);
        const declret = xaGtypRawEval(rawret, al_vec_ref(state, 7n), al_vec_ref(state, 3n), null);
        const dyn1 = xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, declret, null), state, dyn0);
        if ((fret === null)) {
          return xaGtypRefineLambdaArgs(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1);
        } else {
          const ur = xaGtypCompatOne(declret, fret, dyn1);
          if (al_truthy(head(ur))) {
            return xaGtypRefineLambdaArgs(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, tail(ur));
          } else {
            throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected return " + (xaGtypFmtEval(fret, head(dyn1), null) + (", got " + xaGtypFmtEval(declret, head(dyn1), null)))))))));
          }
        }
      } else if (((!(fret === null)) && (!(pairp(fret) && al_equal(head(fret), "uv"))))) {
        const dyn1 = xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, fret, null), state, dyn0);
        return xaGtypRefineLambdaArgs(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1);
      } else {
        const er = xaGtypEval(xaMacMkProgn(lbody), nenv, null, state, dyn0);
        const tr = head(er);
        const dyn1 = tail(er);
        if (((tr === null) || al_equal(tr, "__err__") || (fret === null))) {
          return xaGtypRefineLambdaArgs(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, (
            ((tr === null) && (!(fret === null)))
              ? cons(xaGtypAbsorbUnkDeep(fret, head(dyn1)), tail(dyn1))
              : dyn1
          ));
        } else {
          const ur = xaGtypCompatOne(tr, fret, dyn1);
          if (al_truthy(head(ur))) {
            return xaGtypRefineLambdaArgs(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, tail(ur));
          } else {
            throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (hn + (" expected return " + (xaGtypFmtEval(fret, head(dyn1), null) + (", got " + xaGtypFmtEval(tr, head(dyn1), null)))))))));
          }
        }
      }
    } else if ((pairp(et) &&
      al_equal(head(et), "fn") &&
      pairp(ao) &&
      al_truthy(xaGtypTailLambdaP([ao])) &&
      al_truthy(xaGtypFnHasConcreteP(et, head(dyn))))) {
      const dyn1 = xaGtypChkLoop([[ao, env, xaGtypResolveEval(et, head(dyn), null)]], state, dyn);
      return xaGtypRefineLambdaArgs(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1);
    } else {
      return xaGtypRefineLambdaArgs(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn);
    }
  }
}

/**
 * Rejects a parallel worker (a `pmap`/`pmap-vec`/`pfold` callable, a `par-let` thunk or a `future` body) whose type
 * `wt` carries a definite effect other than `!pure`. Workers run on other threads with no capability at all, so an
 * effect a worker body performs, such as the instantiated `!io` of `(dispatch r x)` on an `(Router !io)`, is an
 * error rather than a charge on the enclosing function. An unknown effect is left to the capability pass.
 */
export function xaGtypChkWorkerPure(hn: unknown, wt: unknown, state: unknown, dyn: unknown): unknown {
  const ft = xaGtypDeref(wt, head(dyn));
  return xaGtypChkWorkerEff(hn, ((pairp(ft) && al_equal(head(ft), "fn")) ? xaGtypFnEff(ft) : null), state);
}

/** `xa-gtyp-chk-worker-pure` for a worker whose static effect `ef` is already known (`nil` when unknown). */
export function xaGtypChkWorkerEff(hn: unknown, ef: unknown, state: unknown): unknown {
  if ((pairp(ef) &&
    al_equal(head(ef), "eff") &&
    ((!(al_equal(nth(1n, ef), 0n))) || (!(nth(2n, ef) === null))))) {
    throw new Error(("Capability error in " + (al_vec_ref(state, 0n) + (": parallel worker of " + (hn + (" must be pure, got effect " + xaGtypFmtEff(ef)))))));
  } else {
    return true;
  }
}

/** Applies `xa-gtyp-chk-worker-pure` to every worker type in `wts`. */
export function xaGtypChkWorkersPure(hn: unknown, wts: unknown, state: unknown, dyn: unknown): unknown {
  if ((wts === null)) {
    return true;
  } else {
    const _w = xaGtypChkWorkerPure(hn, head(wts), state, dyn);
    return xaGtypChkWorkersPure(hn, tail(wts), state, dyn);
  }
}

/**
 * `(list T)` when `(apply vec lst)` spreads a list `lst` of element type `T` into the unshadowed `vec` builtin, else
 * nil. The vector holds exactly the list's elements, so it is typed `(vec T)` rather than `any`, which a binding
 * such as `((entries (vec (Route v w !e))) (apply vec routes))` could not accept for its definite effect claim.
 */
export function xaGtypApplyVecElem(args_orig: unknown, arg_vals: unknown, env: unknown, state: unknown, subst: unknown): unknown {
  if ((pairp(args_orig) &&
    symbolp(head(args_orig)) &&
    al_equal(xaBiName(al_str(head(args_orig))), "vec") &&
    al_truthy(xaGtypBuiltinHeadP(al_str(head(args_orig)), env, state)))) {
    const lt = xaGtypDeref(nth(1n, arg_vals), subst);
    if ((pairp(lt) &&
      al_equal(head(lt), "g") &&
      al_equal(nth(1n, lt), "list") &&
      al_equal(xaListLen(nth(2n, lt)), 1n))) {
      return [xaGtypResolveEval(head(nth(2n, lt)), subst, null)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Result type of `(get m k)`: `any`, as for every map lookup, except that a value type `vt` making a definite effect
 * claim (`xa-gtyp-eff-claim-p`) is kept. A missing key yields `nil`, through which no callback can run, so a lookup
 * in a typed `(map str (Router !pure))` stays usable although no value of unknown type may pass for that type.
 */
export function xaGtypGetClaimVal(vt: unknown, subst: unknown): unknown {
  const r = xaGtypResolveEval(vt, subst, null);
  if (((!(r === null)) && al_truthy(xaGtypEffClaimP([r], subst, 0n)))) {
    return r;
  } else {
    return null;
  }
}

/**
 * At a direct call of `hn`, a verified pure higher-order function (`" ?xsafe <hn>"` from the capability pass: its
 * dynamic calls of the parameters at those indices need no `!dyn`), refuses an argument there whose function type
 * trusts a parameter making a definite effect claim (`xa-gtyp-eff-claim-p`), such as `(r (Router !pure))` or an
 * unannotated lambda parameter inferred as one: `hn` calls it with values of unchecked type, so an `!io` router
 * could run inside that "pure" function uncharged.
 */
export function xaGtypChkPureHoArgs(hn: unknown, arg_vals: unknown, state: unknown, dyn: unknown): unknown {
  const st0 = al_vec_ref(state, 3n);
  const globs = ((st0 === null) ? null : xaSbGetVal(" ?xfglobs", st0));
  const pidxs = ((globs === null) ? null : xaSbGetVal((" ?xsafe " + stringDowncase(hn)), globs));
  if ((pidxs === null)) {
    return true;
  } else {
    return xaGtypChkPureHoIdxs(hn, pidxs, arg_vals, state, dyn);
  }
}

/** Worker of `xa-gtyp-chk-pure-ho-args` over the dynamically called parameter indices `pidxs`. */
export function xaGtypChkPureHoIdxs(hn: unknown, pidxs: unknown, arg_vals: unknown, state: unknown, dyn: unknown): unknown {
  if ((pidxs === null)) {
    return true;
  } else {
    const at = xaGtypDeref(xaNthSafe(head(pidxs), arg_vals), head(dyn));
    if ((pairp(at) &&
      al_equal(head(at), "fn") &&
      al_truthy(xaGtypEffClaimP(nth(1n, at), head(dyn), 0n)))) {
      throw new Error(("Capability error in " + (hn + (": dynamic closure call requires !dyn when module has escaping effectful closures (argument " + (al_str((head(pidxs) + 1n)) + (" passed in " + (al_vec_ref(state, 0n) + (" has type " + (xaGtypFmtEval(at, head(dyn), null) + ", whose parameter types make effect claims the dynamic call cannot check)")))))))));
    } else {
      return xaGtypChkPureHoIdxs(hn, tail(pidxs), arg_vals, state, dyn);
    }
  }
}

/**
 * Checks the arguments `avs` (source forms `aos`) of `(apply f a1 ... an xs)` against `f`'s parameter types `ps` as a
 * direct call would (`xa-gtyp-chk-apply-each-claim`): `apply` hands them over unchecked and its result is typed from
 * `ps` themselves, so a positional argument meets the parameter it fills, and every element the spread list `xs`
 * may hold meets each parameter it may fill (`xa-gtyp-chk-apply-rest-claims`). Returns the updated `dyn`.
 */
export function xaGtypChkApplyClaims(avs: unknown, aos: unknown, ps: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if (((avs === null) || (ps === null))) {
    return dyn;
  } else if ((tail(avs) === null)) {
    return xaGtypChkApplyRestClaims(xaGtypDeref(head(avs), head(dyn)), (pairp(aos) ? head(aos) : null), ps, env, state, dyn);
  } else {
    return xaGtypChkApplyClaims(tail(avs), (pairp(aos) ? tail(aos) : null), tail(ps), env, state, xaGtypChkClaimArg(head(avs), head(ps), state, dyn));
  }
}

/**
 * Checks one `apply` argument type `ta` (nil when unknown) against the parameter type `tk` it fills
 * (`xa-gtyp-chk-apply-each-claim`).
 */
export function xaGtypChkClaimArg(ta: unknown, tk: unknown, state: unknown, dyn: unknown): unknown {
  return xaGtypChkApplyEachClaim([ta], tk, state, dyn);
}

/**
 * `xa-gtyp-chk-apply-claims` for the spread list of type `lt` and source form `lo` against the parameters `ps` it
 * fills: `nil` fills nothing, a literal `(list e1 ... en)` fills them in order (each element typed on its own), a
 * `(pair A B)` fills one with `A` and the rest from `B`, a `(list E)` fills each with `E`, a heterogeneous list of
 * recorded element types may put any of them anywhere, and any other list holds elements of unknown type.
 */
export function xaGtypChkApplyRestClaims(lt: unknown, lo: unknown, ps: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if (((ps === null) || al_equal(lt, "nil"))) {
    return dyn;
  } else if ((pairp(lo) &&
    symbolp(head(lo)) &&
    al_equal(xaBiName(al_str(head(lo))), "list") &&
    al_truthy(xaGtypBuiltinHeadP(al_str(head(lo)), env, state)) &&
    al_truthy(xaProperListP(lo)))) {
    return xaGtypChkApplyLitClaims(tail(lo), ps, env, state, dyn);
  } else if ((pairp(lt) &&
    al_equal(head(lt), "g") &&
    al_equal(nth(1n, lt), "pair") &&
    al_equal(xaListLen(nth(2n, lt)), 2n))) {
    const dyn1 = xaGtypChkClaimArg(nth(0n, nth(2n, lt)), head(ps), state, dyn);
    return xaGtypChkApplyRestClaims(xaGtypDeref(nth(1n, nth(2n, lt)), head(dyn1)), null, tail(ps), env, state, dyn1);
  } else if ((pairp(lt) &&
    al_equal(head(lt), "g") &&
    al_equal(nth(1n, lt), "list") &&
    al_equal(xaListLen(nth(2n, lt)), 1n))) {
    return xaGtypChkApplySameClaims([head(nth(2n, lt))], ps, state, dyn);
  } else if ((pairp(lt) &&
    al_equal(head(lt), "h") &&
    al_equal(nth(1n, lt), "list") &&
    pairp(xaNthSafe(2n, lt)))) {
    return xaGtypChkApplySameClaims(nth(2n, lt), ps, state, dyn);
  } else {
    return xaGtypChkApplySameClaims([null], ps, state, dyn);
  }
}

/** Types each element form of a literal spread list in `env` and checks it against the parameter it fills. */
export function xaGtypChkApplyLitClaims(es: unknown, ps: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if (((es === null) || (ps === null))) {
    return dyn;
  } else {
    const er = xaGtypEval(head(es), env, null, state, dyn);
    return xaGtypChkApplyLitClaims(tail(es), tail(ps), env, state, xaGtypChkClaimArg(head(er), head(ps), state, tail(er)));
  }
}

/** Checks every possible spread-list element type in `ets` (nil when unknown) against every parameter in `ps`. */
export function xaGtypChkApplySameClaims(ets: unknown, ps: unknown, state: unknown, dyn: unknown): unknown {
  if ((ps === null)) {
    return dyn;
  } else {
    return xaGtypChkApplySameClaims(ets, tail(ps), state, xaGtypChkApplyEachClaim(ets, head(ps), state, dyn));
  }
}

/**
 * Checks the possible types `ets` (nil when unknown) of the value `apply` passes to a parameter of type `tk`, as a
 * direct call checks its argument. A parameter making a definite effect claim (`xa-gtyp-eff-claim-p`) is unified with
 * each of them and raises the direct call's type error on a mismatch. Any other parameter is unified with all of them
 * in turn (`xa-gtyp-apply-soft-loop`), so its open variables, such as the `A` of `(def (id A) ((x A)) -> A x)`, are
 * bound to the types they receive: `(apply id (list r))` then types as `r` does, never as an open variable a later
 * use could claim as `(Router !pure)` while `r` is an `(Router !io)` or unknown.
 */
export function xaGtypChkApplyEachClaim(ets: unknown, tk: unknown, state: unknown, dyn: unknown): unknown {
  if ((al_truthy(xaGtypEffClaimP([tk], head(dyn), 0n)) ||
    al_truthy(xaGtypChkApplySinks(ets, tk, state, dyn)))) {
    return xaGtypChkApplyHardLoop(ets, tk, state, dyn);
  } else {
    return xaGtypApplySoftLoop(ets, tk, dyn, dyn);
  }
}

/**
 * Rejects an `apply` value of `ets` that would fill a bottom slot of the parameter type `tk`
 * (`xa-gtyp-chk-bot-sinks`); returns nil when none does.
 */
export function xaGtypChkApplySinks(ets: unknown, tk: unknown, state: unknown, dyn: unknown): unknown {
  if ((ets === null)) {
    return null;
  } else {
    const _bs = xaGtypChkBotSinks("apply", [head(ets)], [tk], state, dyn);
    return xaGtypChkApplySinks(tail(ets), tk, state, dyn);
  }
}

/** Worker of `xa-gtyp-chk-apply-each-claim` for a claiming parameter type `tk`. */
export function xaGtypChkApplyHardLoop(ets: unknown, tk: unknown, state: unknown, dyn: unknown): unknown {
  if ((ets === null)) {
    return dyn;
  } else {
    return xaGtypChkApplyHardLoop(tail(ets), tk, state, xaGtypChkArgPairs("apply", [head(ets)], [tk], state, dyn));
  }
}

/**
 * Worker of `xa-gtyp-chk-apply-each-claim` for a non-claiming parameter type `tk`: unifies it with each of `ets` in
 * turn (an unknown one binds its open variables to `any`, `xa-gtyp-absorb-unk-deep`). A type that does not fit, a
 * mismatch `apply` leaves to the callee's runtime guards, drops the bindings made since `dyn0` and binds the open
 * variables of `tk` to `any` instead, so no single element type stands for values of another type.
 */
export function xaGtypApplySoftLoop(ets: unknown, tk: unknown, dyn0: unknown, dyn: unknown): unknown {
  if ((ets === null)) {
    return dyn;
  } else {
    const ur = xaGtypCompatOne(head(ets), tk, dyn);
    if (al_truthy(head(ur))) {
      return xaGtypApplySoftLoop(tail(ets), tk, dyn0, tail(ur));
    } else {
      return cons(xaGtypAbsorbUnkDeep(tk, head(dyn0)), tail(dyn));
    }
  }
}

/**
 * Type inference and checking for higher-order builtins (`funcall`, `apply`, `pmap-vec`,
 * `pmap`, `pfold`); returns `nil` if unhandled. `apply` is routed through the same callee-type path as
 * `funcall` (checked against the callee's own parameter list, since the spread list hides the arity), so an
 * effectful callback extracted from a container still demands its capability instead of escaping unchecked;
 * its arguments meet the parameters they fill first (`xa-gtyp-chk-apply-claims`).
 */
export function xaGtypEvalHoBi(hn: unknown, argc: unknown, args_orig: unknown, arg_vals: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  if ((al_equal(hn, "funcall") && pairp(arg_vals))) {
    const _sl0 = (pairp(args_orig) ? xaGtypChkStrictLamArgs([head(args_orig)], null, state, dyn) : true);
    return xaGtypCallFnType("funcall", head(arg_vals), tail(arg_vals), (pairp(args_orig) ? tail(args_orig) : null), env, state, dyn);
  } else if ((al_equal(hn, "apply") &&
    al_equal(argc, 2n) &&
    (!(xaGtypApplyVecElem(args_orig, arg_vals, env, state, head(dyn)) === null)))) {
    return cons(["g", "vec", [head(xaGtypApplyVecElem(args_orig, arg_vals, env, state, head(dyn)))]], dyn);
  } else if ((al_equal(hn, "apply") &&
    pairp(arg_vals) &&
    al_truthy((() => {
      const ft0 = xaGtypDeref(head(arg_vals), head(dyn));
      return (pairp(ft0) && al_equal(head(ft0), "fn"));
    })()))) {
    const ft = xaGtypDeref(head(arg_vals), head(dyn));
    const _sl0 = (pairp(args_orig) ? xaGtypChkStrictLamArgs([head(args_orig)], null, state, dyn) : true);
    const dyn1 = xaGtypChkApplyClaims(tail(arg_vals), (pairp(args_orig) ? tail(args_orig) : null), nth(1n, ft), env, state, dyn);
    return xaGtypCallFnType("apply", ft, nth(1n, ft), null, env, state, dyn1);
  } else if (((al_equal(hn, "pmap-vec") || al_equal(hn, "pmap")) && al_equal(argc, 2n))) {
    const ctor = (al_equal(hn, "pmap-vec") ? "vec" : "list");
    const gid = tail(dyn);
    const ua = ["uv", gid];
    const ub = ["uv", (gid + 1n)];
    const fexp = ["fn", [ua], ub];
    const cexp = ["g", ctor, [ua]];
    const dyn1 = cons(head(dyn), (gid + 2n));
    const dyn2 = xaGtypChkArgPairs(hn, arg_vals, [fexp, cexp], state, dyn1);
    const _sl = xaGtypChkStrictLamArgs(args_orig, [fexp, cexp], state, dyn2);
    const dyn3 = xaGtypRefineLambdaArgs(hn, args_orig, arg_vals, [fexp, cexp], env, state, dyn2);
    const _wp = xaGtypChkWorkerPure(hn, head(arg_vals), state, dyn3);
    const rb = xaGtypResolveEval(ub, head(dyn3), null);
    if (((rb === null) || (xaGtypOwnUvOrNil(rb, (gid + 1n)) === null))) {
      return cons(ctor, dyn3);
    } else {
      return cons(["g", ctor, [rb]], dyn3);
    }
  } else if ((al_equal(hn, "pfold") && al_equal(argc, 4n))) {
    const gid = tail(dyn);
    const ua = ["uv", gid];
    const ub = ["uv", (gid + 1n)];
    const uacc = ["uv", (gid + 2n)];
    const uret = ["uv", (gid + 3n)];
    const fexp = ["fn", [ua], ub];
    const cexp = ["fn", [uacc, ub], uret];
    const dyn0 = cons(head(dyn), (gid + 4n));
    const txs = xaGtypVnUnindex(xaGtypDeref(nth(3n, arg_vals), head(dyn0)));
    const dyn1 = ((al_equal(txs, "i64-vec") || al_equal(txs, "i32-vec") || al_equal(txs, "u8-vec")) ? xaGtypChkArgPairs(hn, ["i64"], [ua], state, dyn0) : ((al_equal(txs, "f64-vec") || al_equal(txs, "f32-vec")) ? xaGtypChkArgPairs(hn, ["f64"], [ua], state, dyn0) : (((txs === null) || (pairp(txs) && al_equal(head(txs), "uv"))) ? cons(xaGtypAbsorbUnkDeep(ua, head(dyn0)), tail(dyn0)) : dyn0)));
    const xexp = ((al_equal(txs, "vec") ||
      (pairp(txs) && al_equal(head(txs), "h") && al_equal(nth(1n, txs), "vec")) ||
      (pairp(txs) &&
        al_equal(head(txs), "g") &&
        (al_equal(nth(1n, txs), "vec") || al_equal(nth(1n, txs), "tuple")))) ? ["g", "vec", [ua]] : ((al_equal(txs, "list") ||
      al_equal(txs, "pair") ||
      al_equal(txs, "nil") ||
      (pairp(txs) && al_equal(head(txs), "h") && al_equal(nth(1n, txs), "list")) ||
      (pairp(txs) &&
        al_equal(head(txs), "g") &&
        (al_equal(nth(1n, txs), "list") || al_equal(nth(1n, txs), "pair")))) ? ["g", "list", [ua]] : ((al_truthy(xaGtypPackedVecStrP(txs)) ||
      (txs === null) ||
      al_equal(txs, "__err__") ||
      (pairp(txs) && al_equal(head(txs), "uv"))) ? null : (() => { throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to pfold expected vec/list/packed-vec, got " + xaGtypFmtEval(txs, head(dyn1), null))))); })())));
    const exps = [fexp, cexp, uacc, xexp];
    const dyn2 = xaGtypChkArgPairs(hn, arg_vals, exps, state, dyn1);
    const _sl = xaGtypChkStrictLamArgs(args_orig, exps, state, dyn2);
    const dyn3 = xaGtypRefineLambdaArgs(hn, args_orig, arg_vals, exps, env, state, dyn2);
    const _wp = xaGtypChkWorkersPure(hn, [nth(0n, arg_vals), nth(1n, arg_vals)], state, dyn3);
    const tinit0 = xaGtypResolveEval(uacc, head(dyn3), null);
    const tinit = xaGtypOwnUvOrNil(tinit0, (gid + 2n));
    const tret0 = xaGtypResolveEval(uret, head(dyn3), null);
    const tret = xaGtypOwnUvOrNil(tret0, (gid + 3n));
    const dyn4 = (
      ((!(tret === null)) && (!(al_equal(tret, "__err__"))))
        ? (() => {
          const gid4 = tail(dyn3);
          const uret2 = ["uv", gid4];
          const cexp2 = ["fn", [tret, xaGtypResolveEval(ub, head(dyn3), null)], uret2];
          const c0 = nth(1n, args_orig);
          const dyn4a = cons(head(dyn3), (gid4 + 1n));
          if ((pairp(c0) && symbolp(head(c0)) && al_equal(al_str(head(c0)), "lambda"))) {
            return xaGtypRefineLambdaArgs(hn, [c0], [nth(1n, arg_vals)], [cexp2], env, state, dyn4a);
          } else {
            return xaGtypChkArgPairs(hn, [nth(1n, arg_vals)], [cexp2], state, dyn4a);
          }
        })()
        : dyn3
    );
    if (al_equal(tinit, "__err__")) {
      return cons(tret, dyn4);
    } else if (al_equal(tret, "__err__")) {
      return cons(tinit, dyn4);
    } else if ((tinit === null)) {
      return cons((al_truthy(xaGtypClaimBotP([tret], head(dyn4))) ? null : tret), dyn4);
    } else if ((tret === null)) {
      return cons((al_truthy(xaGtypClaimBotP([tinit], head(dyn4))) ? null : tinit), dyn4);
    } else {
      const ur = xaGtypUnifyOne(tinit, tret, dyn4);
      if (al_truthy(head(ur))) {
        const dyn5 = tail(ur);
        return cons(xaGtypBotKeep(tinit, tret, head(dyn5)), dyn5);
      } else {
        const ur2 = xaGtypUnifyOne(tret, tinit, dyn4);
        if (al_truthy(head(ur2))) {
          const dyn5 = tail(ur2);
          return cons(xaGtypBotKeep(tret, tinit, head(dyn5)), dyn5);
        } else {
          return cons(["u", tinit, tret], dyn4);
        }
      }
    }
  } else {
    return null;
  }
}

/** Evaluates a call site in the generic typechecker and forwards its result to the same charged continuation. */
export function xaGtypApplyCall(hn: unknown, args_orig: unknown, arg_vals: unknown, env: unknown, kstk: unknown, state: unknown, dyn: unknown): unknown {
  const res = xaGtypApplyCallVal(hn, args_orig, arg_vals, env, state, dyn);
  if (((kstk === null) && (al_vec_ref(state, 8n) === null))) {
    return res;
  } else {
    return xaGtypCont(head(res), env, kstk, state, tail(res));
  }
}

/** Collects unification variable ids present in a call's instantiated parameter types `iptypes` into an AVL set. */
export function xaGtypCollectUvsLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((!pairp(x))) {
      return xaGtypCollectUvsLoop(rem, acc);
    } else if (al_equal(head(x), "uv")) {
      return xaGtypCollectUvsLoop(rem, xaAvlPut(al_str(nth(1n, x)), true, acc));
    } else {
      return xaGtypCollectUvsLoop(cons(head(x), cons(tail(x), rem)), acc);
    }
  }
}

/** Replaces any unbound UV in `uvset` (introduced by an untyped `nil` call argument) with `nil` (`any`) in a resolved return type. */
export function xaGtypEraseUvsetEval(t0: unknown, uvset: unknown, kstk: unknown): unknown {
  if ((!pairp(t0))) {
    return xaGtypEraseUvsetCont(t0, uvset, kstk);
  } else if (al_equal(head(t0), "uv")) {
    return xaGtypEraseUvsetCont((al_truthy(xaSbHasP(al_str(nth(1n, t0)), uvset)) ? null : t0), uvset, kstk);
  } else if ((al_equal(head(t0), "g") || al_equal(head(t0), "m"))) {
    const as = nth(2n, t0);
    if ((as === null)) {
      return xaGtypEraseUvsetCont(t0, uvset, kstk);
    } else {
      return xaGtypEraseUvsetEval(head(as), uvset, cons([0n, head(t0), nth(1n, t0), null, tail(as)], kstk));
    }
  } else if (al_equal(head(t0), "fn")) {
    const ps = nth(1n, t0);
    const rt = nth(2n, t0);
    const ef = xaGtypFnEff(t0);
    if ((ps === null)) {
      return xaGtypEraseUvsetEval(rt, uvset, cons([2n, null, ef], kstk));
    } else {
      return xaGtypEraseUvsetEval(head(ps), uvset, cons([1n, null, tail(ps), rt, ef], kstk));
    }
  } else if (al_equal(head(t0), "values")) {
    const ts = nth(1n, t0);
    if ((ts === null)) {
      return xaGtypEraseUvsetCont(t0, uvset, kstk);
    } else {
      return xaGtypEraseUvsetEval(head(ts), uvset, cons([5n, null, tail(ts), xaNthSafe(2n, t0)], kstk));
    }
  } else if (al_equal(head(t0), "?")) {
    return xaGtypEraseUvsetEval(nth(1n, t0), uvset, cons([6n], kstk));
  } else if (al_truthy(xaGtypOrP(t0))) {
    const ms = nth(1n, t0);
    return xaGtypEraseUvsetEval(head(ms), uvset, cons([9n, null, tail(ms)], kstk));
  } else if (al_equal(head(t0), "u")) {
    return xaGtypEraseUvsetEval(nth(1n, t0), uvset, cons([3n, nth(2n, t0)], kstk));
  } else if (al_equal(head(t0), "vn")) {
    return xaGtypEraseUvsetEval(nth(2n, t0), uvset, cons([10n, nth(1n, t0), nth(3n, t0), xaNthSafe(4n, t0)], kstk));
  } else {
    return xaGtypEraseUvsetCont(t0, uvset, kstk);
  }
}

/** Continuation dispatcher for `xa-gtyp-erase-uvset-eval`. */
export function xaGtypEraseUvsetCont(val: unknown, uvset: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(3n, fr));
      const rest = nth(4n, fr);
      if ((rest === null)) {
        return xaGtypEraseUvsetCont([nth(1n, fr), nth(2n, fr), reverse(ndone)], uvset, rem);
      } else {
        return xaGtypEraseUvsetEval(head(rest), uvset, cons([0n, nth(1n, fr), nth(2n, fr), ndone, tail(rest)], rem));
      }
    } else if (al_equal(kind, 1n)) {
      const ndone = cons(val, nth(1n, fr));
      const rest = nth(2n, fr);
      if ((rest === null)) {
        return xaGtypEraseUvsetEval(nth(3n, fr), uvset, cons([2n, reverse(ndone), nth(4n, fr)], rem));
      } else {
        return xaGtypEraseUvsetEval(head(rest), uvset, cons([1n, ndone, tail(rest), nth(3n, fr), nth(4n, fr)], rem));
      }
    } else if (al_equal(kind, 2n)) {
      return xaGtypEraseUvsetCont(xaGtypMkFn(nth(1n, fr), val, nth(2n, fr)), uvset, rem);
    } else if (al_equal(kind, 3n)) {
      return xaGtypEraseUvsetEval(nth(1n, fr), uvset, cons([4n, val], rem));
    } else if (al_equal(kind, 4n)) {
      return xaGtypEraseUvsetCont(["u", nth(1n, fr), val], uvset, rem);
    } else if (al_equal(kind, 5n)) {
      const ndone = cons(val, nth(1n, fr));
      const rest = nth(2n, fr);
      const expl = nth(3n, fr);
      if ((rest === null)) {
        return xaGtypEraseUvsetCont((al_truthy(expl) ? ["values", reverse(ndone), true] : ["values", reverse(ndone)]), uvset, rem);
      } else {
        return xaGtypEraseUvsetEval(head(rest), uvset, cons([5n, ndone, tail(rest), expl], rem));
      }
    } else if (al_equal(kind, 9n)) {
      const ndone = cons(val, nth(1n, fr));
      const rest = nth(2n, fr);
      if ((rest === null)) {
        return xaGtypEraseUvsetCont(xaGtypMkOr(reverse(ndone)), uvset, rem);
      } else {
        return xaGtypEraseUvsetEval(head(rest), uvset, cons([9n, ndone, tail(rest)], rem));
      }
    } else if (al_equal(kind, 10n)) {
      return xaGtypEraseUvsetCont(xaGtypMkVnK(nth(1n, fr), val, nth(2n, fr), nth(3n, fr)), uvset, rem);
    } else {
      return xaGtypEraseUvsetCont(xaGtypMkOpt(val), uvset, rem);
    }
  }
}

/**
 * Explicit-stack walk pairing an instantiated type `pt` with an actual type, classifying the occurrences of the
 * unification variable `uid` in `pt`: 0 none, 1 every occurrence meets bottom ("__err__"), 2 some may hold a value.
 * Occurrences under constructors other than `"g"` (functions, maps, unions, ...) conservatively count as values.
 */
export function xaGtypOccBotLoop(stk: unknown, uid: unknown, subst: unknown, st: unknown): unknown {
  if (((stk === null) || al_equal(st, 2n))) {
    return st;
  } else {
    const pt = head(head(stk));
    const at = tail(head(stk));
    const rem = tail(stk);
    if ((pairp(pt) && al_equal(head(pt), "uv"))) {
      if (al_equal(nth(1n, pt), uid)) {
        return xaGtypOccBotLoop(rem, uid, subst, (al_equal(xaGtypDeref(at, subst), "__err__") ? (al_equal(st, 0n) ? 1n : st) : 2n));
      } else {
        return xaGtypOccBotLoop(rem, uid, subst, st);
      }
    } else if ((pairp(pt) && al_equal(head(pt), "?"))) {
      const d = xaGtypDeref(at, subst);
      if ((al_equal(d, "__err__") || al_equal(d, "nil"))) {
        return xaGtypOccBotLoop(cons(cons(nth(1n, pt), "__err__"), rem), uid, subst, st);
      } else if ((pairp(d) && al_equal(head(d), "?"))) {
        return xaGtypOccBotLoop(cons(cons(nth(1n, pt), nth(1n, d)), rem), uid, subst, st);
      } else {
        return xaGtypOccBotLoop(cons(cons(nth(1n, pt), d), rem), uid, subst, st);
      }
    } else if ((pairp(pt) && al_equal(head(pt), "g"))) {
      const d = xaGtypDeref(at, subst);
      const pargs = nth(2n, pt);
      if (al_equal(d, "__err__")) {
        return xaGtypOccBotLoop(xaGtypPushPairs(pargs, pargs, rem), uid, subst, st);
      } else if ((pairp(d) &&
        al_equal(head(d), "g") &&
        al_equal(nth(1n, d), nth(1n, pt)) &&
        al_equal(xaListLen(nth(2n, d)), xaListLen(pargs)))) {
        return xaGtypOccBotLoop(xaGtypPushPairs(pargs, nth(2n, d), rem), uid, subst, st);
      } else {
        return xaGtypOccBotLoop(xaGtypOccUnknown(pargs, rem), uid, subst, st);
      }
    } else if ((pairp(pt) && al_truthy(xaGtypOccursP(uid, [pt], null)))) {
      return 2n;
    } else {
      return xaGtypOccBotLoop(rem, uid, subst, st);
    }
  }
}

/** Pairs every sub-type with `nil` (an unknown actual) for `xa-gtyp-occ-bot-loop`. */
export function xaGtypOccUnknown(pts: unknown, stk: unknown): unknown {
  if ((pts === null)) {
    return stk;
  } else {
    return xaGtypOccUnknown(tail(pts), cons(cons(head(pts), null), stk));
  }
}

/**
 * Lists the names in `qs` whose marker variables ("p:<q>") in a return template meet bottom at every occurrence
 * of an inferred body type.
 */
export function xaGtypBotQs(qs: unknown, template: unknown, inf: unknown, acc: unknown): unknown {
  if ((qs === null)) {
    return reverse(acc);
  } else {
    return xaGtypBotQs(tail(qs), template, inf, (
      al_equal(xaGtypOccBotLoop([cons(template, inf)], ("p:" + head(qs)), null, 0n), 1n)
        ? cons(head(qs), acc)
        : acc
    ));
  }
}

/** Maps every type parameter name of a return type to its marker variable ("uv" "p:<q>") for return templates. */
export function xaGtypMarkerTmap(qs: unknown, tmap: unknown): unknown {
  if ((qs === null)) {
    return tmap;
  } else {
    return xaGtypMarkerTmap(tail(qs), xaAvlPut(head(qs), ["uv", ("p:" + head(qs))], tmap));
  }
}

/** Lists the type parameter names bound in a (possibly empty) type-parameter map. */
export function xaGtypTmapNames(tmap: unknown): unknown {
  if ((tmap === null)) {
    return null;
  } else {
    return mapKeys(tmap);
  }
}

/**
 * The type-parameter names a polymorphic function's signature may use: module-wide data/struct parameters plus its
 * own explicit `(def (name tp ...) ...)` parameters.
 */
export function xaGtypFnTparamSet(fn: unknown, st0: unknown): unknown {
  return xaStrListToAvl(xaSbGetVal((" ?gfntp:" + fn), st0), xaSbGetVal(" ?all_tparams", st0));
}

/**
 * Probes a polymorphic body's result with selected parameters overridden to bottom, reusing its mutability facts. The
 * probe's substitution carries `" ?probe"`: it only computes bottom flags, so bottom sink checks stay off there.
 */
export function xaGtypProbeBody(fn: unknown, funs: unknown, ft2: unknown, st0: unknown, msets: unknown, grtbl: unknown, tmap: unknown, wlim: unknown, w: unknown): unknown {
  const frec = xaSbGetVal(fn, funs);
  const rawps = head(xaSbGetVal((" ?gfn:" + fn), st0));
  const body = nth(3n, frec);
  const sktmap = xaGtypSkolemTmap(xaSbGetVal((" ?gfntp:" + fn), st0), null);
  const ptmap = xaGtypTmapMerge(xaGtypTmapNames(tmap), tmap, sktmap);
  const ptypes = xaGtypRawList(rawps, ptmap, st0, null);
  const env0 = xaGtypEnvBindParams(nth(2n, frec), ptypes, cons(null, null));
  const state = xaGtypMakeState(fn, funs, ft2, st0, msets.get(fn), grtbl, true, sktmap, wlim);
  const d0 = xaGtypInitDyn(st0, wlim, w);
  const er = xaGtypEval(xaTypLastExpr(body), env0, null, state, cons(xaAvlPut(" ?probe", true, head(d0)), tail(d0)));
  return cons(xaGtypResolveEval(head(er), head(tail(er)), null), ((wlim === null) ? w : tail(tail(er))));
}

/** Copies the entries named in `ks` from `src` over `dst`. */
export function xaGtypTmapMerge(ks: unknown, src: unknown, dst: unknown): unknown {
  if ((ks === null)) {
    return dst;
  } else {
    return xaGtypTmapMerge(tail(ks), src, xaAvlPut(head(ks), tail(xaAvlGet(head(ks), src)), dst));
  }
}

/** Keeps parameters whose result slots stay bottom when every corresponding input slot is bottom. */
export function xaGtypPresQs(qs: unknown, bot: unknown, template: unknown, fn: unknown, funs: unknown, ft2: unknown, st0: unknown, msets: unknown, grtbl: unknown, acc: unknown, wlim: unknown, w: unknown): unknown {
  if ((qs === null)) {
    return cons(reverse(acc), w);
  } else if (al_truthy(member(head(qs), bot))) {
    return xaGtypPresQs(tail(qs), bot, template, fn, funs, ft2, st0, msets, grtbl, cons(head(qs), acc), wlim, w);
  } else {
    const pr = xaGtypProbeBody(fn, funs, ft2, st0, msets, grtbl, xaAvlPut(head(qs), "__err__", null), wlim, w);
    const inf = head(pr);
    return xaGtypPresQs(tail(qs), bot, template, fn, funs, ft2, st0, msets, grtbl, (
      al_equal(xaGtypOccBotLoop([cons(template, inf)], ("p:" + head(qs)), null, 0n), 1n)
        ? cons(head(qs), acc)
        : acc
    ), wlim, tail(pr));
  }
}

/** Re-probes each function with surviving bottom flags, in order, without rewriting unchanged entries. */
export function xaGtypFlagsRound(cands: unknown, funs: unknown, ft2: unknown, st0: unknown, msets: unknown, grtbl: unknown, changed: unknown, wlim: unknown, w: unknown): unknown {
  if ((cands === null)) {
    return [grtbl, changed, w];
  } else {
    const c = head(cands);
    const fn = nth(0n, c);
    const template = nth(1n, c);
    const bkey = nth(3n, c);
    const pkey = nth(4n, c);
    const bot0 = xaSbGetVal(bkey, grtbl);
    const pres0 = xaSbGetVal(pkey, grtbl);
    if (((bot0 === null) && (pres0 === null))) {
      return xaGtypFlagsRound(tail(cands), funs, ft2, st0, msets, grtbl, changed, wlim, w);
    } else {
      const bp = (
        (bot0 === null)
          ? cons(null, w)
          : xaGtypProbeBody(fn, funs, ft2, st0, msets, grtbl, null, wlim, w)
      );
      const bot1 = ((bot0 === null) ? null : xaGtypBotQs(bot0, template, head(bp), null));
      const pr = xaGtypPresQs(pres0, bot1, template, fn, funs, ft2, st0, msets, grtbl, null, wlim, tail(bp));
      const pres1 = head(pr);
      const bchg = al_bool((!(al_equal(bot0, bot1))));
      const pchg = al_bool((!(al_equal(pres0, pres1))));
      const gr1 = (al_truthy(bchg) ? xaSbPut(bkey, bot1, grtbl) : grtbl);
      const gr2 = (al_truthy(pchg) ? xaSbPut(pkey, pres1, gr1) : gr1);
      return xaGtypFlagsRound(tail(cands), funs, ft2, st0, msets, gr2, (al_truthy(changed) ? changed : (al_truthy(bchg) ? bchg : pchg)), wlim, tail(pr));
    }
  }
}

/** Iterates optimistic bottom flags to convergence, or drops all flags at the round cap. */
export function xaGtypFlagsFix(cands: unknown, funs: unknown, ft2: unknown, st0: unknown, msets: unknown, grtbl: unknown, rounds: unknown, wlim: unknown, w: unknown): unknown {
  if ((rounds > 64n)) {
    return cons(xaGtypFlagsClear(cands, grtbl), w);
  } else {
    const r = xaGtypFlagsRound(cands, funs, ft2, st0, msets, grtbl, null, wlim, w);
    if (al_truthy(nth(1n, r))) {
      return xaGtypFlagsFix(cands, funs, ft2, st0, msets, nth(0n, r), (rounds + 1n), wlim, nth(2n, r));
    } else {
      return cons(nth(0n, r), nth(2n, r));
    }
  }
}

/** Drops the bottom flags of every candidate when the fixpoint fails to converge. */
export function xaGtypFlagsClear(cands: unknown, grtbl: unknown): unknown {
  if ((cands === null)) {
    return grtbl;
  } else {
    const c = head(cands);
    return xaGtypFlagsClear(tail(cands), xaSbPut(nth(4n, c), null, xaSbPut(nth(3n, c), null, grtbl)));
  }
}

/** Seeds the optimistic fixpoint: every return-template parameter starts flagged both bottom and bottom-preserving. */
export function xaGtypFlagsSeed(cands: unknown, grtbl: unknown): unknown {
  if ((cands === null)) {
    return grtbl;
  } else {
    const c = head(cands);
    return xaGtypFlagsSeed(tail(cands), xaSbPut(nth(4n, c), nth(2n, c), xaSbPut(nth(3n, c), nth(2n, c), grtbl)));
  }
}

/** Collects polymorphic return templates and their flag keys in declaration order. */
export function xaGtypFlagCands(names: unknown, funs: unknown, st0: unknown, grtbl: unknown, decl: unknown, acc: unknown): unknown {
  return xaGtypFlagCandsIdx(names, funs, st0, xaSbGetVal(" ?gfn-index", st0), grtbl, decl, acc);
}

/** Indexed inner loop for `xa-gtyp-flag-cands` reusing `" ?gfn-index"` to avoid per-function key concatenation. */
export function xaGtypFlagCandsIdx(names: unknown, funs: unknown, st0: unknown, gidx: unknown, grtbl: unknown, decl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fn = head(names);
    const ghit = ((gidx === null) ? xaSbGetVal((" ?gfn:" + fn), st0) : gidx.get(fn));
    const rawret = ((ghit === null) ? null : tail(ghit));
    const inf = ((al_truthy(decl) || al_truthy(rawret)) ? null : xaSbGetVal(fn, grtbl));
    const raw = (al_truthy(decl) ? rawret : (al_truthy(inf) ? head(ghit) : null));
    if (((ghit === null) || (raw === null) || (nth(3n, funs.get(fn)) === null))) {
      return xaGtypFlagCandsIdx(tail(names), funs, st0, gidx, grtbl, decl, acc);
    } else {
      const alltp = xaGtypFnTparamSet(fn, st0);
      const qs = xaGtypTmapNames(head(xaGtypFreshTmapLoop([raw], alltp, null, 0n)));
      const c = (
        (qs === null)
          ? null
          : (() => {
            const tm = xaGtypMarkerTmap(qs, null);
            const tpl = (
              al_truthy(decl)
                ? xaGtypRawEval(raw, tm, st0, null)
                : nth(0n, xaGtypFreshUvsEval(inf, tm, null, null, 0n))
            );
            return [fn, tpl, qs, (" ?bot:" + fn), (" ?pres:" + fn)];
          })()
      );
      return xaGtypFlagCandsIdx(tail(names), funs, st0, gidx, grtbl, decl, ((c === null) ? acc : cons(c, acc)));
    }
  }
}

/**
 * Instantiates a polymorphic callee's result: a parameter whose result slots its body proves empty becomes bottom,
 * and so does a bottom-preserving parameter whose every argument slot is bottom; the rest keep their variables.
 */
export function xaGtypCallRetTmap(hn: unknown, tmap: unknown, iptypes: unknown, arg_vals: unknown, subst: unknown, grtbl: unknown): unknown {
  if ((tmap === null)) {
    return null;
  } else {
    const bot = xaSbGetVal((" ?bot:" + hn), grtbl);
    const pres = xaSbGetVal((" ?pres:" + hn), grtbl);
    return xaGtypCallRetPres(pres, iptypes, arg_vals, subst, xaGtypCallRetBot(bot, tmap));
  }
}

/** Binds every body-proven bottom parameter to "__err__". */
export function xaGtypCallRetBot(qs: unknown, tmap: unknown): unknown {
  if ((qs === null)) {
    return tmap;
  } else {
    return xaGtypCallRetBot(tail(qs), xaAvlPut(head(qs), "__err__", tmap));
  }
}

/**
 * Binds a bottom-preserving parameter to "__err__" when its variable is still unbound and all of its argument slots
 * are bottom.
 */
export function xaGtypCallRetPres(qs: unknown, iptypes: unknown, arg_vals: unknown, subst: unknown, tmap: unknown): unknown {
  if ((qs === null)) {
    return tmap;
  } else {
    const hit = xaAvlGet(head(qs), tmap);
    const u = ((hit === null) ? null : tail(hit));
    const d = ((pairp(u) && al_equal(head(u), "uv")) ? xaGtypDeref(u, subst) : null);
    const allbot = (
      pairp(d) &&
      (
        al_equal(head(d), "uv") &&
        al_equal(xaGtypOccBotLoop(xaGtypPushPairs(iptypes, arg_vals, null), nth(1n, u), subst, 0n), 1n)
      )
    );
    return xaGtypCallRetPres(tail(qs), iptypes, arg_vals, subst, (al_truthy(allbot) ? xaAvlPut(head(qs), "__err__", tmap) : tmap));
  }
}

/**
 * Erases the call's own unbound type variables in its result (`uvset` built from `terms`) to `any`, so a parameter
 * the arguments do not determine and the body does not prove empty never acts as bottom in a later join.
 */
export function xaGtypEraseCallUvs(r0: unknown, terms: unknown): unknown {
  if ((!pairp(r0))) {
    return r0;
  } else {
    const uvset = xaGtypCollectUvsLoop(terms, null);
    if ((uvset === null)) {
      return r0;
    } else {
      return xaGtypEraseUvsetEval(r0, uvset, null);
    }
  }
}

/** Extracts each thunk's primary return type for `__xa_par_vec` so `par-let` bindings preserve static types as a tuple. */
export function xaGtypParVecSlots(arg_vals: unknown, subst: unknown, acc: unknown): unknown {
  if ((arg_vals === null)) {
    return ["g", "tuple", reverse(acc)];
  } else {
    const da = xaGtypDeref(head(arg_vals), subst);
    return xaGtypParVecSlots(tail(arg_vals), subst, cons(((pairp(da) && al_equal(head(da), "fn")) ? xaGtypPrimaryType(nth(2n, da), subst) : null), acc));
  }
}

/** Computes optional expected argument types for `vec-set`/`put` so `--strict-types` checks untyped lambda values against concrete container slots. */
export function xaGtypVecsetStrictExps(args_orig: unknown, arg_vals: unknown, subst: unknown): unknown {
  const t0 = xaGtypDeref(nth(0n, arg_vals), subst);
  if ((pairp(t0) &&
    al_equal(head(t0), "g") &&
    al_equal(nth(1n, t0), "vec") &&
    al_equal(xaListLen(nth(2n, t0)), 1n))) {
    return [null, null, head(nth(2n, t0))];
  } else if ((pairp(t0) &&
    al_equal(head(t0), "g") &&
    al_equal(nth(1n, t0), "map") &&
    al_equal(xaListLen(nth(2n, t0)), 2n))) {
    return [null, nth(0n, nth(2n, t0)), nth(1n, nth(2n, t0))];
  } else if ((pairp(t0) && al_equal(head(t0), "g") && al_equal(nth(1n, t0), "tuple"))) {
    const idx = nth(1n, args_orig);
    const ts = nth(2n, t0);
    const n = xaListLen(ts);
    if ((numberp(idx) && (!f64p(idx)))) {
      const ridx = ((idx < 0n) ? (n + idx) : idx);
      if (((ridx >= 0n) && (ridx < n))) {
        return [null, null, nth(ridx, ts)];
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

/** True when every return type in `xs` is bottom (`"__err__"`). */
export function xaGtypGenUnionAllErrP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (al_equal(head(xs), "__err__")) {
    return xaGtypGenUnionAllErrP(tail(xs));
  } else {
    return null;
  }
}

/** True when any return type in `xs` is a multi-value `("values" ...)` term. */
export function xaGtypGenUnionHasValsP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((pairp(head(xs)) && al_equal(head(head(xs)), "values"))) {
    return true;
  } else {
    return xaGtypGenUnionHasValsP(tail(xs));
  }
}

/** Joins a list of multi-value return types with `xa-gtyp-join2-strict`. */
export function xaGtypGenUnionJoinVals(xs: unknown, acc: unknown, dyn: unknown): unknown {
  if ((xs === null)) {
    return cons(acc, dyn);
  } else {
    const jr = xaGtypJoin2Strict(acc, head(xs), dyn, true);
    return xaGtypGenUnionJoinVals(tail(xs), head(jr), tail(jr));
  }
}

/**
 * Pre-checks that every closed-union member in `ms` is concrete (not `any` or an open `uv`) and fits a fresh
 * instantiation of the 1-arg generic callee described by `spec`, without side effects on failure.
 */
export function xaGtypGenUnionFitsP(ms: unknown, spec: unknown, dyn: unknown): unknown {
  if ((ms === null)) {
    return true;
  } else {
    const dm = xaGtypDeref(head(ms), head(dyn));
    if (((dm === null) || (pairp(dm) && al_equal(head(dm), "uv")))) {
      return null;
    } else {
      const rawps = al_vec_ref(spec, 1n);
      const rawret = al_vec_ref(spec, 2n);
      const fntps = al_vec_ref(spec, 4n);
      const fneff = al_vec_ref(spec, 5n);
      const alltp = al_vec_ref(spec, 6n);
      const st0 = al_vec_ref(spec, 11n);
      const fr0 = xaGtypFreshFromList(fntps, null, tail(dyn));
      const fr = xaGtypFreshTmapLoop([rawps, rawret], alltp, head(fr0), tail(fr0));
      const tmap1 = head(fr);
      const dyn1 = cons(head(dyn), tail(fr));
      const iptypes0 = xaGtypRawList(rawps, tmap1, st0, null);
      const iptypes = ((fneff === null) ? iptypes0 : xaGtypInstEffPtypes(iptypes0, fneff, null));
      const fit = xaGtypArgPairsFit([dm], iptypes, dyn1, 0n);
      if ((head(fit) < 0n)) {
        return xaGtypGenUnionFitsP(tail(ms), spec, tail(fit));
      } else {
        return null;
      }
    }
  }
}

/**
 * Evaluates a 1-arg generic call over every member of a closed union `ms` (already proven by
 * `xa-gtyp-gen-union-fits-p`), checking effects and generic recheck refs per member and combining all member
 * return types into a canonical closed union (or strict join for multi-value returns).
 */
export function xaGtypGenUnionEval(ms: unknown, spec: unknown, state: unknown, dyn: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    const rets = reverse(acc);
    if ((rets === null)) {
      return cons(null, dyn);
    } else if (al_truthy(xaGtypGenUnionHasValsP(rets))) {
      return xaGtypGenUnionJoinVals(tail(rets), head(rets), dyn);
    } else if (al_truthy(xaGtypGenUnionAllErrP(rets))) {
      return cons("__err__", dyn);
    } else {
      return cons(xaGtypMkOr(rets), dyn);
    }
  } else {
    const hn = al_vec_ref(spec, 0n);
    const rawps = al_vec_ref(spec, 1n);
    const rawret = al_vec_ref(spec, 2n);
    const fhit = al_vec_ref(spec, 3n);
    const fntps = al_vec_ref(spec, 4n);
    const fneff = al_vec_ref(spec, 5n);
    const alltp = al_vec_ref(spec, 6n);
    const grhit = al_vec_ref(spec, 7n);
    const isinf = al_vec_ref(spec, 8n);
    const curfn = al_vec_ref(spec, 9n);
    const ft2 = al_vec_ref(spec, 10n);
    const st0 = al_vec_ref(spec, 11n);
    const grtbl = al_vec_ref(spec, 12n);
    const dm = xaGtypDeref(head(ms), head(dyn));
    const av = [dm];
    const fr0 = xaGtypFreshFromList(fntps, null, tail(dyn));
    const fr = xaGtypFreshTmapLoop([rawps, rawret], alltp, head(fr0), tail(fr0));
    const tmap1 = head(fr);
    const dyn1 = cons(head(dyn), tail(fr));
    const iptypes0 = xaGtypRawList(rawps, tmap1, st0, null);
    const iptypes = ((fneff === null) ? iptypes0 : xaGtypInstEffPtypes(iptypes0, fneff, null));
    const dyn2a = tail(xaGtypArgPairsFit(av, iptypes, dyn1, 0n));
    const dyn2 = xaGtypEffTpNoteRef(hn, xaGtypTmapNames(tmap1), tmap1, state, dyn2a);
    const emap = (
      (fneff === null)
        ? null
        : xaGtypBindRetOnly(hn, rawps, fneff, st0, xaGtypBindEffWork(xaGtypPushEffPairs(iptypes0, av, null, null), fneff, head(dyn2), null, null))
    );
    const _effok = (
      (fneff === null)
        ? true
        : xaGtypChkCallEffAllowed(hn, xaGtypEffSubstOne(xaGtypFnCapEff(hn, st0), fneff, emap, sym("subst"), null), state)
    );
    const rr = ((!(rawret === null)) ? (() => {
      const rtmap = xaGtypCallRetTmap(hn, tmap1, iptypes, av, head(dyn2), grtbl);
      const iret0 = xaGtypRawEval(rawret, rtmap, st0, null);
      const iret = ((fneff === null) ? iret0 : xaGtypRwEffEval(iret0, fneff, emap, sym("substt"), null));
      const r0 = xaGtypResolveEval(iret, head(dyn2), null);
      return cons(xaGtypEraseCallUvs(r0, cons(iret, iptypes)), dyn2);
    })() : (al_truthy(xaGtypWidenedP(grhit)) ? cons(null, dyn2) : ((!(grhit === null)) ? (() => {
      const rtmap = xaGtypCallRetTmap(hn, tmap1, iptypes, av, head(dyn2), grtbl);
      const ufr = xaGtypFreshUvsEval(grhit, rtmap, null, null, tail(dyn2));
      const dyn3 = cons(head(dyn2), nth(2n, ufr));
      const iret = (
        (fneff === null)
          ? nth(0n, ufr)
          : xaGtypRwEffEval(nth(0n, ufr), fneff, emap, sym("substt"), null)
      );
      const r0 = xaGtypResolveEval(iret, head(dyn3), null);
      return cons(xaGtypEraseCallUvs(r0, [iret]), dyn3);
    })() : ((al_truthy(isinf) && al_equal(hn, curfn)) ? cons("__err__", dyn2) : (() => {
      const rbase = ((fhit === null) ? null : xaGtypNormBase(tail(fhit)));
      const iret = (al_truthy(xaTypStypesGenericP(rbase, st0)) ? null : rbase);
      return cons(xaGtypResolveEval(iret, head(dyn2), null), dyn2);
    })()))));
    return xaGtypGenUnionEval(tail(ms), spec, state, tail(rr), cons(head(rr), acc));
  }
}

/**
 * Attempts per-member checking of a 1-arg generic call on closed-union members `ms`, returning `(ret . dyn)`
 * when every member fits or `nil` to fall back to the normal raising path.
 */
export function xaGtypGenUnionTry(ms: unknown, spec: unknown, state: unknown, dyn: unknown): unknown {
  if (al_truthy(xaGtypGenUnionFitsP(ms, spec, dyn))) {
    return xaGtypGenUnionEval(ms, spec, state, dyn, null);
  } else {
    return null;
  }
}

/**
 * Rejects a call through a function VALUE that would put an argument value into a bottom slot of the function's
 * parameter type (`xa-gtyp-bot-sink-bad-p`): the function was checked or joined assuming that slot empty, as for the
 * `(fn ((Opt __err__)) i64)` join of `(mk (None))` and a `pf` trusting `(Opt (Router !pure))`.
 */
export function xaGtypChkBotSinks(callee: unknown, args: unknown, fps: unknown, state: unknown, dyn: unknown): unknown {
  if (((pairp(args) === null) || (pairp(fps) === null))) {
    return true;
  } else if (al_truthy(xaGtypBotSinkBadP(head(args), head(fps), head(dyn)))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": argument to " + (callee + (" expected " + (xaGtypFmtEval(head(fps), head(dyn), null) + (", got " + xaGtypFmtEval(head(args), head(dyn), null)))))))));
  } else {
    return xaGtypChkBotSinks(callee, tail(args), tail(fps), state, dyn);
  }
}

/**
 * Core generic call-site type inference/checking handling polymorphic user functions, higher-order calls,
 * `(future T)` thunks, generic structs/ADTs, tuples, and builtins.
 */
export function xaGtypApplyCallVal(hn: unknown, args_orig: unknown, arg_vals0: unknown, env: unknown, state: unknown, dyn: unknown): unknown {
  const arg_vals = xaGtypPrimaryList(arg_vals0, head(dyn), null);
  const hlen = al_len(hn);
  const hc0 = ((hlen > 0n) ? al_at(hn, 0n) : 0n);
  if ((hlen === 0n)) {
    if (pairp(arg_vals)) {
      return xaGtypCallFnType("<expr>", head(arg_vals), tail(arg_vals), (pairp(args_orig) ? tail(args_orig) : null), env, state, dyn);
    } else {
      return cons(null, dyn);
    }
  } else if (((hc0 === 95n) &&
    al_truthy((al_equal(hn, "__xa_par_vec") ? true : (al_equal(hn, "__xa_par_run") ? true : (al_equal(hn, "__xa_par_ref") ? true : (al_equal(hn, "__xa_future") ? true : ((al_equal(hn, "__xa_b_xa-try") &&
      pairp(arg_vals) &&
      (tail(arg_vals) === null) &&
      al_truthy(xaGtypBuiltinHeadP(hn, env, state)) &&
      al_truthy(xaGtypFnArityPosP(head(arg_vals), dyn))) ? true : null)))))))) {
    if (al_equal(hn, "__xa_par_vec")) {
      const _wp = xaGtypChkWorkersPure("par-let", arg_vals, state, dyn);
      return cons(xaGtypParVecSlots(arg_vals, head(dyn), null), dyn);
    } else if (al_equal(hn, "__xa_par_run")) {
      return cons((pairp(arg_vals) ? xaGtypDeref(head(arg_vals), head(dyn)) : "vec"), dyn);
    } else if (al_equal(hn, "__xa_par_ref")) {
      if ((al_equal(xaListLen(arg_vals), 2n) &&
        numberp(nth(1n, args_orig)) &&
        (!(f64p(nth(1n, args_orig)))))) {
        const pv = xaGtypDeref(nth(0n, arg_vals), head(dyn));
        const idx = nth(1n, args_orig);
        if ((pairp(pv) &&
          al_equal(head(pv), "g") &&
          al_equal(nth(1n, pv), "tuple") &&
          (idx >= 0n) &&
          (idx < xaListLen(nth(2n, pv))))) {
          return cons(xaGtypResolveEval(nth(idx, nth(2n, pv)), head(dyn), null), dyn);
        } else {
          return cons(null, dyn);
        }
      } else {
        return cons(null, dyn);
      }
    } else if (al_equal(hn, "__xa_future")) {
      const t0 = (pairp(arg_vals) ? xaGtypDeref(head(arg_vals), head(dyn)) : null);
      const _wp = xaGtypChkWorkerPure("future", t0, state, dyn);
      if ((pairp(t0) && al_equal(head(t0), "fn"))) {
        return cons(["g", "future", [xaGtypPrimaryType(nth(2n, t0), head(dyn))]], dyn);
      } else {
        return cons("future", dyn);
      }
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": xa-try expects a 0-argument thunk, got " + (al_str(xaListLen(nth(1n, xaGtypDeref(head(arg_vals), head(dyn))))) + "-arg function")))));
    }
  } else if (((hc0 === 120n) &&
    al_equal(hn, "xa-try") &&
    pairp(arg_vals) &&
    (tail(arg_vals) === null) &&
    al_truthy(xaGtypBuiltinHeadP(hn, env, state)) &&
    al_truthy(xaGtypFnArityPosP(head(arg_vals), dyn)))) {
    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": xa-try expects a 0-argument thunk, got " + (al_str(xaListLen(nth(1n, xaGtypDeref(head(arg_vals), head(dyn))))) + "-arg function")))));
  } else {
    const ebh = xaAvlGet(hn, head(env));
    if ((!(ebh === null))) {
      const ir = xaGtypEnvLookupInst(tail(ebh), dyn);
      return xaGtypCallFnType(hn, head(ir), arg_vals, args_orig, env, state, tail(ir));
    } else {
      const argc = al_len(arg_vals);
      const curfn = al_vec_ref(state, 0n);
      const funs = al_vec_ref(state, 1n);
      const ft2 = al_vec_ref(state, 2n);
      const st0 = al_vec_ref(state, 3n);
      const grtbl = al_vec_ref(state, 5n);
      const isinf = al_vec_ref(state, 6n);
      const ghit = xaGtypRawSignature(hn, state);
      if ((al_truthy(xaGtypStdPolyP(hn)) &&
        ((al_vec_ref(state, 13n) === null) || (xaSbGetVal((" ?user_std:" + hn), st0) === null)) &&
        al_truthy(xaGtypRawsigUntypedP(ghit)))) {
        const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
        return xaGtypEvalStdPoly(hn, argc, args_orig, arg_vals, state, dyn);
      } else if ((al_truthy(ghit) || al_truthy(xaSbHasP(hn, funs)))) {
        const grhit = xaSbGetVal(hn, grtbl);
        const _ph = xaGtypChkPureHoArgs(hn, arg_vals, state, dyn);
        const midx = al_vec_ref(state, 11n);
        const mono = ((al_truthy(ghit) && al_truthy(midx)) ? midx.get(hn) : null);
        if ((!(mono === null))) {
          if ((!(argc === al_at(mono, 0n)))) {
            return cons(null, dyn);
          } else {
            const iptypes = al_at(mono, 1n);
            const dyn2 = (
              al_truthy(al_at(mono, 5n))
                ? (() => {
                  const _sl = (
                    al_truthy(al_vec_ref(state, 10n))
                      ? xaGtypChkStrictLamArgs(args_orig, iptypes, state, dyn)
                      : true
                  );
                  return dyn;
                })()
                : (() => {
                  const hasc = al_at(mono, 4n);
                  const la = (
                    al_truthy(hasc)
                      ? xaGtypLitArgs(args_orig, arg_vals, iptypes, env, state, dyn, null)
                      : cons(arg_vals, dyn)
                  );
                  const dyn2a = xaGtypChkArgPairs(hn, head(la), iptypes, state, tail(la));
                  const _sl = (
                    al_truthy(al_vec_ref(state, 10n))
                      ? xaGtypChkStrictLamArgs(args_orig, iptypes, state, dyn2a)
                      : true
                  );
                  if (al_truthy(hasc)) {
                    return xaGtypRefineLambdaArgs(hn, args_orig, arg_vals, iptypes, env, state, dyn2a);
                  } else {
                    return dyn2a;
                  }
                })()
            );
            if (al_truthy(al_at(mono, 2n))) {
              return cons(al_at(mono, 3n), dyn2);
            } else if (al_truthy(xaGtypWidenedP(grhit))) {
              return cons(null, dyn2);
            } else if ((!(grhit === null))) {
              const ufr = xaGtypFreshUvsEval(grhit, null, null, null, tail(dyn2));
              const dyn3 = cons(head(dyn2), nth(2n, ufr));
              const r0 = xaGtypResolveEval(nth(0n, ufr), head(dyn3), null);
              return cons(xaGtypEraseCallUvs(r0, [nth(0n, ufr)]), dyn3);
            } else if ((al_truthy(isinf) && al_equal(hn, curfn))) {
              return cons("__err__", dyn2);
            } else {
              const fhit = xaSbGetVal(hn, ft2);
              const rbase = ((fhit === null) ? null : xaGtypNormBase(tail(fhit)));
              const iret = (al_truthy(xaTypStypesGenericP(rbase, st0)) ? null : rbase);
              return cons(xaGtypResolveEval(iret, head(dyn2), null), dyn2);
            }
          }
        } else if ((ghit === null)) {
          const fnidx = al_vec_ref(state, 12n);
          const fnent = ((fnidx === null) ? null : fnidx.get(hn));
          const fhit = ((!(fnent === null)) ? null : xaSbGetVal(hn, ft2));
          const ptypes = ((!(fnent === null)) ? al_at(fnent, 1n) : ((fhit === null) ? null : xaGtypNormList(head(fhit), null)));
          const hasf = (al_bool((!(fnent === null))) || al_bool((!(fhit === null))));
          const par = ((!(fnent === null)) ? al_at(fnent, 0n) : xaListLen(ptypes));
          const _sl = (
            al_truthy(al_vec_ref(state, 10n))
              ? xaGtypChkStrictLamArgs(args_orig, ptypes, state, dyn)
              : true
          );
          const dyn1 = (
            (al_truthy(hasf) && (argc === par) && ((fnent === null) || (al_at(fnent, 4n) === null)))
              ? (() => {
                const la = (
                  ((fnent === null) || al_truthy(al_at(fnent, 3n)))
                    ? xaGtypLitArgs(args_orig, arg_vals, ptypes, env, state, dyn, null)
                    : cons(arg_vals, dyn)
                );
                return xaGtypChkArgPairs(hn, head(la), ptypes, state, tail(la));
              })()
              : dyn
          );
          if (al_truthy(xaGtypWidenedP(grhit))) {
            return cons(null, dyn1);
          } else if ((!(grhit === null))) {
            const fr = xaGtypFreshUvsEval(grhit, null, null, null, tail(dyn1));
            const rt = xaGtypResolveEval(nth(0n, fr), head(dyn1), null);
            return cons(rt, cons(head(dyn1), nth(2n, fr)));
          } else if ((al_truthy(isinf) && al_equal(hn, curfn))) {
            return cons("__err__", dyn1);
          } else if ((!(fnent === null))) {
            return cons(al_at(fnent, 2n), dyn1);
          } else {
            const rbase = ((fhit === null) ? null : xaGtypNormBase(tail(fhit)));
            const rt = (al_truthy(xaTypStypesGenericP(rbase, st0)) ? null : rbase);
            return cons(rt, dyn1);
          }
        } else {
          const rawps = head(ghit);
          const rawret = tail(ghit);
          if ((!(al_equal(argc, xaListLen(rawps))))) {
            return cons(null, dyn);
          } else {
            const fhit = xaSbGetVal(hn, ft2);
            const fntps = xaSbGetVal((" ?gfntp:" + hn), st0);
            const fneff = xaSbGetVal((" ?gfneff:" + hn), st0);
            const fr0 = xaGtypFreshFromList(fntps, null, tail(dyn));
            const alltp = xaSbGetVal(" ?all_tparams", st0);
            const fr = xaGtypFreshTmapLoop([rawps, rawret], alltp, head(fr0), tail(fr0));
            const tmap1 = head(fr);
            const dyn1 = cons(head(dyn), tail(fr));
            const iptypes0 = xaGtypRawList(rawps, tmap1, st0, null);
            const iptypes = ((fneff === null) ? iptypes0 : xaGtypInstEffPtypes(iptypes0, fneff, null));
            const la = xaGtypLitArgs(args_orig, arg_vals, iptypes, env, state, dyn1, null);
            const d0 = (al_equal(argc, 1n) ? xaGtypDeref(head(head(la)), head(tail(la))) : null);
            const ucheck = (
              (al_equal(argc, 1n) &&
                al_truthy(xaGtypOrP(d0)) &&
                pairp(nth(1n, d0)) &&
                pairp(tail(nth(1n, d0))) &&
                (xaListLen(nth(1n, d0)) <= xaGtypOrLim()) &&
                (head(xaGtypArgPairsFit(head(la), iptypes, tail(la), 0n)) >= 0n))
                ? xaGtypGenUnionTry(nth(1n, d0), [hn, rawps, rawret, fhit, fntps, fneff, alltp, grhit, isinf, curfn, ft2, st0, grtbl], state, dyn)
                : null
            );
            if ((!(ucheck === null))) {
              return ucheck;
            } else {
              const dyn2a = xaGtypChkArgPairs(hn, head(la), iptypes, state, tail(la));
              const _sl = xaGtypChkStrictLamArgs(args_orig, iptypes, state, dyn2a);
              const dyn2b = xaGtypRefineLambdaArgs(hn, args_orig, arg_vals, iptypes, env, state, dyn2a);
              const dyn2 = xaGtypEffTpNoteRef(hn, xaGtypTmapNames(tmap1), tmap1, state, dyn2b);
              const emap = (
                (fneff === null)
                  ? null
                  : xaGtypBindRetOnly(hn, rawps, fneff, st0, xaGtypBindEffWork(xaGtypPushEffPairs(iptypes0, arg_vals, null, null), fneff, head(dyn2), null, null))
              );
              const _effok = (
                (fneff === null)
                  ? true
                  : xaGtypChkCallEffAllowed(hn, xaGtypEffSubstOne(xaGtypFnCapEff(hn, st0), fneff, emap, sym("subst"), null), state)
              );
              if ((!(rawret === null))) {
                const rtmap = xaGtypCallRetTmap(hn, tmap1, iptypes, arg_vals, head(dyn2), grtbl);
                const iret0 = xaGtypRawEval(rawret, rtmap, st0, null);
                const iret = ((fneff === null) ? iret0 : xaGtypRwEffEval(iret0, fneff, emap, sym("substt"), null));
                const r0 = xaGtypResolveEval(iret, head(dyn2), null);
                return cons(xaGtypEraseCallUvs(r0, cons(iret, iptypes)), dyn2);
              } else if (al_truthy(xaGtypWidenedP(grhit))) {
                return cons(null, dyn2);
              } else if ((!(grhit === null))) {
                const rtmap = xaGtypCallRetTmap(hn, tmap1, iptypes, arg_vals, head(dyn2), grtbl);
                const ufr = xaGtypFreshUvsEval(grhit, rtmap, null, null, tail(dyn2));
                const dyn3 = cons(head(dyn2), nth(2n, ufr));
                const iret = (
                  (fneff === null)
                    ? nth(0n, ufr)
                    : xaGtypRwEffEval(nth(0n, ufr), fneff, emap, sym("substt"), null)
                );
                const r0 = xaGtypResolveEval(iret, head(dyn3), null);
                return cons(xaGtypEraseCallUvs(r0, [iret]), dyn3);
              } else if ((al_truthy(isinf) && al_equal(hn, curfn))) {
                return cons("__err__", dyn2);
              } else {
                const rbase = ((fhit === null) ? null : xaGtypNormBase(tail(fhit)));
                const iret = (al_truthy(xaTypStypesGenericP(rbase, st0)) ? null : rbase);
                return cons(xaGtypResolveEval(iret, head(dyn2), null), dyn2);
              }
            }
          }
        }
      } else {
        const hn_2 = xaBiName(hn);
        const fastBi = (
          ((al_vec_ref(state, 10n) === null) && (al_len(hn_2) > 0n))
            ? (() => {
              switch (al_at(hn_2, 0n)) {
                case 98n:
                {
                  if ((al_equal(argc, 2n) && al_equal(hn_2, "byte"))) {
                    const t0 = nth(0n, arg_vals);
                    const t1 = nth(1n, arg_vals);
                    if ((((t0 === null) || al_equal(t0, "str")) && ((t1 === null) || al_equal(t1, "i64")))) {
                      return "i64";
                    } else {
                      return sym("slow");
                    }
                  } else {
                    return sym("slow");
                  }
                }
                case 99n:
                {
                  if ((al_equal(argc, 2n) && al_equal(hn_2, "cat"))) {
                    const t0 = nth(0n, arg_vals);
                    const t1 = nth(1n, arg_vals);
                    if ((((t0 === null) || al_equal(t0, "str")) && ((t1 === null) || al_equal(t1, "str")))) {
                      return "str";
                    } else {
                      return sym("slow");
                    }
                  } else {
                    return sym("slow");
                  }
                }
                case 101n:
                {
                  if ((al_equal(argc, 2n) && (al_equal(hn_2, "eq") || al_equal(hn_2, "equal")))) {
                    return "bool";
                  } else {
                    return sym("slow");
                  }
                }
                case 102n:
                {
                  if ((al_equal(argc, 1n) && al_equal(hn_2, "f64p"))) {
                    return "bool";
                  } else if ((al_equal(argc, 2n) && (al_len(hn_2) >= 3n) && (al_at(hn_2, 1n) === 120n))) {
                    const t0 = nth(0n, arg_vals);
                    const t1 = nth(1n, arg_vals);
                    if ((((t0 === null) || al_equal(t0, "i64")) && ((t1 === null) || al_equal(t1, "i64")))) {
                      if (al_truthy(xaStrIn(hn_2, "fx+", "fx-", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr"))) {
                        return "i64";
                      } else if (al_truthy(xaStrIn(hn_2, "fx=", "fx<", "fx>", "fx<=", "fx>="))) {
                        return "bool";
                      } else {
                        return sym("slow");
                      }
                    } else {
                      return sym("slow");
                    }
                  } else {
                    return sym("slow");
                  }
                }
                case 109n:
                {
                  if ((al_equal(argc, 1n) && al_equal(hn_2, "mapp"))) {
                    return "bool";
                  } else {
                    return sym("slow");
                  }
                }
                case 110n:
                {
                  if ((al_equal(argc, 1n) &&
                    (al_equal(hn_2, "null") || al_equal(hn_2, "not") || al_equal(hn_2, "numberp")))) {
                    return "bool";
                  } else {
                    return sym("slow");
                  }
                }
                case 112n:
                {
                  if ((al_equal(argc, 1n) && al_equal(hn_2, "pairp"))) {
                    return "bool";
                  } else {
                    return sym("slow");
                  }
                }
                case 115n:
                {
                  if ((al_equal(argc, 1n) && al_equal(hn_2, "str"))) {
                    return "str";
                  } else if ((al_equal(argc, 1n) && (al_equal(hn_2, "symbolp") || al_equal(hn_2, "stringp")))) {
                    return "bool";
                  } else {
                    return sym("slow");
                  }
                }
                case 118n:
                {
                  if ((al_equal(argc, 1n) && al_equal(hn_2, "vecp"))) {
                    return "bool";
                  } else {
                    return sym("slow");
                  }
                }
                default:
                {
                  return sym("slow");
                }
              }
            })()
            : sym("slow")
        );
        if ((!(al_eq(fastBi, sym("slow"))))) {
          return cons(fastBi, dyn);
        } else if ((al_equal(hn_2, "error") || al_equal(hn_2, "__xa_contract_fail"))) {
          const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
          return cons("__err__", dyn);
        } else if (al_equal(hn_2, "not")) {
          const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
          return cons("bool", dyn);
        } else if ((al_equal(hn_2, "vec") ||
          al_equal(hn_2, "__xa_raw_f64_struct") ||
          al_equal(hn_2, "__xa_raw_i64_struct"))) {
          const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
          return xaGtypEvalVec(hn_2, args_orig, arg_vals, state, dyn);
        } else if (al_equal(hn_2, "__xa_raw_f64_ref")) {
          return cons("f64", dyn);
        } else if (al_equal(hn_2, "__xa_raw_i64_ref")) {
          return cons("i64", dyn);
        } else if ((al_equal(hn_2, "__xa_plain_vec_p") ||
          al_equal(hn_2, "__xa_raw_f64_struct_p") ||
          al_equal(hn_2, "__xa_raw_i64_struct_p"))) {
          return cons("bool", dyn);
        } else if (((al_equal(hn_2, "vec-ref") || al_equal(hn_2, "at")) && al_equal(argc, 2n))) {
          const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
          const dyn1 = (al_equal(hn_2, "at") ? xaGtypChkBiArgs(hn_2, argc, arg_vals, 0n, state, dyn) : dyn);
          return xaGtypEvalVecref(hn_2, args_orig, arg_vals, env, state, dyn1);
        } else if (((al_equal(hn_2, "vec-set") || al_equal(hn_2, "put")) && al_equal(argc, 3n))) {
          const _sl = xaGtypChkStrictLamArgs(args_orig, xaGtypVecsetStrictExps(args_orig, arg_vals, head(dyn)), state, dyn);
          return xaGtypEvalVecset(hn_2, args_orig, arg_vals, state, dyn);
        } else if ((al_equal(hn_2, "vec-make") && al_equal(argc, 2n) && al_truthy(xaVecnLenOkP(head(args_orig))))) {
          const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
          const dyn1 = xaGtypChkBiArgs(hn_2, argc, arg_vals, 0n, state, dyn);
          return cons(xaGtypMkVnK("vec", null, head(args_orig), sym("inf")), dyn1);
        } else if (al_truthy(xaGtypPackedBiP(hn_2, argc))) {
          const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
          const pres = xaGtypEvalPackedVecn(hn_2, argc, args_orig, arg_vals, env, state, dyn);
          if ((!(pres === null))) {
            return pres;
          } else {
            const dyn1 = xaGtypChkBiArgs(hn_2, argc, arg_vals, 0n, state, dyn);
            return cons(xaGtypNormBase(xaTypBuiltinRet(hn_2, argc)), dyn1);
          }
        } else {
          const hores = xaGtypEvalHoBi(hn_2, argc, args_orig, arg_vals, env, state, dyn);
          if ((!(hores === null))) {
            return hores;
          } else {
            const _sl = xaGtypChkStrictLamArgs(args_orig, null, state, dyn);
            const pres = xaGtypEvalBiPoly(hn_2, argc, args_orig, arg_vals, state, dyn);
            if ((!(pres === null))) {
              return pres;
            } else {
              const dyn1 = xaGtypChkBiArgs(hn_2, argc, arg_vals, 0n, state, dyn);
              if ((al_equal(hn_2, "int") && al_equal(argc, 1n))) {
                const t0 = xaGtypDeref(head(arg_vals), head(dyn1));
                return cons(
                  ((al_equal(t0, "f64") || al_equal(t0, "i64")) ? "i64" : ((al_equal(t0, "int") || al_equal(t0, "num")) ? "int" : null)),
                  dyn1
                );
              } else if (al_truthy(xaStrIn(hn_2, "+", "-", "*", "/"))) {
                const dyn2 = xaGtypChkNumOps(hn_2, arg_vals, state, dyn1);
                return cons(((argc > 0n) ? xaGtypNumResType(arg_vals, head(dyn2), "i64") : "i64"), dyn2);
              } else if (al_truthy(xaStrIn(hn_2, "<", "<=", ">", ">=", "="))) {
                const dyn2 = xaGtypChkNumOps(hn_2, arg_vals, state, dyn1);
                return cons("bool", dyn2);
              } else {
                return cons(xaGtypNormBase(xaTypBuiltinRet(hn_2, argc)), dyn1);
              }
            }
          }
        }
      }
    }
  }
}

/** Builds `(arm-progn . refined-arm-env)` work items for every `case` clause using `xa-gtyp-case-arm-env`. */
export function xaGtypPushCaseItems(scrut: unknown, cls: unknown, env: unknown, state: unknown, dyn: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return reverse(acc);
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return xaGtypPushCaseItems(scrut, tail(cls), env, state, dyn, acc);
    } else {
      const aenv = xaGtypCaseArmEnv(scrut, cl, env, state, dyn);
      return xaGtypPushCaseItems(scrut, tail(cls), env, state, dyn, cons(cons(xaMacMkProgn(tail(cl)), aenv), acc));
    }
  }
}

/** Checks whether a `case` form has an `else`/`t` default arm (required to avoid widening its join type to `nil`). */
export function xaGtypCaseHasDefP(cls: unknown, hasdef: unknown): unknown {
  if ((cls === null)) {
    return hasdef;
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return null;
    } else {
      return xaGtypCaseHasDefP(tail(cls), (al_truthy(hasdef) ? hasdef : xaCaseIsDefHeadP(head(cl))));
    }
  }
}

/**
 * Tests whether a resolved generic type never holds `nil` at runtime: scalar, string, symbol, slice, pid, packed
 * vector, struct/ADT, function and non-`list` container types; `any`, `bool`, `list`, `(? T)` and variables may.
 */
export function xaGtypNeverNilP(tp: unknown): unknown {
  if (stringp(tp)) {
    return al_or(
      xaTypIsStructP(tp),
      () => xaStrIn(
        tp,
        "i64",
        "f64",
        "str",
        "sym",
        "slice",
        "strbuf",
        "pid",
        "vec",
        "pvec",
        "map",
        "pair",
        "fn",
        "future",
        "i64-vec",
        "f64-vec",
        "f32-vec",
        "i32-vec",
        "u8-vec"
      )
    );
  } else if ((pairp(tp) === null)) {
    return null;
  } else if (al_equal(head(tp), "fn")) {
    return true;
  } else if ((al_equal(head(tp), "g") || al_equal(head(tp), "m"))) {
    return (stringp(nth(1n, tp)) && al_bool((!(al_equal(nth(1n, tp), "list")))));
  } else if (al_equal(head(tp), "h")) {
    return al_equal(nth(1n, tp), "vec");
  } else if (al_equal(head(tp), "vn")) {
    return true;
  } else if (al_equal(head(tp), "or")) {
    return xaGtypNeverNilAllP(nth(1n, tp));
  } else {
    return null;
  }
}

/** Tests whether every member of a closed union never holds `nil` at runtime. */
export function xaGtypNeverNilAllP(ms: unknown): unknown {
  if ((ms === null)) {
    return true;
  } else if (al_truthy(xaGtypNeverNilP(head(ms)))) {
    return xaGtypNeverNilAllP(tail(ms));
  } else {
    return null;
  }
}

/**
 * Recognizes a `cond` test naming an unmutated local whose flow-refined generic type never holds `nil`, so the clause
 * always runs (a nullable, `bool` or untyped local keeps the fallthrough).
 */
export function xaGtypCondLocalNeverNilP(test: unknown, env: unknown, state: unknown, subst: unknown): unknown {
  if (((test === null) || (symbolp(test) === null))) {
    return null;
  } else {
    const nm = al_str(test);
    const hit = xaAvlGet(nm, head(env));
    return (
      (!(hit === null))
        ? (
          (xaSbHasP(nm, al_vec_ref(state, 4n)) === null)
            ? xaGtypNeverNilP(xaGtypDeref(tail(hit), subst))
            : null
        )
        : null
    );
  }
}

/**
 * Evaluates each reachable `cond` test before refining the environments for its body and fallthrough; `exh` records
 * that a never-`nil` local test already closed the fallthrough, and `tacc` holds pre-joined test-only clause types.
 */
export function xaGtypEvalCond(cls: unknown, env: unknown, arms: unknown, tacc: unknown, kstk: unknown, state: unknown, dyn: unknown, exh: unknown): unknown {
  if ((cls === null)) {
    return xaGtypJoinCondArms(arms, tacc, exh, env, kstk, state, dyn);
  } else if (pairp(head(cls))) {
    return xaGtypEval(head(head(cls)), env, cons([7n, cls, env, arms, exh, tacc], kstk), state, dyn);
  } else {
    return xaGtypEvalCond(tail(cls), env, arms, tacc, kstk, state, dyn, exh);
  }
}

/**
 * Joins the reachable `cond` bodies after the last reachable test, seeding the accumulator with pre-joined
 * test-only clause types `tacc`; a non-exhaustive `cond` falls through to `nil` (widened to `any`).
 */
export function xaGtypJoinCondArms(arms: unknown, tacc: unknown, exhaustive: unknown, env: unknown, kstk: unknown, state: unknown, dyn: unknown): unknown {
  const items = reverse(arms);
  if ((items === null)) {
    return xaGtypCont(((al_truthy(exhaustive) && (!(al_equal(tacc, "__err__")))) ? tacc : null), env, kstk, state, dyn);
  } else {
    return xaGtypEval(head(head(items)), tail(head(items)), cons([1n, tacc, tail(items), exhaustive], kstk), state, dyn);
  }
}

/** Tail-recursive helper pairing each expression in a list with its active generic type environment. */
export function xaGtypPushPairsEnvLoop<A, B>(xs: readonly A[], env: B, acc: XaCompAnaPairList<A, B>): XaCompAnaPairList<A, B> {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaGtypPushPairsEnvLoop(tail(xs), env, cons(cons(head(xs), env), acc));
  }
}

/** Pairs a list of expressions with `env` for sequential generic type evaluation. */
export function xaGtypPushPairsEnv<A, B>(xs: readonly A[], env: B): XaCompAnaPairList<A, B> {
  return xaGtypPushPairsEnvLoop(xs, env, null);
}

/** Pairs reachable short-circuit operands with flow-sensitive `then` (for `and`) or `else` (for `or`) refinements. */
export function xaGtypShortCircuitItems(args: unknown, truth: unknown, env: unknown, state: unknown, dyn: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const val = head(args);
    const done = cons(cons(val, env), acc);
    const next = xaGtypF64TestEnv(val, truth, env, state, head(dyn));
    if (al_truthy(next)) {
      const nenv = (
        al_truthy(truth)
          ? xaGtypIfThenEnv(val, tail(next), state, dyn)
          : xaGtypIfElseEnv(val, tail(next), state, dyn)
      );
      return xaGtypShortCircuitItems(tail(args), truth, nenv, state, dyn, done);
    } else {
      return reverse(done);
    }
  }
}

/**
 * Explicit-stack scan of tail positions (`if`/`cond`/`case` arms, `let`/`let*`/`progn` bodies) for a literal
 * `lambda`, so a typed `fn` let binding checks such branch lambdas bidirectionally instead of only by unification.
 */
export function xaGtypTailLambdaP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) && symbolp(head(e)) && al_truthy(xaProperListP(e)))) {
      const hn = al_str(head(e));
      const args = tail(e);
      if (al_equal(hn, "lambda")) {
        return true;
      } else if (al_equal(hn, "if")) {
        return xaGtypTailLambdaP((pairp(args) ? xaRevPrepend(tail(args), rem) : rem));
      } else if ((al_equal(hn, "progn") || al_equal(hn, "let") || al_equal(hn, "let*"))) {
        const body = (al_equal(hn, "progn") ? args : (pairp(args) ? tail(args) : null));
        return xaGtypTailLambdaP((pairp(body) ? cons(xaGtypLastElt(body), rem) : rem));
      } else if ((al_equal(hn, "cond") || al_equal(hn, "case"))) {
        return xaGtypTailLambdaP(xaGtypPushClauseTails((al_equal(hn, "case") ? (pairp(args) ? tail(args) : null) : args), rem));
      } else if (al_equal(hn, "or")) {
        return xaGtypTailLambdaP(xaRevPrepend(args, rem));
      } else if (al_equal(hn, "and")) {
        return xaGtypTailLambdaP((pairp(args) ? cons(xaGtypLastElt(args), rem) : rem));
      } else {
        return xaGtypTailLambdaP(rem);
      }
    } else {
      return xaGtypTailLambdaP(rem);
    }
  }
}

/** Returns the last element of a non-empty proper list. */
export function xaGtypLastElt(xs: unknown): unknown {
  if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaGtypLastElt(tail(xs));
  }
}

/** Pushes the final body expression of every well-formed `cond`/`case` clause onto worklist `rem`. */
export function xaGtypPushClauseTails(cls: unknown, rem: unknown): unknown {
  if ((pairp(cls) === null)) {
    return rem;
  } else if ((pairp(head(cls)) && al_truthy(xaProperListP(head(cls))) && pairp(tail(head(cls))))) {
    return xaGtypPushClauseTails(tail(cls), cons(xaGtypLastElt(tail(head(cls))), rem));
  } else {
    return xaGtypPushClauseTails(tail(cls), rem);
  }
}

/** Evaluates sequence operands without propagating their final type, retaining each work charge. */
export function xaGtypEvalDiscardArgs(args: unknown, env: unknown, kstk: unknown, state: unknown, dyn: unknown): unknown {
  if ((args === null)) {
    return xaGtypCont(null, env, kstk, state, dyn);
  } else {
    return xaGtypEval(head(args), env, cons([4n, xaGtypPushPairsEnv(tail(args), env), null, null], kstk), state, dyn);
  }
}

/**
 * Checks a typed uniqueness/let-annotation wrapper (including bidirectional typed-lambda, effect, and branch checks),
 * preserving parameter static types across contract snapshot wrappers.
 */
export function xaGtypEvalUniq(args: unknown, env: unknown, kstk: unknown, state: unknown, dyn: unknown): unknown {
  if ((pairp(tail(args)) && pairp(tail(tail(args))) && al_truthy(xaCcCopyTagP(nth(2n, args))))) {
    return xaGtypEval(nth(1n, nth(2n, args)), env, kstk, state, dyn);
  } else if ((pairp(tail(args)) &&
    pairp(tail(tail(args))) &&
    pairp(nth(2n, args)) &&
    al_equal(head(nth(2n, args)), sym("quote")) &&
    pairp(tail(nth(2n, args))))) {
    const rawt = nth(1n, nth(2n, args));
    const declt = xaGtypRawEval(rawt, al_vec_ref(state, 7n), al_vec_ref(state, 3n), null);
    const rhs = nth(1n, args);
    if ((pairp(declt) &&
      al_equal(head(declt), "fn") &&
      pairp(rhs) &&
      symbolp(head(rhs)) &&
      al_equal(al_str(head(rhs)), "lambda") &&
      pairp(tail(rhs)))) {
      const lh = xaParseLambdaHdr(tail(rhs));
      const rawps = nth(0n, lh);
      const hasret = nth(2n, lh);
      const rawret = nth(3n, lh);
      const lbody = nth(4n, lh);
      const fps = nth(1n, declt);
      const fret = nth(2n, declt);
      const deff = xaGtypFnEff(declt);
      if ((!(al_equal(xaListLen(rawps), xaListLen(fps))))) {
        throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": let binding expected " + (xaGtypFmtEval(declt, head(dyn), null) + (", got " + (al_str(xaListLen(rawps)) + "-arg lambda")))))));
      } else {
        const br = xaGtypBindLamExpected(rawps, fps, env, state, dyn);
        const nenv = head(br);
        const dyn0 = tail(br);
        const leff = xaGtypLamEffBody(lbody, nenv, state, head(dyn0));
        const _efchk = (
          ((!(deff === null)) && (!(al_truthy(xaGtypEffSubP(leff, deff)))))
            ? (() => { throw new Error(("Capability error in " + (al_vec_ref(state, 0n) + (": function effect " + (xaGtypFmtEff(leff) + (" exceeds expected " + xaGtypFmtEff(deff))))))); })()
            : true
        );
        const dyn1 = (
          al_truthy(hasret)
            ? (() => {
              const _rv = xaGtypValidateBodyType(rawret, state);
              const dret = xaGtypRawEval(rawret, al_vec_ref(state, 7n), al_vec_ref(state, 3n), null);
              const d1 = xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, dret, null), state, dyn0);
              const ur = xaGtypUnifyOne(dret, fret, d1);
              if (al_truthy(head(ur))) {
                return tail(ur);
              } else {
                throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": let binding expected return " + (xaGtypFmtEval(fret, head(d1), null) + (", got " + xaGtypFmtEval(dret, head(d1), null)))))));
              }
            })()
            : xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, fret, null), state, dyn0)
        );
        return xaGtypCont(xaGtypResolveEval(declt, head(dyn1), null), env, kstk, state, dyn1);
      }
    } else if ((pairp(declt) && al_equal(head(declt), "fn") && al_truthy(xaGtypTailLambdaP([rhs])))) {
      const dyn1 = xaGtypChkLoop([[rhs, env, declt]], state, dyn);
      return xaGtypCont(xaGtypResolveEval(declt, head(dyn1), null), env, kstk, state, dyn1);
    } else if (((!(declt === null)) &&
      pairp(rhs) &&
      symbolp(head(rhs)) &&
      (al_truthy(xaStrIn(al_str(head(rhs)), "if", "cond", "case", "progn", "let", "let*", "mv-let")) ||
        (al_equal(al_str(head(rhs)), "lambda") &&
          al_truthy((() => {
            const u = xaGtypUnwrapOpt(declt, head(dyn));
            return (pairp(u) && al_equal(head(u), "fn"));
          })())) ||
        (al_equal(al_str(head(rhs)), "vec") &&
          al_truthy((() => {
            const u = xaGtypUnwrapOpt(declt, head(dyn));
            return (pairp(u) && (al_equal(head(u), "g") && al_equal(nth(1n, u), "tuple")));
          })())) ||
        (al_equal(al_str(head(rhs)), "values") && pairp(declt) && al_equal(head(declt), "values"))))) {
      const dyn1 = xaGtypChkLoop([[rhs, env, declt]], state, dyn);
      return xaGtypCont(xaGtypResolveEval(declt, head(dyn1), null), env, kstk, state, dyn1);
    } else {
      return xaGtypEval(rhs, env, cons([11n, declt, env, rhs], kstk), state, dyn);
    }
  } else if (pairp(tail(args))) {
    return xaGtypEval(nth(1n, args), env, kstk, state, dyn);
  } else {
    return xaGtypCont(null, env, kstk, state, dyn);
  }
}

/** Fast zero-frame evaluator for atomic arguments (literals and non-scheme local variables); returns `('ok . typ)` or `nil`. */
export function xaGtypTryAtomVal(e: unknown, lex: unknown): unknown {
  if ((e === null)) {
    return cons(sym("ok"), "nil");
  } else if (f64p(e)) {
    return cons(sym("ok"), "f64");
  } else if (numberp(e)) {
    return cons(sym("ok"), xaGtypIntLitType(e));
  } else if (stringp(e)) {
    return cons(sym("ok"), "str");
  } else if (symbolp(e)) {
    const nm = al_str(e);
    const bh = xaAvlGet(nm, lex);
    if ((!(bh === null))) {
      const typ = tail(bh);
      if ((pairp(typ) && al_equal(head(typ), "poly"))) {
        return null;
      } else {
        return cons(sym("ok"), typ);
      }
    } else if (al_eq(e, true)) {
      return cons(sym("ok"), "bool");
    } else {
      return null;
    }
  } else if ((pairp(e) === null)) {
    return cons(sym("ok"), null);
  } else {
    return null;
  }
}

/**
 * Explicit-stack generic type evaluator implementing bidirectional HM inference, flow-sensitive narrowing,
 * `let*` generalization, `mv-let`/`values` destructuring, `case`/`cond` joins, and lambda inference.
 */
export function xaGtypEval(expr: unknown, env: unknown, kstk: unknown, state: unknown, dyn: unknown): unknown {
  if ((expr === null)) {
    return xaGtypCont("nil", env, kstk, state, dyn);
  } else if (f64p(expr)) {
    return xaGtypCont("f64", env, kstk, state, dyn);
  } else if (numberp(expr)) {
    return xaGtypCont(xaGtypIntLitType(expr), env, kstk, state, dyn);
  } else if (stringp(expr)) {
    return xaGtypCont("str", env, kstk, state, dyn);
  } else if (symbolp(expr)) {
    const nm = al_str(expr);
    const bh = xaAvlGet(nm, head(env));
    if ((!(bh === null))) {
      const typ = tail(bh);
      if ((typ === null)) {
        return xaGtypCont(null, env, kstk, state, dyn);
      } else {
        const ir = xaGtypEnvLookupInst(typ, dyn);
        return xaGtypCont(head(ir), env, kstk, state, tail(ir));
      }
    } else if (al_eq(expr, true)) {
      return xaGtypCont("bool", env, kstk, state, dyn);
    } else {
      const fr = xaGtypFnRefType(nm, state, dyn);
      return xaGtypCont(head(fr), env, kstk, state, tail(fr));
    }
  } else if ((pairp(expr) === null)) {
    return xaGtypCont(null, env, kstk, state, dyn);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaGtypEval(hd, env, cons([0n, "", expr, null, args, env], kstk), state, dyn);
    } else {
      switch (hd) {
        case sym("quote"):
        {
          const qr = xaGtypQuoteEval(head(args), null, dyn);
          return xaGtypCont(head(qr), env, kstk, state, tail(qr));
        }
        case sym("progn"):
        case sym("with-arena"):
        {
          if ((args === null)) {
            return xaGtypCont(null, env, kstk, state, dyn);
          } else if ((tail(args) === null)) {
            return xaGtypEval(head(args), env, kstk, state, dyn);
          } else {
            return xaGtypEval(head(args), env, cons([4n, xaGtypPushPairsEnv(tail(args), env), true, null], kstk), state, dyn);
          }
        }
        case sym("let"):
        case sym("let*"):
        {
          const bnds = head(args);
          const body = tail(args);
          if ((body === null)) {
            return xaGtypCont(null, env, kstk, state, dyn);
          } else {
            const bprog = xaMacMkProgn(body);
            if ((bnds === null)) {
              return xaGtypEval(bprog, env, kstk, state, dyn);
            } else {
              const b0 = head(bnds);
              const v0 = al_str(xaMacBndVar(b0));
              const r0 = nth(1n, b0);
              const bgid = tail(dyn);
              const fr = (
                al_eq(hd, sym("let*"))
                  ? [3n, v0, tail(bnds), bprog, env, bgid, r0]
                  : [2n, v0, tail(bnds), bprog, env, env, bgid, r0]
              );
              return xaGtypEval(r0, env, cons(fr, kstk), state, dyn);
            }
          }
        }
        case sym("mv-let"):
        {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return xaGtypCont(null, env, kstk, state, dyn);
          } else {
            return xaGtypEval(nth(1n, args), env, cons([14n, head(args), tail(tail(args)), env], kstk), state, dyn);
          }
        }
        case sym("lambda"):
        {
          const lh = xaParseLambdaHdr(args);
          const rawps = nth(0n, lh);
          const hasret = nth(2n, lh);
          const rawret = nth(3n, lh);
          const lbody = nth(4n, lh);
          if ((lbody === null)) {
            return xaGtypCont(["fn", xaGtypMkNils(xaListLen(rawps), null), null], env, kstk, state, dyn);
          } else {
            const isCallArg = (
              pairp(kstk) &&
              (
                al_equal(al_vec_ref(head(kstk), 0n), 0n) &&
                (al_bool((!(al_equal(al_vec_ref(head(kstk), 1n), "")))) || pairp(al_vec_ref(head(kstk), 3n)))
              )
            );
            const al = xaGtypAllocLamParams(rawps, env, tail(dyn), null, state, al_bool((!al_truthy(isCallArg))));
            const nenv = nth(0n, al);
            const puvs = nth(1n, al);
            const dyn1 = cons(head(dyn), nth(2n, al));
            const leff = xaGtypLamEffBody(lbody, nenv, state, head(dyn1));
            if (al_truthy(hasret)) {
              const _rv = xaGtypValidateBodyType(rawret, state);
              const declret = xaGtypRawEval(rawret, al_vec_ref(state, 7n), al_vec_ref(state, 3n), null);
              const dyn2 = xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, declret, null), state, dyn1);
              const subst2 = head(dyn2);
              const rparams = xaGtypResolveList(puvs, subst2, null);
              const rret = xaGtypResolveEval(declret, subst2, null);
              const cparams = xaGtypCleanOrphanUvs(puvs, rparams, cons(rret, rparams), subst2, null);
              return xaGtypCont(xaGtypMkFn(cparams, rret, leff), env, kstk, state, dyn2);
            } else {
              return xaGtypEval(xaMacMkProgn(lbody), nenv, cons([6n, env, puvs, leff], kstk), state, dyn1);
            }
          }
        }
        case sym("values"):
        {
          if ((args === null)) {
            return xaGtypCont(["values", null], env, kstk, state, dyn);
          } else if ((tail(args) === null)) {
            return xaGtypEval(head(args), env, kstk, state, dyn);
          } else {
            return xaGtypEval(head(args), env, cons([13n, null, tail(args), env], kstk), state, dyn);
          }
        }
        case sym("future"):
        {
          if (pairp(args)) {
            const _wp = xaGtypChkWorkerEff("future", xaGtypLamEffBody([head(args)], env, state, head(dyn)), state);
            return xaGtypEval(head(args), env, cons([15n, env], kstk), state, dyn);
          } else {
            return xaGtypCont("future", env, kstk, state, dyn);
          }
        }
        case sym("if"):
        {
          if (al_equal(xaListLen(args), 3n)) {
            return xaGtypEval(head(args), env, cons([5n, args, env, null], kstk), state, dyn);
          } else if (al_equal(xaListLen(args), 2n)) {
            return xaGtypEval(head(args), env, cons([5n, [head(args), nth(1n, args), null], env, true], kstk), state, dyn);
          } else if ((args === null)) {
            return xaGtypCont(null, env, kstk, state, dyn);
          } else {
            return xaGtypEval(head(args), env, cons([4n, xaGtypPushPairsEnv(tail(args), env), null, null], kstk), state, dyn);
          }
        }
        case sym("cond"):
        {
          return xaGtypEvalCond(args, env, null, "__err__", kstk, state, dyn, null);
        }
        case sym("case"):
        {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return xaGtypCont(null, env, kstk, state, dyn);
          } else {
            const scrut = head(args);
            const hasdef = xaGtypCaseHasDefP(tail(args), null);
            return xaGtypEval(scrut, env, cons([8n, scrut, tail(args), hasdef, env], kstk), state, dyn);
          }
        }
        case sym("and"):
        {
          if ((args === null)) {
            return xaGtypCont("bool", env, kstk, state, dyn);
          } else if ((tail(args) === null)) {
            return xaGtypEval(head(args), env, cons([9n, env, null], kstk), state, dyn);
          } else {
            const items = xaGtypShortCircuitItems(args, true, env, state, dyn, null);
            return xaGtypEval(head(args), env, cons([4n, tail(items), true, [9n, env, true]], kstk), state, dyn);
          }
        }
        case sym("or"):
        {
          if ((args === null)) {
            return xaGtypCont("nil", env, kstk, state, dyn);
          } else {
            const items = xaGtypShortCircuitItems(args, null, env, state, dyn, null);
            return xaGtypEval(head(args), env, cons([1n, "__err__", tail(items), sym("or")], kstk), state, dyn);
          }
        }
        case sym("catch-return"):
        case sym("return-val"):
        {
          return xaGtypEvalDiscardArgs(args, env, kstk, state, dyn);
        }
        default:
        {
          const hn = al_str(hd);
          if (al_equal(hn, "__xa_vec_lit")) {
            const qr = (
              al_truthy(xaTypNullaryAdtLiteral(args, al_vec_ref(state, 0n), al_vec_ref(state, 3n)))
                ? xaGtypEvalVec("vec", args, ["i64"], state, dyn)
                : xaGtypQuoteEval(expr, null, dyn)
            );
            return xaGtypCont(head(qr), env, kstk, state, tail(qr));
          } else if (al_equal(hn, "__xa_uniq")) {
            return xaGtypEvalUniq(args, env, kstk, state, dyn);
          } else if (al_equal(hn, "__xa_while")) {
            return xaGtypEvalDiscardArgs(args, env, kstk, state, dyn);
          } else if (al_equal(hn, "__xa_setq")) {
            if (pairp(tail(args))) {
              return xaGtypEval(nth(1n, args), env, kstk, state, dyn);
            } else {
              return xaGtypCont(null, env, kstk, state, dyn);
            }
          } else if (((al_equal(hn, "xa-try") || al_equal(hn, "__xa_b_xa-try")) &&
            (xaSbHasP(hn, head(env)) === null) &&
            (xaSbHasP(hn, al_vec_ref(state, 1n)) === null) &&
            pairp(args) &&
            (tail(args) === null) &&
            pairp(head(args)) &&
            symbolp(head(head(args))) &&
            al_equal(al_str(head(head(args))), "lambda"))) {
            const lps = (pairp(tail(head(args))) ? nth(1n, head(args)) : null);
            if (pairp(lps)) {
              throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": xa-try expects a 0-argument thunk, got " + (al_str(xaListLen(lps)) + "-arg lambda")))));
            } else {
              return xaGtypEval(head(args), env, cons([12n, "vec", env], kstk), state, dyn);
            }
          } else if ((args === null)) {
            return xaGtypApplyCall(hn, null, null, env, kstk, state, dyn);
          } else if ((al_vec_ref(state, 8n) === null)) {
            const lex = head(env);
            const a0 = head(args);
            const r1 = tail(args);
            const v0 = xaGtypTryAtomVal(a0, lex);
            if ((v0 === null)) {
              return xaGtypEval(a0, env, cons([0n, hn, args, null, r1, env], kstk), state, dyn);
            } else if ((r1 === null)) {
              return xaGtypApplyCall(hn, args, [tail(v0)], env, kstk, state, dyn);
            } else {
              const a1 = head(r1);
              const r2 = tail(r1);
              const v1 = xaGtypTryAtomVal(a1, lex);
              if ((v1 === null)) {
                return xaGtypEval(a1, env, cons([0n, hn, args, [tail(v0)], r2, env], kstk), state, dyn);
              } else if ((r2 === null)) {
                return xaGtypApplyCall(hn, args, [tail(v0), tail(v1)], env, kstk, state, dyn);
              } else {
                const a2 = head(r2);
                const r3 = tail(r2);
                const v2 = xaGtypTryAtomVal(a2, lex);
                if ((v2 === null)) {
                  return xaGtypEval(a2, env, cons([0n, hn, args, [tail(v1), tail(v0)], r3, env], kstk), state, dyn);
                } else if ((r3 === null)) {
                  return xaGtypApplyCall(hn, args, [tail(v0), tail(v1), tail(v2)], env, kstk, state, dyn);
                } else {
                  return xaGtypEval(head(r3), env, cons([0n, hn, args, [tail(v2), tail(v1), tail(v0)], tail(r3), env], kstk), state, dyn);
                }
              }
            }
          } else {
            return xaGtypEval(head(args), env, cons([0n, hn, args, null, tail(args), env], kstk), state, dyn);
          }
        }
      }
    }
  }
}

/**
 * Continuation machine for `xa-gtyp-eval` managing call args, branch joins, `let*` scoping, `case`/`cond`
 * arms, and `setq` checks; each result type is first charged to the sandbox work clock (`xa-gtyp-charge`).
 */
export function xaGtypCont(val: unknown, env: unknown, kstk: unknown, state: unknown, dyn: unknown): unknown {
  const wlim = al_vec_ref(state, 8n);
  return xaGtypContAt(val, env, kstk, state, ((wlim === null) ? dyn : xaGtypCharge(val, wlim, dyn)));
}

/** Continuation dispatcher of `xa-gtyp-cont` once the sub-expression result has been charged to the work clock. */
export function xaGtypContAt(val: unknown, env: unknown, kstk: unknown, state: unknown, dyn: unknown): unknown {
  if ((kstk === null)) {
    return cons(val, dyn);
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = al_vec_ref(fr, 0n);
    switch (kind) {
      case 0n:
      {
        const done = al_vec_ref(fr, 3n);
        const todo = al_vec_ref(fr, 4n);
        const oenv = al_vec_ref(fr, 5n);
        const hn = al_vec_ref(fr, 1n);
        const args_orig = al_vec_ref(fr, 2n);
        if ((todo === null)) {
          const vals = ((done === null) ? [val] : ((tail(done) === null) ? [head(done), val] : xaRevPrepend(done, [val])));
          return xaGtypApplyCall(hn, args_orig, vals, oenv, rem, state, dyn);
        } else {
          return xaGtypEval(head(todo), oenv, cons([0n, hn, args_orig, cons(val, done), tail(todo), oenv], rem), state, dyn);
        }
      }
      case 1n:
      {
        const todo = al_vec_ref(fr, 2n);
        const keep = al_vec_ref(fr, 3n);
        const jval = (
          (al_eq(keep, sym("or")) && (!(todo === null)))
            ? (() => {
              const dv = xaGtypDeref(val, head(dyn));
              if (al_equal(dv, "nil")) {
                return "__err__";
              } else if ((pairp(dv) && al_equal(head(dv), "?"))) {
                return nth(1n, dv);
              } else {
                return val;
              }
            })()
            : val
        );
        const strictP = al_or(
          al_vec_ref(state, 10n),
          () => (al_eq(keep, sym("if2")) || (al_eq(keep, sym("or")) && al_bool((todo === null))))
        );
        const jr = xaGtypJoin2Strict(al_vec_ref(fr, 1n), jval, dyn, strictP);
        const nacc = head(jr);
        const dyn1 = tail(jr);
        if ((todo === null)) {
          return xaGtypCont((al_truthy(keep) ? ((nacc === null) ? null : nacc) : null), env, rem, state, dyn1);
        } else {
          const nx = head(todo);
          return xaGtypEval(head(nx), tail(nx), cons([1n, nacc, tail(todo), keep], rem), state, dyn1);
        }
      }
      case 2n:
      {
        const vn = al_vec_ref(fr, 1n);
        const btodo = al_vec_ref(fr, 2n);
        const bprog = al_vec_ref(fr, 3n);
        const oenv = al_vec_ref(fr, 4n);
        const cenv = al_vec_ref(fr, 5n);
        const bgid = al_vec_ref(fr, 6n);
        const rhs0 = al_vec_ref(fr, 7n);
        const mset = al_vec_ref(state, 4n);
        const pval = xaGtypPrimaryType(val, head(dyn));
        const btyp = xaGtypBindValType(vn, pval, bgid, mset, head(dyn), state);
        const nenv = xaGtypEnvPutAlias(vn, btyp, rhs0, oenv, mset, cenv);
        if ((btodo === null)) {
          return xaGtypEval(bprog, nenv, rem, state, dyn);
        } else {
          const bn = head(btodo);
          const nvn = al_str(xaMacBndVar(bn));
          const nrhs = nth(1n, bn);
          return xaGtypEval(nrhs, oenv, cons([2n, nvn, tail(btodo), bprog, oenv, nenv, tail(dyn), nrhs], rem), state, dyn);
        }
      }
      case 3n:
      {
        const vn = al_vec_ref(fr, 1n);
        const btodo = al_vec_ref(fr, 2n);
        const bprog = al_vec_ref(fr, 3n);
        const cenv = al_vec_ref(fr, 4n);
        const bgid = al_vec_ref(fr, 5n);
        const rhs0 = al_vec_ref(fr, 6n);
        const mset = al_vec_ref(state, 4n);
        const pval = xaGtypPrimaryType(val, head(dyn));
        const btyp = xaGtypBindValType(vn, pval, bgid, mset, head(dyn), state);
        const nenv = xaGtypEnvPutAlias(vn, btyp, rhs0, cenv, mset, cenv);
        if ((btodo === null)) {
          return xaGtypEval(bprog, nenv, rem, state, dyn);
        } else {
          const bn = head(btodo);
          const nvn = al_str(xaMacBndVar(bn));
          const nrhs = nth(1n, bn);
          return xaGtypEval(nrhs, nenv, cons([3n, nvn, tail(btodo), bprog, nenv, tail(dyn), nrhs], rem), state, dyn);
        }
      }
      case 4n:
      {
        const todo = al_vec_ref(fr, 1n);
        const keep = al_vec_ref(fr, 2n);
        const after = al_vec_ref(fr, 3n);
        if ((todo === null)) {
          if ((!(after === null))) {
            return xaGtypCont(val, env, cons(after, rem), state, dyn);
          } else {
            return xaGtypCont((al_truthy(keep) ? val : null), env, rem, state, dyn);
          }
        } else {
          const nx = head(todo);
          if (((tail(todo) === null) && al_truthy(keep) && (after === null))) {
            return xaGtypEval(head(nx), tail(nx), rem, state, dyn);
          } else {
            return xaGtypEval(head(nx), tail(nx), cons([4n, tail(todo), keep, after], rem), state, dyn);
          }
        }
      }
      case 5n:
      {
        const args = al_vec_ref(fr, 1n);
        const oenv = al_vec_ref(fr, 2n);
        const snil = al_vec_ref(fr, 3n);
        const c0 = head(args);
        const e1 = nth(1n, args);
        const e2 = nth(2n, args);
        const yes = xaGtypF64TestEnv(c0, true, oenv, state, head(dyn));
        const no = xaGtypF64TestEnv(c0, null, oenv, state, head(dyn));
        const tenv = (al_truthy(yes) ? xaGtypIfThenEnv(c0, tail(yes), state, dyn) : null);
        const eenv = (al_truthy(no) ? xaGtypIfElseEnv(c0, tail(no), state, dyn) : null);
        if ((yes === null)) {
          if (al_truthy(no)) {
            return xaGtypEval(e2, eenv, rem, state, dyn);
          } else {
            return xaGtypCont("__err__", env, rem, state, dyn);
          }
        } else if ((no === null)) {
          return xaGtypEval(e1, tenv, rem, state, dyn);
        } else {
          return xaGtypEval(e1, tenv, cons([1n, "__err__", [cons(e2, eenv)], (al_truthy(snil) ? sym("if2") : true)], rem), state, dyn);
        }
      }
      case 6n:
      {
        const oenv = al_vec_ref(fr, 1n);
        const puvs = al_vec_ref(fr, 2n);
        const leff = al_vec_ref(fr, 3n);
        const subst = head(dyn);
        const rparams = xaGtypResolveList(puvs, subst, null);
        const rret = (al_equal(val, "__err__") ? null : xaGtypResolveEval(val, subst, null));
        const cparams = xaGtypCleanOrphanUvs(puvs, rparams, cons(rret, rparams), subst, null);
        return xaGtypCont(xaGtypMkFn(cparams, rret, leff), oenv, rem, state, dyn);
      }
      case 7n:
      {
        const cls = al_vec_ref(fr, 1n);
        const oenv = al_vec_ref(fr, 2n);
        const arms = al_vec_ref(fr, 3n);
        const oexh = al_vec_ref(fr, 4n);
        const tacc = al_vec_ref(fr, 5n);
        const cl = head(cls);
        const test = head(cl);
        const isdef = xaTypCondCatchAllP(test, head(oenv), al_vec_ref(state, 1n));
        const branch = xaGtypF64TestEnv(test, true, oenv, state, head(dyn));
        const next = xaGtypF64TestEnv(test, null, oenv, state, head(dyn));
        const tenv = (al_truthy(branch) ? xaGtypIfThenEnv(test, tail(branch), state, dyn) : null);
        const eenv = (al_truthy(next) ? xaGtypIfElseEnv(test, tail(next), state, dyn) : null);
        const tonly = (al_truthy(branch) ? al_bool((tail(cl) === null)) : null);
        const narms = (
          (al_truthy(branch) && (!al_truthy(tonly)))
            ? cons(cons(xaMacMkProgn(tail(cl)), tenv), arms)
            : arms
        );
        const strictP = al_vec_ref(state, 10n);
        const dt = xaGtypDeref(xaGtypPrimaryType(val, head(dyn)), head(dyn));
        const vt0 = (al_truthy(isdef) ? "bool" : ((pairp(dt) && al_equal(head(dt), "?") && pairp(tail(dt))) ? xaGtypDeref(nth(1n, dt), head(dyn)) : dt));
        const jr = (
          ((tonly === null) || ((!al_truthy(isdef)) && al_equal(vt0, "nil")))
            ? cons(tacc, dyn)
            : xaGtypJoin2Strict(tacc, vt0, dyn, strictP)
        );
        const ntacc = head(jr);
        const dyn1 = tail(jr);
        const closed = ((next === null) ? true : isdef);
        const exh = (al_truthy(oexh) ? oexh : xaGtypCondLocalNeverNilP(test, oenv, state, head(dyn1)));
        if ((al_truthy(closed) || (tail(cls) === null))) {
          return xaGtypJoinCondArms(narms, ntacc, (al_truthy(closed) ? closed : exh), oenv, rem, state, dyn1);
        } else {
          return xaGtypEvalCond(tail(cls), eenv, narms, ntacc, rem, state, dyn1, exh);
        }
      }
      case 8n:
      {
        const scrut = al_vec_ref(fr, 1n);
        const cls = al_vec_ref(fr, 2n);
        const hasdef = al_vec_ref(fr, 3n);
        const oenv = al_vec_ref(fr, 4n);
        const arms = xaGtypPushCaseItems(scrut, cls, oenv, state, dyn, null);
        if ((arms === null)) {
          return xaGtypCont(null, oenv, rem, state, dyn);
        } else {
          const a0 = head(arms);
          return xaGtypEval(head(a0), tail(a0), cons([1n, "__err__", tail(arms), hasdef], rem), state, dyn);
        }
      }
      case 10n:
      {
        const vnm = al_vec_ref(fr, 1n);
        const vexp = al_vec_ref(fr, 2n);
        const oenv = al_vec_ref(fr, 3n);
        if ((al_equal(val, "__err__") || ((val === null) && (xaGtypEffCastBadP(vexp, head(dyn)) === null)))) {
          return xaGtypCont(val, oenv, rem, state, dyn);
        } else {
          const ur = xaGtypCompatOne(val, vexp, dyn);
          if (al_truthy(head(ur))) {
            return xaGtypCont(val, oenv, rem, state, tail(ur));
          } else {
            throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": setq " + (vnm + (" expected " + (xaGtypFmtEval(vexp, head(dyn), null) + (", got " + xaGtypFmtEval(val, head(dyn), null)))))))));
          }
        }
      }
      case 11n:
      {
        const declt = al_vec_ref(fr, 1n);
        const oenv = al_vec_ref(fr, 2n);
        const cval = xaGtypPrimaryType(val, head(dyn));
        if ((declt === null)) {
          return xaGtypCont(cval, oenv, rem, state, dyn);
        } else if (al_equal(cval, "__err__")) {
          return xaGtypCont(declt, oenv, rem, state, dyn);
        } else {
          const ur0 = xaGtypCompatOne(cval, declt, dyn);
          const ur = (al_truthy(head(ur0)) ? ur0 : xaGtypLitFit(al_vec_ref(fr, 3n), cval, declt, oenv, state, dyn));
          if (al_truthy(head(ur))) {
            const dyn1 = tail(ur);
            return xaGtypCont((
              (stringp(declt) && al_truthy(xaGtypEffEraseBadP(cval, head(dyn1))))
                ? xaGtypResolveEval(cval, head(dyn1), null)
                : xaGtypResolveEval(declt, head(dyn1), null)
            ), oenv, rem, state, dyn1);
          } else {
            const da = xaGtypDeref(cval, head(dyn));
            const dk = xaGtypDeref(declt, head(dyn));
            if ((pairp(da) &&
              al_equal(head(da), "fn") &&
              pairp(dk) &&
              al_equal(head(dk), "fn") &&
              al_equal(xaListLen(nth(1n, da)), xaListLen(nth(1n, dk))) &&
              (!(al_truthy(xaGtypEffSubP(xaGtypFnEff(da), xaGtypFnEff(dk))))))) {
              throw new Error(("Capability error in " + (al_vec_ref(state, 0n) + (": function effect " + (xaGtypFmtEff(xaGtypFnEff(da)) + (" exceeds expected " + xaGtypFmtEff(xaGtypFnEff(dk))))))));
            } else {
              throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": let binding expected " + (xaGtypFmtEval(declt, head(dyn), null) + (", got " + xaGtypFmtEval(cval, head(dyn), null)))))));
            }
          }
        }
      }
      case 12n:
      {
        return xaGtypCont(al_vec_ref(fr, 1n), al_vec_ref(fr, 2n), rem, state, dyn);
      }
      case 13n:
      {
        const ndone = cons(xaGtypPrimaryType(val, head(dyn)), al_vec_ref(fr, 1n));
        const todo = al_vec_ref(fr, 2n);
        const oenv = al_vec_ref(fr, 3n);
        if ((todo === null)) {
          return xaGtypCont(["values", reverse(ndone)], oenv, rem, state, dyn);
        } else {
          return xaGtypEval(head(todo), oenv, cons([13n, ndone, tail(todo), oenv], rem), state, dyn);
        }
      }
      case 14n:
      {
        const vars = al_vec_ref(fr, 1n);
        const body = al_vec_ref(fr, 2n);
        const oenv = al_vec_ref(fr, 3n);
        const br = xaGtypBindMvlet(vars, val, oenv, state, dyn);
        const nenv = head(br);
        const dyn1 = tail(br);
        if ((body === null)) {
          return xaGtypCont(null, oenv, rem, state, dyn1);
        } else {
          return xaGtypEval(xaMacMkProgn(body), nenv, rem, state, dyn1);
        }
      }
      case 15n:
      {
        return xaGtypCont(["g", "future", [xaGtypPrimaryType(val, head(dyn))]], al_vec_ref(fr, 1n), rem, state, dyn);
      }
      default:
      {
        const dval = xaGtypDeref(val, head(dyn));
        const multi = al_vec_ref(fr, 2n);
        if ((al_equal(dval, "bool") || al_equal(dval, "nil"))) {
          return xaGtypCont("bool", al_vec_ref(fr, 1n), rem, state, dyn);
        } else if ((al_truthy(multi) && (!(dval === null)) && (!(al_equal(dval, "__err__"))))) {
          return xaGtypCont(xaGtypMkOptK(dval, true), al_vec_ref(fr, 1n), rem, state, dyn);
        } else {
          return xaGtypCont((al_truthy(multi) ? null : val), al_vec_ref(fr, 1n), rem, state, dyn);
        }
      }
    }
  }
}

/**
 * Evaluates a tail expression in the generic typechecker and checks its result against the declared return type `exp`,
 * supporting `(values ...)`, `(? T)` subtyping, `(tuple ...)`, and `(fn ... eff)` sub-effecting.
 */
export function xaGtypChkRet(expr: unknown, env: unknown, exp: unknown, state: unknown, dyn: unknown): unknown {
  const er = xaGtypEval(expr, env, null, state, dyn);
  const tr = head(er);
  const dyn1 = tail(er);
  if (((exp === null) && (xaGtypEffClaimNegP(tr, head(dyn1)) === null))) {
    return dyn1;
  } else {
    const dtr = xaGtypDeref(tr, head(dyn1));
    const dexp = xaGtypDeref(exp, head(dyn1));
    const strictP = al_vec_ref(state, 10n);
    const chkTr = (
      ((strictP === null) &&
        pairp(dtr) &&
        al_equal(head(dtr), "values") &&
        (xaNthSafe(2n, dtr) === null) &&
        (!(pairp(dexp) && al_equal(head(dexp), "values"))))
        ? (pairp(nth(1n, dtr)) ? head(nth(1n, dtr)) : "nil")
        : tr
    );
    const ur0 = xaGtypCompatOne(chkTr, exp, dyn1);
    const ur = (al_truthy(head(ur0)) ? ur0 : xaGtypLitFit(expr, chkTr, exp, env, state, dyn1));
    if (al_truthy(head(ur))) {
      return tail(ur);
    } else if ((pairp(dtr) &&
      al_equal(head(dtr), "fn") &&
      pairp(dexp) &&
      al_equal(head(dexp), "fn") &&
      al_equal(xaListLen(nth(1n, dtr)), xaListLen(nth(1n, dexp))) &&
      (!(al_truthy(xaGtypEffSubP(xaGtypFnEff(dtr), xaGtypFnEff(dexp))))))) {
      throw new Error(("Capability error in " + (al_vec_ref(state, 0n) + (": function effect " + (xaGtypFmtEff(xaGtypFnEff(dtr)) + (" exceeds expected " + xaGtypFmtEff(xaGtypFnEff(dexp))))))));
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": return expected " + (xaGtypFmtEval(exp, head(dyn1), null) + (", got " + xaGtypFmtEval(tr, head(dyn1), null)))))));
    }
  }
}

/** Pushes body expressions onto the generic typecheck stack, forwarding `exp` only to the final tail expression. */
export function xaGtypChkPushSeq(exprs: unknown, env: unknown, exp: unknown, stk: unknown): unknown {
  if ((exprs === null)) {
    return stk;
  } else if ((tail(exprs) === null)) {
    return cons([head(exprs), env, exp], stk);
  } else {
    return xaGtypChkPushSeq(tail(exprs), env, exp, cons([head(exprs), env, null], stk));
  }
}

/** Evaluates `let`/`let*` initializers in the generic typechecker and extends `cenv` with inferred/generalized types. */
export function xaGtypChkLetBnds(bnds: unknown, isstar: unknown, oenv: unknown, cenv: unknown, state: unknown, dyn: unknown): unknown {
  if ((bnds === null)) {
    return cons(cenv, dyn);
  } else {
    const b = head(bnds);
    const vn = al_str(xaMacBndVar(b));
    const evalenv = (al_truthy(isstar) ? cenv : oenv);
    const bgid = tail(dyn);
    const er = xaGtypEval(nth(1n, b), evalenv, null, state, dyn);
    const tb = xaGtypPrimaryType(head(er), head(tail(er)));
    const dyn1 = tail(er);
    const tbind = xaGtypBindValType(vn, tb, bgid, al_vec_ref(state, 4n), head(dyn1), state);
    return xaGtypChkLetBnds(tail(bnds), isstar, oenv, xaGtypEnvPutAlias(vn, tbind, nth(1n, b), evalenv, al_vec_ref(state, 4n), cenv), state, dyn1);
  }
}

/**
 * Checks the value of a reachable test-only `cond` clause, which is its truthy test (`t` for a catch-all keyword): the
 * test's generic type `tt` without a `(? T)` wrapper must fit `exp`; a `nil`-typed test never takes the clause.
 */
export function xaGtypChkTestOnly(tt: unknown, exp: unknown, state: unknown, dyn: unknown): unknown {
  const dt = xaGtypDeref(xaGtypPrimaryType(tt, head(dyn)), head(dyn));
  if (((exp === null) || al_equal(dt, "nil") || al_equal(dt, "__err__"))) {
    return dyn;
  } else {
    const vt = (
      (pairp(dt) && al_equal(head(dt), "?") && pairp(tail(dt)))
        ? xaGtypDeref(nth(1n, dt), head(dyn))
        : dt
    );
    const ur = (al_equal(vt, "nil") ? cons(true, dyn) : xaGtypCompatOne(vt, exp, dyn));
    if (al_truthy(head(ur))) {
      return tail(ur);
    } else {
      throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": return expected " + (xaGtypFmtEval(exp, head(dyn), null) + (", got " + xaGtypFmtEval(vt, head(dyn), null)))))));
    }
  }
}

/**
 * Checks reachable `cond` tests and queues bodies with flow-sensitive `then` and `else` refinements, stopping after a
 * catch-all and checking the implicit `nil` fallthrough against `exp` unless a never-`nil` local test (`exh`) closed it.
 */
export function xaGtypChkCondCls(cls: unknown, env: unknown, exp: unknown, state: unknown, dyn: unknown, stk: unknown, exh: unknown): unknown {
  if ((cls === null)) {
    return cons(dyn, ((al_truthy(exh) || (exp === null)) ? stk : cons([null, env, exp], stk)));
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaGtypChkCondCls(tail(cls), env, exp, state, dyn, stk, exh);
    } else {
      const test = head(cl);
      const er = xaGtypEval(test, env, null, state, dyn);
      const dyn0 = tail(er);
      const isdef = xaTypCondCatchAllP(test, head(env), al_vec_ref(state, 1n));
      const branch = xaGtypF64TestEnv(test, true, env, state, head(dyn0));
      const next = xaGtypF64TestEnv(test, null, env, state, head(dyn0));
      const tenv = (al_truthy(branch) ? xaGtypIfThenEnv(test, tail(branch), state, dyn0) : null);
      const eenv = (al_truthy(next) ? xaGtypIfElseEnv(test, tail(next), state, dyn0) : null);
      const tonly = (al_truthy(branch) ? al_bool((tail(cl) === null)) : null);
      const dyn1 = (
        al_truthy(tonly)
          ? xaGtypChkTestOnly((al_truthy(isdef) ? "bool" : head(er)), exp, state, dyn0)
          : dyn0
      );
      const s1 = ((al_truthy(branch) && (!al_truthy(tonly))) ? xaGtypChkPushSeq(tail(cl), tenv, exp, stk) : stk);
      if (((next === null) || al_truthy(isdef))) {
        return cons(dyn1, s1);
      } else {
        return xaGtypChkCondCls(tail(cls), eenv, exp, state, dyn1, s1, (al_truthy(exh) ? exh : xaGtypCondLocalNeverNilP(test, env, state, head(dyn1))));
      }
    }
  }
}

/** Pushes element-wise `(expr env expected_slot)` items onto the check stack for bidirectional `(vec ...)` vs `(tuple ...)` checks. */
export function xaGtypChkPushTupleElems(args: unknown, es: unknown, env: unknown, stk: unknown): unknown {
  if (((args === null) || (es === null))) {
    return stk;
  } else {
    return xaGtypChkPushTupleElems(tail(args), tail(es), env, cons([head(args), env, head(es)], stk));
  }
}

/**
 * Queues `case` clause bodies onto the generic typecheck stack under each arm's ADT-refined environment,
 * checking implicit `nil` fallthrough against `exp` when no `else`/`t` default arm is present.
 */
export function xaGtypChkCaseCls(scrut: unknown, cls: unknown, hasdef: unknown, env: unknown, exp: unknown, state: unknown, dyn: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    if ((al_truthy(hasdef) || (exp === null))) {
      return stk;
    } else {
      return cons([null, env, exp], stk);
    }
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaGtypChkCaseCls(scrut, tail(cls), hasdef, env, exp, state, dyn, stk);
    } else {
      const nd = (al_truthy(hasdef) ? hasdef : (pairp(tail(cl)) ? xaCaseIsDefHeadP(head(cl)) : null));
      const aenv = xaGtypCaseArmEnv(scrut, cl, env, state, dyn);
      const s1 = (
        (tail(cl) === null)
          ? ((exp === null) ? stk : cons([null, aenv, exp], stk))
          : xaGtypChkPushSeq(tail(cl), aenv, exp, stk)
      );
      return xaGtypChkCaseCls(scrut, tail(cls), nd, env, exp, state, dyn, s1);
    }
  }
}

/** Pushes every expression in `xs` onto the generic typecheck stack with expected type `nil` (`any`). */
export function xaGtypChkPushAnyList(xs: unknown, env: unknown, stk: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    return xaGtypChkPushAnyList(tail(xs), env, cons([head(xs), env, null], stk));
  }
}

/**
 * Explicit-stack bidirectional generic typechecker enforcing polymorphic argument, `let*`, `mv-let`, `lambda`,
 * `(tuple ...)`, `case`, `cond`, `if`, and return constraints.
 */
export function xaGtypChkLoop(stk: unknown, state: unknown, dyn: unknown): unknown {
  if ((stk === null)) {
    return dyn;
  } else {
    const item = head(stk);
    const rem = tail(stk);
    const expr = head(item);
    const env = nth(1n, item);
    const exp = nth(2n, item);
    if ((pairp(expr) === null)) {
      if (((exp === null) && (al_vec_ref(state, 8n) === null))) {
        return xaGtypChkLoop(rem, state, dyn);
      } else {
        return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
      }
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
      } else {
        switch (hd) {
          case sym("quote"):
          {
            if (((exp === null) && (al_vec_ref(state, 8n) === null))) {
              return xaGtypChkLoop(rem, state, dyn);
            } else {
              return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
            }
          }
          case sym("lambda"):
          {
            const dexp = xaGtypUnwrapOpt(exp, head(dyn));
            if ((pairp(dexp) && al_equal(head(dexp), "fn") && pairp(args))) {
              const lh = xaParseLambdaHdr(args);
              const rawps = nth(0n, lh);
              const hasret = nth(2n, lh);
              const rawret = nth(3n, lh);
              const lbody = nth(4n, lh);
              const fps = nth(1n, dexp);
              const fret = nth(2n, dexp);
              const deff = xaGtypFnEff(dexp);
              if ((!(al_equal(xaListLen(rawps), xaListLen(fps))))) {
                throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": return expected " + (xaGtypFmtEval(dexp, head(dyn), null) + (", got " + (al_str(xaListLen(rawps)) + "-arg lambda")))))));
              } else {
                const br = xaGtypBindLamExpected(rawps, fps, env, state, dyn);
                const nenv = head(br);
                const dyn0 = tail(br);
                const leff = xaGtypLamEffBody(lbody, nenv, state, head(dyn0));
                const _efchk = (
                  ((!(deff === null)) && (!(al_truthy(xaGtypEffSubP(leff, deff)))))
                    ? (() => { throw new Error(("Capability error in " + (al_vec_ref(state, 0n) + (": function effect " + (xaGtypFmtEff(leff) + (" exceeds expected " + xaGtypFmtEff(deff))))))); })()
                    : true
                );
                if (al_truthy(hasret)) {
                  const _rv = xaGtypValidateBodyType(rawret, state);
                  const dret = xaGtypRawEval(rawret, al_vec_ref(state, 7n), al_vec_ref(state, 3n), null);
                  const ur = ((fret === null) ? cons(true, dyn0) : xaGtypUnifyOne(dret, fret, dyn0));
                  if (al_truthy(head(ur))) {
                    return xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, dret, rem), state, tail(ur));
                  } else {
                    throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": return expected " + (xaGtypFmtEval(fret, head(dyn0), null) + (", got " + xaGtypFmtEval(dret, head(dyn0), null)))))));
                  }
                } else {
                  return xaGtypChkLoop(xaGtypChkPushSeq(lbody, nenv, fret, rem), state, dyn0);
                }
              }
            } else {
              return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
            }
          }
          case sym("vec"):
          {
            if (((exp === null) &&
              (al_vec_ref(state, 8n) === null) &&
              (al_vec_ref(state, 10n) === null) &&
              (xaAvlGet("vec", head(env)) === null) &&
              (xaSbGet("vec", al_vec_ref(state, 1n)) === null))) {
              return xaGtypChkLoop(xaGtypChkPushAnyList(args, env, rem), state, dyn);
            } else if (((!(exp === null)) &&
              (xaAvlGet("vec", head(env)) === null) &&
              (xaSbGet("vec", al_vec_ref(state, 1n)) === null) &&
              al_truthy((() => {
                const dexp = xaGtypUnwrapOpt(exp, head(dyn));
                return (pairp(dexp) && (al_equal(head(dexp), "g") && al_equal(nth(1n, dexp), "tuple")));
              })()))) {
              const dexp = xaGtypUnwrapOpt(exp, head(dyn));
              const es = nth(2n, dexp);
              if (al_equal(xaListLen(args), xaListLen(es))) {
                return xaGtypChkLoop(xaGtypChkPushTupleElems(args, es, env, rem), state, dyn);
              } else {
                throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": return expected " + (xaGtypFmtEval(dexp, head(dyn), null) + (", got " + (al_str(xaListLen(args)) + "-element vec")))))));
              }
            } else {
              return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
            }
          }
          case sym("list"):
          {
            if (((exp === null) &&
              (al_vec_ref(state, 8n) === null) &&
              (al_vec_ref(state, 10n) === null) &&
              (xaAvlGet("list", head(env)) === null) &&
              (xaSbGet("list", al_vec_ref(state, 1n)) === null))) {
              return xaGtypChkLoop(xaGtypChkPushAnyList(args, env, rem), state, dyn);
            } else {
              return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
            }
          }
          case sym("cons"):
          {
            if (((exp === null) &&
              (al_vec_ref(state, 8n) === null) &&
              (al_vec_ref(state, 10n) === null) &&
              pairp(args) &&
              pairp(tail(args)) &&
              (tail(tail(args)) === null) &&
              (xaAvlGet("cons", head(env)) === null) &&
              (xaSbGet("cons", al_vec_ref(state, 1n)) === null))) {
              return xaGtypChkLoop(cons([head(args), env, null], cons([nth(1n, args), env, null], rem)), state, dyn);
            } else {
              return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
            }
          }
          case sym("values"):
          {
            if (((exp === null) && (al_vec_ref(state, 8n) === null) && (al_vec_ref(state, 10n) === null))) {
              return xaGtypChkLoop(xaGtypChkPushAnyList(args, env, rem), state, dyn);
            } else {
              const dexp = ((exp === null) ? null : xaGtypDeref(exp, head(dyn)));
              if ((pairp(dexp) &&
                al_equal(head(dexp), "values") &&
                al_equal(xaListLen(args), xaListLen(nth(1n, dexp))))) {
                return xaGtypChkLoop(xaGtypChkPushTupleElems(args, nth(1n, dexp), env, rem), state, dyn);
              } else {
                return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
              }
            }
          }
          case sym("error"):
          {
            if (((xaSbHasP("error", head(env)) === null) && (xaSbGet("error", al_vec_ref(state, 1n)) === null))) {
              return xaGtypChkLoop(rem, state, tail(xaGtypEval(expr, env, null, state, dyn)));
            } else {
              return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
            }
          }
          case sym("progn"):
          case sym("with-arena"):
          {
            return xaGtypChkLoop(xaGtypChkPushSeq(args, env, exp, rem), state, dyn);
          }
          case sym("let"):
          case sym("let*"):
          {
            const lr = xaGtypChkLetBnds(head(args), al_eq(hd, sym("let*")), env, env, state, dyn);
            return xaGtypChkLoop(xaGtypChkPushSeq(tail(args), head(lr), exp, rem), state, tail(lr));
          }
          case sym("mv-let"):
          {
            const pr = xaGtypEval(nth(1n, args), env, null, state, dyn);
            const br = xaGtypBindMvlet(head(args), head(pr), env, state, tail(pr));
            return xaGtypChkLoop(xaGtypChkPushSeq(tail(tail(args)), head(br), exp, rem), state, tail(br));
          }
          case sym("if"):
          {
            const dyn1 = (pairp(args) ? tail(xaGtypEval(head(args), env, null, state, dyn)) : dyn);
            const yes = (pairp(args) ? xaGtypF64TestEnv(head(args), true, env, state, head(dyn1)) : cons(true, env));
            const no = (pairp(args) ? xaGtypF64TestEnv(head(args), null, env, state, head(dyn1)) : cons(true, env));
            const tenv = ((al_truthy(yes) && pairp(args)) ? xaGtypIfThenEnv(head(args), tail(yes), state, dyn1) : (al_truthy(yes) ? tail(yes) : env));
            const eenv = ((al_truthy(no) && pairp(args)) ? xaGtypIfElseEnv(head(args), tail(no), state, dyn1) : (al_truthy(no) ? tail(no) : env));
            const s1 = (al_truthy(no) ? cons([(pairp(tail(tail(args))) ? nth(2n, args) : null), eenv, exp], rem) : rem);
            const s2 = ((al_truthy(yes) && pairp(tail(args))) ? cons([nth(1n, args), tenv, exp], s1) : s1);
            return xaGtypChkLoop(s2, state, dyn1);
          }
          case sym("cond"):
          {
            const cr = xaGtypChkCondCls(args, env, exp, state, dyn, rem, null);
            return xaGtypChkLoop(tail(cr), state, head(cr));
          }
          case sym("case"):
          {
            const dyn1 = (pairp(args) ? tail(xaGtypEval(head(args), env, null, state, dyn)) : dyn);
            const s1 = (pairp(tail(args)) ? xaGtypChkCaseCls(head(args), tail(args), null, env, exp, state, dyn1, rem) : ((exp === null) ? rem : cons([null, env, exp], rem)));
            return xaGtypChkLoop(s1, state, dyn1);
          }
          case sym("or"):
          case sym("and"):
          {
            if ((pairp(args) &&
              (al_eq(hd, sym("or")) || (tail(args) === null)) &&
              al_truthy(xaGtypFnExpP(exp, dyn)))) {
              if (al_eq(hd, sym("or"))) {
                return xaGtypChkLoop(xaGtypChkPushAll(args, env, exp, rem), state, dyn);
              } else {
                return xaGtypChkLoop(xaGtypChkPushSeq(args, env, exp, rem), state, dyn);
              }
            } else {
              return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
            }
          }
          default:
          {
            const hn = al_str(hd);
            if (((al_len(hn) > 0n) && (al_at(hn, 0n) === 95n))) {
              if (al_equal(hn, "__xa_vec_lit")) {
                if (((exp === null) && (al_vec_ref(state, 8n) === null))) {
                  return xaGtypChkLoop(rem, state, dyn);
                } else {
                  return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
                }
              } else if ((al_equal(hn, "__xa_contract_fail") || al_equal(hn, "__xa_b_error"))) {
                return xaGtypChkLoop(rem, state, tail(xaGtypEval(expr, env, null, state, dyn)));
              } else if (al_equal(hn, "__xa_uniq")) {
                if ((pairp(tail(args)) && pairp(tail(tail(args))))) {
                  return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
                } else {
                  return xaGtypChkLoop((pairp(tail(args)) ? cons([nth(1n, args), env, exp], rem) : rem), state, dyn);
                }
              } else {
                return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
              }
            } else {
              return xaGtypChkLoop(rem, state, xaGtypChkRet(expr, env, exp, state, dyn));
            }
          }
        }
      }
    }
  }
}

/** Tests whether the expectation is a function type for bidirectional checking of short-circuit operands. */
export function xaGtypFnExpP(exp: unknown, dyn: unknown): unknown {
  const d = xaGtypDeref(exp, head(dyn));
  return (pairp(d) && al_equal(head(d), "fn"));
}

/**
 * Pushes `or` operands onto the check stack when expecting a function type `exp`: non-last operands may
 * produce `nil` (checked against `(? exp)`), while the final operand must satisfy `exp` directly.
 */
export function xaGtypChkPushAll(xs: unknown, env: unknown, exp: unknown, rem: unknown): unknown {
  if ((pairp(xs) === null)) {
    return rem;
  } else if ((tail(xs) === null)) {
    return cons([head(xs), env, exp], rem);
  } else if ((head(xs) === null)) {
    return xaGtypChkPushAll(tail(xs), env, exp, rem);
  } else {
    return xaGtypChkPushAll(tail(xs), env, exp, cons([head(xs), env, xaGtypMkOpt(exp)], rem));
  }
}

/**
 * Sentinel `grtbl` entry for a function whose inferred return type a later round contradicted: it reads as `any`
 * everywhere and is sticky, so polymorphic recursion can neither keep the stale round-1 type nor oscillate back to it.
 */
export function xaGtypWidenedP(gr: unknown): unknown {
  return al_equal(gr, "__any__");
}

/**
 * Explicit-stack structural equality of two inferred types up to a consistent bijective renaming of `"uv"` variables
 * (fresh ids differ between inference rounds), used to detect the fixed point of `xa-gtyp-infer-fix`.
 */
export function xaGtypAlphaEqLoop(stk: unknown, m1: unknown, m2: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const pr = head(stk);
    const a = head(pr);
    const b = tail(pr);
    const rem = tail(stk);
    if ((pairp(a) &&
      pairp(b) &&
      al_equal(head(a), "uv") &&
      al_equal(head(b), "uv") &&
      pairp(tail(a)) &&
      pairp(tail(b)))) {
      const ka = al_str(nth(1n, a));
      const kb = al_str(nth(1n, b));
      const ha = xaAvlGet(ka, m1);
      const hb = xaAvlGet(kb, m2);
      if (((ha === null) && (hb === null))) {
        return xaGtypAlphaEqLoop(rem, xaAvlPut(ka, kb, m1), xaAvlPut(kb, ka, m2));
      } else if (((!(ha === null)) && (!(hb === null)) && al_equal(tail(ha), kb) && al_equal(tail(hb), ka))) {
        return xaGtypAlphaEqLoop(rem, m1, m2);
      } else {
        return null;
      }
    } else if ((pairp(a) && pairp(b))) {
      return xaGtypAlphaEqLoop(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)), m1, m2);
    } else if ((pairp(a) || pairp(b))) {
      return null;
    } else if (al_equal(a, b)) {
      return xaGtypAlphaEqLoop(rem, m1, m2);
    } else {
      return null;
    }
  }
}

/**
 * Tests whether a function last inferred at stamp `s` (`nil`: never) read a callee entry that changed after it: some
 * callee in `cs` has a change stamp in `ctm` later than `s`.
 */
export function xaGtypStaleP(cs: unknown, ctm: unknown, s: unknown): unknown {
  if ((s === null)) {
    return true;
  } else if ((cs === null)) {
    return null;
  } else {
    const c = ctm.get(head(cs));
    if (((!(c === null)) && (c > s))) {
      return true;
    } else {
      return xaGtypStaleP(tail(cs), ctm, s);
    }
  }
}

/**
 * Runs one inter-procedural generic return-type inference pass over functions without explicit return annotations,
 * returning `(grtbl w changed clk itm ctm)`: an entry contradicted by this round (now `any`/bottom), or a self-recursive
 * function whose new type is not a fixed point of its own body (polymorphic recursion), is widened to the sticky
 * `"__any__"` sentinel; `changed` lists the names whose entry was added, altered (modulo uv renaming), or widened.
 * With a work budget `wlim` (Tier-1 sandbox) the work clock `w` carries over between functions. Each inference is
 * stamped from clock `clk` in `itm` and each entry change in `ctm`; unless `full`, a function none of whose `deps`
 * callees changed after its last stamp is skipped, since re-inferring it from identical inputs yields an alpha-equal
 * type (its own entry is settled by the self-recursion re-check), so `grtbl` and `changed` match a full round.
 */
export function xaGtypInferRound(names: unknown, funs: unknown, ft2: unknown, st0: unknown, hasGen: unknown, msets: unknown, selfs: unknown, grtbl: unknown, wlim: unknown, w: unknown, chg: unknown, full: unknown, deps: unknown, clk: unknown, itm: unknown, ctm: unknown): unknown {
  if ((names === null)) {
    return [grtbl, w, chg, clk, itm, ctm];
  } else {
    const fn = head(names);
    const old = xaSbGetVal(fn, grtbl);
    if ((al_truthy(xaGtypWidenedP(old)) ||
      ((full === null) && (xaGtypStaleP(deps.get(fn), ctm, itm.get(fn)) === null)))) {
      return xaGtypInferRound(tail(names), funs, ft2, st0, hasGen, msets, selfs, grtbl, wlim, w, chg, full, deps, clk, itm, ctm);
    } else {
      const frec = funs.get(fn);
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      const midx = (al_truthy(hasGen) ? xaSbGetVal(" ?gfn-mono", st0) : null);
      const mono = ((midx === null) ? null : midx.get(fn));
      const fnidx = ((mono === null) ? xaSbGetVal(" ?ft2-norm", st0) : null);
      const fnent = ((fnidx === null) ? null : fnidx.get(fn));
      const sktmap = ((!(mono === null)) ? null : ((hasGen === null) ? null : (() => {
        const tpidx = xaSbGetVal(" ?gfntp-index", st0);
        const fntps = ((tpidx === null) ? null : tpidx.get(fn));
        if ((fntps === null)) {
          return null;
        } else {
          return xaGtypSkolemTmap(fntps, null);
        }
      })()));
      const ptypes0 = ((!(mono === null)) ? al_at(mono, 1n) : ((!(fnent === null)) ? al_at(fnent, 1n) : (() => {
        const gidx = (al_truthy(hasGen) ? xaSbGetVal(" ?gfn-index", st0) : null);
        const ghit = ((gidx === null) ? null : gidx.get(fn));
        if ((ghit === null)) {
          const fhit = xaSbGetVal(fn, ft2);
          if ((fhit === null)) {
            return null;
          } else {
            return xaGtypNormList(head(fhit), null);
          }
        } else {
          return xaGtypRawList(head(ghit), sktmap, st0, null);
        }
      })()));
      const ptypes = xaRestFixPtypes(fn, st0, ptypes0);
      const mset = msets.get(fn);
      const r1 = xaGtypInferOne(fn, params, body, ptypes, sktmap, funs, ft2, st0, mset, grtbl, wlim, w);
      const inf1 = head(r1);
      const good = (al_bool((!(inf1 === null))) && al_bool((!(al_equal(inf1, "__err__")))));
      const fresh = (
        al_truthy(good)
          ? (
            al_bool((old === null)) ||
            al_bool((xaGtypAlphaEqLoop([cons(old, inf1)], null, null) === null))
          )
          : null
      );
      const selfr = (al_truthy(fresh) ? xaSbHasP(fn, selfs) : null);
      const r2 = (
        al_truthy(selfr)
          ? xaGtypInferOne(fn, params, body, ptypes, sktmap, funs, ft2, st0, mset, xaSbPut(fn, inf1, grtbl), wlim, tail(r1))
          : r1
      );
      const w1 = tail(r2);
      const inf = (
        (al_truthy(selfr) && (xaGtypAlphaEqLoop([cons(inf1, head(r2))], null, null) === null))
          ? "__any__"
          : inf1
      );
      const itm1 = mapPut(itm, fn, clk);
      const clk1 = al_wrap((clk + 1n));
      if ((good === null)) {
        if ((old === null)) {
          return xaGtypInferRound(tail(names), funs, ft2, st0, hasGen, msets, selfs, grtbl, wlim, w1, chg, full, deps, clk1, itm1, ctm);
        } else {
          return xaGtypInferRound(tail(names), funs, ft2, st0, hasGen, msets, selfs, xaSbPut(fn, "__any__", grtbl), wlim, w1, cons(fn, chg), full, deps, clk1, itm1, mapPut(ctm, fn, clk));
        }
      } else if ((fresh === null)) {
        return xaGtypInferRound(tail(names), funs, ft2, st0, hasGen, msets, selfs, grtbl, wlim, w1, chg, full, deps, clk1, itm1, ctm);
      } else {
        return xaGtypInferRound(tail(names), funs, ft2, st0, hasGen, msets, selfs, xaSbPut(fn, inf, grtbl), wlim, w1, cons(fn, chg), full, deps, clk1, itm1, mapPut(ctm, fn, clk));
      }
    }
  }
}

/**
 * Evaluates one function body for return-type inference against `grtbl`, returning `(inferred-type . w)`
 * (an inferred `fn` type with no concrete part collapses to bare `"fn"`).
 */
export function xaGtypInferOne(fn: unknown, params: unknown, body: unknown, ptypes: unknown, sktmap: unknown, funs: unknown, ft2: unknown, st0: unknown, mset: unknown, grtbl: unknown, wlim: unknown, w: unknown): unknown {
  const env0 = xaGtypEnvBindParams(params, ptypes, cons(null, null));
  const state = xaGtypMakeState(fn, funs, ft2, st0, mset, grtbl, true, sktmap, wlim);
  const er = xaGtypEval(xaTypLastExpr(body), env0, null, state, xaGtypInitDyn(st0, wlim, w));
  const w1 = ((wlim === null) ? w : tail(tail(er)));
  const inf0 = xaGtypResolveEval(head(er), head(tail(er)), null);
  const inf = ((pairp(inf0) &&
    al_equal(head(inf0), "fn") &&
    (xaGtypFnHasConcreteP(inf0, head(tail(er))) === null)) ? "fn" : ((al_equal(inf0, "nil") || (pairp(inf0) && al_equal(head(inf0), "?"))) ? null : xaGtypWidenInfOpt(inf0)));
  return cons(inf, w1);
}

/** Builds a symbol-keyed copy of `nset` mapping exact and lowercased symbols to canonical function names for fast lookup. */
export function xaGtypNameSymSet(names: unknown, nset: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fn = head(names);
    const low = stringDowncase(al_str(fn));
    const canon = nset.get(low);
    const a1 = mapPut(acc, stringToSymbol(fn), canon);
    const a2 = (al_equal(low, fn) ? a1 : mapPut(a1, stringToSymbol(low), canon));
    return xaGtypNameSymSet(tail(names), nset, a2);
  }
}

/**
 * Caches non-self edges and case-insensitive self mentions in the original leaf order, using symbol-keyed O(1) lookup
 * to skip `string-downcase` on lowercase symbols.
 */
export function xaGtypBodyCallees(x: unknown, stk: unknown, nset: unknown, nsym: unknown, self: unknown, selfS: unknown, selfLs: unknown, seen: unknown, acc: unknown, selfr: unknown): unknown {
  const hasTail = pairp(x);
  const hd = (al_truthy(hasTail) ? head(x) : x);
  const tl = (al_truthy(hasTail) ? tail(x) : null);
  if ((al_truthy(hasTail) && pairp(hd))) {
    return xaGtypBodyCallees(hd, ((tl === null) ? stk : cons(tl, stk)), nset, nsym, self, selfS, selfLs, seen, acc, selfr);
  } else if ((symbolp(hd) && (!(hd === null)))) {
    if ((al_eq(hd, selfS) || al_eq(hd, selfLs))) {
      if (al_truthy(tl)) {
        return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, seen, acc, true);
      } else if ((stk === null)) {
        return cons(true, acc);
      } else {
        return xaGtypBodyCallees(head(stk), tail(stk), nset, nsym, self, selfS, selfLs, seen, acc, true);
      }
    } else {
      const r0 = nsym.get(hd);
      if ((!(r0 === null))) {
        const add = al_bool((!(al_truthy(xaSbHasP(r0, seen)))));
        const a1 = (al_truthy(add) ? cons(r0, acc) : acc);
        const sn1 = (al_truthy(add) ? xaSbPut(r0, true, seen) : seen);
        if (al_truthy(tl)) {
          return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, sn1, a1, selfr);
        } else if ((stk === null)) {
          return cons(selfr, a1);
        } else {
          return xaGtypBodyCallees(head(stk), tail(stk), nset, nsym, self, selfS, selfLs, sn1, a1, selfr);
        }
      } else {
        const s = al_str(hd);
        const slen = al_len(s);
        if (al_truthy(xaStrHasUpperP(s, 0n, slen))) {
          const k = stringDowncase(s);
          const isSelf = al_equal(k, self);
          const r = ((!al_truthy(isSelf)) ? nset.get(k) : null);
          const add = (al_truthy(r) ? al_bool((!(al_truthy(xaSbHasP(r, seen))))) : null);
          const a1 = (al_truthy(add) ? cons(r, acc) : acc);
          const sn1 = (al_truthy(add) ? xaSbPut(r, true, seen) : seen);
          const s1 = (al_truthy(selfr) ? selfr : isSelf);
          if (al_truthy(tl)) {
            return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, sn1, a1, s1);
          } else if ((stk === null)) {
            return cons(s1, a1);
          } else {
            return xaGtypBodyCallees(head(stk), tail(stk), nset, nsym, self, selfS, selfLs, sn1, a1, s1);
          }
        } else if (al_truthy(tl)) {
          return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, seen, acc, selfr);
        } else if ((stk === null)) {
          return cons(selfr, acc);
        } else {
          return xaGtypBodyCallees(head(stk), tail(stk), nset, nsym, self, selfS, selfLs, seen, acc, selfr);
        }
      }
    }
  } else if (al_truthy(tl)) {
    return xaGtypBodyCallees(tl, stk, nset, nsym, self, selfS, selfLs, seen, acc, selfr);
  } else if ((stk === null)) {
    return cons(selfr, acc);
  } else {
    return xaGtypBodyCallees(head(stk), tail(stk), nset, nsym, self, selfS, selfLs, seen, acc, selfr);
  }
}

/** Keeps the original case-insensitive vertex mapping, including collisions with declared functions. */
export function xaGtypNameSet(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaGtypNameSet(tail(names), mapPut(acc, stringDowncase(al_str(head(names))), head(names)));
  }
}

/** Indexes bodies that participate in inference; declared returns and empty bodies have no inference step. */
export function xaGtypInferNames(names: unknown, funs: unknown, st0: unknown, hasGen: unknown, acc: unknown): unknown {
  return xaGtypInferNamesIdx(names, funs, (al_truthy(hasGen) ? xaSbGetVal(" ?gfn-index", st0) : null), acc);
}

/** Indexed worker for `xa-gtyp-infer-names` reading raw return annotations from `" ?gfn-index"`. */
export function xaGtypInferNamesIdx(names: unknown, funs: unknown, gidx: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fn = head(names);
    const body = nth(3n, funs.get(fn));
    const rawret = ((gidx === null) ? null : tail(gidx.get(fn)));
    return xaGtypInferNamesIdx(tail(names), funs, gidx, ((al_truthy(body) && (rawret === null)) ? cons(fn, acc) : acc));
  }
}

/**
 * Builds the forward dependency map and the self-mention set, retaining all vertices that can affect the old postorder.
 * A dependency on a declared function can still order inferred functions through its body; the reverse map is
 * rebuilt from `deps` by `xa-gtyp-rdeps-loop` only when a non-converged fixpoint needs it.
 */
export function xaGtypCallGraph(ns: unknown, nset: unknown, nsym: unknown, funs: unknown, deps: unknown, selfs: unknown): unknown {
  if ((ns === null)) {
    return cons(deps, selfs);
  } else {
    const fn = head(ns);
    const body = nth(3n, funs.get(fn));
    const low = stringDowncase(fn);
    const rel = (
      al_truthy(body)
        ? xaGtypBodyCallees(body, null, nset, nsym, low, stringToSymbol(fn), stringToSymbol(low), null, null, null)
        : null
    );
    const cs = ((rel === null) ? null : tail(rel));
    return xaGtypCallGraph(tail(ns), nset, nsym, funs, (al_truthy(cs) ? mapPut(deps, fn, cs) : deps), ((al_truthy(rel) && al_truthy(head(rel))) ? xaSbPut(fn, true, selfs) : selfs));
  }
}

/** Records `fn` as a caller of every callee in `cs` in the reverse call map. */
export function xaGtypAddCallers(cs: unknown, fn: unknown, rdeps: unknown): unknown {
  if ((cs === null)) {
    return rdeps;
  } else {
    return xaGtypAddCallers(tail(cs), fn, xaSbPut(head(cs), cons(fn, xaSbGetVal(head(cs), rdeps)), rdeps));
  }
}

/**
 * Rebuilds the reverse call map from the forward `deps` of `xa-gtyp-call-graph`, visiting vertices `ns` in the same
 * order so every callee's caller list matches an eager build.
 */
export function xaGtypRdepsLoop(ns: unknown, deps: unknown, rdeps: unknown): unknown {
  if ((ns === null)) {
    return rdeps;
  } else {
    return xaGtypRdepsLoop(tail(ns), deps, xaGtypAddCallers(deps.get(head(ns)), head(ns), rdeps));
  }
}

/** Marks the exact names to retain after touring the full dependency graph. */
export function xaGtypNameSetExact(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaGtypNameSetExact(tail(names), mapPut(acc, head(names), true));
  }
}

/** Explicit-stack DFS in the original edge order, yielding only vertices with an inference step. */
export function xaGtypTopoLoop(todo: unknown, stk: unknown, deps: unknown, seen: unknown, active: unknown, acc: unknown): unknown {
  if (pairp(stk)) {
    const fr = head(stk);
    const fn = head(fr);
    const rem = tail(fr);
    const rest = tail(stk);
    if ((rem === null)) {
      return xaGtypTopoLoop(todo, rest, deps, seen, active, (((active === null) || active.has(fn)) ? cons(fn, acc) : acc));
    } else if (seen.has(head(rem))) {
      return xaGtypTopoLoop(todo, cons(cons(fn, tail(rem)), rest), deps, seen, active, acc);
    } else {
      const c = head(rem);
      return xaGtypTopoLoop(todo, cons(cons(c, deps.get(c)), cons(cons(fn, tail(rem)), rest)), deps, mapPut(seen, c, true), active, acc);
    }
  } else if ((todo === null)) {
    return reverse(acc);
  } else if (seen.has(head(todo))) {
    return xaGtypTopoLoop(tail(todo), stk, deps, seen, active, acc);
  } else {
    return xaGtypTopoLoop(tail(todo), [cons(head(todo), deps.get(head(todo)))], deps, mapPut(seen, head(todo), true), active, acc);
  }
}

/**
 * Widens the entries changed in a non-converged last round and every inferred entry that transitively depends on
 * them (it may have been computed from their stale values) to `"__any__"`; unrelated entries keep their types.
 */
export function xaGtypWidenDeps(work: unknown, rdeps: unknown, grtbl: unknown, seen: unknown): unknown {
  if ((work === null)) {
    return grtbl;
  } else if (al_truthy(xaSbHasP(head(work), seen))) {
    return xaGtypWidenDeps(tail(work), rdeps, grtbl, seen);
  } else {
    const fn = head(work);
    const g2 = ((xaSbGetVal(fn, grtbl) === null) ? grtbl : xaSbPut(fn, "__any__", grtbl));
    return xaGtypWidenDeps(xaRevPrepend(xaSbGetVal(fn, rdeps), tail(work)), rdeps, g2, xaSbPut(fn, true, seen));
  }
}

/**
 * Re-runs inference rounds (in call-graph postorder) from `grtbl` until a round changes nothing (a consistent fixed
 * point, so no stale round-1 type survives a later widening); after `left` more rounds without convergence the last
 * round's changes and their transitive dependents (through the reverse map of `deps` over `cgnames`) are widened.
 * Rounds re-infer only stale functions unless `full`. Returns `(grtbl . w)`.
 */
export function xaGtypInferFix(names: unknown, funs: unknown, ft2: unknown, st0: unknown, hasGen: unknown, msets: unknown, selfs: unknown, grtbl: unknown, wlim: unknown, w: unknown, left: unknown, cgnames: unknown, deps: unknown, chg: unknown, full: unknown, clk: unknown, itm: unknown, ctm: unknown): unknown {
  if ((left <= 0n)) {
    return cons(xaGtypWidenDeps(chg, xaGtypRdepsLoop(cgnames, deps, null), grtbl, null), w);
  } else {
    const r = xaGtypInferRound(names, funs, ft2, st0, hasGen, msets, selfs, grtbl, wlim, w, null, full, deps, clk, itm, ctm);
    if ((nth(2n, r) === null)) {
      return cons(nth(0n, r), nth(1n, r));
    } else {
      return xaGtypInferFix(names, funs, ft2, st0, hasGen, msets, selfs, nth(0n, r), wlim, nth(1n, r), (left - 1n), cgnames, deps, nth(2n, r), full, nth(3n, r), nth(4n, r), nth(5n, r));
    }
  }
}

/** True when any element in type list `ts` is a compound pair (`(g ...)`, `(fn ...)`, `(or ...)`, etc.). */
export function xaGtypListHasPairP(ts: unknown): unknown {
  if ((ts === null)) {
    return null;
  } else if (pairp(head(ts))) {
    return true;
  } else {
    return xaGtypListHasPairP(tail(ts));
  }
}

/**
 * Runs generic bidirectional typechecking across every function in the module using inferred `grtbl` return types,
 * carrying the sandbox work clock `w` across functions when `wlim` is set; returns the final clock.
 */
export function xaGtypChkDefuns(names: unknown, funs: unknown, ft2: unknown, st0: unknown, hasGen: unknown, msets: unknown, grtbl: unknown, wlim: unknown, w: unknown): unknown {
  return xaGtypChkDefunsIdx(names, funs, ft2, st0, hasGen, (al_truthy(hasGen) ? xaSbGetVal(" ?gfn-index", st0) : null), (al_truthy(hasGen) ? xaSbGetVal(" ?gfn-mono", st0) : null), (al_truthy(hasGen) ? xaSbGetVal(" ?gfntp-index", st0) : null), (al_truthy(hasGen) ? xaSbGetVal(" ?gfneff-index", st0) : null), xaSbGetVal(" ?ft2-norm", st0), msets, grtbl, wlim, w);
}

/** Indexed worker for `xa-gtyp-chk-defuns` reusing precomputed monomorphic and normalized signature tables. */
export function xaGtypChkDefunsIdx(names: unknown, funs: unknown, ft2: unknown, st0: unknown, hasGen: unknown, gidx: unknown, midx: unknown, tpidx: unknown, efidx: unknown, fnidx: unknown, msets: unknown, grtbl: unknown, wlim: unknown, w: unknown): unknown {
  if ((names === null)) {
    return w;
  } else {
    const fn = head(names);
    const frec = funs.get(fn);
    const params = nth(2n, frec);
    const body = nth(3n, frec);
    if ((body === null)) {
      return xaGtypChkDefunsIdx(tail(names), funs, ft2, st0, hasGen, gidx, midx, tpidx, efidx, fnidx, msets, grtbl, wlim, w);
    } else {
      const mono = ((midx === null) ? null : midx.get(fn));
      const fnent = (((mono === null) && (!(fnidx === null))) ? fnidx.get(fn) : null);
      const ghit = (((!(mono === null)) || (gidx === null)) ? null : gidx.get(fn));
      const rawps = ((ghit === null) ? null : head(ghit));
      const rawret = ((ghit === null) ? null : tail(ghit));
      const fntps = (((!(mono === null)) || (tpidx === null)) ? null : tpidx.get(fn));
      const sktmap0 = ((fntps === null) ? null : xaGtypSkolemTmap(fntps, null));
      const sktmap = (
        ((mono === null) && (!(efidx === null)) && efidx.has(fn))
          ? xaGtypRetOnlyTmap(fn, rawps, st0, sktmap0)
          : sktmap0
      );
      const fhit = (((!(mono === null)) || (!(fnent === null))) ? null : xaSbGetVal(fn, ft2));
      const ptypes0 = ((!(mono === null)) ? al_at(mono, 1n) : ((!(fnent === null)) ? al_at(fnent, 1n) : ((ghit === null) ? ((fhit === null) ? null : xaGtypNormList(head(fhit), null)) : xaGtypRawList(rawps, sktmap, st0, null))));
      const ptypes = xaRestFixPtypes(fn, st0, ptypes0);
      const ret = ((!(mono === null)) ? (
        al_truthy(al_at(mono, 2n))
          ? al_at(mono, 3n)
          : (() => {
            const fh = xaSbGetVal(fn, ft2);
            const rb = ((fh === null) ? null : xaGtypNormBase(tail(fh)));
            if ((al_truthy(hasGen) && al_truthy(xaTypStypesGenericP(rb, st0)))) {
              return null;
            } else {
              return rb;
            }
          })()
      ) : ((!(fnent === null)) ? al_at(fnent, 2n) : ((!(rawret === null)) ? xaGtypRawEval(rawret, sktmap, st0, null) : (() => {
        const rbase = ((fhit === null) ? null : xaGtypNormBase(tail(fhit)));
        if ((al_truthy(hasGen) && al_truthy(xaTypStypesGenericP(rbase, st0)))) {
          return null;
        } else {
          return rbase;
        }
      })())));
      const mset = msets.get(fn);
      const env0 = xaGtypEnvBindParams(params, ptypes, cons(null, null));
      const state = xaGtypMakeState(fn, funs, ft2, st0, mset, grtbl, null, sktmap, wlim);
      const dyn0 = xaGtypChkLoop(xaGtypChkPushSeq(body, env0, ret, null), state, xaGtypInitDyn(st0, wlim, w));
      const dyn = xaGtypEffTpDrain(state, dyn0);
      return xaGtypChkDefunsIdx(tail(names), funs, ft2, st0, hasGen, gidx, midx, tpidx, efidx, fnidx, msets, grtbl, wlim, ((wlim === null) ? w : tail(dyn)));
    }
  }
}

/**
 * Single-pass index builder over `st0` keys collecting raw signatures, function type/effect params, `" ?user_std:"`,
 * and whether any `struct:`/`data:` entries exist.
 */
export function xaGtypIndexAll(keys: unknown, st0: unknown, gidx: unknown, tpidx: unknown, efidx: unknown, hasUstd: unknown, hasSd: unknown): unknown {
  if ((keys === null)) {
    return [gidx, tpidx, efidx, hasUstd, hasSd];
  } else {
    const k = head(keys);
    const n = al_len(k);
    if (((n >= 6n) && al_truthy(stringEqAt(k, 0n, " ?gfn:")))) {
      return xaGtypIndexAll(tail(keys), st0, mapPut(gidx, al_sub(k, 6n, n), st0.get(k)), tpidx, efidx, hasUstd, hasSd);
    } else if (((n >= 8n) && al_truthy(stringEqAt(k, 0n, " ?gfntp:")))) {
      return xaGtypIndexAll(tail(keys), st0, gidx, mapPut(tpidx, al_sub(k, 8n, n), st0.get(k)), efidx, hasUstd, hasSd);
    } else if (((n >= 9n) && al_truthy(stringEqAt(k, 0n, " ?gfneff:")))) {
      return xaGtypIndexAll(tail(keys), st0, gidx, tpidx, mapPut(efidx, al_sub(k, 9n, n), st0.get(k)), hasUstd, hasSd);
    } else if (((hasUstd === null) && (n >= 11n) && al_truthy(stringEqAt(k, 0n, " ?user_std:")))) {
      return xaGtypIndexAll(tail(keys), st0, gidx, tpidx, efidx, true, hasSd);
    } else if (((hasSd === null) &&
      (((n >= 7n) && al_truthy(stringEqAt(k, 0n, "struct:"))) ||
        ((n >= 5n) && al_truthy(stringEqAt(k, 0n, "data:")))))) {
      return xaGtypIndexAll(tail(keys), st0, gidx, tpidx, efidx, hasUstd, true);
    } else {
      return xaGtypIndexAll(tail(keys), st0, gidx, tpidx, efidx, hasUstd, hasSd);
    }
  }
}

/**
 * Precomputes evaluated monomorphic signatures `#(argc iptypes has-rawret iret has-compound all-nil-p)` for every
 * non-generic, non-effect-poly function in `gidx` so call sites and body checks skip raw-type re-evaluation.
 */
export function xaGtypBuildMono(ks: unknown, gidx: unknown, tpidx: unknown, efidx: unknown, alltp: unknown, st0: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const fn = head(ks);
    const ghit = gidx.get(fn);
    const rawps = head(ghit);
    const rawret = tail(ghit);
    if (((al_truthy(tpidx) && tpidx.has(fn)) || (al_truthy(efidx) && efidx.has(fn)))) {
      return xaGtypBuildMono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc);
    } else if (((rawret === null) && al_truthy(xaGtypAllNilP(rawps)))) {
      return xaGtypBuildMono(tail(ks), gidx, tpidx, efidx, alltp, st0, mapPut(acc, fn, [xaListLen(rawps), rawps, null, null, null, true]));
    } else if (((!(alltp === null)) &&
      (!(head(xaGtypFreshTmapLoop([rawps, rawret], alltp, null, 0n)) === null)))) {
      return xaGtypBuildMono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc);
    } else {
      const iptypes = xaGtypRawList(rawps, null, st0, null);
      const hasret = al_bool((!(rawret === null)));
      const iret = (al_truthy(hasret) ? xaGtypRawEval(rawret, null, st0, null) : null);
      const bigret = (
        al_truthy(hasret)
          ? (pairp(iret) && al_bool((xaGtypSizeN([iret], null, 0n, xaGtypSizeLim()) > xaGtypSizeLim())))
          : null
      );
      if (al_truthy(bigret)) {
        return xaGtypBuildMono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc);
      } else {
        const hasc = xaGtypListHasPairP(iptypes);
        const allnil = xaGtypAllNilP(iptypes);
        return xaGtypBuildMono(tail(ks), gidx, tpidx, efidx, alltp, st0, mapPut(acc, fn, [xaListLen(rawps), iptypes, hasret, iret, hasc, allnil]));
      }
    }
  }
}

/** Pre-normalizes `ft2` signatures not covered by `gidx` into `#(argc ptypes ret has-compound all-nil-p)`. */
export function xaGtypBuildFt2Norm(ks: unknown, ft2: unknown, gidx: unknown, hasGen: unknown, st0: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const fn = head(ks);
    if ((al_truthy(gidx) && gidx.has(fn))) {
      return xaGtypBuildFt2Norm(tail(ks), ft2, gidx, hasGen, st0, acc);
    } else {
      const fhit = ft2.get(fn);
      const ptypes = xaGtypNormList(head(fhit), null);
      const rbase = xaGtypNormBase(tail(fhit));
      const rt = ((al_truthy(hasGen) && al_truthy(xaTypStypesGenericP(rbase, st0))) ? null : rbase);
      const hasc = xaGtypListHasPairP(ptypes);
      const allnil = xaGtypAllNilP(ptypes);
      return xaGtypBuildFt2Norm(tail(ks), ft2, gidx, hasGen, st0, mapPut(acc, fn, [xaListLen(ptypes), ptypes, rt, hasc, allnil]));
    }
  }
}

/** Pre-indexes raw signatures once for this checker invocation, including cross-module signatures. */
export function xaGtypIndexRaws(keys: unknown, st0: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const n = al_len(k);
    const a1 = (
      ((n >= 6n) && al_truthy(stringEqAt(k, 0n, " ?gfn:")))
        ? xaSbPut(al_sub(k, 6n, n), st0.get(k), acc)
        : acc
    );
    return xaGtypIndexRaws(tail(keys), st0, a1);
  }
}

/**
 * Runs postorder return inference and bottom-flag discovery before checking each definition.
 * The sandbox keeps the original order of every charged inference, probe, and body check. A module with generics
 * also records its mutation sets (for generic re-checks) and its nominal effect-claim table in `st0`.
 */
export function xaGtypCheckModLim(names: unknown, funs: unknown, tops: unknown, ft2: unknown, st0: unknown, msets: unknown, wlim: unknown): unknown {
  const hasGen = xaSbHasP(" ?has_gen", st0);
  const st1 = ((st0 === null) ? new Map() : st0);
  const keys = mapKeys(st1);
  const ix = xaGtypIndexAll(keys, st1, new Map(), new Map(), new Map(), null, null);
  const gidx0 = nth(0n, ix);
  const tpidx0 = nth(1n, ix);
  const efidx0 = nth(2n, ix);
  const hasUstd = nth(3n, ix);
  const hasSd = nth(4n, ix);
  const gidx = ((al_truthy(hasGen) && (al_len(gidx0) > 0n)) ? gidx0 : null);
  const tpidx = ((al_truthy(hasGen) && (al_len(tpidx0) > 0n)) ? tpidx0 : null);
  const efidx = ((al_truthy(hasGen) && (al_len(efidx0) > 0n)) ? efidx0 : null);
  const alltp = ((gidx === null) ? null : xaSbGetVal(" ?all_tparams", st1));
  const midx = (
    (gidx === null)
      ? null
      : xaGtypBuildMono(mapKeys(gidx), gidx, tpidx, efidx, alltp, st1, new Map())
  );
  const fnidx = ((ft2 === null) ? null : xaGtypBuildFt2Norm(mapKeys(ft2), ft2, gidx, hasGen, st1, new Map()));
  const st0a = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(st1, " ?gfn-index", gidx), " ?gfntp-index", tpidx), " ?gfneff-index", efidx), " ?gfn-mono", midx), " ?ft2-norm", fnidx), " ?has-user-std", hasUstd), " ?has-struct-data", hasSd);
  const st0b = (
    al_truthy(hasGen)
      ? xaGtypWithClaimNoms(keys, xaGtypWithTvarNoms(keys, mapPut(st0a, " ?gtyp-msets", msets)))
      : st0a
  );
  const evtbl = (al_truthy(hasGen) ? xaGtypEffvarTbl(keys, st0b) : null);
  const st0_2 = ((evtbl === null) ? st0b : mapPut(st0b, " ?effcov", evtbl));
  const eligible = xaGtypInferNames(names, funs, st0_2, hasGen, null);
  const c1 = (al_truthy(hasGen) ? xaGtypFlagCands(names, funs, st0_2, null, true, null) : null);
  const f1 = (
    (c1 === null)
      ? cons(null, 1n)
      : xaGtypFlagsFix(c1, funs, ft2, st0_2, msets, xaGtypFlagsSeed(c1, null), 0n, wlim, 1n)
  );
  const r3 = (
    (eligible === null)
      ? f1
      : xaGtypInferMod(names, eligible, funs, ft2, st0_2, hasGen, msets, wlim, f1)
  );
  const gr3 = head(r3);
  const w3 = xaGtypChkDefuns(names, funs, ft2, st0_2, hasGen, msets, gr3, wlim, tail(r3));
  if ((tops === null)) {
    return true;
  } else {
    const tmset = xaTypScanMsetLoop(tops, null);
    const tstate = xaGtypMakeState("<top>", funs, ft2, st0_2, tmset, gr3, null, null, wlim);
    const tdyn = xaGtypChkLoop(xaGtypChkPushSeq(tops, cons(null, null), null, null), tstate, xaGtypInitDyn(st0_2, wlim, w3));
    const _dr = xaGtypEffTpDrain(tstate, tdyn);
    return true;
  }
}

/**
 * Inference keeps the postorder of the full dependency graph, even through non-inferred definitions. Fixpoint rounds
 * re-infer only stale functions (see `xa-gtyp-infer-round`) except under a sandbox work budget, whose clock must
 * charge every body, or when two definitions share a case-folded name (the case-insensitive edges could then miss a
 * read entry).
 */
export function xaGtypInferMod(names: unknown, eligible: unknown, funs: unknown, ft2: unknown, st0: unknown, hasGen: unknown, msets: unknown, wlim: unknown, f1: unknown): unknown {
  const nset = xaGtypNameSet(names, new Map());
  const nsym = xaGtypNameSymSet(names, nset, new Map());
  const nn = al_len(names);
  const cg = xaGtypCallGraph(names, nset, nsym, funs, new Map(), null);
  const deps = head(cg);
  const selfs = tail(cg);
  const full = (al_bool((!(wlim === null))) || al_bool((!(al_len(nset) === nn))));
  const active = (al_eq(al_len(eligible), nn) ? null : xaGtypNameSetExact(eligible, new Map()));
  const inames = xaGtypTopoLoop(names, null, deps, new Map(), active, null);
  const r1 = xaGtypInferRound(inames, funs, ft2, st0, hasGen, msets, selfs, head(f1), wlim, tail(f1), null, true, deps, 0n, new Map(), new Map());
  const gr1 = nth(0n, r1);
  const ch1 = nth(2n, r1);
  const r2 = (
    ((gr1 === null) || ((wlim === null) && (ch1 === null)))
      ? cons(gr1, nth(1n, r1))
      : xaGtypInferFix(inames, funs, ft2, st0, hasGen, msets, selfs, gr1, wlim, nth(1n, r1), 4n, names, deps, ch1, full, nth(3n, r1), nth(4n, r1), nth(5n, r1))
  );
  const gr2 = head(r2);
  const c2 = (
    (al_truthy(hasGen) && al_truthy(gr2))
      ? xaGtypFlagCands(eligible, funs, st0, gr2, null, null)
      : null
  );
  if ((c2 === null)) {
    return r2;
  } else {
    const f2 = xaGtypFlagsFix(c2, funs, ft2, st0, msets, xaGtypFlagsSeed(c2, gr2), 0n, wlim, tail(r2));
    const r3a = xaGtypInferRound(inames, funs, ft2, st0, hasGen, msets, selfs, head(f2), wlim, tail(f2), null, true, deps, 0n, new Map(), new Map());
    if ((nth(2n, r3a) === null)) {
      return cons(nth(0n, r3a), nth(1n, r3a));
    } else {
      return xaGtypInferFix(inames, funs, ft2, st0, hasGen, msets, selfs, nth(0n, r3a), wlim, nth(1n, r3a), 4n, names, deps, nth(2n, r3a), full, nth(3n, r3a), nth(4n, r3a), nth(5n, r3a));
    }
  }
}

/** `pmap-vec` worker entry checking gradual types on one slice of functions (`t` or `nil`, trapping on first error). */
export function xaTypChkChunkWorker(task: unknown): unknown {
  return xaTypChkDefuns(al_at(task, 0n), al_at(task, 1n), al_at(task, 2n), al_at(task, 3n), al_at(task, 4n));
}

/** Builds chunk task vector for parallel `xa-typ-chk-defuns-par`. */
export function xaTypChkMkTasks(chunks: unknown, funs: unknown, ftypes: unknown, stypes: unknown, msets: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaTypChkMkTasks(tail(chunks), funs, ftypes, stypes, msets, cons([head(chunks), funs, ftypes, stypes, msets], acc));
  }
}

/** Verifies every worker chunk in `res-vec` returned non-nil. */
export function xaTypChkAllOkP(rv: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if ((al_at(rv, i) === null)) {
    return null;
  } else {
    return xaTypChkAllOkP(rv, al_wrap((i + 1n)), n);
  }
}

/** Runs gradual typechecking over `names`, parallelizing via `pmap-vec` only for large non-sandbox modules (>=1024 defs). */
export function xaTypChkDefunsPar(names: unknown, funs: unknown, ftypes: unknown, stypes: unknown, msets: unknown, sb: unknown): unknown {
  const n = xaListLen(names);
  if (((sb === null) && (n >= 1024n))) {
    const nw = 8n;
    const chunks = xaO2SplitNamesLoop(names, nw, al_wrap(al_div(n, nw)), al_mod(n, nw), null);
    const tasks = xaTypChkMkTasks(chunks, funs, ftypes, stypes, msets, null);
    const rv = pmapVec(xaTypChkChunkWorker, tasks);
    return xaTypChkAllOkP(rv, 0n, al_len(rv));
  } else {
    return xaTypChkDefuns(names, funs, ftypes, stypes, msets);
  }
}

/** Runs non-generic gradual bidirectional typechecking over all module functions against their declared signatures. */
export function xaTypChkDefuns(names: unknown, funs: unknown, ftypes: unknown, stypes: unknown, msets: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const params = nth(2n, frec);
    const body = nth(3n, frec);
    if ((body === null)) {
      return xaTypChkDefuns(tail(names), funs, ftypes, stypes, msets);
    } else {
      const fhit = xaSbGetVal(fn, ftypes);
      const ptypes = ((fhit === null) ? null : head(fhit));
      const ret = ((fhit === null) ? 0n : tail(fhit));
      const mset = msets.get(fn);
      const env0 = xaTypEnvBindParams(params, ptypes, null);
      const state = [fn, ftypes, stypes, mset, null, funs];
      if (al_truthy(xaTypChkLoop(xaTypChkPushSeq(body, env0, ret, null), state))) {
        return xaTypChkDefuns(tail(names), funs, ftypes, stypes, msets);
      } else {
        return null;
      }
    }
  }
}

/**
 * Tests whether `stypes` holds no real type/generic/struct/data metadata, ignoring the soft `" ?has_ho"` /
 * `" ?has_ho_strong"` pre-scan flags and the `" ?rest_none"` marker `xa-rstl-lower-cmod` leaves on a module
 * without `&rest`.
 */
export function xaTypStHasOnlyHoP(st: unknown): unknown {
  return (
    al_bool((st === null)) ||
    (
      mapp(st) &&
      al_equal(al_len(st), ((st.has(" ?has_ho") ? 1n : 0n) + ((st.has(" ?has_ho_strong") ? 1n : 0n) + (st.has(" ?rest_none") ? 1n : 0n))))
    )
  );
}

/** Fast-path check testing whether both `ftypes` and `stypes` have no type/generic metadata (ignoring HO pre-scan flags). */
export function xaTypTableEmptyP(tt: unknown): unknown {
  return ((tt === null) ? true : ((head(tt) === null) ? xaTypStHasOnlyHoP(head(tail(tt))) : null));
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

/**
 * Builds a shadow-proof `__xa_b_*` boolean predicate AST validating non-nullable runtime value `vsym` against `pt`
 * (matching `defun` guards on 61-bit fixnum `i64`, `pvec` invariants, plain subtag-104 tuples/boxed structs/ADTs, and raw `f64`/`i64` structs).
 */
export function xaInlineTypeGuardBase(vsym: unknown, pt: unknown, st0: unknown): unknown {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return null;
  } else if (al_truthy(xaNormOrDescP(pt))) {
    return xaInlineOrGuard(tail(pt), vsym, st0, null);
  } else if (al_equal(pt, 1n)) {
    return [
      sym("and"),
      [sym("__xa_b_numberp"), vsym],
      [sym("__xa_b_not"), [sym("__xa_b_f64p"), vsym]],
      [sym("__xa_b_>="), vsym, -1152921504606846976n],
      [sym("__xa_b_<="), vsym, 1152921504606846975n]
    ];
  } else if (al_equal(pt, "f64")) {
    return [sym("__xa_b_f64p"), vsym];
  } else if (al_equal(pt, "int")) {
    return [sym("and"), [sym("__xa_b_numberp"), vsym], [sym("__xa_b_not"), [sym("__xa_b_f64p"), vsym]]];
  } else if (al_equal(pt, "num")) {
    return [sym("or"), [sym("__xa_b_numberp"), vsym], [sym("__xa_b_f64p"), vsym]];
  } else if (al_equal(pt, "str")) {
    return [sym("__xa_b_stringp"), vsym];
  } else if (al_equal(pt, "sym")) {
    return [sym("__xa_b_symbolp"), vsym];
  } else if (al_equal(pt, "pair")) {
    return [sym("__xa_b_pairp"), vsym];
  } else if (al_equal(pt, "fn")) {
    return [sym("__xa_b_functionp"), vsym];
  } else if (al_equal(pt, "list")) {
    return [sym("or"), [sym("__xa_b_null"), vsym], [sym("__xa_b_pairp"), vsym]];
  } else if (al_equal(pt, "vec")) {
    return [sym("__xa_b_vecp"), vsym];
  } else if (al_equal(pt, "map")) {
    return [sym("__xa_b_mapp"), vsym];
  } else if (al_equal(pt, "slice")) {
    return [sym("__xa_b_slicep"), vsym];
  } else if (al_equal(pt, "strbuf")) {
    return [sym("__xa_b_strbufp"), vsym];
  } else if (al_equal(pt, "pid")) {
    return [sym("__xa_b_pidp"), vsym];
  } else if (al_equal(pt, "future")) {
    return [sym("__xa_b_futurep"), vsym];
  } else if (al_equal(pt, "i64-vec")) {
    return [sym("__xa_b_i64-vecp"), vsym];
  } else if (al_equal(pt, "f64-vec")) {
    return [sym("__xa_b_f64-vecp"), vsym];
  } else if (al_equal(pt, "f32-vec")) {
    return [sym("__xa_b_f32-vecp"), vsym];
  } else if (al_equal(pt, "i32-vec")) {
    return [sym("__xa_b_i32-vecp"), vsym];
  } else if (al_equal(pt, "u8-vec")) {
    return [sym("__xa_b_u8-vecp"), vsym];
  } else if (al_equal(pt, "pvec")) {
    return [
      sym("and"),
      [sym("__xa_plain_vec_p"), vsym],
      [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], 5n],
      [sym("__xa_b_symbolp"), [sym("__xa_b_vec-ref"), vsym, 0n]],
      [sym("__xa_b_equal"), [sym("__xa_b_str"), [sym("__xa_b_vec-ref"), vsym, 0n]], "__pvec"],
      [
        sym("let"),
        [
          [sym("__xa_pv_c"), [sym("__xa_b_vec-ref"), vsym, 1n]],
          [sym("__xa_pv_s"), [sym("__xa_b_vec-ref"), vsym, 2n]],
          [sym("__xa_pv_r"), [sym("__xa_b_vec-ref"), vsym, 3n]],
          [sym("__xa_pv_t"), [sym("__xa_b_vec-ref"), vsym, 4n]]
        ],
        [
          sym("and"),
          [sym("__xa_b_numberp"), sym("__xa_pv_c")],
          [sym("__xa_b_not"), [sym("__xa_b_f64p"), sym("__xa_pv_c")]],
          [sym("__xa_b_>="), sym("__xa_pv_c"), 0n],
          [sym("__xa_b_<="), sym("__xa_pv_c"), 1152921504606846975n],
          [sym("__xa_b_numberp"), sym("__xa_pv_s")],
          [sym("__xa_b_not"), [sym("__xa_b_f64p"), sym("__xa_pv_s")]],
          [sym("__xa_b_>="), sym("__xa_pv_s"), 5n],
          [sym("__xa_b_<="), sym("__xa_pv_s"), 60n],
          [sym("__xa_b_fx="), [sym("__xa_b_fxmod"), sym("__xa_pv_s"), 5n], 0n],
          [sym("__xa_plain_vec_p"), sym("__xa_pv_t")],
          [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), sym("__xa_pv_t")], 32n],
          [
            sym("or"),
            [sym("__xa_b_null"), sym("__xa_pv_r")],
            [
              sym("and"),
              [sym("__xa_plain_vec_p"), sym("__xa_pv_r")],
              [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), sym("__xa_pv_r")], 32n]
            ]
          ]
        ]
      ]
    ];
  } else if (al_truthy(xaTypIsVecnP(pt))) {
    const k = xaTypVecnKind(pt);
    const n = xaTypVecnLen(pt);
    if (al_equal(k, "vec")) {
      return [sym("and"), [sym("__xa_plain_vec_p"), vsym], [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], n]];
    } else if (al_equal(k, "f64-vec")) {
      return [
        sym("and"),
        [sym("__xa_b_f64-vecp"), vsym],
        [sym("__xa_b_fx="), [sym("__xa_b_f64-vec-len"), vsym], n]
      ];
    } else if (al_equal(k, "i64-vec")) {
      return [
        sym("and"),
        [sym("__xa_b_i64-vecp"), vsym],
        [sym("__xa_b_fx="), [sym("__xa_b_i64-vec-len"), vsym], n]
      ];
    } else if (al_equal(k, "f32-vec")) {
      return [
        sym("and"),
        [sym("__xa_b_f32-vecp"), vsym],
        [sym("__xa_b_fx="), [sym("__xa_b_f32-vec-len"), vsym], n]
      ];
    } else if (al_equal(k, "i32-vec")) {
      return [
        sym("and"),
        [sym("__xa_b_i32-vecp"), vsym],
        [sym("__xa_b_fx="), [sym("__xa_b_i32-vec-len"), vsym], n]
      ];
    } else {
      return [
        sym("and"),
        [sym("__xa_b_u8-vecp"), vsym],
        [sym("__xa_b_fx="), [sym("__xa_b_u8-vec-len"), vsym], n]
      ];
    }
  } else if (al_truthy(xaTypIsTupP(pt))) {
    const n = xaParseUintStr(al_sub(pt, 4n, al_len(pt)), 0n, 0n);
    return [sym("and"), [sym("__xa_plain_vec_p"), vsym], [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], n]];
  } else if ((stringp(pt) && al_truthy(xaTypIsStructP(pt)) && (!(st0 === null)))) {
    const srec = xaSbGetVal(pt, st0);
    if ((srec === null)) {
      return null;
    } else if ((numberp(head(srec)) && (head(srec) >= 0n))) {
      const sn = al_sub(pt, 7n, al_len(pt));
      const tsym = stringToSymbol(("__struct_" + sn));
      const tm = xaSbGetVal((" ?typmeta:" + sn), st0);
      const ntp = ((tm === null) ? 0n : nth(0n, tm));
      const isf64 = (al_equal(ntp, 0n) ? xaTypAllF64FieldsP(tail(srec)) : null);
      const isi64 = (al_truthy(isf64) ? null : (al_equal(ntp, 0n) ? xaTypAllI64FieldsP(tail(srec)) : null));
      if (al_truthy(isf64)) {
        return [sym("__xa_raw_f64_struct_p"), vsym, head(srec), [sym("quote"), tsym]];
      } else if (al_truthy(isi64)) {
        return [sym("__xa_raw_i64_struct_p"), vsym, head(srec), [sym("quote"), tsym]];
      } else {
        return [
          sym("and"),
          [sym("__xa_plain_vec_p"), vsym],
          [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], (head(srec) + 1n)],
          [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vsym, 0n], [sym("quote"), tsym]]
        ];
      }
    } else if ((numberp(head(srec)) && al_equal(head(srec), -1n) && pairp(tail(srec)))) {
      const drec = tail(srec);
      const base = head(drec);
      const nvars = xaListLen(nth(1n, drec));
      return [
        sym("and"),
        [sym("__xa_plain_vec_p"), vsym],
        [sym("__xa_b_>="), [sym("__xa_b_vec-len"), vsym], 1n],
        [
          sym("let"),
          [[sym("__xa_adt_t"), [sym("__xa_b_vec-ref"), vsym, 0n]]],
          [
            sym("and"),
            [sym("__xa_b_numberp"), sym("__xa_adt_t")],
            [sym("__xa_b_not"), [sym("__xa_b_f64p"), sym("__xa_adt_t")]],
            [sym("__xa_b_>="), sym("__xa_adt_t"), base],
            [sym("__xa_b_<"), sym("__xa_adt_t"), (base + nvars)]
          ]
        ]
      ];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Builds a shadow-proof `__xa_b_*` boolean predicate AST validating runtime value `vsym` against normalized type `pt`
 * (including nullable `"opt:..."` / `(opt . union)` wrappers and closed unions without direct self-recursion).
 */
export function xaInlineTypeGuardCore(vsym: unknown, pt: unknown, st0: unknown): unknown {
  if ((stringp(pt) && al_truthy(xaTypIsOptP(pt)))) {
    const ig = xaInlineTypeGuardBase(vsym, xaTypOptInner(pt), st0);
    if ((ig === null)) {
      return null;
    } else {
      return [sym("or"), [sym("__xa_b_null"), vsym], ig];
    }
  } else if ((pairp(pt) && al_eq(head(pt), sym("opt")))) {
    const ig = xaInlineTypeGuardBase(vsym, tail(pt), st0);
    if ((ig === null)) {
      return null;
    } else {
      return [sym("or"), [sym("__xa_b_null"), vsym], ig];
    }
  } else {
    return xaInlineTypeGuardBase(vsym, pt, st0);
  }
}

/**
 * Builds the `(or <m1-guard> <m2-guard> ...)` runtime check of a closed union, or `nil` when any member
 * is unguardable (an unguardable member makes the whole union unconstrained).
 */
export function xaInlineOrGuard(ms: unknown, vsym: unknown, st0: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    if ((acc === null)) {
      return null;
    } else {
      return cons(sym("or"), reverse(acc));
    }
  } else {
    const g = xaInlineTypeGuardCore(vsym, head(ms), st0);
    if ((g === null)) {
      return null;
    } else {
      return xaInlineOrGuard(tail(ms), vsym, st0, cons(g, acc));
    }
  }
}

/**
 * Normalizes a raw surface type inside a `lambda` parameter or return annotation for runtime guard emission
 * (passing `isstypes = t` for `st0` and treating function type parameters in `tpset` as erased `0`).
 */
export function xaInlineNormLamType(rawt: unknown, st0: unknown, tpset: unknown): unknown {
  return xaNormTypeIn(rawt, st0, true, tpset, true);
}

/** Builds a guard statement `(if <pred> nil (__xa_b_error msg))` for `vsym` against `rawt`, or `nil` if unconstrained. */
export function xaInlineTypeGuardStmt(vsym: unknown, rawt: unknown, msg: unknown, st0: unknown, tpset: unknown): unknown {
  const pt = xaInlineNormLamType(rawt, st0, tpset);
  const pred = xaInlineTypeGuardCore(vsym, pt, st0);
  if ((pred === null)) {
    return null;
  } else {
    return [sym("if"), pred, null, [sym("__xa_b_error"), msg]];
  }
}

/** Collects inline runtime parameter guard statements for all typed parameters `(x T)` of a `lambda`. */
export function xaWrapLamParamGuards(rawps: unknown, st0: unknown, tpset: unknown, acc: unknown): unknown {
  if ((rawps === null)) {
    return reverse(acc);
  } else {
    const p = head(rawps);
    if ((pairp(p) && pairp(tail(p)))) {
      const psym = head(p);
      const rawt = nth(1n, p);
      const g = xaInlineTypeGuardStmt(psym, rawt, ("Type error: lambda parameter " + (al_str(psym) + " failed runtime type check")), st0, tpset);
      return xaWrapLamParamGuards(tail(rawps), st0, tpset, ((g === null) ? acc : cons(g, acc)));
    } else {
      return xaWrapLamParamGuards(tail(rawps), st0, tpset, acc);
    }
  }
}

/** Collects temporary symbols and inline runtime return guard statements for `(values T1 ... TN)` lambda return types. */
export function xaWrapLamMvRetLoop(ts: unknown, idx: unknown, st0: unknown, tpset: unknown, syms: unknown, guards: unknown): unknown {
  if ((ts === null)) {
    return cons(reverse(syms), reverse(guards));
  } else {
    const vs = stringToSymbol(("__xa_lr" + al_str(idx)));
    const g = xaInlineTypeGuardStmt(vs, head(ts), ("Type error: lambda return slot " + (al_str(idx) + " failed runtime type check")), st0, tpset);
    return xaWrapLamMvRetLoop(tail(ts), (idx + 1n), st0, tpset, cons(vs, syms), ((g === null) ? guards : cons(g, guards)));
  }
}

/**
 * Maps a normalized single-value lambda return type `pt` to its O(1)-stack `rt_tail_guard` AIR kind
 * (`"any"` for unconstrained/bool/type-param, scalar/built-in kind string, or `nil` for composite guards).
 */
export function xaLamRtTailGuardKind(pt: unknown): unknown {
  if (((pt === null) || al_equal(pt, 0n) || al_equal(pt, "bool"))) {
    return "any";
  } else if (al_equal(pt, 1n)) {
    return "fix";
  } else if (al_equal(pt, "str")) {
    return "string";
  } else if (al_equal(pt, "sym")) {
    return "symbol";
  } else if (al_equal(pt, "fn")) {
    return "closure";
  } else if ((stringp(pt) &&
    al_truthy(xaStrIn(
      pt,
      "f64",
      "pair",
      "list",
      "vec",
      "map",
      "slice",
      "pid",
      "future",
      "i64-vec",
      "f64-vec",
      "f32-vec",
      "i32-vec",
      "u8-vec"
    )))) {
    return pt;
  } else {
    return null;
  }
}

/**
 * Wraps a single-value (or 1-slot `(values T)`) lambda return, selecting O(1)-stack AIR `rt_tail_guard`
 * via `(cons gk body)` for `any`/bool/type-param/scalar/built-in types and an inline guard for composite types.
 */
export function xaWrapLamSingleRetGuard(body: unknown, rawt: unknown, st0: unknown, tpset: unknown): unknown {
  const pt = xaInlineNormLamType(rawt, st0, tpset);
  const tgk = xaLamRtTailGuardKind(pt);
  if ((!(tgk === null))) {
    return cons(tgk, body);
  } else {
    const pred = xaInlineTypeGuardCore(sym("__xa_lr"), pt, st0);
    if ((pred === null)) {
      return cons("any", body);
    } else {
      return cons(
        null,
        [
          [
            sym("let"),
            [[sym("__xa_lr"), xaMacMkProgn(body)]],
            [sym("if"), pred, sym("__xa_lr"), [sym("__xa_b_error"), "Runtime type error\n"]]
          ]
        ]
      );
    }
  }
}

/**
 * Wraps a stripped `lambda` body with return-guard metadata (`(cons tail-gk body)`): single-value and
 * 1-slot `(values T)` scalar/any/bool returns use O(1)-stack `rt_tail_guard`; composite single returns and
 * guarded 2+-slot `(values ...)` use inline guards; unguarded 2+-slot `(values ...)` stays unwrapped for TCO.
 */
export function xaWrapLamRetGuard(body: unknown, hasret: unknown, rawret: unknown, st0: unknown, tpset: unknown): unknown {
  if (((hasret === null) || (body === null))) {
    return cons(null, body);
  } else if ((pairp(rawret) &&
    symbolp(head(rawret)) &&
    al_equal(stringDowncase(al_str(head(rawret))), "values") &&
    pairp(tail(rawret)))) {
    const slots = tail(rawret);
    if ((tail(slots) === null)) {
      return xaWrapLamSingleRetGuard(body, head(slots), st0, tpset);
    } else {
      const mvr = xaWrapLamMvRetLoop(slots, 0n, st0, tpset, null, null);
      const syms = head(mvr);
      const guards = tail(mvr);
      if ((guards === null)) {
        return cons(null, body);
      } else {
        return cons(
          null,
          [
            cons(
              sym("mv-let"),
              cons(syms, cons(xaMacMkProgn(body), xaAppendFast(guards, [cons(sym("values"), syms)])))
            )
          ]
        );
      }
    }
  } else {
    return xaWrapLamSingleRetGuard(body, rawret, st0, tpset);
  }
}

/** Explicit-stack list walker helper for `xa-strip-la-eval` removing post-typecheck let/bind/lambda annotations. */
export function xaStripLaList(xs: unknown, kstk: unknown, st0: unknown, tpset: unknown): unknown {
  if ((xs === null)) {
    return xaStripLaCont(null, kstk, st0, tpset);
  } else {
    return xaStripLaEval(head(xs), cons([0n, null, tail(xs)], kstk), st0, tpset);
  }
}

/** Explicit-stack `case` clause walker helper for `xa-strip-la-eval`. */
export function xaStripLaClauses(cls: unknown, kstk: unknown, st0: unknown, tpset: unknown): unknown {
  if ((cls === null)) {
    return xaStripLaCont(null, kstk, st0, tpset);
  } else {
    const cl0 = head(cls);
    return xaStripLaList(tail(cl0), cons([4n, null, tail(cls), head(cl0)], kstk), st0, tpset);
  }
}

/**
 * Strips 3-arg `(__xa_uniq ...)` wrappers, typed `mv-let` binders, and typed `lambda` headers after type checking,
 * injecting shadow-proof `__xa_b_*` runtime parameter/return guards on typed lambdas.
 */
export function xaStripLaEval(expr: unknown, kstk: unknown, st0: unknown, tpset: unknown): unknown {
  if ((pairp(expr) === null)) {
    return xaStripLaCont(expr, kstk, st0, tpset);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaStripLaList(expr, kstk, st0, tpset);
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaStripLaCont(expr, kstk, st0, tpset);
      } else if (al_equal(hn, "__xa_uniq")) {
        if ((pairp(tail(args)) === null)) {
          return xaStripLaCont(expr, kstk, st0, tpset);
        } else if ((head(args) === null)) {
          return xaStripLaEval(nth(1n, args), kstk, st0, tpset);
        } else {
          return xaStripLaEval(nth(1n, args), cons([5n, hd, head(args)], kstk), st0, tpset);
        }
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        const bnds = head(args);
        const body = tail(args);
        if ((bnds === null)) {
          return xaStripLaList(body, cons([1n, [hd, null]], kstk), st0, tpset);
        } else {
          const b0 = head(bnds);
          return xaStripLaEval(nth(1n, b0), cons([2n, hd, null, tail(bnds), body, head(b0)], kstk), st0, tpset);
        }
      } else if (al_equal(hn, "cond")) {
        if ((args === null)) {
          return xaStripLaCont(expr, kstk, st0, tpset);
        } else {
          return xaStripLaList(head(args), cons([3n, null, tail(args)], cons([1n, [hd]], kstk)), st0, tpset);
        }
      } else if (al_equal(hn, "case")) {
        if ((pairp(args) === null)) {
          return xaStripLaCont(expr, kstk, st0, tpset);
        } else {
          return xaStripLaEval(head(args), cons([6n, hd, tail(args)], kstk), st0, tpset);
        }
      } else if (al_equal(hn, "mv-let")) {
        if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
          return xaStripLaCont(expr, kstk, st0, tpset);
        } else {
          const vnames = xaPureParamNames(head(args), null);
          return xaStripLaEval(nth(1n, args), cons([7n, hd, vnames, tail(tail(args))], kstk), st0, tpset);
        }
      } else if (al_equal(hn, "lambda")) {
        if ((pairp(args) === null)) {
          return xaStripLaCont(expr, kstk, st0, tpset);
        } else {
          const lh = xaParseLambdaHdr(args);
          const rawps = nth(0n, lh);
          const pnames = nth(1n, lh);
          const hasret = nth(2n, lh);
          const rawret = nth(3n, lh);
          const lbody = nth(4n, lh);
          return xaStripLaList(lbody, cons([8n, hd, rawps, pnames, hasret, rawret], kstk), st0, tpset);
        }
      } else if (al_equal(hn, "__xa_setq")) {
        if ((pairp(tail(args)) === null)) {
          return xaStripLaCont(expr, kstk, st0, tpset);
        } else {
          return xaStripLaEval(nth(1n, args), cons([5n, hd, head(args)], kstk), st0, tpset);
        }
      } else {
        return xaStripLaList(args, cons([1n, [hd]], kstk), st0, tpset);
      }
    }
  }
}

/** Continuation step rebuilding rewritten AST forms (including guarded stripped lambdas) for `xa-strip-la-eval`. */
export function xaStripLaCont(val: unknown, kstk: unknown, st0: unknown, tpset: unknown): unknown {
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
        return xaStripLaCont(reverse(ndone), rem, st0, tpset);
      } else {
        return xaStripLaEval(head(todo), cons([0n, ndone, tail(todo)], rem), st0, tpset);
      }
    } else if (al_equal(kind, 1n)) {
      return xaStripLaCont(xaAppendFast(nth(1n, fr), val), rem, st0, tpset);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const ndone = cons([nth(5n, fr), val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      if ((btodo === null)) {
        return xaStripLaList(body, cons([1n, [hd, reverse(ndone)]], rem), st0, tpset);
      } else {
        const bn = head(btodo);
        return xaStripLaEval(nth(1n, bn), cons([2n, hd, ndone, tail(btodo), body, head(bn)], rem), st0, tpset);
      }
    } else if (al_equal(kind, 3n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaStripLaCont(reverse(ndone), rem, st0, tpset);
      } else {
        return xaStripLaList(head(todo), cons([3n, ndone, tail(todo)], rem), st0, tpset);
      }
    } else if (al_equal(kind, 4n)) {
      const ncl = cons(nth(3n, fr), val);
      const ndone = cons(ncl, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((todo === null)) {
        return xaStripLaCont(reverse(ndone), rem, st0, tpset);
      } else {
        const nxt = head(todo);
        return xaStripLaList(tail(nxt), cons([4n, ndone, tail(todo), head(nxt)], rem), st0, tpset);
      }
    } else if (al_equal(kind, 5n)) {
      return xaStripLaCont([nth(1n, fr), nth(2n, fr), val], rem, st0, tpset);
    } else if (al_equal(kind, 6n)) {
      return xaStripLaClauses(nth(2n, fr), cons([1n, [nth(1n, fr), val]], rem), st0, tpset);
    } else if (al_equal(kind, 7n)) {
      return xaStripLaList(nth(3n, fr), cons([1n, [nth(1n, fr), nth(2n, fr), val]], rem), st0, tpset);
    } else {
      const hd = nth(1n, fr);
      const rawps = nth(2n, fr);
      const pnames = nth(3n, fr);
      const hasret = nth(4n, fr);
      const rawret = nth(5n, fr);
      const rg = xaWrapLamRetGuard(val, hasret, rawret, st0, tpset);
      const retgk = head(rg);
      const b1 = tail(rg);
      const pgs = xaWrapLamParamGuards(rawps, st0, tpset, null);
      const b2 = ((pgs === null) ? b1 : xaAppendFast(pgs, b1));
      const b3 = ((retgk === null) ? b2 : cons([sym("__xa_lam_ret"), retgk], b2));
      return xaStripLaCont(cons(hd, cons(pnames, b3)), rem, st0, tpset);
    }
  }
}

/**
 * Read-only mirror of an AST rewriter's traversal: walks the current item list `xs` of `kind` (0: expressions,
 * 1: checked `let` bindings, 2: `cond` clauses, 3: `case` clauses, 4: a `case` scrutinee then its clauses) and the
 * suspended `(kind . items)` frames in `stk`, dispatching heads as `xa-strip-la-eval` (mode 0) or
 * `xa-ta-rw-expr-eval` (mode 1) does: returns t when the rewrite could rebuild a node differently (a form it rewrites,
 * a shape it normalizes, or a malformed list it rejects).
 */
export function xaRwNeedLoop(kind: unknown, xs: unknown, stk: unknown, mode: unknown): unknown {
  if ((xs === null)) {
    if ((stk === null)) {
      return null;
    } else {
      const fr = head(stk);
      return xaRwNeedLoop(head(fr), tail(fr), tail(stk), mode);
    }
  } else if ((pairp(xs) === null)) {
    return true;
  } else {
    const x = head(xs);
    const rest = tail(xs);
    if (al_equal(kind, 1n)) {
      return xaRwNeedStep(head(tail(x)), 1n, rest, stk, mode);
    } else if (al_equal(kind, 2n)) {
      if ((x === null)) {
        return xaRwNeedLoop(2n, rest, stk, mode);
      } else if (pairp(x)) {
        return xaRwNeedLoop(0n, x, xaRwNeedPush(2n, rest, stk), mode);
      } else {
        return true;
      }
    } else if (al_equal(kind, 3n)) {
      if (pairp(x)) {
        return xaRwNeedLoop(0n, tail(x), xaRwNeedPush(3n, rest, stk), mode);
      } else {
        return true;
      }
    } else if (al_equal(kind, 4n)) {
      return xaRwNeedStep(x, 3n, rest, stk, mode);
    } else {
      return xaRwNeedStep(x, 0n, rest, stk, mode);
    }
  }
}

/** Suspends the remaining items `rest` of `kind` on `stk` (an exhausted list needs no frame). */
export function xaRwNeedPush(kind: unknown, rest: unknown, stk: unknown): unknown {
  if ((rest === null)) {
    return stk;
  } else {
    return cons(cons(kind, rest), stk);
  }
}

/** Examines one expression `x` for `xa-rw-need-loop`, then resumes with the remaining items `rest` of `kind`. */
export function xaRwNeedStep(x: unknown, kind: unknown, rest: unknown, stk: unknown, mode: unknown): unknown {
  if ((pairp(x) === null)) {
    return xaRwNeedLoop(kind, rest, stk, mode);
  } else if (al_equal(mode, 0n)) {
    return xaStripLaNeedExpr(x, kind, rest, stk);
  } else {
    return xaTaRwNeedExpr(x, kind, rest, stk);
  }
}

/**
 * Compound-expression step of `xa-rw-need-loop` mode 0, dispatching on the head exactly as `xa-strip-la-eval` does
 * (symbols are interned case-folded, so `case` keys match its name comparisons).
 */
export function xaStripLaNeedExpr(x: unknown, kind: unknown, rest: unknown, stk: unknown): unknown {
  const hd = head(x);
  const args = tail(x);
  if ((symbolp(hd) === null)) {
    return xaRwNeedLoop(0n, x, xaRwNeedPush(kind, rest, stk), 0n);
  } else {
    switch (hd) {
      case sym("quote"):
      {
        return xaRwNeedLoop(kind, rest, stk, 0n);
      }
      case sym("let"):
      case sym("let*"):
      {
        if ((pairp(args) && al_truthy(xaModBndsPairListP(head(args))))) {
          return xaRwNeedLoop(1n, head(args), xaRwNeedPush(0n, tail(args), xaRwNeedPush(kind, rest, stk)), 0n);
        } else {
          return true;
        }
      }
      case sym("cond"):
      {
        if ((args === null)) {
          return xaRwNeedLoop(kind, rest, stk, 0n);
        } else {
          return xaRwNeedLoop(2n, args, xaRwNeedPush(kind, rest, stk), 0n);
        }
      }
      case sym("case"):
      {
        if (pairp(args)) {
          return xaRwNeedLoop(4n, args, xaRwNeedPush(kind, rest, stk), 0n);
        } else {
          return xaRwNeedLoop(kind, rest, stk, 0n);
        }
      }
      case sym("mv-let"):
      {
        if ((pairp(args) && pairp(tail(args)))) {
          return true;
        } else {
          return xaRwNeedLoop(kind, rest, stk, 0n);
        }
      }
      case sym("lambda"):
      {
        if (pairp(args)) {
          return true;
        } else {
          return xaRwNeedLoop(kind, rest, stk, 0n);
        }
      }
      default:
      {
        const hn = al_str(hd);
        if (al_equal(hn, "__xa_vec_lit")) {
          return xaRwNeedLoop(kind, rest, stk, 0n);
        } else if ((al_equal(hn, "__xa_uniq") || al_equal(hn, "__xa_setq"))) {
          if (pairp(tail(args))) {
            return true;
          } else {
            return xaRwNeedLoop(kind, rest, stk, 0n);
          }
        } else {
          return xaRwNeedLoop(0n, args, xaRwNeedPush(kind, rest, stk), 0n);
        }
      }
    }
  }
}

/**
 * Applies `xa-strip-la-list` across all module `defun` bodies so downstream `-O2` and codegen see clean guarded ASTs;
 * a 4-slot record whose body stripping would rebuild unchanged (`xa-rw-need-loop` mode 0) is kept as is.
 */
export function xaStripLaDefuns(names: unknown, funs: unknown, st0: unknown): unknown {
  if ((names === null)) {
    return funs;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if (((frec === null) ||
      (nth(3n, frec) === null) ||
      ((tail(tail(tail(tail(frec)))) === null) &&
        (xaRwNeedLoop(0n, nth(3n, frec), null, 0n) === null)))) {
      return xaStripLaDefuns(tail(names), funs, st0);
    } else {
      const fntps = ((st0 === null) ? null : xaSbGetVal((" ?gfntp:" + fn), st0));
      const tpset = ((fntps === null) ? null : xaStrListToAvl(fntps, null));
      const nbody = xaStripLaList(nth(3n, frec), null, st0, tpset);
      const nrec = [nth(0n, frec), nth(1n, frec), nth(2n, frec), nbody];
      return xaStripLaDefuns(tail(names), xaSbPut(fn, nrec, funs), st0);
    }
  }
}

/** Strips typed-let/bind/lambda annotation wrappers from `mod` when `" ?has_let_ann"` is set, emitting lambda runtime guards. */
export function xaStripLetAnnMod(mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const st = ((tt === null) ? null : head(tail(tt)));
  if (((st === null) || (xaSbGetVal(" ?has_let_ann", st) === null))) {
    return mod;
  } else {
    const names = (
      al_truthy(xaSbHasP(" ?let_ann_fns", st))
        ? xaSbGetVal(" ?let_ann_fns", st)
        : xaCmodXcmfunord(mod)
    );
    const nfuns = xaStripLaDefuns(names, xaCmodXcmfuns(mod), st);
    const ntops = (() => {
      const ts = xaCmodXcmtops(mod);
      if (((ts === null) || (xaRwNeedLoop(0n, ts, null, 0n) === null))) {
        return ts;
      } else {
        return xaStripLaList(ts, null, st, null);
      }
    })();
    const v = tail(tail(tail(mod)));
    const mod1 = xaCmodWithV(mod, mapPut(mapPut(v, 0n, nfuns), 4n, ntops));
    const nst = xaSbPut(
      " ?has_let_ann",
      null,
      (al_truthy(xaSbHasP(" ?let_ann_fns", st)) ? mapDel(st, " ?let_ann_fns") : st)
    );
    return xaCmodSetTyptbl(mod1, [head(tt), nst]);
  }
}

/**
 * Explicit-stack validator enforcing `--strict-types` on one raw type expression: rejects explicit `any` and
 * bare unparameterized containers (`vec`, `list`, `map`, `pair`, `pvec`, `fn`, `future`, `tuple`, generic user types).
 */
export function xaStrictCheckRawTypeLoop(stk: unknown, st0: unknown, ctx: unknown, what: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const t0 = head(stk);
    const rem = tail(stk);
    if ((t0 === null)) {
      return xaStrictCheckRawTypeLoop(rem, st0, ctx, what);
    } else if ((!(xaEffTokenName(t0) === null))) {
      return xaStrictCheckRawTypeLoop(rem, st0, ctx, what);
    } else if (symbolp(t0)) {
      const raws = stringDowncase(al_str(t0));
      const low = (al_truthy(xaTypeIsUniqueP(t0)) ? xaTypeUniqueBase(t0) : raws);
      if ((al_equal(low, "any") || al_equal(low, "t"))) {
        throw new Error(("Strict type error in " + (ctx + (": explicit '" + (low + ("' is forbidden in " + what))))));
      } else if (al_equal(low, "pid")) {
        throw new Error(("Strict type error in " + (ctx + (": bare pid requires a message type argument (pid M) in " + what))));
      } else if (al_truthy(xaStrIn(low, "vec", "vector", "list", "map", "pair", "pvec", "fn", "function", "future", "tuple"))) {
        throw new Error(("Strict type error in " + (ctx + (": unparameterized container '" + (low + ("' is forbidden in " + what))))));
      } else if (al_truthy((() => {
        const tm = ((st0 === null) ? null : xaSbGetVal((" ?typmeta:" + low), st0));
        return (al_bool((!(tm === null))) && al_bool((nth(0n, tm) > 0n)));
      })())) {
        throw new Error(("Strict type error in " + (ctx + (": unparameterized generic type '" + (low + ("' is forbidden in " + what))))));
      } else {
        return xaStrictCheckRawTypeLoop(rem, st0, ctx, what);
      }
    } else if ((pairp(t0) && symbolp(head(t0)))) {
      const hs = stringDowncase(al_str(head(t0)));
      if (al_equal(hs, "fn")) {
        const args = tail(t0);
        const fps = (pairp(args) ? head(args) : null);
        const fret = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
        const s1 = (al_truthy(xaProperListP(fps)) ? xaRevPrepend(fps, rem) : rem);
        return xaStrictCheckRawTypeLoop(cons(fret, s1), st0, ctx, what);
      } else {
        return xaStrictCheckRawTypeLoop((al_truthy(xaProperListP(tail(t0))) ? xaRevPrepend(tail(t0), rem) : cons(tail(t0), rem)), st0, ctx, what);
      }
    } else if (pairp(t0)) {
      return xaStrictCheckRawTypeLoop(cons(head(t0), cons(tail(t0), rem)), st0, ctx, what);
    } else {
      return xaStrictCheckRawTypeLoop(rem, st0, ctx, what);
    }
  }
}

/**
 * Pushes post-expansion `let`/`let*` initializer expressions onto the `--strict-types` body walk stack without
 * rejecting compiler-synthesized `__xa_*` bindings.
 */
export function xaStrictPushLetBnds(bnds: unknown, rem: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return rem;
  } else {
    const b = head(bnds);
    return xaStrictPushLetBnds(tail(bnds), ((pairp(b) && pairp(tail(b))) ? cons(nth(1n, b), rem) : rem));
  }
}

/** Pushes `case` clause bodies (skipping key datums like `quote`) onto the `--strict-types` body walk stack. */
export function xaStrictPushCaseCls(cls: unknown, rem: unknown): unknown {
  if ((pairp(cls) === null)) {
    return rem;
  } else {
    const cl = head(cls);
    return xaStrictPushCaseCls(tail(cls), (pairp(cl) ? xaRevPrepend(tail(cl), rem) : rem));
  }
}

/** Pushes all `cond` clause test and body expressions onto the `--strict-types` body walk stack. */
export function xaStrictPushCondCls(cls: unknown, rem: unknown): unknown {
  if ((pairp(cls) === null)) {
    return rem;
  } else {
    const cl = head(cls);
    return xaStrictPushCondCls(tail(cls), (pairp(cl) ? xaRevPrepend(cl, rem) : rem));
  }
}

/** Validates all inline surface type annotations inside `exprs` (`let`, `lambda`, `mv-let`/`bind`) under `--strict-types`. */
export function xaStrictCheckBodyLoop(stk: unknown, st0: unknown, fn: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaStrictCheckBodyLoop(rem, st0, fn);
    } else {
      const hd = head(e);
      const args = tail(e);
      if ((symbolp(hd) === null)) {
        return xaStrictCheckBodyLoop(xaRevPrepend(e, rem), st0, fn);
      } else {
        const hn = al_str(hd);
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaStrictCheckBodyLoop(rem, st0, fn);
        } else if ((al_equal(hn, "__xa_uniq") &&
          pairp(tail(args)) &&
          pairp(tail(tail(args))) &&
          pairp(nth(2n, args)) &&
          al_equal(head(nth(2n, args)), sym("quote")) &&
          pairp(tail(nth(2n, args))))) {
          const _ok = xaStrictCheckRawTypeLoop([nth(1n, nth(2n, args))], st0, fn, "let binding");
          return xaStrictCheckBodyLoop(cons(nth(1n, args), rem), st0, fn);
        } else if ((al_equal(hn, "lambda") && pairp(args))) {
          const lh = xaParseLambdaHdr(args);
          const _pk = xaStrictCheckTypedBinders(nth(0n, lh), st0, fn, "lambda parameter");
          const _rk = (
            al_truthy(nth(2n, lh))
              ? xaStrictCheckRawTypeLoop([nth(3n, lh)], st0, fn, "lambda return type")
              : true
          );
          return xaStrictCheckBodyLoop(xaRevPrepend(nth(4n, lh), rem), st0, fn);
        } else if ((al_equal(hn, "mv-let") && pairp(args) && pairp(tail(args)))) {
          const _bk = xaStrictCheckTypedBinders(head(args), st0, fn, "bind variable");
          return xaStrictCheckBodyLoop(cons(nth(1n, args), xaRevPrepend(tail(tail(args)), rem)), st0, fn);
        } else if (((al_equal(hn, "let") || al_equal(hn, "let*")) && pairp(args))) {
          return xaStrictCheckBodyLoop(xaRevPrepend(tail(args), xaStrictPushLetBnds(head(args), rem)), st0, fn);
        } else if ((al_equal(hn, "case") && pairp(args))) {
          return xaStrictCheckBodyLoop(cons(head(args), xaStrictPushCaseCls(tail(args), rem)), st0, fn);
        } else if (al_equal(hn, "cond")) {
          return xaStrictCheckBodyLoop(xaStrictPushCondCls(args, rem), st0, fn);
        } else {
          return xaStrictCheckBodyLoop(xaRevPrepend(args, rem), st0, fn);
        }
      }
    }
  }
}

/** Checks every explicitly typed binder `(x T)` in a `lambda` or `mv-let` binder list under `--strict-types`. */
export function xaStrictCheckTypedBinders(bs: unknown, st0: unknown, fn: unknown, what: unknown): unknown {
  if ((pairp(bs) === null)) {
    return true;
  } else {
    const b = head(bs);
    if ((pairp(b) && pairp(tail(b)))) {
      const _ok = xaStrictCheckRawTypeLoop([nth(1n, b)], st0, fn, (what + (" " + al_str(head(b)))));
      return xaStrictCheckTypedBinders(tail(bs), st0, fn, what);
    } else {
      return xaStrictCheckTypedBinders(tail(bs), st0, fn, what);
    }
  }
}

/** Checks all parameter annotations of user function `fn` under `--strict-types`. */
export function xaStrictCheckFnParams(fn: unknown, params: unknown, rawps: unknown, st0: unknown): unknown {
  if ((params === null)) {
    return true;
  } else {
    const p = head(params);
    const rt = (pairp(rawps) ? head(rawps) : null);
    if (al_truthy(xaRestMarkerP(p))) {
      return xaStrictCheckFnParams(fn, tail(params), (pairp(rawps) ? tail(rawps) : null), st0);
    } else if ((rt === null)) {
      throw new Error(("Strict type error in " + (fn + (": missing type annotation for parameter " + al_str(p)))));
    } else {
      const _ok = xaStrictCheckRawTypeLoop([rt], st0, fn, ("parameter " + al_str(p)));
      return xaStrictCheckFnParams(fn, tail(params), (pairp(rawps) ? tail(rawps) : null), st0);
    }
  }
}

/** Checks all field type annotations of a user `struct` or `data` variant list under `--strict-types`. */
export function xaStrictCheckFields(fts: unknown, st0: unknown, ctx: unknown): unknown {
  if ((fts === null)) {
    return true;
  } else if (((head(fts) === null) || al_equal(head(fts), 0n))) {
    throw new Error(("Strict type error in " + (ctx + ": missing field type annotation")));
  } else {
    const _ok = xaStrictCheckRawTypeLoop([head(fts)], st0, ctx, "field");
    return xaStrictCheckFields(tail(fts), st0, ctx);
  }
}

/** Checks every variant of a user `data` declaration under `--strict-types`. */
export function xaStrictCheckDataVars(vars: unknown, st0: unknown, ctx: unknown): unknown {
  if ((vars === null)) {
    return true;
  } else {
    const v = head(vars);
    const _ok = (pairp(v) ? xaStrictCheckFields(tail(v), st0, ctx) : true);
    return xaStrictCheckDataVars(tail(vars), st0, ctx);
  }
}

/** Checks all user `struct` and `data` definitions recorded under `" ?user_types"` for `--strict-types`. */
export function xaStrictCheckUserTypes(names: unknown, st0: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const nm = head(names);
    const tm = xaSbGetVal((" ?typmeta:" + nm), st0);
    if ((tm === null)) {
      return xaStrictCheckUserTypes(tail(names), st0);
    } else {
      const _ok = (
        al_truthy(nth(3n, tm))
          ? xaStrictCheckDataVars(nth(2n, tm), st0, ("data " + nm))
          : xaStrictCheckFields(nth(2n, tm), st0, ("struct " + nm))
      );
      return xaStrictCheckUserTypes(tail(names), st0);
    }
  }
}

/** Checks all user `(type Name ...)` alias targets recorded under `" ?user_taliases"` for `--strict-types`. */
export function xaStrictCheckUserTaliases(aliases: unknown, st0: unknown): unknown {
  if ((aliases === null)) {
    return true;
  } else {
    const al = head(aliases);
    const _ok = xaStrictCheckRawTypeLoop([tail(al)], st0, ("type " + head(al)), "alias target");
    return xaStrictCheckUserTaliases(tail(aliases), st0);
  }
}

/** Checks all non-stdlib, non-generated user `def`/`def-` declarations in `mod` under `--strict-types`. */
export function xaStrictCheckDefuns(names: unknown, funs: unknown, st0: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const skip = (
      al_bool((frec === null)) ||
      (
        al_bool((nth(3n, frec) === null)) ||
        (
          (al_bool((al_len(fn) >= 5n)) && al_equal(al_sub(fn, 0n, 5n), "__xa_")) ||
          (
            al_bool((!(xaSbGetVal((" ?std_fn:" + fn), st0) === null))) ||
            al_bool((!(xaSbGetVal((" ?genfn:" + fn), st0) === null)))
          )
        )
      )
    );
    if (al_truthy(skip)) {
      return xaStrictCheckDefuns(tail(names), funs, st0);
    } else {
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      const ghit = xaSbGetVal((" ?gfn:" + fn), st0);
      const rawps = ((ghit === null) ? null : head(ghit));
      const rawret = ((ghit === null) ? null : tail(ghit));
      const _pk = xaStrictCheckFnParams(fn, params, rawps, st0);
      const _rk = (
        (rawret === null)
          ? (() => { throw new Error(("Strict type error in " + (fn + ": missing return type annotation"))); })()
          : xaStrictCheckRawTypeLoop([rawret], st0, fn, "return type")
      );
      const _bk = xaStrictCheckBodyLoop(body, st0, fn);
      return xaStrictCheckDefuns(tail(names), funs, st0);
    }
  }
}

/**
 * Top-level `--strict-types` structural verifier enforcing explicit parameter/return/field types and forbidding
 * `any` and bare unparameterized container types across user declarations and bodies.
 */
export function xaStrictCheckMod(mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const st0 = ((tt === null) ? null : head(tail(tt)));
  const _ut = xaStrictCheckUserTypes(((st0 === null) ? null : xaSbGetVal(" ?user_types", st0)), st0);
  const _ua = xaStrictCheckUserTaliases(((st0 === null) ? null : xaSbGetVal(" ?user_taliases", st0)), st0);
  const _ud = xaStrictCheckDefuns(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), st0);
  const tops = xaCmodXcmtops(mod);
  if ((tops === null)) {
    return true;
  } else {
    return xaStrictCheckBodyLoop(tops, st0, "<top-level>");
  }
}

/**
 * Core gradual/generic type inference and checking pass with optional type-check and `$f64` ABI gates,
 * enforcing `--strict-types`, syncing fixparams, stripping let/bind/lambda annotations, and honoring `--no-typecheck`.
 */
export function xaInferTypesModOpts(mod: unknown, doChk: unknown, doF64abi: unknown): unknown {
  return head(xaInferTypesModCore(mod, doChk, doF64abi, null));
}

/**
 * Runs the generic checker now, or with `defer` returns it as a deferred `(gtyp names funs tops ft2 st0 msets wlim)`
 * check: the checker only validates (it returns `t` or raises), so its verdict never changes the typed module. The
 * check keeps the pre-strip `funs`/`tops`, so `xa-strip-let-ann-mod` never changes what it sees. A sandbox work budget
 * (`wlim`) always checks inline.
 */
export function xaTypGtypRunOrDefer(defer: unknown, names: unknown, funs: unknown, tops: unknown, ft2: unknown, st0: unknown, msets: unknown, wlim: unknown): unknown {
  if ((al_truthy(defer) && (wlim === null))) {
    return cons(true, [sym("gtyp"), names, funs, tops, ft2, st0, msets, wlim]);
  } else {
    return cons(xaGtypCheckModLim(names, funs, tops, ft2, st0, msets, wlim), null);
  }
}

/**
 * `xa-infer-types-mod-opts` returning `(module . deferred-check)`: with `defer`, the generic checker is handed back as
 * a `(gtyp ...)` check (see `xa-typ-gtyp-run-or-defer`) for the caller to run, else the check slot is `nil`. A deferred
 * check has not run when the annotation strip raises, so a deferring caller must fall back to the canonical order.
 */
export function xaInferTypesModCore(mod: unknown, doChk: unknown, doF64abi: unknown, defer: unknown): unknown {
  const _cf = xaCheckStrictNotcConflict(mod);
  const strictP = xaCmodStrictTypesP(mod);
  const tt0 = xaCmodTyptbl(mod);
  const hasexp = (al_truthy(strictP) ? strictP : al_bool((!al_truthy(xaTypTableEmptyP(tt0)))));
  const st0pre = ((tt0 === null) ? null : head(tail(tt0)));
  const untyped_ho = (
    (hasexp === null)
      ? (
        (!(st0pre === null))
          ? (
            al_truthy(xaSbHasP(" ?has_ho_strong", st0pre))
              ? (
                al_bool((xaCmodSandboxP(mod) === null)) &&
                al_bool((xaSbHasP(" ?o2_transformed", st0pre) === null))
              )
              : null
          )
          : null
      )
      : null
  );
  const fixp0 = xaCmodXcmfixparams(mod);
  if (((hasexp === null) && (untyped_ho === null) && (xaCmodO2P(mod) === null))) {
    if ((fixp0 === null)) {
      return cons(mod, null);
    } else {
      const names = xaCmodXcmfunord(mod);
      const funs = xaCmodXcmfuns(mod);
      const synced = xaTypSyncFixLoop(names, funs, null, fixp0);
      const v = tail(tail(tail(mod)));
      const mod1 = xaCmodWithV(mod, mapPut(v, 17n, tail(synced)));
      return cons(xaCmodSetTyptbl(mod1, [head(synced), null]), null);
    }
  } else {
    const ft0 = ((tt0 === null) ? null : head(tt0));
    const st0 = ((tt0 === null) ? null : head(tail(tt0)));
    const names = xaCmodXcmfunord(mod);
    const funs = xaCmodXcmfuns(mod);
    const synced = xaTypSyncFixLoop(names, funs, ft0, fixp0);
    const ft0s = head(synced);
    const notc = al_bool((!(xaNthSafe(6n, xaCmodCflags(mod)) === null)));
    const _sck = (
      (al_truthy(doChk) &&
        al_truthy(strictP) &&
        (notc === null) &&
        ((st0 === null) || (xaSbHasP(" ?o2_transformed", st0) === null)))
        ? xaStrictCheckMod(mod)
        : true
    );
    const runGtyp = (
      al_truthy(doChk)
        ? (
          (notc === null)
            ? (
              al_truthy(untyped_ho)
                ? untyped_ho
                : (
                  al_truthy(hasexp)
                    ? (
                      al_truthy((
                        al_truthy(strictP)
                          ? strictP
                          : al_or(
                            xaSbHasP(" ?has_gen", st0),
                            () => al_or(xaSbHasP(" ?has_ho", st0), () => xaSbHasP(" ?has_ho_strong", st0))
                          )
                      ))
                        ? (al_bool((st0 === null)) || al_bool((xaSbHasP(" ?o2_transformed", st0) === null)))
                        : null
                    )
                    : null
                )
            )
            : null
        )
        : null
    );
    const ut0 = xaCmodUtbl(mod);
    const msets = (al_truthy(notc) ? new Map() : (((!(ut0 === null)) && al_truthy(xaSbHasP(" ?saw_setq_scan", ut0))) ? (() => {
      const sfns = xaSbGetVal(" ?setq_fns", ut0);
      if ((sfns === null)) {
        return new Map();
      } else {
        return xaTypBuildMsets(sfns, funs, new Map());
      }
    })() : xaTypBuildMsets(names, funs, new Map())));
    const ft1 = (al_truthy(notc) ? ft0s : xaTypInferRound(names, funs, ft0s, st0, msets));
    const ft2 = ((al_truthy(notc) || al_eq(ft1, ft0s)) ? ft1 : xaTypInferRound(names, funs, ft1, st0, msets));
    const ftc0 = (
      (al_truthy(notc) || (doChk === null) || al_eq(ft0s, ft0))
        ? ft2
        : (() => {
          const fc1 = xaTypInferRound(names, funs, ft0, st0, msets);
          if (al_eq(fc1, ft0)) {
            return fc1;
          } else {
            return xaTypInferRound(names, funs, fc1, st0, msets);
          }
        })()
    );
    const ftc = ((al_truthy(notc) || (doChk === null)) ? ft2 : xaXifMergeExtft(ftc0, st0));
    const stg0 = (
      al_truthy(runGtyp)
        ? (() => {
          const s1 = xaSbPut(" ?xfglobs", xaCmodXcmglobs(mod), st0);
          if (al_truthy(strictP)) {
            return xaSbPut(" ?strict_tc", true, s1);
          } else {
            return s1;
          }
        })()
        : st0
    );
    const okc = ((al_truthy(doChk) && al_truthy(hasexp) && (notc === null)) ? (
      al_truthy(xaTypChkDefunsPar(names, funs, ftc, st0, msets, xaCmodSandboxP(mod)))
        ? (() => {
          const tops = xaCmodXcmtops(mod);
          const oktop = (
            (tops === null)
              ? true
              : (() => {
                const tmset = xaTypScanMsetLoop(tops, null);
                return xaTypChkLoop(xaTypChkPushAll0(tops, null, null), ["<top>", ftc, st0, tmset, null, funs]);
              })()
          );
          if ((al_truthy(oktop) && al_truthy(runGtyp))) {
            return xaTypGtypRunOrDefer(defer, names, funs, tops, ftc, stg0, msets, xaGtypWorkLim(mod));
          } else {
            return cons(oktop, null);
          }
        })()
        : cons(null, null)
    ) : (al_truthy(runGtyp) ? xaTypGtypRunOrDefer(defer, names, funs, xaCmodXcmtops(mod), ftc, stg0, msets, xaGtypWorkLim(mod)) : cons(true, null)));
    if (al_truthy(head(okc))) {
      const v = tail(tail(tail(mod)));
      const mod1 = xaCmodWithV(mod, mapPut(v, 17n, tail(synced)));
      const mod2 = xaCmodSetTyptbl(mod1, [ft2, st0]);
      const mod3 = xaStripLetAnnMod(mod2);
      return cons(((al_truthy(doF64abi) && (notc === null)) ? xaO2AttachF64abi(mod3) : mod3), tail(okc));
    } else {
      return cons(mod, null);
    }
  }
}

/**
 * Top-level gradual/generic type inference and checking pass syncing fixparams, running 2 infer rounds,
 * checking, and attaching `$f64` ABI.
 */
export function xaInferTypesMod(mod: unknown): unknown {
  return xaInferTypesModOpts(mod, true, true);
}

/**
 * Extern (sibling-module) function types recorded by the linker interface live
 * under " ?extft" in the struct table. They only feed the static type check (so
 * cross-module calls are checked like whole-program builds); they never enter
 * the fn-type table that drives code generation / calling conventions.
 * Merges sibling-module `" ?extft"` function signatures into a temporary checker `ft` map without
 * overwriting local defs.
 */
export function xaXifMergeExtftLoop(es: unknown, ft: unknown): unknown {
  if ((es === null)) {
    return ft;
  } else {
    const e = head(es);
    return xaXifMergeExtftLoop(tail(es), ((xaSbGet(head(e), ft) === null) ? xaSbPut(head(e), tail(e), ft) : ft));
  }
}

/**
 * Augments the static checker's `ft` map with cross-module extern signatures from `" ?extft"` while keeping
 * codegen `ftypes` clean.
 */
export function xaXifMergeExtft(ft: unknown, st: unknown): unknown {
  const h = xaSbGet(" ?extft", st);
  if ((h === null)) {
    return ft;
  } else {
    return xaXifMergeExtftLoop(tail(h), ft);
  }
}

