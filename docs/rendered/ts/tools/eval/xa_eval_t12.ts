// [Alien pure view (ts) | 101 fns, 0 structs | 2 effectful]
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

/** Recognizes the reader's spelling of a singleton symbol literal type: `'ok` arrives as `(quote ok)`. */
export function xaeT12QuoteTypeP(texpr: unknown): boolean {
  return (
    pairp(texpr) &&
    (
      symbolp(head(texpr)) &&
      (
        al_bool((!(head(texpr) === null))) &&
        (
          al_equal(stringDowncase(al_str(head(texpr))), "quote") &&
          (pairp(tail(texpr)) && al_bool((tail(tail(texpr)) === null)))
        )
      )
    )
  );
}

/**
 * Lowercase payload name of a singleton type, or nil when the quoted payload cannot inhabit one
 * (a list, string, number, or the reserved nil/t/_ spellings).
 */
export function xaeT12SingletonName(texpr: unknown): unknown {
  const p = head(tail(texpr));
  if ((symbolp(p) && (!(p === null)))) {
    const low = stringDowncase(al_str(p));
    if ((al_equal(low, "nil") || al_equal(low, "t") || al_equal(low, "_"))) {
      return null;
    } else {
      return low;
    }
  } else {
    return null;
  }
}

/** Validates a singleton symbol literal type, returning its lowercase name and rejecting every other payload. */
export function xaeT12ChkSingleton(texpr: unknown): unknown {
  const low = xaeT12SingletonName(texpr);
  if ((low === null)) {
    return xaeRaise(("Type error: invalid singleton symbol literal type " + xaeFormatSexp(texpr) + " (only a plain symbol inhabits a singleton)"));
  } else {
    return low;
  }
}

/** Runtime descriptor of a validated singleton symbol literal type. */
export function xaeT12SingletonPt(texpr: unknown): string {
  return ("sym:" + xaeT12ChkSingleton(texpr));
}

/** Guard for a `sym:<name>` descriptor: only that one symbol inhabits it (symbols are case-insensitive). */
export function xaeT12SingletonOkP(pt: string, v: unknown): boolean {
  return (
    symbolp(v) &&
    (al_bool((!(v === null))) && al_equal(stringDowncase(al_str(v)), al_sub(pt, 4n, al_len(pt))))
  );
}

/** Recognizes a length-variable vector descriptor `xlen:<head>:<var>`, built for `(f64-vec N)` with a symbolic N. */
export function xaeT12LenvarPtP(pt: unknown): boolean {
  return (stringp(pt) ? xaeStrPfxP(pt, "xlen:") : null);
}

/** Container head name of a length-variable descriptor (`vec`, `f64-vec`, `u8-vec`, ...). */
export function xaeT12LenvarHead(pt: string): string {
  return al_sub(pt, 5n, stringFind(pt, ":", 5n));
}

/** Length-variable name carried by a length-variable descriptor. */
export function xaeT12LenvarVar(pt: string): string {
  return al_sub(pt, al_wrap((stringFind(pt, ":", 5n) + 1n)), al_len(pt));
}

/** Readable spelling of a length-indexed vector type for guard diagnostics. */
export function xaeT12LenvarName(pt: string): string {
  return ("(" + xaeT12LenvarHead(pt) + " " + xaeT12LenvarVar(pt) + ")");
}

/** Descriptor prefix a resolved concrete length uses, per length-indexed family. */
export function xaeT12LenPfx(hd: string): string {
  if (al_equal(hd, "vec")) {
    return "vecn:";
  } else {
    return xaeTypedVecPfx(hd);
  }
}

/** Builds the erased length-variable descriptor for one length-indexed container head. */
export function xaeT12LenvarPt(hd: string, x: unknown): string {
  return ("xlen:" + hd + ":" + stringDowncase(al_str(x)));
}

/**
 * True for a length index spelled as a header type variable rather than an integer literal: a plain symbol that
 * is not a builtin type name, so `(vec i64 str)` keeps reporting its own arity error.
 */
export function xaeT12LenSymP(x: unknown): boolean {
  return (
    symbolp(x) &&
    (
      al_bool((!(x === null))) &&
      (
        al_bool((!(al_eq(x, true)))) &&
        (al_bool((!al_truthy(xaeSymBangP(x)))) && al_bool((!al_truthy(xaeKnownTypeSymP(x)))))
      )
    )
  );
}

/** Rejects a symbolic length index that no enclosing generic header declares, so a typo never erases silently. */
export function xaeT12ChkLenvarScope(x: unknown, tpset: unknown, texpr: unknown): unknown {
  if ((al_truthy(xaeT12LenSymP(x)) && (!tpset.has(stringDowncase(al_str(x)))))) {
    return xaeRaise(("Type error: undeclared length variable " + stringDowncase(al_str(x)) + " in " + xaeFormatSexp(texpr)));
  } else {
    return true;
  }
}

/** Element count of any length-indexed container value, or -1 when the value carries no length. */
export function xaeT12ValLen(v: unknown): bigint {
  if ((v instanceof Float64Array)) {
    return al_len(v);
  } else if (Array.isArray(v)) {
    return al_len(v);
  } else if ((v instanceof Float32Array)) {
    return al_len(v);
  } else if ((v instanceof Int32Array)) {
    return al_len(v);
  } else if ((v instanceof Uint8Array)) {
    return al_len(v);
  } else if (al_truthy(xaePlainVecP(v))) {
    return al_len(v);
  } else {
    return -1n;
  }
}

/** True when any parameter descriptor carries a length variable; the only case the entry equality check runs. */
export function xaeT12AnyLenvarP(pts: unknown): boolean {
  return (pairp(pts) ? al_or(xaeT12LenvarPtP(head(pts)), () => xaeT12AnyLenvarP(tail(pts))) : null);
}

/** Length bound to a length variable by the first parameter annotated with it, or -1 when none supplies one. */
export function xaeT12LookupLenvar(var_: string, pts: unknown, vals: unknown): bigint {
  if (((pts === null) || (vals === null))) {
    return -1n;
  } else if ((al_truthy(xaeT12LenvarPtP(head(pts))) && al_equal(xaeT12LenvarVar(head(pts)), var_))) {
    return xaeT12ValLen(head(vals));
  } else {
    return xaeT12LookupLenvar(var_, tail(pts), tail(vals));
  }
}

/** Walks the parameter descriptors once, trapping as soon as two parameters sharing a length variable disagree. */
export function xaeT12LenvarLoop(pts: unknown, vals: unknown, seen: unknown, cname: string): unknown {
  if (((pts === null) || (vals === null))) {
    return true;
  } else if ((!al_truthy(xaeT12LenvarPtP(head(pts))))) {
    return xaeT12LenvarLoop(tail(pts), tail(vals), seen, cname);
  } else {
    const var_ = xaeT12LenvarVar(head(pts));
    const l = xaeT12ValLen(head(vals));
    const prev = (seen.get(var_) ?? null);
    if ((l < 0n)) {
      return xaeT12LenvarLoop(tail(pts), tail(vals), seen, cname);
    } else if ((prev === null)) {
      return xaeT12LenvarLoop(tail(pts), tail(vals), mapPut(seen, var_, l), cname);
    } else if (al_equal(prev, l)) {
      return xaeT12LenvarLoop(tail(pts), tail(vals), seen, cname);
    } else {
      return xaeRaise(("Type error: length variable " + var_ + " in " + cname + ": expected " + al_str(prev) + ", got " + al_str(l)));
    }
  }
}

/** Entry guard enforcing that every parameter annotated with one length variable has the same length. */
export function xaeT12CheckLenvars(pts: unknown, vals: unknown, cname: string): unknown {
  if (al_truthy(xaeT12AnyLenvarP(pts))) {
    return xaeT12LenvarLoop(pts, vals, new Map(), cname);
  } else {
    return true;
  }
}

/**
 * Resolves a `-> (f64-vec N)` return descriptor against the call's actual argument lengths so the exit guard
 * checks exactly the length the entry guard bound; every other return descriptor passes through untouched.
 */
export function xaeT12RtLenvar(rt: unknown, pts: unknown, vals: unknown): unknown {
  if ((!al_truthy(xaeT12LenvarPtP(rt)))) {
    return rt;
  } else {
    const hd = xaeT12LenvarHead(rt);
    const l = xaeT12LookupLenvar(xaeT12LenvarVar(rt), pts, vals);
    if ((l < 0n)) {
      return hd;
    } else {
      return (xaeT12LenPfx(hd) + al_str(l));
    }
  }
}

/** Heads that already spell a parameterized constructor or a quoted singleton, so they never base a refinement. */
export function xaeT12RefineBadHeadP(s: string): boolean {
  return al_or(
    xaeBuiltinTypeCtorP(s),
    () => al_or(
      xaeTypedVecHeadP(s),
      () => (al_equal(s, "quote") || (al_equal(s, "record") || al_equal(s, "!record")))
    )
  );
}

/** True when every element of a proper list is a pair, the shape each refinement predicate must have. */
export function xaeT12AllPairsP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if ((!pairp(head(xs)))) {
    return null;
  } else {
    return xaeT12AllPairsP(tail(xs));
  }
}

/** True for a usable refinement binder: a non-nil symbol that is not the reserved nil/t/_ spelling. */
export function xaeT12BinderP(b: unknown): boolean {
  return (
    symbolp(b)
      ? (
        (!(b === null))
          ? (() => {
            const s = stringDowncase(al_str(b));
            return (
              al_bool((!(al_equal(s, "t")))) &&
              (al_bool((!(al_equal(s, "_")))) && al_bool((!(al_equal(s, "nil")))))
            );
          })()
          : null
      )
      : null
  );
}

/** Shape-only refinement test for the `!`-annotation pre-pass, which has no declaration scope to consult. */
export function xaeT12RefineShapeP(texpr: unknown): boolean {
  return (
    pairp(texpr)
      ? (
        (xaeProperListLenLoop(texpr, 0n) >= 3n)
          ? (
            symbolp(head(texpr))
              ? (
                (!(head(texpr) === null))
                  ? (
                    (!al_truthy(xaeSymBangP(head(texpr))))
                      ? (
                        (!al_truthy(xaeT12RefineBadHeadP(stringDowncase(al_str(head(texpr))))))
                          ? (al_truthy(xaeT12BinderP(head(tail(texpr)))) ? xaeT12AllPairsP(tail(tail(texpr))) : null)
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
 * True when a refinement head names a non-parameterized type: an atomic builtin, a 0-arity user type, or
 * another refinement alias.  This is what tells `(i64 p (>= p 0))` apart from `(Map2 k (list v))`.
 */
export function xaeT12RefineBaseP(hd: unknown, smap: unknown, tpset: unknown): boolean {
  const s = stringDowncase(al_str(hd));
  return (
    (!tpset.has(s))
      ? al_or(
        xaeAtomicTypeSymP(hd),
        () => (() => {
          const ar = xaeLookupTdeclArity(s, smap);
          return (al_bool((!(ar === null))) && al_bool((ar === 0n)));
        })()
      )
      : null
  );
}

/** Recognizes a Wave-T12 refinement type expression `(Base b p1 ...)` in a declaration scope. */
export function xaeT12RefineP(texpr: unknown, smap: unknown, tpset: unknown): boolean {
  return (al_truthy(xaeT12RefineShapeP(texpr)) ? xaeT12RefineBaseP(head(texpr), smap, tpset) : null);
}

/** Substitutes a refinement binder throughout a predicate expression, leaving quoted data untouched. */
export function xaeT12SubstSym(e: unknown, from: string, to_2: unknown): unknown {
  if ((symbolp(e) && (!(e === null)) && al_equal(stringDowncase(al_str(e)), from))) {
    return to_2;
  } else if ((pairp(e) &&
    symbolp(head(e)) &&
    (!(head(e) === null)) &&
    al_equal(stringDowncase(al_str(head(e))), "quote"))) {
    return e;
  } else if (pairp(e)) {
    return cons(xaeT12SubstSym(head(e), from, to_2), xaeT12SubstSym(tail(e), from, to_2));
  } else {
    return e;
  }
}

/** Renames the binder of every predicate in a refinement's predicate list. */
export function xaeT12SubstPreds(ps: unknown, from: string, to_2: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else {
    return xaeT12SubstPreds(tail(ps), from, to_2, cons(xaeT12SubstSym(head(ps), from, to_2), acc));
  }
}

/**
 * Merges an expanded base into one refinement: a refined base contributes its own predicates first, renamed to
 * this binder, so a chained alias reads as the conjunction of the whole chain with the outermost clause last.
 */
export function xaeT12RefineMerge(eb: unknown, b: unknown, preds: unknown, smap: unknown, tpset: unknown): unknown {
  if (al_truthy(xaeT12RefineP(eb, smap, tpset))) {
    return cons(
      head(eb),
      cons(
        b,
        append(xaeT12SubstPreds(tail(tail(eb)), stringDowncase(al_str(head(tail(eb)))), b, null), preds)
      )
    );
  } else {
    return cons(eb, cons(b, preds));
  }
}

/**
 * Validates a refinement in a type position: its base must be a legal non-parameterized type, and at least one
 * predicate must be present (the shape test already requires each to be a pair).
 */
export function xaeT12ValidateRefine(texpr: unknown, smap: unknown, tpset: unknown, effset: unknown): unknown {
  xaeValidateTypeExpr(head(texpr), smap, tpset, effset, null, null);
  if (pairp(tail(tail(texpr)))) {
    return true;
  } else {
    return xaeRaise(("Type error: refinement " + xaeFormatSexp(texpr) + " needs at least one predicate"));
  }
}

/**
 * Module-pass check that a refinement head names a non-parameterized type, given the module rewriter's own
 * arity maps.  It is what keeps `(Pair2 k (list v))` on a two-parameter type from reading as a refinement.
 */
export function xaeT12ModRefineBaseArityP(hd: unknown, typs: unknown, aliases: unknown, modmap: unknown, tpset: unknown): boolean {
  const s = stringDowncase(al_str(hd));
  return (
    (!tpset.has(s))
      ? al_or(
        xaeAtomicTypeSymP(hd),
        () => (() => {
          const ar = xaeModLookupTypeArity(s, typs, aliases, modmap);
          return (al_bool((!(ar === null))) && al_bool((ar === 0n)));
        })()
      )
      : null
  );
}

/**
 * Same check against a module rewrite env, for the type and macro-template rewriters.  The caller gates this
 * behind the cheap shape test, so the arity maps are only built for refinement-shaped nodes.
 */
export function xaeT12ModRefineBaseP(hd: unknown, tpset: unknown, env: unknown): boolean {
  return xaeT12ModRefineBaseArityP(hd, xaeModAllTypesMap(env), al_at(env, 5n), al_at(env, 6n), tpset);
}

/**
 * Cheap pre-test before any alias expansion: only a refinement expression itself, or a symbol naming a
 * non-generic alias, can expand into a refinement.  Every other annotation is left alone so a malformed one
 * keeps reporting its own diagnostic, in its own order.
 */
export function xaeT12MaybeRefinedP(texpr: unknown, smap: unknown, tpset: unknown): boolean {
  return al_or(
    xaeT12RefineP(texpr, smap, tpset),
    () => (
      symbolp(texpr)
        ? (
          (!(texpr === null))
            ? (
              (!al_truthy(xaeSymBangP(texpr)))
                ? (
                  (!tpset.has(stringDowncase(al_str(texpr))))
                    ? (() => {
                      const arec = xaeLookupAlias(stringDowncase(al_str(texpr)), smap);
                      return (al_bool((!(arec === null))) && al_bool((al_at(arec, 0n) === null)));
                    })()
                    : null
                )
                : null
            )
            : null
        )
        : null
    )
  );
}

/** Expands a surface type and, when it refines a base type, reports (binder-name . predicates); nil otherwise. */
export function xaeT12RefineOf(texpr: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!(al_truthy(xaeT12MaybeRefinedP(texpr, smap, tpset))))) {
    return null;
  } else {
    const et = xaeExpandType(texpr, smap, tpset, new Map(), new Map());
    if (al_truthy(xaeT12RefineP(et, smap, tpset))) {
      return cons(stringDowncase(al_str(head(tail(et)))), tail(tail(et)));
    } else {
      return null;
    }
  }
}

/**
 * Refinement predicates of a type annotation rewritten onto a concrete name: a parameter, a field, `result`,
 * or a nullable `(? T)` wrapper (enforced whenever the value is non-nil).
 */
export function xaeT12PredsFor(texpr: unknown, smap: unknown, tpset: unknown, to_2: unknown): unknown {
  if ((pairp(texpr) &&
    symbolp(head(texpr)) &&
    (!(head(texpr) === null)) &&
    al_equal(stringDowncase(al_str(head(texpr))), "?") &&
    pairp(tail(texpr)) &&
    (tail(tail(texpr)) === null))) {
    const inner = xaeT12PredsFor(head(tail(texpr)), smap, tpset, to_2);
    if ((inner === null)) {
      return null;
    } else {
      return [[sym("if"), [sym("null"), to_2], true, xaeT12Conj(inner)]];
    }
  } else {
    const r = xaeT12RefineOf(texpr, smap, tpset);
    if ((r === null)) {
      return xaeT15RecRefinePreds(texpr, smap, tpset, to_2);
    } else {
      return xaeT12SubstPreds(tail(r), head(r), to_2, null);
    }
  }
}

/** Conjoins a refinement's predicates into one expression (implicit conjunction), or nil when there are none. */
export function xaeT12Conj(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if ((tail(ps) === null)) {
    return head(ps);
  } else {
    return cons(sym("and"), ps);
  }
}

/** Collects refinement predicates for every slot of a multi-value `(values T0 T1 ...)` return annotation. */
export function xaeT12ValuesRetPreds(slots: unknown, idx: bigint, smap: unknown, tpset: unknown, acc: unknown): unknown {
  if ((!pairp(slots))) {
    return reverse(acc);
  } else {
    const rsym = ((idx === 0n) ? sym("result") : stringToSymbol(("__xa_cr" + al_str(idx))));
    const ps = xaeT12PredsFor(head(slots), smap, tpset, rsym);
    return xaeT12ValuesRetPreds(tail(slots), al_wrap((idx + 1n)), smap, tpset, xaeRevAppend(ps, acc));
  }
}

/**
 * Splits a refinement return annotation (`-> Port`, `-> (? Port)`, `-> (values Port ...)`, or inline) into its
 * base type and the conjunction of its predicates over `result` / `__xa_cr<k>`; nil when unrefined.
 */
export function xaeT12RetRefine(rawret: unknown, smap: unknown, tpset: unknown): unknown {
  if ((pairp(rawret) &&
    symbolp(head(rawret)) &&
    (!(head(rawret) === null)) &&
    al_equal(stringDowncase(al_str(head(rawret))), "values") &&
    pairp(tail(rawret)))) {
    const vps = xaeT12ValuesRetPreds(tail(rawret), 0n, smap, tpset, null);
    if ((vps === null)) {
      return null;
    } else {
      return cons(rawret, xaeT12Conj(vps));
    }
  } else {
    const ps = xaeT12PredsFor(rawret, smap, tpset, sym("result"));
    if ((ps === null)) {
      return null;
    } else {
      return cons((al_truthy(xaeT12RefineP(rawret, smap, tpset)) ? head(rawret) : rawret), xaeT12Conj(ps));
    }
  }
}

/** Enforces a typed `let` / `let*` / `bind` binder's refinement predicate under `--check-contracts`. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeT12CheckTypedBinder(lhs: unknown, lenv: XaeLenv, genv: unknown, who: string): unknown {
  if ((al_truthy(xaeGenvCtr(genv)) &&
    pairp(lhs) &&
    symbolp(head(lhs)) &&
    (!(head(lhs) === null)) &&
    pairp(tail(lhs)) &&
    (tail(tail(lhs)) === null))) {
    const smap = xaeGenvStructs(genv);
    const tsent = xaeLenvFind(sym("__xa_tscope"), lenv);
    const tpset = ((tsent === null) ? new Map() : head(tail(tsent)));
    const ps = xaeT12PredsFor(head(tail(lhs)), smap, tpset, head(lhs));
    if ((ps === null)) {
      return [true, genv];
    } else {
      return xaeCheckContractList(ps, lenv, genv, who, who);
    }
  } else {
    return [true, genv];
  }
}

/** Enforces every refined typed binder of a `bind` / `mv-let` binder list under `--check-contracts`. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeT12CheckBindList(rawVars: unknown, lenv: XaeLenv, genv: unknown, who: string): unknown {
  if (((!al_truthy(xaeGenvCtr(genv))) || (!pairp(rawVars)))) {
    return [true, genv];
  } else {
    const [_ok, ng] = xaeT12CheckTypedBinder(head(rawVars), lenv, genv, who);
    return xaeT12CheckBindList(tail(rawVars), lenv, ng, who);
  }
}

/** Binds single or multi-value return slots (`result`, `__xa_cr1`, ...) into `call-lenv` for `ensures` checking. */
export function xaeT12BindEnsResults(res: unknown, callLenv: XaeLenv): XaeLenv {
  if (al_truthy(xaeMvp(res))) {
    return xaeT12BindEnsSlots(tail(res), 0n, callLenv);
  } else {
    return cons(cons(sym("result"), xaeSingle(res)), callLenv);
  }
}

/** Helper binding positional multi-value slots into `env` for `ensures` evaluation. */
export function xaeT12BindEnsSlots(vals: unknown, idx: bigint, env: XaeLenv): XaeLenv {
  if ((!pairp(vals))) {
    return env;
  } else {
    const rsym = ((idx === 0n) ? sym("result") : stringToSymbol(("__xa_cr" + al_str(idx))));
    return xaeT12BindEnsSlots(tail(vals), al_wrap((idx + 1n)), cons(cons(rsym, head(vals)), env));
  }
}

/**
 * Constructor `requires` clauses for a declaration's fields: each refined field's predicates rewritten onto that
 * field's own constructor parameter, in field order.
 */
export function xaeT12FieldReqs(rawFields: unknown, fields: unknown, smap: unknown, tpset: unknown): unknown {
  if (((!pairp(rawFields)) || (!pairp(fields)))) {
    return null;
  } else {
    return append(
      (
        (pairp(head(rawFields)) && pairp(tail(head(rawFields))))
          ? xaeT12PredsFor(head(tail(head(rawFields))), smap, tpset, head(fields))
          : null
      ),
      xaeT12FieldReqs(tail(rawFields), tail(fields), smap, tpset)
    );
  }
}

/** Per-field `requires` clauses for the generated functional updaters, rewritten onto the updater's `nv` parameter. */
export function xaeT12FieldUpdReqs(rawFields: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!pairp(rawFields))) {
    return null;
  } else {
    return cons(
      (
        (pairp(head(rawFields)) && pairp(tail(head(rawFields))))
          ? xaeT12PredsFor(head(tail(head(rawFields))), smap, tpset, sym("nv"))
          : null
      ),
      xaeT12FieldUpdReqs(tail(rawFields), smap, tpset)
    );
  }
}

/** True when a lowercase name is one of a closed union's singleton members. */
export function xaeT12MemP(s: string, mems: unknown): boolean {
  return (pairp(mems) ? (al_equal(head(mems), s) ? true : xaeT12MemP(s, tail(mems))) : null);
}

/** Members of a closed union that no `case` arm key covers, in declaration order. */
export function xaeT12Missing(mems: unknown, keys: unknown, acc: unknown): unknown {
  if ((!pairp(mems))) {
    return reverse(acc);
  } else if (al_truthy(xaeT12MemP(head(mems), keys))) {
    return xaeT12Missing(tail(mems), keys, acc);
  } else {
    return xaeT12Missing(tail(mems), keys, cons(head(mems), acc));
  }
}

/** Renders a singleton member list as the `'get | 'post` spelling used in every T12 case diagnostic. */
export function xaeT12MemsName(mems: unknown, acc: string): string {
  if ((!pairp(mems))) {
    return acc;
  } else {
    return xaeT12MemsName(tail(mems), (al_equal(acc, "") ? ("'" + head(mems)) : (acc + " | '" + head(mems))));
  }
}

/**
 * Collects the singleton member names of a closed union, or nil when any member is not a singleton (a mixed
 * union such as `(or 'ok str)` is deliberately not exhaustiveness-checked).
 */
export function xaeT12SingletonMembers(ms: unknown, acc: unknown): unknown {
  if ((!pairp(ms))) {
    return reverse(acc);
  } else if ((!al_truthy(xaeT12QuoteTypeP(head(ms))))) {
    return null;
  } else {
    const nm = xaeT12SingletonName(head(ms));
    if ((nm === null)) {
      return null;
    } else {
      return xaeT12SingletonMembers(tail(ms), cons(nm, acc));
    }
  }
}

/**
 * Static type of one annotation for the T12 audits: a declared closed singleton union (`syms`), a nullable
 * wrapper (`opt`), a container element (`cont`/`pair`), a declared struct/ADT (`nom`), or nil.
 */
export function xaeT12StaticTy(texpr: unknown, smap: unknown, tpset: unknown, noms: unknown): unknown {
  const et = xaeExpandType(texpr, smap, tpset, new Map(), new Map());
  if (al_truthy(xaeT12QuoteTypeP(et))) {
    const nm = xaeT12SingletonName(et);
    if ((nm === null)) {
      return null;
    } else {
      return cons(sym("syms"), [nm]);
    }
  } else if ((pairp(et) && symbolp(head(et)) && (!(head(et) === null)))) {
    const hd = stringDowncase(al_str(head(et)));
    if (al_equal(hd, "or")) {
      const ms = xaeT12SingletonMembers(tail(et), null);
      if ((ms === null)) {
        const nm = xaeT12UnionNom(tail(et), noms);
        if ((nm === null)) {
          return null;
        } else {
          return cons(sym("nom"), nm);
        }
      } else {
        return cons(sym("syms"), ms);
      }
    } else if ((al_equal(hd, "?") && pairp(tail(et)) && (tail(tail(et)) === null))) {
      const in_ = xaeT12StaticTy(head(tail(et)), smap, tpset, noms);
      if ((in_ === null)) {
        return null;
      } else {
        return cons(sym("opt"), in_);
      }
    } else if (((al_equal(hd, "list") || al_equal(hd, "vec") || al_equal(hd, "pvec")) && pairp(tail(et)))) {
      const el = xaeT12StaticTy(head(tail(et)), smap, tpset, noms);
      if ((el === null)) {
        return null;
      } else {
        return cons(sym("cont"), el);
      }
    } else if ((al_equal(hd, "pair") &&
      pairp(tail(et)) &&
      pairp(tail(tail(et))) &&
      (tail(tail(tail(et))) === null))) {
      const a = xaeT12StaticTy(head(tail(et)), smap, tpset, noms);
      const b = xaeT12StaticTy(nth(2n, et), smap, tpset, noms);
      if (((a === null) && (b === null))) {
        return null;
      } else {
        return cons(sym("pair"), cons(a, b));
      }
    } else {
      return null;
    }
  } else if ((symbolp(et) && (!(et === null)) && noms.has(stringDowncase(al_str(et))))) {
    return cons(sym("nom"), stringDowncase(al_str(et)));
  } else {
    return null;
  }
}

/**
 * First declared struct or ADT member of a closed union, so narrowing a union away is not a back door into a
 * struct value: the store seal fires on `(or Pt1 Pt2)` exactly as it does on `Pt1`.
 */
export function xaeT12UnionNom(ms: unknown, noms: unknown): unknown {
  if ((!pairp(ms))) {
    return null;
  } else if ((symbolp(head(ms)) && (!(head(ms) === null)) && noms.has(stringDowncase(al_str(head(ms)))))) {
    return stringDowncase(al_str(head(ms)));
  } else {
    return xaeT12UnionNom(tail(ms), noms);
  }
}

export function xaeT12CaseKeys(cls: unknown, acc: unknown, dflt: unknown): unknown {
  if ((!pairp(cls))) {
    return [reverse(acc), dflt];
  } else {
    const cl = head(cls);
    if ((!pairp(cl))) {
      return xaeT12CaseKeys(tail(cls), acc, dflt);
    } else {
      const chd = head(cl);
      if ((symbolp(chd) &&
        (!(chd === null)) &&
        al_truthy((() => {
          const s = stringDowncase(al_str(chd));
          return (al_equal(s, "else") || al_equal(s, "t"));
        })()))) {
        return xaeT12CaseKeys(tail(cls), acc, true);
      } else if (pairp(chd)) {
        return xaeT12CaseKeys(tail(cls), xaeRevAppend(chd, acc), dflt);
      } else if ((chd === null)) {
        return xaeT12CaseKeys(tail(cls), acc, dflt);
      } else {
        return xaeT12CaseKeys(tail(cls), cons(chd, acc), dflt);
      }
    }
  }
}

/**
 * Rejects the `(quote s)` key spelling: `case` datums are unevaluated, so it compares against a two-element
 * list and can never match the symbol the scrutinee holds.
 */
export function xaeT12RejectQuotedKey(k: unknown): unknown {
  const nm = xaeT12SingletonName(k);
  return xaeRaise(("Type error: case key " + xaeFormatSexp(k) + " never matches a symbol (case keys are unevaluated datums); write the bare key (" + ((nm === null) ? "sym" : nm) + ")"));
}

/**
 * Checks each `case` key of a closed singleton-union scrutinee: non-members are unreachable and repeats are
 * duplicates, whether they repeat across arms or inside one arm's key list. `open` (a catch-all over a lone
 * singleton, matching the compiler's open dispatch) skips the reachability test but still rejects quoted
 * and repeated keys.
 */
export function xaeT12ChkCaseKeys(keys: unknown, mems: unknown, seen: unknown, open: unknown): unknown {
  if ((!pairp(keys))) {
    return true;
  } else {
    const k = head(keys);
    if (al_truthy(xaeT12QuoteTypeP(k))) {
      return xaeT12RejectQuotedKey(k);
    } else if ((al_truthy(open) && (!(symbolp(k) && (!(k === null)))))) {
      return xaeT12ChkCaseKeys(tail(keys), mems, seen, open);
    } else if ((!(symbolp(k) && (!(k === null))))) {
      return xaeRaise(("Type error: unreachable case arm key " + xaeFormatSexp(k) + ": not a member of " + xaeT12MemsName(mems, "")));
    } else if (seen.has(stringDowncase(al_str(k)))) {
      return xaeRaise(("Type error: duplicate case arm key '" + stringDowncase(al_str(k))));
    } else if (((!al_truthy(open)) && (!(al_truthy(xaeT12MemP(stringDowncase(al_str(k)), mems)))))) {
      return xaeRaise(("Type error: unreachable case arm key '" + stringDowncase(al_str(k)) + ": not a member of " + xaeT12MemsName(mems, "")));
    } else {
      return xaeT12ChkCaseKeys(tail(keys), mems, mapPut(seen, stringDowncase(al_str(k)), true), open);
    }
  }
}

/** Lowercase names of the collected `case` keys, for the coverage comparison against the union's members. */
export function xaeT12KeyNames(keys: unknown, acc: unknown): unknown {
  if ((!pairp(keys))) {
    return reverse(acc);
  } else {
    return xaeT12KeyNames(tail(keys), cons(stringDowncase(al_str(head(keys))), acc));
  }
}

/**
 * Full static audit of one `case` over a closed singleton union: key legality, then coverage when no default arm
 * absorbs the remaining members. Declared 2+ member unions (`inf` = nil) keep reachability under a catch-all,
 * while narrowed/inferred unions (`inf` = t) and lone singletons get the open scan.
 */
export function xaeT12ChkCaseArms(mems: unknown, cls: unknown, inf: boolean): unknown {
  const [keys, dflt] = xaeT12CaseKeys(cls, null, null);
  xaeT12ChkCaseKeys(keys, mems, new Map(), (al_truthy(dflt) ? (al_truthy(inf) ? inf : al_bool((!pairp(tail(mems))))) : null));
  if (al_truthy(dflt)) {
    return true;
  } else {
    const miss = xaeT12Missing(mems, xaeT12KeyNames(keys, null), null);
    if ((miss === null)) {
      return true;
    } else {
      return xaeRaise(("Type error: non-exhaustive case over " + xaeT12MemsName(mems, "") + ": missing " + xaeT12MemsName(miss, "")));
    }
  }
}

/** Looks up the audited static type a name carries in the current scope, or nil for anything untracked. */
export function xaeT12EnvTy(x: unknown, env: unknown): unknown {
  if ((symbolp(x) && (!(x === null)))) {
    return (env.get(stringDowncase(al_str(x))) ?? null);
  } else {
    return null;
  }
}

/** Drops one member name from a closed singleton member list. */
export function xaeT12DropMem(nm: string, mems: unknown, acc: unknown): unknown {
  if ((!pairp(mems))) {
    return reverse(acc);
  } else if (al_equal(head(mems), nm)) {
    return xaeT12DropMem(nm, tail(mems), acc);
  } else {
    return xaeT12DropMem(nm, tail(mems), cons(head(mems), acc));
  }
}

/** Extracts `(var-key . sym-name)` from an `(eq x 's)` / `(equal 's x)` test, else nil. */
export function xaeT12EqPair(args: unknown): unknown {
  if ((!(pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null)))) {
    return null;
  } else {
    const a = head(args);
    const b = head(tail(args));
    const an = (al_truthy(xaeT12QuoteTypeP(a)) ? xaeT12SingletonName(a) : null);
    const bn = (al_truthy(xaeT12QuoteTypeP(b)) ? xaeT12SingletonName(b) : null);
    if (((an === null) && (!(bn === null)) && symbolp(a) && (!(a === null)))) {
      return cons(stringDowncase(al_str(a)), bn);
    } else if (((bn === null) && (!(an === null)) && symbolp(b) && (!(b === null)))) {
      return cons(stringDowncase(al_str(b)), an);
    } else {
      return null;
    }
  }
}

/** Narrows a closed singleton union (or optional wrapper around one) under an equality test and branch polarity. */
export function xaeT12NarrowSymTy(ty: unknown, nm: string, pol: boolean): unknown {
  if ((!pairp(ty))) {
    return ty;
  } else if (al_eq(head(ty), sym("opt"))) {
    const in_ = xaeT12NarrowSymTy(tail(ty), nm, pol);
    if (al_truthy(pol)) {
      return in_;
    } else if ((in_ === null)) {
      return null;
    } else {
      return cons(sym("opt"), in_);
    }
  } else if ((al_eq(head(ty), sym("syms")) || al_eq(head(ty), sym("syms-inf")))) {
    const ms = tail(ty);
    if (al_truthy(pol)) {
      if (al_truthy(xaeT12MemP(nm, ms))) {
        return cons(sym("syms-inf"), [nm]);
      } else {
        return ty;
      }
    } else {
      const rest = xaeT12DropMem(nm, ms, null);
      if ((rest === null)) {
        return ty;
      } else {
        return cons(sym("syms-inf"), rest);
      }
    }
  } else {
    return ty;
  }
}

/** Applies flow-sensitive narrowing for unshadowed `if` / `cond` / `and` / `or` / `not` / `null` / `eq` / `equal` to `env`. */
export function xaeT12NarrowEnv(condE: unknown, pol: boolean, env: unknown): unknown {
  if ((symbolp(condE) && (!(condE === null)))) {
    const k = stringDowncase(al_str(condE));
    const ty = (env.get(k) ?? null);
    if ((al_truthy(pol) && pairp(ty) && al_eq(head(ty), sym("opt")))) {
      return mapPut(env, k, tail(ty));
    } else {
      return env;
    }
  } else if ((!(pairp(condE) && symbolp(head(condE)) && (!(head(condE) === null))))) {
    return env;
  } else {
    const hn = stringDowncase(al_str(head(condE)));
    const args = tail(condE);
    if (env.has(hn)) {
      return env;
    } else if ((al_equal(hn, "not") && pairp(args) && (tail(tail(condE)) === null))) {
      return xaeT12NarrowEnv(head(args), al_bool((!al_truthy(pol))), env);
    } else if ((al_equal(hn, "and") && al_truthy(pol))) {
      return xaeT12NarrowList(args, true, env);
    } else if ((al_equal(hn, "or") && (!al_truthy(pol)))) {
      return xaeT12NarrowList(args, null, env);
    } else if ((al_equal(hn, "null") &&
      pairp(args) &&
      (tail(args) === null) &&
      symbolp(head(args)) &&
      (!(head(args) === null)))) {
      const k = stringDowncase(al_str(head(args)));
      const ty = (env.get(k) ?? null);
      if (((!al_truthy(pol)) && pairp(ty) && al_eq(head(ty), sym("opt")))) {
        return mapPut(env, k, tail(ty));
      } else {
        return env;
      }
    } else if ((al_equal(hn, "eq") || al_equal(hn, "equal"))) {
      const pr = xaeT12EqPair(args);
      if ((pr === null)) {
        return env;
      } else {
        const ty = (env.get(head(pr)) ?? null);
        if ((ty === null)) {
          return env;
        } else {
          return mapPut(env, head(pr), xaeT12NarrowSymTy(ty, tail(pr), pol));
        }
      }
    } else {
      return env;
    }
  }
}

/** Folds `xae-t12-narrow-env` across a conjunction or negated disjunction of tests. */
export function xaeT12NarrowList(cs: unknown, pol: boolean, env: unknown): unknown {
  if ((!pairp(cs))) {
    return env;
  } else {
    return xaeT12NarrowList(tail(cs), pol, xaeT12NarrowEnv(head(cs), pol, env));
  }
}

/** Finds the parameter index whose raw type equals generic type parameter `tp`, or -1. */
export function xaeT12FindTparamIdx(ptys: unknown, tp: string, idx: bigint): bigint {
  if ((!pairp(ptys))) {
    return -1n;
  } else if ((symbolp(head(ptys)) &&
    (!(head(ptys) === null)) &&
    al_equal(stringDowncase(al_str(head(ptys))), tp))) {
    return idx;
  } else {
    return xaeT12FindTparamIdx(tail(ptys), tp, al_wrap((idx + 1n)));
  }
}

/**
 * Resolves the audited static type of a scrutinee expression: a local variable, unshadowed container read,
 * or unshadowed annotated/generic call.
 */
export function xaeT12ExprTy(e: unknown, env: unknown, fsigs: unknown, smap: unknown, noms: unknown): unknown {
  if ((symbolp(e) && (!(e === null)))) {
    return (env.get(stringDowncase(al_str(e))) ?? null);
  } else if ((!(pairp(e) && symbolp(head(e)) && (!(head(e) === null))))) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(e)));
    const args = tail(e);
    if (env.has(hn)) {
      return null;
    } else if ((al_equal(hn, "car") && pairp(args) && (tail(args) === null))) {
      const ct = xaeT12ExprTy(head(args), env, fsigs, smap, noms);
      if ((pairp(ct) && al_eq(head(ct), sym("cont")))) {
        return tail(ct);
      } else if ((pairp(ct) && al_eq(head(ct), sym("pair")))) {
        return head(tail(ct));
      } else {
        return null;
      }
    } else if ((al_equal(hn, "cdr") && pairp(args) && (tail(args) === null))) {
      const ct = xaeT12ExprTy(head(args), env, fsigs, smap, noms);
      if ((pairp(ct) && al_eq(head(ct), sym("pair")))) {
        return tail(tail(ct));
      } else {
        return null;
      }
    } else if (((al_equal(hn, "vec-ref") || al_equal(hn, "pvec-ref") || al_equal(hn, "at")) && pairp(args))) {
      const ct = xaeT12ExprTy(head(args), env, fsigs, smap, noms);
      if ((pairp(ct) && al_eq(head(ct), sym("cont")))) {
        return tail(ct);
      } else {
        return null;
      }
    } else if ((al_equal(hn, "nth") && pairp(args) && pairp(tail(args)))) {
      const ct = xaeT12ExprTy(head(tail(args)), env, fsigs, smap, noms);
      if ((pairp(ct) && al_eq(head(ct), sym("cont")))) {
        return tail(ct);
      } else {
        return null;
      }
    } else if (fsigs.has(hn)) {
      const sig = (fsigs.get(hn) ?? null);
      const tpset = al_at(sig, 0n);
      const ptys = al_at(sig, 1n);
      const rty = al_at(sig, 2n);
      if ((rty === null)) {
        return null;
      } else if ((symbolp(rty) && tpset.has(stringDowncase(al_str(rty))))) {
        const ix = xaeT12FindTparamIdx(ptys, stringDowncase(al_str(rty)), 0n);
        if (((ix >= 0n) && (ix < xaeProperListLenLoop(args, 0n)))) {
          return xaeT12ExprTy(nth(ix, args), env, fsigs, smap, noms);
        } else {
          return null;
        }
      } else {
        return xaeT12StaticTy(rty, smap, tpset, noms);
      }
    } else {
      return null;
    }
  }
}

/** Collects raw parameter/return types of top-level function definitions for call-return auditing. */
export function xaeT12CollectFsigs(forms: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    if ((!(pairp(f) && symbolp(head(f)) && (!(head(f) === null))))) {
      return xaeT12CollectFsigs(tail(forms), acc);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if (((al_equal(hn, "progn") || al_equal(hn, "module")) && al_truthy(xaeProperListP(f)))) {
        return xaeT12CollectFsigs(tail(forms), xaeT12CollectFsigs(tail(f), acc));
      } else if ((al_equal(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0n) >= 3n))) {
        return xaeT12CollectFsigs(tail(forms), xaeT12CollectFsigs([nth(2n, f)], acc));
      } else if (((al_equal(hn, "def") ||
          al_equal(hn, "def-") ||
          al_equal(hn, "defun") ||
          al_equal(hn, "defun-local")) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))))) {
        const hinfo = xaeParseFnHdr(head(tail(f)));
        const fnm = stringDowncase(al_str(al_at(hinfo, 0n)));
        const tpset = al_at(hinfo, 2n);
        const ptys = xaeT12RawParamTys(nth(2n, f), null);
        const rest = tail(tail(tail(f)));
        const rty = (
          (pairp(rest) &&
            symbolp(head(rest)) &&
            al_equal(stringDowncase(al_str(head(rest))), "->") &&
            pairp(tail(rest)))
            ? head(tail(rest))
            : null
        );
        return xaeT12CollectFsigs(tail(forms), mapPut(acc, fnm, [tpset, ptys, rty]));
      } else {
        return xaeT12CollectFsigs(tail(forms), acc);
      }
    }
  }
}

/** Extracts raw parameter type expressions (nil for untyped params) in positional order. */
export function xaeT12RawParamTys(ps: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xaeT12RawParamTys(tail(ps), cons(((pairp(p) && pairp(tail(p))) ? head(tail(p)) : null), acc));
  }
}

/** Walks a list of expressions for the T12 static audits. */
export function xaeT12WalkList(xs: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if (pairp(xs)) {
    xaeT12Walk(head(xs), env, noms, smap, fsigs);
    return xaeT12WalkList(tail(xs), env, noms, smap, fsigs);
  } else {
    return true;
  }
}

/** Records one typed binder's audited static type, forgetting any outer name it shadows. */
export function xaeT12BindOne(p: unknown, env: unknown, noms: unknown, smap: unknown, tpset: unknown): unknown {
  if ((symbolp(p) && (!(p === null)))) {
    return mapPut(env, stringDowncase(al_str(p)), null);
  } else if ((pairp(p) && symbolp(head(p)) && (!(head(p) === null)) && pairp(tail(p)))) {
    return mapPut(env, stringDowncase(al_str(head(p))), xaeT12StaticTy(head(tail(p)), smap, tpset, noms));
  } else {
    return env;
  }
}

/** Extends a scope with every binder of a parameter or binder list, typed entries included. */
export function xaeT12BindParams(ps: unknown, env: unknown, noms: unknown, smap: unknown, tpset: unknown): unknown {
  if ((!pairp(ps))) {
    return env;
  } else {
    return xaeT12BindParams(tail(ps), xaeT12BindOne(head(ps), env, noms, smap, tpset), noms, smap, tpset);
  }
}

/** Audits a `def`/`def-`/`defun`/`defun-local` body under a scope built from its typed parameters. */
export function xaeT12WalkDef(args: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if (((!pairp(args)) || (!pairp(tail(args))))) {
    return true;
  } else {
    const hinfo = xaeParseFnHdr(head(args));
    const tpset = al_at(hinfo, 2n);
    return xaeT12WalkList(tail(tail(args)), xaeT12BindParams(head(tail(args)), env, noms, smap, tpset), noms, smap, fsigs);
  }
}

/** Audits a `lambda` body under a scope extended with its own binders. */
export function xaeT12WalkLambda(args: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(args))) {
    return true;
  } else {
    return xaeT12WalkList(tail(args), xaeT12BindParams(head(args), env, noms, smap, new Map()), noms, smap, fsigs);
  }
}

/** Audits `let` / `let*` / `par-let`: sequential scope for `let*`, parallel scope for `let`/`par-let`. */
export function xaeT12WalkLet(hn: unknown, args: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(args))) {
    return true;
  } else if (al_equal(hn, "let*")) {
    return xaeT12WalkLetstarBnds(head(args), tail(args), env, noms, smap, fsigs);
  } else {
    xaeT12WalkBndInits(head(args), env, noms, smap, fsigs);
    return xaeT12WalkList(tail(args), xaeT12BindBnds(head(args), env, noms, smap), noms, smap, fsigs);
  }
}

/** Walks `let*` bindings sequentially so each binding's static type is visible to later initializers. */
export function xaeT12WalkLetstarBnds(bnds: unknown, body: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(bnds))) {
    return xaeT12WalkList(body, env, noms, smap, fsigs);
  } else {
    const b = head(bnds);
    if (pairp(b)) {
      xaeT12WalkList(tail(b), env, noms, smap, fsigs);
    } else {
      true;
    }
    return xaeT12WalkLetstarBnds(tail(bnds), body, (pairp(b) ? xaeT12BindOne(head(b), env, noms, smap, new Map()) : env), noms, smap, fsigs);
  }
}

/** Walks the initializer expressions of a binding list. */
export function xaeT12WalkBndInits(bnds: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(bnds))) {
    return true;
  } else {
    if (pairp(head(bnds))) {
      xaeT12WalkList(tail(head(bnds)), env, noms, smap, fsigs);
    } else {
      true;
    }
    return xaeT12WalkBndInits(tail(bnds), env, noms, smap, fsigs);
  }
}

/** Extends a scope with every binding-list left-hand side, typed `(x T)` forms included. */
export function xaeT12BindBnds(bnds: unknown, env: unknown, noms: unknown, smap: unknown): unknown {
  if ((!pairp(bnds))) {
    return env;
  } else {
    return xaeT12BindBnds(tail(bnds), (pairp(head(bnds)) ? xaeT12BindOne(head(head(bnds)), env, noms, smap, new Map()) : env), noms, smap);
  }
}

/** Audits `bind` / `mv-let`: the producer in the outer scope, the body under the extended one. */
export function xaeT12WalkBind(args: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if (((!pairp(args)) || (!pairp(tail(args))))) {
    return true;
  } else {
    xaeT12Walk(head(tail(args)), env, noms, smap, fsigs);
    return xaeT12WalkList(tail(tail(args)), xaeT12BindParams(head(args), env, noms, smap, new Map()), noms, smap, fsigs);
  }
}

/**
 * Walks only the bodies of clause lists whose binders this audit does not model, with a cleared scope so a
 * pattern variable can never be mistaken for an outer binding.
 */
export function xaeT12WalkClBodies(cls: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown, clear: boolean): unknown {
  if ((!pairp(cls))) {
    return true;
  } else {
    if (pairp(head(cls))) {
      xaeT12WalkList(tail(head(cls)), (al_truthy(clear) ? new Map() : env), noms, smap, fsigs);
    } else {
      true;
    }
    return xaeT12WalkClBodies(tail(cls), env, noms, smap, fsigs, clear);
  }
}

/** Audits `if` with flow-sensitive narrowing on the true and false branches. */
export function xaeT12WalkIf(args: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(args))) {
    return true;
  } else {
    const c = head(args);
    xaeT12Walk(c, env, noms, smap, fsigs);
    if (pairp(tail(args))) {
      xaeT12Walk(head(tail(args)), xaeT12NarrowEnv(c, true, env), noms, smap, fsigs);
    } else {
      true;
    }
    if (pairp(tail(tail(args)))) {
      return xaeT12Walk(nth(2n, args), xaeT12NarrowEnv(c, null, env), noms, smap, fsigs);
    } else {
      return true;
    }
  }
}

/** Audits `cond` clauses sequentially, propagating negated test narrowings to subsequent arms. */
export function xaeT12WalkCond(cls: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(cls))) {
    return true;
  } else {
    const cl = head(cls);
    if ((!pairp(cl))) {
      return xaeT12WalkCond(tail(cls), env, noms, smap, fsigs);
    } else {
      const test = head(cl);
      xaeT12Walk(test, env, noms, smap, fsigs);
      xaeT12WalkList(tail(cl), xaeT12NarrowEnv(test, true, env), noms, smap, fsigs);
      return xaeT12WalkCond(tail(cls), xaeT12NarrowEnv(test, null, env), noms, smap, fsigs);
    }
  }
}

/**
 * Audits one `case`: its scrutinee, the arm keys when the scrutinee has a closed singleton-union type, and
 * every arm body.
 */
export function xaeT12WalkCase(args: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(args))) {
    return true;
  } else {
    const ty = xaeT12ExprTy(head(args), env, fsigs, smap, noms);
    xaeT12Walk(head(args), env, noms, smap, fsigs);
    if ((pairp(ty) && al_eq(head(ty), sym("syms")))) {
      xaeT12ChkCaseArms(tail(ty), tail(args), null);
    } else if ((pairp(ty) && al_eq(head(ty), sym("syms-inf")))) {
      xaeT12ChkCaseArms(tail(ty), tail(args), true);
    } else {
      true;
    }
    return xaeT12WalkClBodies(tail(args), env, noms, smap, fsigs, null);
  }
}

/**
 * Statically rejects `(vec-set s i v)` / `(put s i v)` on a value whose static type is a declared struct or
 * ADT (a closed union with such a member included): structs are vectors at run time, so the write would reach
 * a field slot past its declared type and its invariant.  The seal is unconditional, matching the compiler,
 * `alien-verify` and `alien-lean`.
 */
export function xaeT12WalkStore(op: unknown, args: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  const ty = (pairp(args) ? xaeT12EnvTy(head(args), env) : null);
  if ((pairp(ty) && al_eq(head(ty), sym("nom")))) {
    xaeRaise(("Type error: " + (op + (" on a value of struct or ADT type " + (tail(ty) + " is not allowed (it would bypass that type's declared field invariants)")))));
  } else {
    true;
  }
  return xaeT12WalkList(args, env, noms, smap, fsigs);
}

/** Audits short-circuit `and` / `or` operands sequentially, propagating truthy or falsy narrowings forward. */
export function xaeT12WalkSc(args: unknown, pol: boolean, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(args))) {
    return true;
  } else {
    xaeT12Walk(head(args), env, noms, smap, fsigs);
    return xaeT12WalkSc(tail(args), pol, xaeT12NarrowEnv(head(args), pol, env), noms, smap, fsigs);
  }
}

/**
 * Walks one expression for the Wave-T12 static audits, threading the scope of names whose static type is a
 * closed singleton union or a declared struct/ADT.
 */
export function xaeT12Walk(e: unknown, env: unknown, noms: unknown, smap: unknown, fsigs: unknown): unknown {
  if ((!pairp(e))) {
    return true;
  } else if ((!(symbolp(head(e)) && (!(head(e) === null))))) {
    return xaeT12WalkList(e, env, noms, smap, fsigs);
  } else {
    const hn = stringDowncase(al_str(head(e)));
    const args = tail(e);
    if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, "quasiquote"))) {
      return true;
    } else if (al_equal(hn, "pack-dyn")) {
      if ((pairp(args) && pairp(tail(args)))) {
        return xaeT12Walk(head(tail(args)), env, noms, smap, fsigs);
      } else {
        return true;
      }
    } else if ((al_equal(hn, "def") ||
      al_equal(hn, "def-") ||
      al_equal(hn, "defun") ||
      al_equal(hn, "defun-local"))) {
      return xaeT12WalkDef(args, env, noms, smap, fsigs);
    } else if (al_equal(hn, "lambda")) {
      return xaeT12WalkLambda(args, env, noms, smap, fsigs);
    } else if ((al_equal(hn, "let") || al_equal(hn, "let*") || al_equal(hn, "par-let"))) {
      return xaeT12WalkLet(hn, args, env, noms, smap, fsigs);
    } else if ((al_equal(hn, "bind") || al_equal(hn, "mv-let"))) {
      return xaeT12WalkBind(args, env, noms, smap, fsigs);
    } else if (al_equal(hn, "if")) {
      return xaeT12WalkIf(args, env, noms, smap, fsigs);
    } else if (al_equal(hn, "cond")) {
      return xaeT12WalkCond(args, env, noms, smap, fsigs);
    } else if ((al_equal(hn, "and") && (!env.has("and")))) {
      return xaeT12WalkSc(args, true, env, noms, smap, fsigs);
    } else if ((al_equal(hn, "or") && (!env.has("or")))) {
      return xaeT12WalkSc(args, null, env, noms, smap, fsigs);
    } else if (al_equal(hn, "case")) {
      return xaeT12WalkCase(args, env, noms, smap, fsigs);
    } else if (al_equal(hn, "vec-set")) {
      return xaeT12WalkStore("vec-set", args, env, noms, smap, fsigs);
    } else if (al_equal(hn, "put")) {
      return xaeT12WalkStore("put", args, env, noms, smap, fsigs);
    } else if (al_equal(hn, "match")) {
      if (pairp(args)) {
        xaeT12Walk(head(args), env, noms, smap, fsigs);
      } else {
        true;
      }
      return xaeT12WalkClBodies(tail(args), env, noms, smap, fsigs, true);
    } else if (al_equal(hn, "recv-match")) {
      return xaeT12WalkClBodies(args, env, noms, smap, fsigs, true);
    } else if ((al_equal(hn, "struct") ||
      al_equal(hn, "defstruct") ||
      al_equal(hn, "data") ||
      al_equal(hn, "type") ||
      al_equal(hn, "trait") ||
      al_equal(hn, "export") ||
      al_equal(hn, "import") ||
      al_equal(hn, "defmacro"))) {
      return true;
    } else {
      return xaeT12WalkList(args, env, noms, smap, fsigs);
    }
  }
}

/**
 * True when one field spec declares a refinement invariant, descending through grouped field lists and `data`
 * variant specs.
 */
export function xaeT12FieldRefinedP(sp: unknown, smap: unknown): unknown {
  if ((!pairp(sp))) {
    return null;
  } else if ((symbolp(head(sp)) && (!(head(sp) === null)) && pairp(tail(sp)) && (tail(tail(sp)) === null))) {
    return al_bool((!(xaeT12RefineOf(head(tail(sp)), smap, new Map()) === null)));
  } else {
    return xaeT12AnyRefinedFieldP(sp, smap);
  }
}

/** True when any element of a field or variant list declares a refinement invariant. */
export function xaeT12AnyRefinedFieldP(xs: unknown, smap: unknown): boolean {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xaeT12FieldRefinedP(head(xs), smap))) {
    return true;
  } else {
    return xaeT12AnyRefinedFieldP(tail(xs), smap);
  }
}

/**
 * Collects the lowercase names of every declared struct and ADT: the Wave-T12 struct-write seal is
 * unconditional, so a `vec-set` into any value whose static type is a declared `struct` or `data` type is
 * rejected here exactly as the compiler, `alien-verify` and `alien-lean` reject it, whether or not the
 * declaration carries a refinement field invariant.
 */
export function xaeT12CollectNoms(forms: unknown, acc: unknown, smap: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    if ((!(pairp(f) && symbolp(head(f)) && (!(head(f) === null))))) {
      return xaeT12CollectNoms(tail(forms), acc, smap);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if (((al_equal(hn, "progn") || al_equal(hn, "module")) && al_truthy(xaeProperListP(f)))) {
        return xaeT12CollectNoms(tail(forms), xaeT12CollectNoms(tail(f), acc, smap), smap);
      } else if ((al_equal(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0n) >= 3n))) {
        return xaeT12CollectNoms(tail(forms), xaeT12CollectNoms([nth(2n, f)], acc, smap), smap);
      } else if (((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data")) &&
        pairp(tail(f)))) {
        return xaeT12CollectNoms(tail(forms), xaeT12AddNom(head(tail(f)), acc), smap);
      } else {
        return xaeT12CollectNoms(tail(forms), acc, smap);
      }
    }
  }
}

/** Records one declaration header's lowercase type name, accepting both plain and generic `(Name T ...)` headers. */
export function xaeT12AddNom(hdr: unknown, acc: unknown): unknown {
  if ((symbolp(hdr) && (!(hdr === null)))) {
    return mapPut(acc, stringDowncase(al_str(hdr)), true);
  } else if ((pairp(hdr) && symbolp(head(hdr)) && (!(head(hdr) === null)))) {
    return mapPut(acc, stringDowncase(al_str(head(hdr))), true);
  } else {
    return acc;
  }
}

/**
 * Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
 * the check never turns a pathological but legal predicate into an evaluation error.  Mirrors
 * `xa-ref-fv-lim` in `src/xa_comp_refine.aln`.
 */
export function xaeT12FvLim(): unknown {
  return 2048n;
}

/** Binding special forms the free-variable scan models exactly. */
export function xaeT12FvBinderHeadP(s: string): boolean {
  return (al_equal(s, "let") || (al_equal(s, "let*") || al_equal(s, "lambda")));
}

/**
 * Binding forms the scan does not model; meeting one makes the whole predicate pass unchecked rather than
 * risk rejecting a name those forms bind.
 */
export function xaeT12FvOpaqueHeadP(s: string): boolean {
  return (
    al_equal(s, "bind") ||
    (
      al_equal(s, "mv-let") ||
      (
        al_equal(s, "match") ||
        (
          al_equal(s, "recv-match") ||
          (
            al_equal(s, "par-let") ||
            (
              al_equal(s, "with-arena") ||
              (al_equal(s, "case") || (al_equal(s, "quote") || al_equal(s, "for")))
            )
          )
        )
      )
    )
  );
}

/** Names that are values in their own right rather than references: `t`, `nil`, `_`, a keyword, an effect token. */
export function xaeT12FvLiteralSymP(x: unknown): boolean {
  return (
    (x === null)
      ? true
      : (
        al_eq(x, true)
          ? true
          : (() => {
            const s = stringDowncase(al_str(x));
            return (
              al_equal(s, "t") ||
              (
                al_equal(s, "nil") ||
                (
                  al_equal(s, "_") ||
                  (
                    al_bool((al_len(s) > 0n)) &&
                    (al_bool((al_at(s, 0n) === 58n)) || al_bool((al_at(s, 0n) === 33n)))
                  )
                )
              )
            );
          })()
      )
  );
}

/** Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`). */
export function xaeT12FvBndName(b: unknown): unknown {
  if (symbolp(b)) {
    return b;
  } else if ((!pairp(b))) {
    return null;
  } else if (symbolp(head(b))) {
    return head(b);
  } else if ((pairp(head(b)) && symbolp(head(head(b))))) {
    return head(head(b));
  } else {
    return null;
  }
}

/** Adds every name a binding or parameter list introduces to the scope map. */
export function xaeT12FvAddNames(bs: unknown, sc: unknown): unknown {
  if ((!pairp(bs))) {
    return sc;
  } else {
    const nm = xaeT12FvBndName(head(bs));
    return xaeT12FvAddNames(tail(bs), ((symbolp(nm) && (!(nm === null))) ? mapPut(sc, stringDowncase(al_str(nm)), true) : sc));
  }
}

/** Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`. */
export function xaeT12FvPushInits(bs: unknown, sc: unknown, stk: unknown): unknown {
  if ((!pairp(bs))) {
    return stk;
  } else {
    const b = head(bs);
    return xaeT12FvPushInits(tail(bs), sc, ((pairp(b) && pairp(tail(b))) ? cons(cons(nth(1n, b), sc), stk) : stk));
  }
}

/** Pushes every form of a body list onto the scan worklist under scope `sc`. */
export function xaeT12FvPushBody(es: unknown, sc: unknown, stk: unknown): unknown {
  if ((!pairp(es))) {
    return stk;
  } else {
    return xaeT12FvPushBody(tail(es), sc, cons(cons(head(es), sc), stk));
  }
}

/**
 * Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
 * tokens are types rather than expressions.
 */
export function xaeT12FvLamBody(e: unknown): unknown {
  const rest = tail(tail(e));
  if ((pairp(rest) &&
    symbolp(head(rest)) &&
    (!(head(rest) === null)) &&
    al_equal(stringDowncase(al_str(head(rest))), "->"))) {
    return tail(tail(rest));
  } else {
    return rest;
  }
}

/**
 * Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
 * inside the predicate and a call head (a function name) may appear.  A refined alias is expanded at every
 * use site, so a free name would silently capture whatever the use site happens to bind under that name
 * (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
 */
export function xaeT12FvScan(stk: unknown, bsym: unknown, ctx: string, n: bigint): unknown {
  if ((!pairp(stk))) {
    return true;
  } else if ((n > xaeT12FvLim())) {
    return true;
  } else {
    const it = head(stk);
    const e = head(it);
    const sc = tail(it);
    const rem = tail(stk);
    if (al_truthy(xaeT12FvLiteralSymP(e))) {
      return xaeT12FvScan(rem, bsym, ctx, al_wrap((n + 1n)));
    } else if (symbolp(e)) {
      if ((al_equal(stringDowncase(al_str(e)), stringDowncase(al_str(bsym))) ||
        sc.has(stringDowncase(al_str(e))))) {
        return xaeT12FvScan(rem, bsym, ctx, al_wrap((n + 1n)));
      } else {
        return xaeRaise(("Type error: refinement predicate in " + (ctx + (" references free variable " + (al_str(e) + ("; only the binder " + (al_str(bsym) + " and function names may appear")))))));
      }
    } else if ((!pairp(e))) {
      return xaeT12FvScan(rem, bsym, ctx, al_wrap((n + 1n)));
    } else if ((!al_truthy(xaeProperListP(e)))) {
      return xaeT12FvScan(rem, bsym, ctx, al_wrap((n + 1n)));
    } else if ((!symbolp(head(e)))) {
      return xaeT12FvScan(xaeT12FvPushBody(e, sc, rem), bsym, ctx, al_wrap((n + 1n)));
    } else if (al_truthy(xaeT12FvOpaqueHeadP(stringDowncase(al_str(head(e)))))) {
      return true;
    } else if (al_truthy(xaeT12FvBinderHeadP(stringDowncase(al_str(head(e)))))) {
      const hs = stringDowncase(al_str(head(e)));
      const bs = nth(1n, e);
      const nsc = xaeT12FvAddNames(bs, sc);
      if (al_equal(hs, "lambda")) {
        return xaeT12FvScan(xaeT12FvPushBody(xaeT12FvLamBody(e), nsc, rem), bsym, ctx, al_wrap((n + 1n)));
      } else {
        return xaeT12FvScan(xaeT12FvPushInits(bs, (al_equal(hs, "let") ? sc : nsc), xaeT12FvPushBody(tail(tail(e)), nsc, rem)), bsym, ctx, al_wrap((n + 1n)));
      }
    } else {
      return xaeT12FvScan(xaeT12FvPushBody(tail(e), sc, rem), bsym, ctx, al_wrap((n + 1n)));
    }
  }
}

/** Runs the free-variable check over every predicate of one refined alias. */
export function xaeT12FvChkPreds(ps: unknown, bsym: unknown, ctx: string): unknown {
  if ((!pairp(ps))) {
    return true;
  } else {
    const _r = xaeT12FvScan([cons(head(ps), new Map())], bsym, ctx, 0n);
    return xaeT12FvChkPreds(tail(ps), bsym, ctx);
  }
}

/**
 * Checks one `(type Name Target)` form: a refined target may only constrain its own binder, so a predicate
 * naming anything else is rejected before the alias can capture it at a use site, and a predicate that names
 * a refined alias (its own or another's) is refused rather than re-entering the alias being expanded.
 */
export function xaeT12ChkAliasFv(f: unknown, smap: unknown, rtab: unknown): unknown {
  if ((!(pairp(f) && (xaeProperListLenLoop(f, 0n) === 3n) && al_truthy(xaeT12RefineShapeP(nth(2n, f)))))) {
    return true;
  } else {
    const tgt = nth(2n, f);
    const hdr = nth(1n, f);
    const nm = ((symbolp(hdr) && (!(hdr === null))) ? stringDowncase(al_str(hdr)) : ((pairp(hdr) && symbolp(head(hdr)) && (!(head(hdr) === null))) ? stringDowncase(al_str(head(hdr))) : ""));
    const tpset = (
      (pairp(hdr) && al_truthy(xaeProperListP(hdr)))
        ? xaeTparamSet(tail(hdr), new Map())
        : new Map()
    );
    if ((!(al_truthy(xaeT12RefineBaseP(head(tgt), smap, tpset))))) {
      return true;
    } else {
      const hit = xaeT12NamesAlias(tail(tail(tgt)), rtab, stringDowncase(al_str(head(tail(tgt)))));
      if ((hit === null)) {
        return xaeT12FvChkPreds(tail(tail(tgt)), head(tail(tgt)), ("type " + nm));
      } else {
        return xaeRaise(("Type error: refinement predicate of " + (nm + (" may not name the refined type alias " + hit))));
      }
    }
  }
}

/**
 * First refined-alias name mentioned anywhere inside a predicate, in a value or a type position alike; such a
 * predicate would re-enter the alias being expanded, so it fails closed instead of growing without bound.
 * The refinement's own binder is exempt: it is a local binding that may legally share an alias's spelling.
 */
export function xaeT12NamesAlias(e: unknown, rtab: unknown, bnd: string): unknown {
  if ((symbolp(e) &&
    (!(e === null)) &&
    (!(al_equal(stringDowncase(al_str(e)), bnd))) &&
    rtab.has(stringDowncase(al_str(e))))) {
    return stringDowncase(al_str(e));
  } else if ((!pairp(e))) {
    return null;
  } else {
    const hd = xaeT12NamesAlias(head(e), rtab, bnd);
    if ((hd === null)) {
      return xaeT12NamesAlias(tail(e), rtab, bnd);
    } else {
      return hd;
    }
  }
}

/**
 * Collects the lowercase name of every refined `(type Name (Base b pred ...))` alias in a program, so the
 * self-reference check knows which names re-enter a refinement.
 */
export function xaeT12CollectRefAliases(forms: unknown, smap: unknown, acc: unknown): unknown {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    if ((!(pairp(f) && symbolp(head(f)) && (!(head(f) === null))))) {
      return xaeT12CollectRefAliases(tail(forms), smap, acc);
    } else {
      const hn = stringDowncase(al_str(head(f)));
      if (((al_equal(hn, "progn") || al_equal(hn, "module")) && al_truthy(xaeProperListP(f)))) {
        return xaeT12CollectRefAliases(tail(forms), smap, xaeT12CollectRefAliases(tail(f), smap, acc));
      } else if ((al_equal(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0n) >= 3n))) {
        return xaeT12CollectRefAliases(tail(forms), smap, xaeT12CollectRefAliases([nth(2n, f)], smap, acc));
      } else if ((al_equal(hn, "type") &&
        (xaeProperListLenLoop(f, 0n) === 3n) &&
        al_truthy(xaeT12RefineShapeP(nth(2n, f))))) {
        return xaeT12CollectRefAliases(tail(forms), smap, xaeT12AddNom(nth(1n, f), acc));
      } else {
        return xaeT12CollectRefAliases(tail(forms), smap, acc);
      }
    }
  }
}

/**
 * Walks a whole expanded program applying the alias capture check to every `(type ...)` declaration, inside
 * `progn`, `module` and rewritten `__xa_mod_top` wrappers alike.
 */
export function xaeT12ChkAliases(forms: unknown, smap: unknown, rtab: unknown): unknown {
  if ((!pairp(forms))) {
    return true;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && (!(head(f) === null)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (((al_equal(hn, "progn") || al_equal(hn, "module")) && al_truthy(xaeProperListP(f)))) {
        xaeT12ChkAliases(tail(f), smap, rtab);
      } else if ((al_equal(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0n) >= 3n))) {
        xaeT12ChkAliases([nth(2n, f)], smap, rtab);
      } else if (al_equal(hn, "type")) {
        xaeT12ChkAliasFv(f, smap, rtab);
      } else {
        true;
      }
    } else {
      true;
    }
    return xaeT12ChkAliases(tail(forms), smap, rtab);
  }
}

/**
 * Runs the Wave-T12 static audits over a whole expanded program, after type declarations are prescanned and
 * every annotation has already been validated. The singleton-symbol and length-variable flow checks
 * (`xae-t12s-program`, tools/eval/xa_eval_t12s.aln) run last.
 */
export function xaeT12StaticProgram(forms: unknown, smap: unknown): unknown {
  xaeT12ChkAliases(forms, smap, xaeT12CollectRefAliases(forms, smap, new Map()));
  xaeT12WalkList(forms, new Map(), xaeT12CollectNoms(forms, new Map(), smap), smap, xaeT12CollectFsigs(forms, new Map()));
  return xaeT12sProgram(forms, smap);
}

