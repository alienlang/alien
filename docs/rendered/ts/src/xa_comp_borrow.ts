// [Alien pure view (ts) | 184 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * True for the exact borrow head names (lowercased). Matching is by whole name, never by prefix, so `&rest`,
 * `&open` and other `&` markers are never mistaken for a borrow type.
 */
export function xaBorHeadP(s: unknown): unknown {
  return xaStrIn(
    s,
    "&vec",
    "&map",
    "&record",
    "&strbuf",
    "&i64-vec",
    "&f64-vec",
    "&f32-vec",
    "&i32-vec",
    "&u8-vec"
  );
}

/**
 * True when a raw type expression is a borrow type: a bare borrow symbol (`&strbuf`) or an application headed by
 * one (`(&vec i64)`).
 */
export function xaBorTypeP(typ: unknown): unknown {
  if (al_truthy(xaNtNtbP(typ))) {
    return true;
  } else if ((symbolp(typ) && (!(typ === null)))) {
    return xaBorHeadP(stringDowncase(al_str(typ)));
  } else if ((pairp(typ) && symbolp(head(typ)) && (!(head(typ) === null)))) {
    return xaBorHeadP(stringDowncase(al_str(head(typ))));
  } else {
    return null;
  }
}

/** Name of a borrow head with its leading `&` removed (`&vec` -> `vec`). */
export function xaBorTail(s: unknown): unknown {
  const n = al_str(s);
  return al_sub(n, 1n, al_len(n));
}

/**
 * The base type a borrow type erases to: `(&vec T)` -> `(vec T)`, `&strbuf` -> `strbuf`, `(&record ...)` ->
 * `(record ...)`. Any other type is returned unchanged.
 */
export function xaBorErase(typ: unknown): unknown {
  if (al_truthy(xaNtNtbP(typ))) {
    return nth(1n, typ);
  } else if ((xaBorTypeP(typ) === null)) {
    return typ;
  } else if (pairp(typ)) {
    return cons(stringToSymbol(xaBorTail(head(typ))), tail(typ));
  } else {
    return stringToSymbol(xaBorTail(typ));
  }
}

/** The `!` spelling of a borrow type, whose shape rules `xa-type-unique-base` already enforces. */
export function xaBorToBang(typ: unknown): unknown {
  if (pairp(typ)) {
    return cons(stringToSymbol(("!" + xaBorTail(head(typ)))), tail(typ));
  } else {
    return stringToSymbol(("!" + xaBorTail(typ)));
  }
}

/**
 * True when the `!` spelling of a borrow type is a well-formed unique type (the same arities `!` accepts), so
 * `xa-type-unique-base` on it cannot fail.
 */
export function xaBorValidBangP(bang: unknown): unknown {
  if (pairp(bang)) {
    return (
      al_truthy(xaAsmProperListP(bang))
        ? (() => {
          const s = stringDowncase(al_str(head(bang)));
          const base = al_sub(s, 1n, al_len(s));
          const argc = xaListLen(tail(bang));
          if (al_equal(base, "record")) {
            return true;
          } else if (al_equal(base, "vec")) {
            return (al_equal(argc, 1n) || (al_equal(argc, 2n) && al_bool((!(xaVecnParse(bang) === null)))));
          } else if (al_equal(base, "map")) {
            return al_equal(argc, 2n);
          } else if (al_truthy(xaVecnPackedKindP(base))) {
            return (al_equal(argc, 1n) && al_bool((!(xaVecnParse(bang) === null))));
          } else {
            return null;
          }
        })()
        : null
    );
  } else {
    const s = stringDowncase(al_str(bang));
    return xaTypeFbipBaseP(al_sub(s, 1n, al_len(s)));
  }
}

/**
 * Container base code of a borrow type (`"vec"`, `"map"`, `"strbuf"`, a packed kind), raising
 * `Type error: invalid borrow type <t>` for a malformed one.
 */
export function xaBorBase(typ: unknown): unknown {
  const bang = (al_truthy(xaNtNtbP(typ)) ? xaBorToBang(nth(2n, typ)) : xaBorToBang(typ));
  if (al_truthy(xaBorValidBangP(bang))) {
    return xaTypeUniqueBase(bang);
  } else {
    throw new Error(("Type error: invalid borrow type " + al_str(typ)));
  }
}

/** Message for a borrow type outside the top level of a `def` parameter. */
export function xaBorPosMsg(): unknown {
  return "Type error: borrow annotation & is only allowed at the top level of a def parameter";
}

/**
 * Rejects a borrow type in a non-parameter position (a return, binder, field or `&rest` type): returns `t`
 * when `typ` is not a borrow type.
 */
export function xaBorChkNotHere(typ: unknown): unknown {
  if (al_truthy(xaBorTypeP(typ))) {
    throw new Error(xaBorPosMsg());
  } else {
    return true;
  }
}

/** Rejects a borrow type on a lambda or `bind` parameter. */
export function xaBorChkLambdaParam(typ: unknown): unknown {
  if (al_truthy(xaBorTypeP(typ))) {
    throw new Error("Type error: borrow annotation & is not supported in lambda/bind");
  } else {
    return true;
  }
}

/** True for a borrow slot: `(bor . base)` in a uniqueness table or `(bor base fname)` in a checker environment. */
export function xaBorSlotP(x: unknown): unknown {
  return (pairp(x) && al_eq(head(x), sym("bor")));
}

/** Uniqueness-table slot for a borrow parameter of container base `base`. */
export function xaBorMkSlot(base: unknown): unknown {
  return cons(sym("bor"), base);
}

/** Uniqueness-table slot of one parameter's raw type: a base string for `!`, `(bor . base)` for `&`, else nil. */
export function xaBorParamSlot(rawt: unknown): unknown {
  if (al_truthy(xaTypeIsUniqueP(rawt))) {
    return xaTypeUniqueBase(rawt);
  } else if (al_truthy(xaBorTypeP(rawt))) {
    return xaBorMkSlot(xaBorBase(rawt));
  } else {
    return null;
  }
}

/**
 * 60-bit borrow mask of a uniqueness list: bit `i` set for a borrow slot at parameter index `i < 60`. A borrow at
 * index 60 or above is checked inside its unit but never published (a cross-unit caller then consumes, which is
 * sound).
 */
export function xaBorMask(pu: unknown, idx: unknown, acc: unknown): unknown {
  if (((pu === null) || (idx >= 60n))) {
    return acc;
  } else if (al_truthy(xaBorSlotP(head(pu)))) {
    return xaBorMask(tail(pu), (idx + 1n), (acc | al_wrap((1n << (idx & 63n)))));
  } else {
    return xaBorMask(tail(pu), (idx + 1n), acc);
  }
}

/**
 * Decodes a cross-unit borrow mask into a uniqueness list of arity `ar`, keeping every slot `pu0` already gives
 * and turning a set bit over a nil slot into `(bor . "!any")`.
 */
export function xaBorMaskMerge(bmask: unknown, pu0: unknown, idx: unknown, ar: unknown, acc: unknown): unknown {
  if ((idx >= ar)) {
    return reverse(acc);
  } else {
    const s0 = (pairp(pu0) ? head(pu0) : null);
    const bit = (al_bool((idx < 60n)) && al_bool((!(al_equal((bmask & al_wrap((1n << (idx & 63n)))), 0n)))));
    const s1 = ((al_truthy(bit) && (s0 === null)) ? xaBorMkSlot("!any") : s0);
    return xaBorMaskMerge(bmask, (pairp(pu0) ? tail(pu0) : null), (idx + 1n), ar, cons(s1, acc));
  }
}

/**
 * Checker-environment form of a function's uniqueness list: every borrow slot `(bor . base)` becomes
 * `(bor base fname)` so later diagnostics can name the borrowing function.
 */
export function xaBorEnvPu(pu: unknown, fname: unknown, acc: unknown): unknown {
  if ((pu === null)) {
    return reverse(acc);
  } else {
    const s = head(pu);
    return xaBorEnvPu(tail(pu), fname, cons((al_truthy(xaBorSlotP(s)) ? [sym("bor"), tail(s), fname] : s), acc));
  }
}

/** True for a `ubor` checker value (a borrowed container read outside a borrow position). */
export function xaBorValP(v: unknown): unknown {
  return (pairp(v) && al_eq(head(v), sym("ubor")));
}

/** Raises the borrow-escape diagnostic for value `v` with `verb` (`be returned`, `be stored in vec` ...). */
export function xaBorErr(v: unknown, verb: unknown): unknown {
  throw new Error(("Borrow error: borrowed parameter " + (nth(3n, v) + (" of " + (nth(4n, v) + (" cannot " + verb))))));
}

/** Raises the borrow-escape diagnostic for a borrowed environment entry slot `(bor base fname)` read as `nm`. */
export function xaBorErrSlot(nm: unknown, slot: unknown, verb: unknown): unknown {
  return xaBorErr([sym("ubor"), nth(1n, slot), 0n, nm, nth(2n, slot)], verb);
}

/**
 * Reads a borrowed variable: a read inside a closure body is a capture (checked first, so even a borrow position
 * inside a `lambda` is rejected); a borrow position yields `'shared`; anything else yields a `ubor` value.
 */
export function xaBorRead(nm: unknown, slot: unknown, vuid: unknown, borrowP: unknown, env: unknown): unknown {
  if ((vuid < xaUqEnvLamfloor(env))) {
    return xaBorErrSlot(nm, slot, "be captured by a closure");
  } else if (al_truthy(borrowP)) {
    return sym("shared");
  } else {
    return [sym("ubor"), nth(1n, slot), vuid, nm, nth(2n, slot)];
  }
}

/** Environment slot 0 of a borrowed alias bound from `ubor` value `v`: the alias obeys the same rules. */
export function xaBorAliasSlot(v: unknown): unknown {
  return [sym("bor"), nth(1n, v), nth(4n, v)];
}

/** Binds every name of `pnames` as a borrowed alias with slot `slot` (an `mv-let` destructuring a borrowed value). */
export function xaBorBindAliasList(pnames: unknown, vars: unknown, ld: unknown, ad: unknown, uid: unknown, slot: unknown): unknown {
  if ((pnames === null)) {
    return cons(vars, uid);
  } else {
    return xaBorBindAliasList(tail(pnames), xaAvlPut(al_str(head(pnames)), [slot, ld, ad, uid], vars), ld, ad, (uid + 1n), slot);
  }
}

/** Builtins that store an argument inside the container they build or update. */
export function xaBorStoreCtorP(fname: unknown): unknown {
  return xaSetHas(
    fname,
    " cons list list* vec map make-map pvec pvec-conj pvec-set append put map-put vec-set vec-set! vec-push vec-make __xa_par_vec make-vec hash-set send spawn atom reset! box set-box! "
  );
}

/**
 * Decides a `ubor` value reaching a call argument of `fname` at 1-based index `i` with uniqueness slot `pt`:
 * a borrow slot re-lends (accepted, `t`); a result-position form (`return-val`, `values`, `catch-return`)
 * returns it; a constructor stores it; any other slot passes it to a non-borrowing parameter.
 */
export function xaBorCallArg(v: unknown, pt: unknown, i: unknown, fname: unknown): unknown {
  if (al_truthy(xaBorSlotP(pt))) {
    return true;
  } else if (al_truthy(xaStrIn((stringp(fname) ? fname : ""), "return-val", "values", "catch-return"))) {
    return xaBorErr(v, "be returned");
  } else if (((pt === null) && al_truthy(xaBorStoreCtorP(fname)))) {
    return xaBorErr(v, ("be stored in " + fname));
  } else {
    return xaBorErr(v, ("be passed to non-borrowing parameter " + (al_str(i) + (" of " + (stringp(fname) ? fname : "funcall")))));
  }
}

/**
 * Collects `(vuid . name)` for every bare-symbol `!T` variable an argument list lends to a borrow slot of `pu`,
 * so the call's `chk-borrows` frame rejects a sibling argument that consumes or updates it.
 */
export function xaBorCollectLent(args: unknown, pu: unknown, env: unknown, acc: unknown): unknown {
  if (((args === null) || (pu === null))) {
    return acc;
  } else {
    const a0 = head(args);
    if ((al_truthy(xaBorSlotP(head(pu))) && symbolp(a0) && (!(a0 === null)))) {
      const hit = xaAvlGet(al_str(a0), xaUqEnvVars(env));
      if (((!(hit === null)) && stringp(nth(0n, tail(hit))))) {
        return xaBorCollectLent(tail(args), tail(pu), env, cons(cons(nth(3n, tail(hit)), al_str(a0)), acc));
      } else {
        return xaBorCollectLent(tail(args), tail(pu), env, acc);
      }
    } else {
      return xaBorCollectLent(tail(args), tail(pu), env, acc);
    }
  }
}

/** Binder name of the `let` / `let*` frame directly under a `uniq-cast` frame, for the unique-binder diagnostic. */
export function xaBorCastBinder(rem: unknown): unknown {
  if ((rem === null)) {
    return "?";
  } else {
    const fr = head(rem);
    if ((al_eq(head(fr), sym("let-bnd")) || al_eq(head(fr), sym("letstar-bnd")))) {
      return al_str(xaMacBndVar(nth(1n, fr)));
    } else if (al_eq(head(fr), sym("par-branch"))) {
      return ("par-let branch " + al_str(nth(1n, fr)));
    } else {
      return "?";
    }
  }
}

/**
 * Uniqueness-table update for the cross-unit borrow masks ` ?xb <name>` the linker seeded into `globs`: a callee
 * without a local entry in `utbl0` (no XIF1 stub) gets `(bor . "!any")` slots, merged with any ` ?xu` slots
 * `utbl` already holds for it, so a caller lends rather than consumes.
 */
export function xaBorBuildExt(ks: unknown, globs: unknown, funs: unknown, utbl0: unknown, utbl: unknown): unknown {
  if ((ks === null)) {
    return utbl;
  } else {
    const k = head(ks);
    if ((stringp(k) && (al_len(k) >= 6n) && al_truthy(stringEqAt(k, 0n, " ?xb ")))) {
      const nm = al_sub(k, 5n, al_len(k));
      const vhit = xaSbGet(k, globs);
      const bmask = ((vhit === null) ? 0n : tail(vhit));
      const fhit = xaSbGet(nm, funs);
      if ((numberp(bmask) &&
        (bmask > 0n) &&
        (!(fhit === null)) &&
        (xaSbHasP(nm, utbl0) === null) &&
        (nth(1n, tail(fhit)) > 0n))) {
        const old = xaSbGetVal(nm, utbl);
        const pu0 = (pairp(old) ? head(old) : null);
        const pu = xaBorMaskMerge(bmask, pu0, 0n, nth(1n, tail(fhit)), null);
        const ut1 = xaSbPut(" ?has_uniq", true, xaSbPut(nm, cons(pu, (pairp(old) ? tail(old) : null)), utbl));
        return xaBorBuildExt(tail(ks), globs, funs, utbl0, ut1);
      } else {
        return xaBorBuildExt(tail(ks), globs, funs, utbl0, utbl);
      }
    } else {
      return xaBorBuildExt(tail(ks), globs, funs, utbl0, utbl);
    }
  }
}

/**
 * Value of a `drop-shared` frame tagged `tag`: a `ubor` value assigned by `__xa_setq` escapes (`be stored by
 * assignment`), one that is the value arm of `and` / `or` stays borrowed for the enclosing join, and every other
 * dropped value is `'shared`.
 */
export function xaBorDrop(val: unknown, tag: unknown): unknown {
  if ((xaBorValP(val) === null)) {
    return sym("shared");
  } else if (al_eq(tag, sym("setq"))) {
    return xaBorErr(val, "be stored by assignment");
  } else if (al_eq(tag, sym("andor"))) {
    return val;
  } else {
    return sym("shared");
  }
}

/**
 * Value a body-less `cond` clause contributes: its test value when that is borrowed (the clause returns it), else
 * `'shared`.
 */
export function xaBorTv(val: unknown): unknown {
  if (al_truthy(xaBorValP(val))) {
    return val;
  } else {
    return sym("shared");
  }
}

/**
 * Explicit-stack scan: true when any symbol inside a type tree is a borrow head, for positions such as trait method
 * signatures where a borrow may appear at no depth.
 */
export function xaBorTreeHasLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    if ((symbolp(x) && (!(x === null)))) {
      if (al_truthy(xaBorHeadP(stringDowncase(al_str(x))))) {
        return true;
      } else {
        return xaBorTreeHasLoop(tail(stk));
      }
    } else if (pairp(x)) {
      return xaBorTreeHasLoop(cons(head(x), cons(tail(x), tail(stk))));
    } else {
      return xaBorTreeHasLoop(tail(stk));
    }
  }
}

/** Rejects a borrow type anywhere in a trait method's parameter or return types. */
export function xaBorChkTraitSig(ps: unknown, ret: unknown, mdisp: unknown, tdisp: unknown): unknown {
  if (al_truthy(xaBorTreeHasLoop([ps, ret]))) {
    throw new Error(("Trait error: borrow annotation & is not supported in the signature of method " + (mdisp + (" of trait " + tdisp))));
  } else {
    return true;
  }
}

/** Rejects a user type name beginning with `&` (borrow heads are reserved spellings). */
export function xaBorChkTypeName(nm: unknown): unknown {
  if ((stringp(nm) && (al_len(nm) > 0n) && al_equal(al_at(nm, 0n), 38n))) {
    throw new Error("Struct error: type names may not begin with &");
  } else {
    return true;
  }
}

/**
 * The `!T` part of a uniqueness list: borrow slots become nil, and a list with no `!T` slot left becomes nil, for
 * consumers (contract pre-state copies) that only track owned parameters.
 */
export function xaBorUniqOnly(pu: unknown): unknown {
  if ((xaUqAnyNonnullP(pu) === null)) {
    return null;
  } else {
    return xaBorUniqOnlyLoop(pu, null);
  }
}

/** Worker of `xa-bor-uniq-only`. */
export function xaBorUniqOnlyLoop(pu: unknown, acc: unknown): unknown {
  if ((pu === null)) {
    return reverse(acc);
  } else {
    return xaBorUniqOnlyLoop(tail(pu), cons((stringp(head(pu)) ? head(pu) : null), acc));
  }
}

/** `(name . bmask)` pairs of every public function `names` whose uniqueness slots carry a borrow (`UNIQ_BORROW`). */
export function xaBorCollectBexp(names: unknown, utbl: unknown, acc: unknown): unknown {
  if (((names === null) || (utbl === null))) {
    return acc;
  } else {
    const fname = head(names);
    const uhit = (() => {
      const h1 = xaSbGet(fname, utbl);
      if ((h1 === null)) {
        return xaSbGet(stringDowncase(fname), utbl);
      } else {
        return h1;
      }
    })();
    const bm = (((uhit === null) || (tail(uhit) === null)) ? 0n : xaBorMask(head(tail(uhit)), 0n, 0n));
    return xaBorCollectBexp(tail(names), utbl, ((bm > 0n) ? cons(cons(stringDowncase(fname), bm), acc) : acc));
  }
}

/**
 * `(name . bmask)` pairs of the ` ?xb <name>` extern borrow masks this unit's callers were checked against
 * (`UNIQ_BORROW_CHECKED`).
 */
export function xaBorCollectBchk(ks: unknown, globs: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if ((stringp(k) && (al_len(k) >= 6n) && al_truthy(stringEqAt(k, 0n, " ?xb ")))) {
      const vhit = xaSbGet(k, globs);
      const bm = ((vhit === null) ? 0n : tail(vhit));
      return xaBorCollectBchk(tail(ks), globs, ((numberp(bm) && (bm > 0n)) ? cons(cons(al_sub(k, 5n, al_len(k)), bm), acc) : acc));
    } else {
      return xaBorCollectBchk(tail(ks), globs, acc);
    }
  }
}

/** Checked borrow pairs of a module (empty without globals). */
export function xaBorModBchk(mod: unknown): unknown {
  const globs = xaCmodXcmglobs(mod);
  if ((globs === null)) {
    return null;
  } else {
    return xaBorCollectBchk(mapKeys(globs), globs, null);
  }
}

/** Prepends one `<tag> <name> <mask>` XAO1 line per pair (sorted by name) onto `acc`. */
export function xaBorEmitLines(tag: unknown, pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const p = head(pairs);
    return xaBorEmitLines(tag, tail(pairs), cons(xaCat5(tag, xaXaoEsc(head(p)), " ", al_str(tail(p)), "\n"), acc));
  }
}

/**
 * XAO1 borrow lines of a unit: `UNIQ_BORROW` for public borrowing functions, `UNIQ_BORROW_CHECKED` for checked
 * externs, each only for a non-zero mask (a borrow-free unit's XAO1 text is unchanged).
 */
export function xaBorFmtXao(pubs: unknown, mod: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaBorEmitLines("UNIQ_BORROW ", xaXaoSortPairs(xaBorCollectBexp(pubs, xaCmodUtbl(mod), null), null), __th_1);
  return xaBorEmitLines("UNIQ_BORROW_CHECKED ", xaXaoSortPairs(xaBorModBchk(mod), null), __th_2);
}

/**
 * Records an imported sibling's published borrow mask under ` ?xb <name>` (from its XIF1 stub), so this unit's
 * `UNIQ_BORROW_CHECKED` names every borrow its callers relied on. A `&` at index 60 or above has no bit: the stub's
 * slot is dropped to an ordinary parameter by `xa-bor-cap60`.
 */
export function xaBorRecordXb(name: unknown, pu: unknown, mod: unknown): unknown {
  const bm = xaBorMask(pu, 0n, 0n);
  if ((bm > 0n)) {
    return xaCmodUpd(mod, _globs, xaSbPut((" ?xb " + stringDowncase(name)), bm, xaCmodXcmglobs(mod)));
  } else {
    return mod;
  }
}

/**
 * A cross-unit uniqueness list with every borrow slot at index 60 or above turned into an ordinary parameter: such a
 * borrow is never published, so a caller in another unit must consume rather than lend (sound, only less precise).
 */
export function xaBorCap60(pu: unknown, idx: unknown, acc: unknown): unknown {
  if ((pu === null)) {
    return reverse(acc);
  } else {
    return xaBorCap60(tail(pu), (idx + 1n), cons((((idx >= 60n) && al_truthy(xaBorSlotP(head(pu)))) ? null : head(pu)), acc));
  }
}

/**
 * Alias-expanded twin of `xa-bor-chk-trait-sig` over a parsed trait method record `(mlow mdisp params ret ...)`
 * (`params` as `(name . type)` pairs): Pass A runs before alias expansion, so a `(type BV (&vec i64))` alias in a
 * method signature is expanded through the trait context's alias table before the borrow ban is applied.
 */
export function xaBorChkTraitRec(rec: unknown, tdisp: unknown, ctx: unknown): unknown {
  return xaBorChkTraitSig(xaBorExpParamTys(nth(2n, rec), ctx, null), xaTrExpTy(nth(3n, rec), null, ctx), nth(1n, rec), tdisp);
}

/** Alias-expanded types of `(name . type)` parameter pairs. */
export function xaBorExpParamTys(ps: unknown, ctx: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xaBorExpParamTys(tail(ps), ctx, (pairp(p) ? cons(xaTrExpTy(tail(p), null, ctx), acc) : acc));
  }
}

/** 60-bit borrow mask of `fname` in uniqueness table `ut` (0 when `ut` is nil or `fname` has no `&` parameters). */
export function xaBorUtblBmask(fname: unknown, ut: unknown): unknown {
  if ((ut === null)) {
    return 0n;
  } else {
    const uhit = xaUqUtblGet(fname, ut);
    if ((pairp(uhit) && pairp(tail(uhit)) && pairp(head(tail(uhit))))) {
      return xaBorMask(head(tail(uhit)), 0n, 0n);
    } else {
      return 0n;
    }
  }
}

/** Returns `cmod` with cross-unit ` ?xu`/` ?xb` masks merged into its uniqueness table (a no-op when absent). */
export function xaBorCmodWithExt(cmod: unknown): unknown {
  const ut0 = xaCmodUtbl(cmod);
  const ut1 = xaUqBuildTbl(xaCmodXcmfuns(cmod), ut0, xaCmodXcmglobs(cmod));
  if (al_eq(ut1, ut0)) {
    return cmod;
  } else {
    return xaCmodSetUtbl(cmod, ut1);
  }
}

/** True when `th` is a zero-arg compiler-generated `par-let` thunk `(lambda () body)`. */
export function xaBorpThunkP(th: unknown): unknown {
  return (
    pairp(th) &&
    (
      symbolp(head(th)) &&
      (
        al_equal(al_str(head(th)), "lambda") &&
        (
          pairp(tail(th)) &&
          (
            al_bool((nth(1n, th) === null)) &&
            (pairp(tail(tail(th))) && al_bool((tail(tail(tail(th))) === null)))
          )
        )
      )
    )
  );
}

/** True when every element of `ths` is a `(lambda () body)` thunk. */
export function xaBorpThunksP(ths: unknown): unknown {
  if ((ths === null)) {
    return true;
  } else if ((pairp(ths) === null)) {
    return null;
  } else if (al_truthy(xaBorpThunkP(head(ths)))) {
    return xaBorpThunksP(tail(ths));
  } else {
    return null;
  }
}

/** True when `args` of `__xa_par_run` is the compiler-generated shape `((__xa_par_vec (lambda () body) ...))`. */
export function xaBorpShapeP(args: unknown): unknown {
  return (
    pairp(args)
      ? (
        (tail(args) === null)
          ? (() => {
            const v = head(args);
            return (
              pairp(v)
                ? (
                  symbolp(head(v))
                    ? (
                      al_equal(al_str(head(v)), "__xa_par_vec")
                        ? (pairp(tail(v)) ? xaBorpThunksP(tail(v)) : null)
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
  );
}

/** True when `kstk` contains an enclosing `par-branch` frame (lexically nested `par-let`). */
export function xaBorpInBranchP(kstk: unknown): unknown {
  if ((kstk === null)) {
    return null;
  } else if ((pairp(head(kstk)) && al_eq(head(head(kstk)), sym("par-branch")))) {
    return true;
  } else {
    return xaBorpInBranchP(tail(kstk));
  }
}

/** Raises one of the exact Pillar B diagnostics (B1, B2, B3) for a branch index. */
export function xaBorpErr(kind: unknown, ctx: unknown, vnm: unknown): unknown {
  throw new Error((al_eq(kind, sym("b1")) ? ("Borrow error: par-let branch " + (al_str(ctx) + (" cannot return the borrowed variable " + vnm))) : (al_eq(kind, sym("b2")) ? ("Borrow error: par-let branch " + (al_str(ctx) + (" cannot consume or update the outer unique variable " + (vnm + "; par-let branches may only read it")))) : ("Borrow error: par-let branch " + (al_str(ctx) + (" cannot assign the outer variable " + vnm))))));
}

/** Enters a compiler-generated `par-let` under the outer lambda floor, or falls back to closure capture when lexically nested. */
export function xaBorpEval(args: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if (al_truthy(xaBorpInBranchP(kstk))) {
    return xaUqEvalFnArgs(
      args,
      0n,
      null,
      "__xa_par_run",
      env,
      dead,
      uid,
      cons([sym("ret-shared")], kstk),
      state
    );
  } else {
    const bodies = xaMpatFieldSubs(tail(head(args)), null);
    return xaUqEval(
      head(bodies),
      null,
      env,
      dead,
      uid,
      cons([sym("par-branch"), 1n, tail(bodies), dead, uid, env], kstk),
      state
    );
  }
}

/** Rejects a `par-let` branch result that is a borrowed `ubor` or an outer `!T` owner (`vuid < floor`) with B1. */
export function xaBorpChkResult(i: unknown, val: unknown, floor: unknown): unknown {
  if (al_truthy(xaBorValP(val))) {
    return xaBorpErr(sym("b1"), i, nth(3n, val));
  } else if ((pairp(val) && al_eq(head(val), sym("uvar")) && (nth(2n, val) < floor))) {
    return xaBorpErr(sym("b1"), i, nth(3n, val));
  } else {
    return true;
  }
}

/** Finds the outer variable name bound to `target-uid` in `vars` (or `"?"` if absent). */
export function xaBorpUidName(ks: unknown, vars: unknown, targetUid: unknown): unknown {
  if ((ks === null)) {
    return "?";
  } else {
    const k = head(ks);
    const ent = (vars.get(k) ?? null);
    if ((pairp(ent) && al_equal(nth(3n, ent), targetUid))) {
      return k;
    } else {
      return xaBorpUidName(tail(ks), vars, targetUid);
    }
  }
}

/** Rejects any outer unique variable (`uid < floor` live before `par-let`) consumed inside branch `i` with B2. */
export function xaBorpOuterDead(i: unknown, us: unknown, stop: unknown, preDead: unknown, floor: unknown, env: unknown, found: unknown): unknown {
  if (((us === null) || al_eq(us, stop))) {
    if ((found === null)) {
      return true;
    } else {
      const vars = xaUqEnvVars(env);
      return xaBorpErr(sym("b2"), i, xaBorpUidName(((vars === null) ? null : mapKeys(vars)), vars, found));
    }
  } else {
    const u = head(us);
    const hit = (al_bool((u < floor)) && al_bool((xaUqDeadHasP(u, preDead) === null)));
    return xaBorpOuterDead(i, tail(us), stop, preDead, floor, env, (al_truthy(hit) ? u : found));
  }
}

/** Continuation for a `par-branch` frame: enforces B1/B2 on branch `i`, then advances to the next branch or exits with `'shared`. */
export function xaBorpCont(fr: unknown, val: unknown, dead: unknown, uid: unknown, rem: unknown, state: unknown): unknown {
  const i = nth(1n, fr);
  const bodies = nth(2n, fr);
  const preDead = nth(3n, fr);
  const floor = nth(4n, fr);
  const env = nth(5n, fr);
  const _rchk = xaBorpChkResult(i, val, floor);
  const _dchk = xaBorpOuterDead(i, tail(dead), tail(preDead), preDead, floor, env, null);
  if ((bodies === null)) {
    return xaUqCont(sym("shared"), preDead, uid, rem, state);
  } else {
    return xaUqEval(
      head(bodies),
      null,
      env,
      preDead,
      uid,
      cons([sym("par-branch"), (i + 1n), tail(bodies), preDead, uid, env], rem),
      state
    );
  }
}

/** Rejects `__xa_setq` of a global (`hit` nil) or outer local (`vuid < floor`) inside any enclosing `par-branch` with B3. */
export function xaBorpChkSetq(vn: unknown, hit: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return true;
  } else if ((pairp(head(kstk)) && al_eq(head(head(kstk)), sym("par-branch")))) {
    const fr = head(kstk);
    const i = nth(1n, fr);
    const floor = nth(4n, fr);
    if (((hit === null) || (nth(3n, tail(hit)) < floor))) {
      return xaBorpErr(sym("b3"), i, vn);
    } else {
      return xaBorpChkSetq(vn, hit, tail(kstk));
    }
  } else {
    return xaBorpChkSetq(vn, hit, tail(kstk));
  }
}

/** True when `sk` holds at least one valid PTW container kind (single kind symbol or non-empty `pidx -> kind` map). */
export function xaAirPtwSkNonemptyP(sk: unknown): unknown {
  if ((sk === null)) {
    return null;
  } else if (symbolp(sk)) {
    return xaAirPtwKindOkP(sk);
  } else if (mapp(sk)) {
    return al_bool((al_len(sk) > 0n));
  } else {
    return null;
  }
}

/** Uniform kind symbol when every entry in `kmap` shares one kind, else nil (heterogeneous `'mix` or empty). */
// local
function xaAirPtwKmapUniform(ks: unknown, kmap: unknown, cur: unknown): unknown {
  if ((ks === null)) {
    return cur;
  } else {
    const k = (kmap.get(head(ks)) ?? null);
    if ((k === null)) {
      return null;
    } else if ((cur === null)) {
      return xaAirPtwKmapUniform(tail(ks), kmap, k);
    } else if (al_eq(k, cur)) {
      return xaAirPtwKmapUniform(tail(ks), kmap, cur);
    } else {
      return null;
    }
  }
}

/** Return the single uniform kind symbol of `sk` (for GFP return-kind seeding), or nil for heterogeneous `'mix` maps. */
export function xaAirPtwSkUniform(sk: unknown): unknown {
  if ((sk === null)) {
    return null;
  } else if (symbolp(sk)) {
    if (al_truthy(xaAirPtwKindOkP(sk))) {
      return sk;
    } else {
      return null;
    }
  } else if (mapp(sk)) {
    return xaAirPtwKmapUniform(mapKeys(sk), sk, null);
  } else {
    return null;
  }
}

/** True when any entry of `kmap` over keys `ks` has kind `'strbuf`. */
// local
function xaAirPtwKmapHasSbP(ks: unknown, kmap: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else if (al_eq((kmap.get(head(ks)) ?? null), sym("strbuf"))) {
    return true;
  } else {
    return xaAirPtwKmapHasSbP(tail(ks), kmap);
  }
}

/** True when PTW kind descriptor `sk` includes `'strbuf` (whose cold push slow path may reallocate and trigger GC). */
export function xaAirPtwSkHasSbP(sk: unknown): unknown {
  if (al_eq(sk, sym("strbuf"))) {
    return true;
  } else if (mapp(sk)) {
    return xaAirPtwKmapHasSbP(mapKeys(sk), sk);
  } else {
    return null;
  }
}

/** True when at least two entries of `plist` require the same container kind `want-k` (requiring disjoint provenance roots). */
export function xaAirPtwKindDupP(plist: unknown, sk: unknown, wantK: unknown, seen: unknown): unknown {
  if ((plist === null)) {
    return null;
  } else if (al_eq(xaAirPtwParamKind(sk, head(head(plist))), wantK)) {
    if (al_truthy(seen)) {
      return true;
    } else {
      return xaAirPtwKindDupP(tail(plist), sk, wantK, true);
    }
  } else {
    return xaAirPtwKindDupP(tail(plist), sk, wantK, seen);
  }
}

/** Seed entry provenance state `pnm -> ('any . pidx)` for local demand-driven writable-param discovery. */
// local
function xaAirPtwSeedProv(vps: unknown, acc: unknown): unknown {
  if ((vps === null)) {
    return acc;
  } else {
    const p = head(vps);
    return xaAirPtwSeedProv(tail(vps), mapPut(acc, tail(p), cons(sym("any"), head(p))));
  }
}

/** Transfer one block's instructions for local provenance discovery (propagates entry param index across copies and FBIP sets). */
// local
function xaAirPtwProvXfer(insts: unknown, i: unknown, n: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    const dst = xaAirPwfDst(ins);
    if ((al_equal(op, "l.copy") || al_equal(op, "h.refine"))) {
      const v = (pairp(args) ? xaAirPwfVar(head(args)) : null);
      const vk = ((v === null) ? null : (st.get(v) ?? null));
      const st1 = ((dst === null) ? st : ((vk === null) ? xaAirPwfKill(st, dst) : mapPut(st, dst, vk)));
      return xaAirPtwProvXfer(insts, al_wrap((i + 1n)), n, st1);
    } else if ((al_equal(op, "l.select") && (xaListLen(args) === 3n) && (!(dst === null)))) {
      const va = xaAirPwfVar(nth(1n, args));
      const vb = xaAirPwfVar(nth(2n, args));
      const mv = (
        ((va === null) || (vb === null))
          ? null
          : xaAirPtwMeetVal((st.get(va) ?? null), (st.get(vb) ?? null))
      );
      const st1 = ((mv === null) ? xaAirPwfKill(st, dst) : mapPut(st, dst, mv));
      return xaAirPtwProvXfer(insts, al_wrap((i + 1n)), n, st1);
    } else if ((al_equal(op, "call.rt") && al_truthy(xaAirPtwFbipRtP(xaAirVCalleeName(args))))) {
      const v = ((pairp(args) && pairp(tail(args))) ? xaAirPwfVar(nth(1n, args)) : null);
      const ve = ((v === null) ? null : (st.get(v) ?? null));
      const st1 = (
        ((!(ve === null)) && (!(dst === null)))
          ? mapPut(st, dst, ve)
          : xaAirPtwKillDsts(xaAirInstDsts(ins), st)
      );
      return xaAirPtwProvXfer(insts, al_wrap((i + 1n)), n, st1);
    } else {
      return xaAirPtwProvXfer(insts, al_wrap((i + 1n)), n, xaAirPtwKillDsts(xaAirInstDsts(ins), st));
    }
  }
}

/** Single RPO pass for local entry-parameter provenance discovery. */
// local
function xaAirPtwProvPass(rpo: unknown, blocks: unknown, preds: unknown, deadf: unknown, exits: unknown, entrySt: unknown, strictP: unknown): unknown {
  if ((rpo === null)) {
    return exits;
  } else {
    const b = head(rpo);
    if (deadf.has(b)) {
      return xaAirPtwProvPass(tail(rpo), blocks, preds, deadf, exits, entrySt, strictP);
    } else {
      const blk = al_vec_ref(blocks, b);
      const es = (preds.get(b) ?? null);
      const bps = xaAirBlkParams(blk);
      const st0 = (((b === 0n) && (es === null)) ? entrySt : ((b === 0n) ? tail(xaAirPtwJoinEdges(es, exits, bps, entrySt, new Map(), null, strictP, deadf)) : (() => {
        const jr = xaAirPtwJoinEdges(es, exits, bps, new Map(), new Map(), true, strictP, deadf);
        return xaAirR2mMergeMap(mapKeys(tail(jr)), tail(jr), xaAirPtwKillParams(bps, head(jr)));
      })()));
      const insts = xaAirBlkInsts(blk);
      const st1 = xaAirPtwProvXfer(insts, 0n, xaAirVNinsts(insts), st0);
      return xaAirPtwProvPass(tail(rpo), blocks, preds, deadf, mapPut(exits, b, st1), entrySt, strictP);
    }
  }
}

/** Bounded fixpoint for local entry-parameter provenance discovery. */
// local
function xaAirPtwProvFp(rpo: unknown, blocks: unknown, preds: unknown, deadf: unknown, est: unknown, exits: unknown, prev: unknown, rounds: unknown): unknown {
  if ((rounds <= 0n)) {
    return null;
  } else {
    const nex = xaAirPtwProvPass(rpo, blocks, preds, deadf, exits, est, al_bool((!(prev === null))));
    if (((!(prev === null)) && al_equal(nex, prev))) {
      return nex;
    } else {
      return xaAirPtwProvFp(rpo, blocks, preds, deadf, est, nex, nex, al_wrap((rounds - 1n)));
    }
  }
}

/** Flatten per-block provenance exits `ex` into a `var -> pidx` map for caller-to-callee argument resolution. */
// local
function xaAirPtwFlatSt(ks: unknown, st: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const r = xaAirPtwVroot((st.get(k) ?? null));
    return xaAirPtwFlatSt(tail(ks), st, (numberp(r) ? mapPut(acc, k, r) : acc));
  }
}

/** Collect `var -> pidx` across all converged blocks in `ex` (seeded with direct entry params `vps`). */
// local
function xaAirPtwFlatExits(bs: unknown, ex: unknown, acc: unknown): unknown {
  if ((bs === null)) {
    return acc;
  } else {
    const st = (ex.get(head(bs)) ?? null);
    return xaAirPtwFlatExits(tail(bs), ex, ((st === null) ? acc : xaAirPtwFlatSt(mapKeys(st), st, acc)));
  }
}

/** Map each local setter site's container root to its required kind in `kmap`; returns `(kmap . unmatched-p)` or `'conflict`. */
// local
function xaAirPtwSitesKmap(sites: unknown, ex: unknown, kmap: unknown, unm: unknown): unknown {
  if ((sites === null)) {
    return cons(kmap, unm);
  } else {
    const s = head(sites);
    const st = (ex.get(nth(0n, s)) ?? null);
    const ve = ((st === null) ? null : (st.get(nth(4n, s)) ?? null));
    const pidx = xaAirPtwVroot(ve);
    const sk = nth(5n, s);
    if ((!numberp(pidx))) {
      return xaAirPtwSitesKmap(tail(sites), ex, kmap, true);
    } else {
      const old = (kmap.get(pidx) ?? null);
      if (((!(old === null)) && (!(al_eq(old, sk))))) {
        return sym("conflict");
      } else if (((old === null) && (al_len(kmap) >= 4n))) {
        return sym("conflict");
      } else {
        return xaAirPtwSitesKmap(tail(sites), ex, mapPut(kmap, pidx, sk), unm);
      }
    }
  }
}

/** Take at most `n` entries from list `xs` in order. */
// local
function xaAirPtwTakeN(xs: unknown, n: bigint, acc: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return xaAirPtwTakeN(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** Build a uniform `pidx -> sk` map for every `(pidx . _)` in `plist`. */
// local
function xaAirPtwUniformKmap(plist: unknown, sk: unknown, acc: unknown): unknown {
  if ((plist === null)) {
    return acc;
  } else {
    return xaAirPtwUniformKmap(tail(plist), sk, mapPut(acc, head(head(plist)), sk));
  }
}

/** Try uniform-kind prefixes of `vps` of lengths `k..4` in ascending order so unannotated non-container tail params stay out. */
// local
function xaAirPtwTryUniformPrefix(k: unknown, rpo: unknown, blocks: unknown, preds: unknown, deadf: unknown, sites: unknown, vps: unknown, sk0: unknown): unknown {
  if ((k > 4n)) {
    return null;
  } else {
    const vk = xaAirPtwTakeN(vps, k, null);
    if (al_truthy(xaAirPtwLocalSitesOkP(rpo, blocks, preds, deadf, sites, vk, sk0))) {
      return [vk, xaAirPtwUniformKmap(vk, sk0, new Map())];
    } else if ((xaListLen(vk) < k)) {
      return null;
    } else {
      return xaAirPtwTryUniformPrefix(al_wrap((k + 1n)), rpo, blocks, preds, deadf, sites, vps, sk0);
    }
  }
}

/**
 * Discover exact `(plist kmap prov-m)` for one PTW candidate (supports `'mix` kinds and up to 4 writable params), or nil.
 * Uses forward RPO pass `ex1` to seed `prov-m` (and callee-rejoined loop-param sites) so back-edges fed by callee twin
 * returns do not erase entry-param provenance before `prop-kinds`; `xa-air-ptw-verify-fp` enforces full strict soundness.
 */
export function xaAirPtwInferLocal(rpo: unknown, blocks: unknown, preds: unknown, deadf: unknown, sites: unknown, vps: unknown, callees: unknown): unknown {
  const est = xaAirPtwSeedProv(vps, new Map());
  const ex1 = xaAirPtwProvPass(rpo, blocks, preds, deadf, new Map(), est, null);
  const ex = xaAirPtwProvFp(rpo, blocks, preds, deadf, est, ex1, ex1, 7n);
  const pm0 = xaAirPtwFlatSt(mapKeys(est), est, new Map());
  const pm1 = xaAirPtwFlatExits(mapKeys(ex1), ex1, pm0);
  const provM = ((ex === null) ? pm1 : xaAirPtwFlatExits(mapKeys(ex), ex, pm1));
  if ((sites === null)) {
    return [null, new Map(), provM];
  } else if ((ex === null)) {
    return null;
  } else {
    const kr0 = xaAirPtwSitesKmap(sites, ex, new Map(), null);
    const kr = (
      (pairp(kr0) && al_truthy(tail(kr0)) && pairp(callees))
        ? xaAirPtwSitesKmap(sites, ex1, new Map(), null)
        : kr0
    );
    if (al_eq(kr, sym("conflict"))) {
      return null;
    } else if ((!al_truthy(tail(kr)))) {
      const km = head(kr);
      if ((al_len(km) === 0n)) {
        return null;
      } else {
        return [xaAirPtwFilterVps(vps, km, null), km, provM];
      }
    } else if (pairp(callees)) {
      return [xaAirPtwFilterVps(vps, head(kr), null), head(kr), provM];
    } else {
      const sk0 = xaAirPtwSitesKind(sites, null);
      if (((sk0 === null) || al_eq(sk0, sym("mix")))) {
        return null;
      } else {
        const pr = xaAirPtwTryUniformPrefix(1n, rpo, blocks, preds, deadf, sites, vps, sk0);
        if ((pr === null)) {
          return null;
        } else {
          return [nth(0n, pr), nth(1n, pr), provM];
        }
      }
    }
  }
}

/** Merge callee `cplist`/`csk` parameter demands for call args `cargs` into caller `kmap`, or return `'conflict`. */
// local
function xaAirPtwPropMergeArgs(cplist: unknown, cargs: unknown, csk: unknown, provM: unknown, kmap: unknown): unknown {
  if (((cplist === null) || al_eq(kmap, sym("conflict")))) {
    return kmap;
  } else {
    const cidx = head(head(cplist));
    const ck = xaAirPtwParamKind(csk, cidx);
    const ca = nth(cidx, cargs);
    const cv = ((ca === null) ? null : xaAirPwfVar(ca));
    const pidx = ((cv === null) ? null : (provM.get(cv) ?? null));
    if (((ck === null) || (!numberp(pidx)))) {
      return xaAirPtwPropMergeArgs(tail(cplist), cargs, csk, provM, kmap);
    } else {
      const old = (kmap.get(pidx) ?? null);
      if (((!(old === null)) && (!(al_eq(old, ck))))) {
        return sym("conflict");
      } else if (((old === null) && (al_len(kmap) >= 4n))) {
        return sym("conflict");
      } else {
        return xaAirPtwPropMergeArgs(tail(cplist), cargs, csk, provM, mapPut(kmap, pidx, ck));
      }
    }
  }
}

/** Propagate per-param writable kind demands from candidate callees `cs` into caller `kmap` (up to 4 writable params). */
export function xaAirPtwPropCallees(cs: unknown, cands: unknown, provM: unknown, kmap: unknown): unknown {
  if (((cs === null) || al_eq(kmap, sym("conflict")))) {
    return kmap;
  } else {
    const c = head(cs);
    const cr = (cands.get(head(tail(c))) ?? null);
    if (((cr === null) || (!(al_truthy(xaAirPtwSkNonemptyP(al_vec_ref(cr, 3n))))))) {
      return xaAirPtwPropCallees(tail(cs), cands, provM, kmap);
    } else {
      return xaAirPtwPropCallees(tail(cs), cands, provM, xaAirPtwPropMergeArgs(al_vec_ref(cr, 1n), tail(tail(c)), al_vec_ref(cr, 3n), provM, kmap));
    }
  }
}

/**
 * Self-test helper verifying 3-param same-kind pairwise aliasing rejection (`0==1`, `0==2`, `1==2`) and heterogeneous
 * `'mix` kind-map validation (including mixed `{i64, f64, f64}` aliasing rejection) in `xa-air-ptw-call-args-ok-p`.
 */
export function xaAirPtwStMix3OkP(): unknown {
  const st = mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "a", cons(sym("f64"), "ra")), "b", cons(sym("f64"), "rb")), "c", cons(sym("f64"), "rc")), "iv", cons(sym("i64"), "ri")), "uv", cons(sym("u8"), "ru"));
  const pl3 = [cons(0n, "p0"), cons(1n, "p1"), cons(2n, "p2")];
  const km3 = mapPut(mapPut(mapPut(new Map(), 0n, sym("i64")), 1n, sym("f64")), 2n, sym("u8"));
  const kmDup = mapPut(mapPut(mapPut(new Map(), 0n, sym("i64")), 1n, sym("f64")), 2n, sym("f64"));
  return (
    al_truthy(xaAirPtwCallArgsOkP(pl3, [[sym("var"), "a"], [sym("var"), "b"], [sym("var"), "c"]], st, sym("f64")))
      ? (
        (!(al_truthy(xaAirPtwCallArgsOkP(pl3, [[sym("var"), "a"], [sym("var"), "a"], [sym("var"), "c"]], st, sym("f64")))))
          ? (
            (!(al_truthy(xaAirPtwCallArgsOkP(pl3, [[sym("var"), "a"], [sym("var"), "b"], [sym("var"), "a"]], st, sym("f64")))))
              ? (
                (!(al_truthy(xaAirPtwCallArgsOkP(pl3, [[sym("var"), "a"], [sym("var"), "b"], [sym("var"), "b"]], st, sym("f64")))))
                  ? (
                    al_truthy(xaAirPtwCallArgsOkP(pl3, [[sym("var"), "iv"], [sym("var"), "a"], [sym("var"), "uv"]], st, km3))
                      ? (
                        (!(al_truthy(xaAirPtwCallArgsOkP(pl3, [[sym("var"), "a"], [sym("var"), "iv"], [sym("var"), "uv"]], st, km3))))
                          ? (
                            al_truthy(xaAirPtwCallArgsOkP(pl3, [[sym("var"), "iv"], [sym("var"), "a"], [sym("var"), "b"]], st, kmDup))
                              ? al_bool((!(al_truthy(xaAirPtwCallArgsOkP(pl3, [[sym("var"), "iv"], [sym("var"), "a"], [sym("var"), "a"]], st, kmDup)))))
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
 * Self-test helper verifying root-PTW `cold-ok` `fbox` alignment (rejecting `fbox` after `call ro_id`, accepting clean `fbox`)
 * and `ext-tc` kill-on-return in `xa-air-ptw-root-xfer`.
 */
export function xaAirPtwStRootFboxOkP(): unknown {
  const iRo = xaAirMkInst(
    [["y", "i64"]],
    "call",
    [[sym("imm-sym"), "ro_id"], [sym("var"), "i"]],
    null,
    null,
    null
  );
  const iAl = xaAirMkInst(
    [["p0", "ptr"]],
    "l.alloc",
    [[sym("imm-i"), 16n], [sym("imm-i"), 4312n]],
    null,
    null,
    null
  );
  const iSt = xaAirMkInst(
    null,
    "l.store",
    [[sym("imm-type"), "f64"], [sym("var"), "p0"], [sym("imm-i"), 8n], [sym("var"), "fv"]],
    null,
    null,
    null
  );
  const iTg = xaAirMkInst([["bx", "val"]], "l.tag", [[sym("var"), "p0"], [sym("imm-i"), 5n]], null, null, null);
  const iFb = xaAirMkInst(
    [["v1", "val"]],
    "call.rt",
    [[sym("imm-sym"), "rt_fbip_f64_vec_set"], [sym("var"), "v"], [sym("var"), "i"], [sym("var"), "bx"]],
    null,
    null,
    null
  );
  const iLf = xaAirMkInst(
    [["v2", "val"]],
    "call",
    [[sym("imm-sym"), "leaf_f"], [sym("var"), "v1"], [sym("var"), "i"]],
    null,
    null,
    null
  );
  const iEx = xaAirMkInst(
    [["c", "val"]],
    "call",
    [[sym("imm-sym"), "b_ext"], [sym("var"), "v"]],
    null,
    null,
    null
  );
  const iL2 = xaAirMkInst(
    [["v3", "val"]],
    "call",
    [[sym("imm-sym"), "leaf_f"], [sym("var"), "v"], [sym("var"), "i"]],
    null,
    null,
    null
  );
  const recL = [null, [cons(0n, "v")], null, sym("f64"), null, null, null, null, null, null, null];
  const tw = mapPut(mapPut(new Map(), "leaf_f", recL), "b_ext", recL);
  const env = [
    tw,
    mapPut(new Map(), "ro_id", true),
    mapPut(new Map(), "leaf_f", sym("f64")),
    mapPut(new Map(), "b_ext", true)
  ];
  const st0 = mapPut(new Map(), "v", cons(sym("f64"), "v"));
  const uses = mapPut(mapPut(new Map(), "p0", 2n), "bx", 1n);
  const rNeg = xaAirPtwRootXfer([iRo, iAl, iSt, iTg, iFb, iLf], 0n, 6n, true, st0, env, uses, new Map(), null, 0n, null);
  const rPos = xaAirPtwRootXfer([iAl, iSt, iTg, iFb, iLf], 0n, 5n, true, st0, env, uses, new Map(), null, 0n, null);
  const rExt = xaAirPtwRootXfer([iEx, iL2], 0n, 2n, null, st0, env, uses, new Map(), null, 0n, null);
  return (
    al_bool((al_len(head(rNeg)) === 0n)) &&
    (
      al_bool((head(tail(rNeg)) === 0n)) &&
      (
        al_bool((al_len(head(rPos)) > 0n)) &&
        (
          al_bool((head(tail(rPos)) === 1n)) &&
          (al_bool((al_len(head(rExt)) === 0n)) && al_bool((head(tail(rExt)) === 1n)))
        )
      )
    )
  );
}

/** Construct a prefixed fresh block/SSA name `<pfx><tag>_<sfx>`. */
export function xaAirPtwNmP(pfx: unknown, s: unknown, fs: unknown): unknown {
  return (pfx + (s + ("_" + fs)));
}

/** True when operand `op` is a `var` carrying the `"fix"` fact in `valtbl`. */
export function xaAirPtwValFixP(op: unknown, valtbl: unknown): unknown {
  return (
    (!(valtbl === null))
      ? (
        al_eq(xaAirVOpTag(op), sym("var"))
          ? xaAirOptLicmTagP(xaAirVValFacts(xaAirVOpArg1(op), valtbl), "fix")
          : null
      )
      : null
  );
}

/**
 * Match a 4-inst cold `fbox` sequence (`l.alloc 16 4312`, `l.store f64`, `l.tag 5`, `call.rt rt_fbip_f{64,32}_vec_set`)
 * starting at `insts[k]`, verifying local-only uses of `p0` (2) and `bx` (1); returns `(kind v idx fv dst)` or nil.
 */
export function xaAirPtwMatchFboxAt(insts: unknown, k: bigint, n: bigint, uses: unknown): unknown {
  if ((al_wrap((k + 4n)) > n)) {
    return null;
  } else {
    const i0 = xaAirVInstAt(insts, k);
    const i1 = xaAirVInstAt(insts, al_wrap((k + 1n)));
    const i2 = xaAirVInstAt(insts, al_wrap((k + 2n)));
    const i3 = xaAirVInstAt(insts, al_wrap((k + 3n)));
    const a0 = xaAirInstArgs(i0);
    const a1 = xaAirInstArgs(i1);
    const a2 = xaAirInstArgs(i2);
    const a3 = xaAirInstArgs(i3);
    const p0 = xaAirPwfDst(i0);
    const bx = xaAirPwfDst(i2);
    const dst = xaAirPwfDst(i3);
    const rtn = (
      (al_equal(xaAirPwfOp(i3), "call.rt") && (xaListLen(a3) === 4n) && (!(dst === null)))
        ? xaAirVCalleeName(a3)
        : null
    );
    const kind = (al_equal(rtn, "rt_fbip_f64_vec_set") ? sym("f64") : (al_equal(rtn, "rt_fbip_f32_vec_set") ? sym("f32") : null));
    if (((!(kind === null)) &&
      (!(p0 === null)) &&
      (!(bx === null)) &&
      (xaAirInstAttrs(i0) === null) &&
      (xaAirInstAttrs(i1) === null) &&
      (xaAirInstAttrs(i2) === null) &&
      (xaAirInstAttrs(i3) === null) &&
      al_equal(xaAirPwfOp(i0), "l.alloc") &&
      al_equal(a0, [[sym("imm-i"), 16n], [sym("imm-i"), 4312n]]) &&
      al_equal(xaAirPwfOp(i1), "l.store") &&
      (xaListLen(a1) === 4n) &&
      al_equal(nth(0n, a1), [sym("imm-type"), "f64"]) &&
      al_equal(xaAirPwfVar(nth(1n, a1)), p0) &&
      al_equal(nth(2n, a1), [sym("imm-i"), 8n]) &&
      al_equal(xaAirPwfOp(i2), "l.tag") &&
      (xaListLen(a2) === 2n) &&
      al_equal(xaAirPwfVar(nth(0n, a2)), p0) &&
      al_equal(nth(1n, a2), [sym("imm-i"), 5n]) &&
      al_equal(xaAirPwfVar(nth(3n, a3)), bx) &&
      (xaAirIpaGetCnt(uses, p0) === 2n) &&
      (xaAirIpaGetCnt(uses, bx) === 1n))) {
      return [kind, nth(1n, a3), nth(2n, a3), nth(3n, a1), dst];
    } else {
      return null;
    }
  }
}

/** Add a `"fix"` fact to `vt` for every `l.fix.word` result of `insts[i..n)` (a fixnum by construction). */
// local
function xaAirPtwFixwordVtInsts(insts: unknown, i: bigint, n: bigint, vt: unknown): unknown {
  if ((i >= n)) {
    return vt;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const d = xaAirPwfDst(ins);
    const e = ((d === null) ? null : (vt.get(d) ?? null));
    return xaAirPtwFixwordVtInsts(insts, al_wrap((i + 1n)), n, (
      ((!(d === null)) && al_equal(xaAirPwfOp(ins), "l.fix.word"))
        ? mapPut(vt, d, (pairp(e) ? [nth(0n, e), nth(1n, e), cons("fix", nth(2n, e))] : [d, "val", ["fix"]]))
        : vt
    ));
  }
}

/** Fixnum-augmented value table over `blocks[b..nb)` for cold `rt_fbip_i64_vec_set` expansion. */
export function xaAirPtwFixwordVt(blocks: unknown, b: bigint, nb: bigint, vt: unknown): unknown {
  if ((b >= nb)) {
    return vt;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirPtwFixwordVt(blocks, al_wrap((b + 1n)), nb, xaAirPtwFixwordVtInsts(insts, 0n, xaAirVNinsts(insts), vt));
  }
}

/** Match an expandable 1-inst `rt_fbip_*_vec_set` at `insts[k]`: `(tag rk v idx val dst width)` or nil. */
export function xaAirPtwMatchFbip1At(insts: unknown, k: bigint, valtbl: unknown): unknown {
  const ins = xaAirVInstAt(insts, k);
  const args = xaAirInstArgs(ins);
  const dst = xaAirPwfDst(ins);
  const rtn = (
    (al_equal(xaAirPwfOp(ins), "call.rt") &&
      (xaAirInstAttrs(ins) === null) &&
      (xaListLen(args) === 4n) &&
      (!(dst === null)))
      ? xaAirVCalleeName(args)
      : null
  );
  if ((rtn === null)) {
    return null;
  } else if (al_equal(rtn, "rt_fbip_i32_vec_set")) {
    return [sym("i32"), sym("i32"), nth(1n, args), nth(2n, args), nth(3n, args), dst, 0n];
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set")) {
    return [sym("u8"), sym("u8"), nth(1n, args), nth(2n, args), nth(3n, args), dst, 0n];
  } else if ((al_equal(rtn, "rt_fbip_i64_vec_set") && al_truthy(xaAirPtwValFixP(nth(3n, args), valtbl)))) {
    return [sym("i64"), sym("i64"), nth(1n, args), nth(2n, args), nth(3n, args), dst, 0n];
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set_u16")) {
    return [sym("u8w"), sym("u8"), nth(1n, args), nth(2n, args), nth(3n, args), dst, 2n];
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set_u32")) {
    return [sym("u8w"), sym("u8"), nth(1n, args), nth(2n, args), nth(3n, args), dst, 4n];
  } else if (al_equal(rtn, "rt_fbip_u8_vec_set_u56")) {
    return [sym("u8w"), sym("u8"), nth(1n, args), nth(2n, args), nth(3n, args), dst, 7n];
  } else {
    return null;
  }
}

/**
 * Match any expandable cold FBIP setter at `insts[k]` whose container is proven of matching kind in `b-st`.
 * Returns `(tag step rk v idx val-or-fv dst width)` or nil.
 */
export function xaAirPtwMatchColdAt(insts: unknown, k: bigint, n: bigint, bSt: unknown, uses: unknown, valtbl: unknown): unknown {
  const fb = xaAirPtwMatchFboxAt(insts, k, n, uses);
  if ((!(fb === null))) {
    const vnm = xaAirPwfVar(nth(1n, fb));
    if (((!(vnm === null)) && al_eq(xaAirPtwVk((bSt.get(vnm) ?? null)), nth(0n, fb)))) {
      return [sym("fbox"), 4n, nth(0n, fb), nth(1n, fb), nth(2n, fb), nth(3n, fb), nth(4n, fb), 0n];
    } else {
      return null;
    }
  } else {
    const f1 = xaAirPtwMatchFbip1At(insts, k, valtbl);
    if ((f1 === null)) {
      return null;
    } else {
      const vnm = xaAirPwfVar(nth(2n, f1));
      if (((!(vnm === null)) && al_eq(xaAirPtwVk((bSt.get(vnm) ?? null)), nth(1n, f1)))) {
        return [nth(0n, f1), 1n, nth(1n, f1), nth(2n, f1), nth(3n, f1), nth(4n, f1), nth(5n, f1), nth(6n, f1)];
      } else {
        return null;
      }
    }
  }
}

/** Emit prefixed `u8` word-store instructions for `width` in `{2, 4, 7}`. */
// local
function xaAirPtwU8wStP(width: unknown, vOp: unknown, vBi: unknown, vIv: unknown, pfx: unknown, fs: unknown): unknown {
  const t1 = xaAirPtwNmP(pfx, "wt1", fs);
  const s1 = xaAirPtwNmP(pfx, "ws1", fs);
  const t2 = xaAirPtwNmP(pfx, "wt2", fs);
  const s2 = xaAirPtwNmP(pfx, "ws2", fs);
  const t3 = xaAirPtwNmP(pfx, "wt3", fs);
  if ((width === 2n)) {
    return [
      xaAirMkInst(
        [[t1, "i16"]],
        "l.trunc",
        [[sym("imm-type"), "i16"], [sym("var"), vIv]],
        null,
        null,
        null
      ),
      xaAirMkInst(
        null,
        "l.storex",
        [
          [sym("imm-type"), "i16"],
          vOp,
          [sym("var"), vBi],
          [sym("imm-i"), 1n],
          [sym("imm-i"), 11n],
          [sym("var"), t1]
        ],
        null,
        null,
        null
      )
    ];
  } else if ((width === 4n)) {
    return [
      xaAirMkInst(
        [[t1, "i32"]],
        "l.trunc",
        [[sym("imm-type"), "i32"], [sym("var"), vIv]],
        null,
        null,
        null
      ),
      xaAirMkInst(
        null,
        "l.storex",
        [
          [sym("imm-type"), "i32"],
          vOp,
          [sym("var"), vBi],
          [sym("imm-i"), 1n],
          [sym("imm-i"), 11n],
          [sym("var"), t1]
        ],
        null,
        null,
        null
      )
    ];
  } else {
    return [
      xaAirMkInst(
        [[t1, "i32"]],
        "l.trunc",
        [[sym("imm-type"), "i32"], [sym("var"), vIv]],
        null,
        null,
        null
      ),
      xaAirMkInst(
        null,
        "l.storex",
        [
          [sym("imm-type"), "i32"],
          vOp,
          [sym("var"), vBi],
          [sym("imm-i"), 1n],
          [sym("imm-i"), 11n],
          [sym("var"), t1]
        ],
        null,
        null,
        null
      ),
      xaAirMkInst([[s1, "i64"]], "l.shr", [[sym("var"), vIv], [sym("imm-i"), 32n]], null, null, null),
      xaAirMkInst(
        [[t2, "i16"]],
        "l.trunc",
        [[sym("imm-type"), "i16"], [sym("var"), s1]],
        null,
        null,
        null
      ),
      xaAirMkInst(
        null,
        "l.storex",
        [
          [sym("imm-type"), "i16"],
          vOp,
          [sym("var"), vBi],
          [sym("imm-i"), 1n],
          [sym("imm-i"), 15n],
          [sym("var"), t2]
        ],
        null,
        null,
        null
      ),
      xaAirMkInst([[s2, "i64"]], "l.shr", [[sym("var"), vIv], [sym("imm-i"), 48n]], null, null, null),
      xaAirMkInst([[t3, "i8"]], "l.trunc", [[sym("imm-type"), "i8"], [sym("var"), s2]], null, null, null),
      xaAirMkInst(
        null,
        "l.storex",
        [
          [sym("imm-type"), "i8"],
          vOp,
          [sym("var"), vBi],
          [sym("imm-i"), 1n],
          [sym("imm-i"), 17n],
          [sym("var"), t3]
        ],
        null,
        null,
        null
      )
    ];
  }
}

/** Build zero-alloc `nogc` index-check + negative-wrap prefix `(b0 b1 b2 b2b b-oob)` jumping to `b-ok(bi)` or `b-oob`. */
// local
function xaAirPtwExpIdxBlks(enm: unknown, bid: unknown, vOp: unknown, idxOp: unknown, bOk: unknown, pfx: unknown, fs: unknown): unknown {
  const bIdx = xaAirPtwNmP(pfx, "idx", fs);
  const bNeg = xaAirPtwNmP(pfx, "neg", fs);
  const bNg2 = xaAirPtwNmP(pfx, "ng2", fs);
  const bOob = xaAirPtwNmP(pfx, "oob", fs);
  const vWi = xaAirPtwNmP(pfx, "wi", fs);
  const vItg = xaAirPtwNmP(pfx, "itg", fs);
  const vIok = xaAirPtwNmP(pfx, "iok", fs);
  const vI = xaAirPtwNmP(pfx, "i", fs);
  const vN = xaAirPtwNmP(pfx, "n", fs);
  const vIc = xaAirPtwNmP(pfx, "ic", fs);
  const vLt0 = xaAirPtwNmP(pfx, "lt0", fs);
  const vI2 = xaAirPtwNmP(pfx, "i2", fs);
  const vU2 = xaAirPtwNmP(pfx, "u2", fs);
  const b0 = xaAirMkBlk(
    bid,
    enm,
    null,
    xaAirListToVec(
      [
        xaAirMkInst([[vWi, "i64"]], "l.val.bits", [idxOp], null, null, null),
        xaAirMkInst([[vItg, "i64"]], "l.and", [[sym("var"), vWi], [sym("imm-i"), 7n]], null, null, null),
        xaAirMkInst([[vIok, "b1"]], "l.eq", [[sym("var"), vItg], [sym("imm-i"), 0n]], null, null, null)
      ]
    ),
    xaAirMkTerm(
      "br",
      [[sym("var"), vIok], [sym("blk-ref"), bIdx, null], [sym("blk-ref"), bOob, null]],
      null,
      null
    ),
    ["cold"]
  );
  const b1 = xaAirMkBlk(
    0n,
    bIdx,
    null,
    xaAirListToVec(
      [
        xaAirMkInst([[vI, "i64"]], "l.sar", [[sym("var"), vWi], [sym("imm-i"), 3n]], null, null, null),
        xaAirMkInst(
          [[vN, "i64"]],
          "l.load",
          [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), 3n]],
          null,
          null,
          null
        ),
        xaAirMkInst([[vIc, "b1"]], "l.ult", [[sym("var"), vI], [sym("var"), vN]], null, null, null)
      ]
    ),
    xaAirMkTerm(
      "br",
      [[sym("var"), vIc], [sym("blk-ref"), bOk, [[sym("var"), vI]]], [sym("blk-ref"), bNeg, null]],
      null,
      null
    ),
    ["cold"]
  );
  const b2 = xaAirMkBlk(
    0n,
    bNeg,
    null,
    xaAirListToVec([xaAirMkInst([[vLt0, "b1"]], "l.lt", [[sym("var"), vI], [sym("imm-i"), 0n]], null, null, null)]),
    xaAirMkTerm(
      "br",
      [[sym("var"), vLt0], [sym("blk-ref"), bNg2, null], [sym("blk-ref"), bOob, null]],
      null,
      null
    ),
    ["cold"]
  );
  const b2b = xaAirMkBlk(
    0n,
    bNg2,
    null,
    xaAirListToVec(
      [
        xaAirMkInst([[vI2, "i64"]], "l.add", [[sym("var"), vI], [sym("var"), vN]], null, null, null),
        xaAirMkInst([[vU2, "b1"]], "l.ult", [[sym("var"), vI2], [sym("var"), vN]], null, null, null)
      ]
    ),
    xaAirMkTerm(
      "br",
      [[sym("var"), vU2], [sym("blk-ref"), bOk, [[sym("var"), vI2]]], [sym("blk-ref"), bOob, null]],
      null,
      null
    ),
    ["cold"]
  );
  const bOb = xaAirMkBlk(
    0n,
    bOob,
    null,
    xaAirListToVec(null),
    xaAirMkTerm("trap", [[sym("imm-sym"), "bounds"]], null, null),
    ["cold"]
  );
  return [b0, b1, b2, b2b, bOb];
}

/** Build zero-alloc `nogc` blocks for an `i32`/`u8`/`i64` cold FBIP match `m`, jumping to `(blk-ref jbn jargs)`. */
// local
function xaAirPtwExpIntBlks(m: unknown, enm: unknown, bid: unknown, pfx: unknown, fs: unknown, jbn: unknown, jargs: unknown): unknown {
  const tag = nth(0n, m);
  const vOp = nth(3n, m);
  const idxOp = nth(4n, m);
  const valOp = nth(5n, m);
  const isI32 = al_eq(tag, sym("i32"));
  const isI64 = al_eq(tag, sym("i64"));
  const bCv = xaAirPtwNmP(pfx, "cv", fs);
  const bNv = xaAirPtwNmP(pfx, "nv", fs);
  const bRg = xaAirPtwNmP(pfx, "rg", fs);
  const bSt = xaAirPtwNmP(pfx, "st", fs);
  const bTi = xaAirPtwNmP(pfx, "ti", fs);
  const bRng = xaAirPtwNmP(pfx, "rng", fs);
  const vBi = xaAirPtwNmP(pfx, "bi", fs);
  const vWv = xaAirPtwNmP(pfx, "wv", fs);
  const vVtg = xaAirPtwNmP(pfx, "vtg", fs);
  const vVok = xaAirPtwNmP(pfx, "vok", fs);
  const vBig = xaAirPtwNmP(pfx, "big", fs);
  const vIv = xaAirPtwNmP(pfx, "iv", fs);
  const vTr = xaAirPtwNmP(pfx, "tr", fs);
  const vSx = xaAirPtwNmP(pfx, "sx", fs);
  const vRok = xaAirPtwNmP(pfx, "rok", fs);
  const ib = xaAirPtwExpIdxBlks(enm, bid, vOp, idxOp, bCv, pfx, fs);
  const b3 = xaAirMkBlk(
    0n,
    bCv,
    [[vBi, "i64", null]],
    xaAirListToVec(
      [
        xaAirMkInst([[vWv, "i64"]], "l.val.bits", [valOp], null, null, null),
        xaAirMkInst([[vVtg, "i64"]], "l.and", [[sym("var"), vWv], [sym("imm-i"), 7n]], null, null, null),
        xaAirMkInst([[vVok, "b1"]], "l.eq", [[sym("var"), vVtg], [sym("imm-i"), 0n]], null, null, null)
      ]
    ),
    xaAirMkTerm(
      "br",
      [
        [sym("var"), vVok],
        [sym("blk-ref"), (al_truthy(isI64) ? bSt : bRg), null],
        [sym("blk-ref"), (al_truthy(isI64) ? bTi : bNv), null]
      ],
      null,
      null
    ),
    ["cold"]
  );
  const b6 = xaAirMkBlk(
    0n,
    bSt,
    null,
    xaAirListToVec(
      (al_truthy(isI64) ? [
        xaAirMkInst([[vIv, "i64"]], "l.sar", [[sym("var"), vWv], [sym("imm-i"), 3n]], null, null, null),
        xaAirMkInst(
          null,
          "l.storex",
          [
            [sym("imm-type"), "i64"],
            vOp,
            [sym("var"), vBi],
            [sym("imm-i"), 8n],
            [sym("imm-i"), 11n],
            [sym("var"), vIv]
          ],
          null,
          null,
          null
        )
      ] : (al_truthy(isI32) ? [
        xaAirMkInst(
          null,
          "l.storex",
          [
            [sym("imm-type"), "i32"],
            vOp,
            [sym("var"), vBi],
            [sym("imm-i"), 4n],
            [sym("imm-i"), 11n],
            [sym("var"), vTr]
          ],
          null,
          null,
          null
        )
      ] : [
        xaAirMkInst(
          [[vTr, "i8"]],
          "l.trunc",
          [[sym("imm-type"), "i8"], [sym("var"), vIv]],
          null,
          null,
          null
        ),
        xaAirMkInst(
          null,
          "l.storex",
          [
            [sym("imm-type"), "i8"],
            vOp,
            [sym("var"), vBi],
            [sym("imm-i"), 1n],
            [sym("imm-i"), 11n],
            [sym("var"), vTr]
          ],
          null,
          null,
          null
        )
      ]))
    ),
    xaAirMkTerm("jump", [[sym("blk-ref"), jbn, jargs]], null, null),
    ["cold"]
  );
  const b8 = xaAirMkBlk(
    0n,
    bTi,
    null,
    xaAirListToVec(null),
    xaAirMkTerm("trap", [[sym("imm-sym"), "int"]], null, null),
    ["cold"]
  );
  if (al_truthy(isI64)) {
    return cons(head(ib), xaAppendFast(tail(ib), [b3, b6, b8]));
  } else {
    const b4 = xaAirMkBlk(
      0n,
      bNv,
      null,
      xaAirListToVec([xaAirMkInst([[vBig, "b1"]], "l.eq", [[sym("var"), vVtg], [sym("imm-i"), 6n]], null, null, null)]),
      xaAirMkTerm(
        "br",
        [[sym("var"), vBig], [sym("blk-ref"), bRng, null], [sym("blk-ref"), bTi, null]],
        null,
        null
      ),
      ["cold"]
    );
    const b5 = xaAirMkBlk(
      0n,
      bRg,
      null,
      xaAirListToVec(
        (
          al_truthy(isI32)
            ? [
              xaAirMkInst([[vIv, "i64"]], "l.sar", [[sym("var"), vWv], [sym("imm-i"), 3n]], null, null, null),
              xaAirMkInst(
                [[vTr, "i32"]],
                "l.trunc",
                [[sym("imm-type"), "i32"], [sym("var"), vIv]],
                null,
                null,
                null
              ),
              xaAirMkInst(
                [[vSx, "i64"]],
                "l.sext",
                [[sym("imm-type"), "i64"], [sym("var"), vTr]],
                null,
                null,
                null
              ),
              xaAirMkInst([[vRok, "b1"]], "l.eq", [[sym("var"), vSx], [sym("var"), vIv]], null, null, null)
            ]
            : [
              xaAirMkInst([[vIv, "i64"]], "l.sar", [[sym("var"), vWv], [sym("imm-i"), 3n]], null, null, null),
              xaAirMkInst([[vRok, "b1"]], "l.ule", [[sym("var"), vIv], [sym("imm-i"), 255n]], null, null, null)
            ]
        )
      ),
      xaAirMkTerm(
        "br",
        [[sym("var"), vRok], [sym("blk-ref"), bSt, null], [sym("blk-ref"), bRng, null]],
        null,
        null
      ),
      ["cold"]
    );
    const b9 = xaAirMkBlk(
      0n,
      bRng,
      null,
      xaAirListToVec(
        [
          xaAirMkInst(
            null,
            "call.rt",
            [[sym("imm-sym"), (al_truthy(isI32) ? "rt_err_i32_rng" : "rt_err_u8_rng")]],
            null,
            null,
            null
          )
        ]
      ),
      xaAirMkTerm("unreachable", null, null, null),
      ["cold"]
    );
    return cons(head(ib), xaAppendFast(tail(ib), [b3, b4, b5, b6, b8, b9]));
  }
}

/** Build zero-alloc `nogc` blocks for an `fbox` or `u8w` cold FBIP match `m`, jumping to `(blk-ref jbn jargs)`. */
// local
function xaAirPtwExpOtherBlks(m: unknown, enm: unknown, bid: unknown, pfx: unknown, fs: unknown, jbn: unknown, jargs: unknown): unknown {
  const tag = nth(0n, m);
  const rk = nth(2n, m);
  const vOp = nth(3n, m);
  const idxOp = nth(4n, m);
  const valOp = nth(5n, m);
  const w = nth(7n, m);
  if (al_eq(tag, sym("fbox"))) {
    const bSt = xaAirPtwNmP(pfx, "fst", fs);
    const vBi = xaAirPtwNmP(pfx, "fbi", fs);
    const vF32 = xaAirPtwNmP(pfx, "ff32", fs);
    const ib = xaAirPtwExpIdxBlks(enm, bid, vOp, idxOp, bSt, pfx, fs);
    const bst = xaAirMkBlk(
      0n,
      bSt,
      [[vBi, "i64", null]],
      xaAirListToVec(
        (
          al_eq(rk, sym("f64"))
            ? [
              xaAirMkInst(
                null,
                "l.storex",
                [[sym("imm-type"), "f64"], vOp, [sym("var"), vBi], [sym("imm-i"), 8n], [sym("imm-i"), 11n], valOp],
                null,
                null,
                null
              )
            ]
            : [
              xaAirMkInst([[vF32, "f32"]], "l.cvt.f32.f64", [valOp], null, null, null),
              xaAirMkInst(
                null,
                "l.storex",
                [
                  [sym("imm-type"), "f32"],
                  vOp,
                  [sym("var"), vBi],
                  [sym("imm-i"), 4n],
                  [sym("imm-i"), 11n],
                  [sym("var"), vF32]
                ],
                null,
                null,
                null
              )
            ]
        )
      ),
      xaAirMkTerm("jump", [[sym("blk-ref"), jbn, jargs]], null, null),
      ["cold"]
    );
    return cons(head(ib), xaAppendFast(tail(ib), [bst]));
  } else {
    const bI1 = xaAirPtwNmP(pfx, "wi1", fs);
    const bI2 = xaAirPtwNmP(pfx, "wi2", fs);
    const bCv = xaAirPtwNmP(pfx, "wcv", fs);
    const bSt = xaAirPtwNmP(pfx, "wst", fs);
    const bOob = xaAirPtwNmP(pfx, "woob", fs);
    const bTi = xaAirPtwNmP(pfx, "wti", fs);
    const vWi = xaAirPtwNmP(pfx, "wwi", fs);
    const vItg = xaAirPtwNmP(pfx, "wit", fs);
    const vIok = xaAirPtwNmP(pfx, "wik", fs);
    const vI = xaAirPtwNmP(pfx, "wi", fs);
    const vN = xaAirPtwNmP(pfx, "wn", fs);
    const vOkn = xaAirPtwNmP(pfx, "won", fs);
    const vLim = xaAirPtwNmP(pfx, "wlm", fs);
    const vIc = xaAirPtwNmP(pfx, "wic", fs);
    const vWv = xaAirPtwNmP(pfx, "wwv", fs);
    const vVtg = xaAirPtwNmP(pfx, "wvt", fs);
    const vVok = xaAirPtwNmP(pfx, "wvk", fs);
    const vIv = xaAirPtwNmP(pfx, "wiv", fs);
    const b0 = xaAirMkBlk(
      bid,
      enm,
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vWi, "i64"]], "l.val.bits", [idxOp], null, null, null),
          xaAirMkInst([[vItg, "i64"]], "l.and", [[sym("var"), vWi], [sym("imm-i"), 7n]], null, null, null),
          xaAirMkInst([[vIok, "b1"]], "l.eq", [[sym("var"), vItg], [sym("imm-i"), 0n]], null, null, null)
        ]
      ),
      xaAirMkTerm(
        "br",
        [[sym("var"), vIok], [sym("blk-ref"), bI1, null], [sym("blk-ref"), bOob, null]],
        null,
        null
      ),
      ["cold"]
    );
    const b1 = xaAirMkBlk(
      0n,
      bI1,
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vI, "i64"]], "l.sar", [[sym("var"), vWi], [sym("imm-i"), 3n]], null, null, null),
          xaAirMkInst(
            [[vN, "i64"]],
            "l.load",
            [[sym("imm-type"), "i64"], vOp, [sym("imm-i"), 3n]],
            null,
            null,
            null
          ),
          xaAirMkInst(
            [[vOkn, "b1"]],
            "l.ule",
            [[sym("imm-i"), al_wrap((w - 1n))], [sym("var"), vN]],
            null,
            null,
            null
          )
        ]
      ),
      xaAirMkTerm(
        "br",
        [[sym("var"), vOkn], [sym("blk-ref"), bI2, null], [sym("blk-ref"), bOob, null]],
        null,
        null
      ),
      ["cold"]
    );
    const b2 = xaAirMkBlk(
      0n,
      bI2,
      null,
      xaAirListToVec(
        [
          xaAirMkInst(
            [[vLim, "i64"]],
            "l.sub",
            [[sym("var"), vN], [sym("imm-i"), al_wrap((w - 1n))]],
            null,
            null,
            null
          ),
          xaAirMkInst([[vIc, "b1"]], "l.ult", [[sym("var"), vI], [sym("var"), vLim]], null, null, null)
        ]
      ),
      xaAirMkTerm(
        "br",
        [[sym("var"), vIc], [sym("blk-ref"), bCv, null], [sym("blk-ref"), bOob, null]],
        null,
        null
      ),
      ["cold"]
    );
    const b3 = xaAirMkBlk(
      0n,
      bCv,
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vWv, "i64"]], "l.val.bits", [valOp], null, null, null),
          xaAirMkInst([[vVtg, "i64"]], "l.and", [[sym("var"), vWv], [sym("imm-i"), 7n]], null, null, null),
          xaAirMkInst([[vVok, "b1"]], "l.eq", [[sym("var"), vVtg], [sym("imm-i"), 0n]], null, null, null)
        ]
      ),
      xaAirMkTerm(
        "br",
        [[sym("var"), vVok], [sym("blk-ref"), bSt, null], [sym("blk-ref"), bTi, null]],
        null,
        null
      ),
      ["cold"]
    );
    const b4 = xaAirMkBlk(
      0n,
      bSt,
      null,
      xaAirListToVec(
        cons(
          xaAirMkInst([[vIv, "i64"]], "l.sar", [[sym("var"), vWv], [sym("imm-i"), 3n]], null, null, null),
          xaAirPtwU8wStP(w, vOp, vI, vIv, pfx, fs)
        )
      ),
      xaAirMkTerm("jump", [[sym("blk-ref"), jbn, jargs]], null, null),
      ["cold"]
    );
    const b5 = xaAirMkBlk(
      0n,
      bOob,
      null,
      xaAirListToVec(null),
      xaAirMkTerm("trap", [[sym("imm-sym"), "bounds"]], null, null),
      ["cold"]
    );
    const b6 = xaAirMkBlk(
      0n,
      bTi,
      null,
      xaAirListToVec(null),
      xaAirMkTerm("trap", [[sym("imm-sym"), "int"]], null, null),
      ["cold"]
    );
    return cons(b0, [b1, b2, b3, b4, b5, b6]);
  }
}

/** Dispatch cold expansion block construction for any match `m` from `xa-air-ptw-match-cold-at`. */
// local
function xaAirPtwBuildExpBlks(m: unknown, enm: unknown, bid: unknown, pfx: unknown, fs: unknown, jbn: unknown, jargs: unknown): unknown {
  const tag = nth(0n, m);
  if ((al_eq(tag, sym("i32")) || al_eq(tag, sym("u8")) || al_eq(tag, sym("i64")))) {
    return xaAirPtwExpIntBlks(m, enm, bid, pfx, fs, jbn, jargs);
  } else {
    return xaAirPtwExpOtherBlks(m, enm, bid, pfx, fs, jbn, jargs);
  }
}

/** Step proven-writable state `st` across one non-matched prefix instruction `ins` inside a cold block (kills on unsafe ops). */
// local
function xaAirPtwColdStepSt(ins: unknown, st: unknown): unknown {
  const op = xaAirPwfOp(ins);
  const args = xaAirInstArgs(ins);
  const dst = xaAirPwfDst(ins);
  if ((al_equal(op, "l.copy") || al_equal(op, "h.refine"))) {
    const v = (pairp(args) ? xaAirPwfVar(head(args)) : null);
    const vk = ((v === null) ? null : (st.get(v) ?? null));
    if ((dst === null)) {
      return st;
    } else if ((vk === null)) {
      return xaAirPwfKill(st, dst);
    } else {
      return mapPut(st, dst, vk);
    }
  } else if ((al_equal(op, "l.select") && (xaListLen(args) === 3n) && (!(dst === null)))) {
    const va = xaAirPwfVar(nth(1n, args));
    const vb = xaAirPwfVar(nth(2n, args));
    const mv = (
      ((va === null) || (vb === null))
        ? null
        : xaAirPtwMeetVal((st.get(va) ?? null), (st.get(vb) ?? null))
    );
    if ((mv === null)) {
      return xaAirPwfKill(st, dst);
    } else {
      return mapPut(st, dst, mv);
    }
  } else if ((al_truthy(xaAirPwfSafeInstP(ins)) ||
    al_truthy(xaAirPtwOvfAluP(op)) ||
    (al_equal(op, "call.rt") &&
      (al_truthy(xaAirPtwTrapRtP(xaAirVCalleeName(args))) ||
        al_truthy(xaAirPtwRoRtP(xaAirVCalleeName(args))))))) {
    return xaAirPtwKillDsts(xaAirInstDsts(ins), st);
  } else {
    return new Map();
  }
}

/** Collect instruction slice `insts[i..n)` into a list. */
// local
function xaAirPtwInstSlice(insts: unknown, i: bigint, n: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaAirPtwInstSlice(insts, al_wrap((i + 1n)), n, cons(xaAirVInstAt(insts, i), acc));
  }
}

/** Find the first expandable cold FBIP setter in `insts[k..n)`: returns `(k m st-at-k)` or nil. */
// local
function xaAirPtwFindColdSplit(insts: unknown, k: bigint, n: bigint, st: unknown, uses: unknown, valtbl: unknown): unknown {
  if (((k >= n) || (al_len(st) === 0n))) {
    return null;
  } else {
    const m = xaAirPtwMatchColdAt(insts, k, n, st, uses, valtbl);
    if ((!(m === null))) {
      return [k, m, st];
    } else {
      return xaAirPtwFindColdSplit(insts, al_wrap((k + 1n)), n, xaAirPtwColdStepSt(xaAirVInstAt(insts, k), st), uses, valtbl);
    }
  }
}

/** Strictly tail-recursive cold-block split loop accumulating `(head . extras)` in reverse into `acc`. */
// local
function xaAirPtwSplitColdLoop(blk: unknown, b: bigint, bSt: unknown, uses: unknown, valtbl: unknown, pfx: unknown, step: bigint, acc: unknown): unknown {
  if (((step >= 64n) ||
    (bSt === null) ||
    (al_len(bSt) === 0n) ||
    (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")))) ||
    (!(xaAirBlkParams(blk) === null)))) {
    if ((acc === null)) {
      return null;
    } else {
      const rs = reverse(cons(blk, acc));
      return cons(head(rs), tail(rs));
    }
  } else {
    const insts = xaAirBlkInsts(blk);
    const n = xaAirVNinsts(insts);
    const hit = xaAirPtwFindColdSplit(insts, 0n, n, bSt, uses, valtbl);
    if ((hit === null)) {
      if ((acc === null)) {
        return null;
      } else {
        const rs = reverse(cons(blk, acc));
        return cons(head(rs), tail(rs));
      }
    } else {
      const k = nth(0n, hit);
      const m = nth(1n, hit);
      const st = nth(2n, hit);
      const slen = nth(1n, m);
      const vOp = nth(3n, m);
      const dst = nth(6n, m);
      const term = xaAirBlkTerm(blk);
      const targs = ((term === null) ? null : xaAirTermArgs(term));
      const fs = ((step === 0n) ? al_str(b) : (al_str(b) + ("_" + al_str(step))));
      const soleJump = (
        al_bool((k === 0n)) &&
        (
          al_bool((slen === n)) &&
          (
            al_bool((!(term === null))) &&
            (
              al_equal(al_str(xaAirTermOp(term)), "jump") &&
              (
                pairp(targs) &&
                (
                  al_bool((tail(targs) === null)) &&
                  (
                    al_eq(xaAirVOpTag(head(targs)), sym("blk-ref")) &&
                    al_bool((xaAirIpaGetCnt(uses, dst) === xaAirPtwCountVarOps(xaAirVOpArg2(head(targs)), dst, 0n)))
                  )
                )
              )
            )
          )
        )
      );
      if (al_truthy(soleJump)) {
        const jbn = xaAirVOpArg1(head(targs));
        const jargs = xaAirOptSubstOps(xaAirVOpArg2(head(targs)), mapPut(new Map(), dst, vOp), null);
        const er = xaAirPtwBuildExpBlks(m, xaAirBlkName(blk), ((acc === null) ? b : 0n), pfx, fs, jbn, jargs);
        if ((acc === null)) {
          return er;
        } else {
          const rs = xaAppendFast(reverse(acc), cons(head(er), tail(er)));
          return cons(head(rs), tail(rs));
        }
      } else {
        const ctNm = xaAirPtwNmP(pfx, "ct", fs);
        const copyI = xaAirMkInst(
          [[dst, "val"]],
          "h.refine",
          [vOp, [sym("imm-fact"), ["kind", xaAirPtwKindStr(nth(2n, m))]]],
          null,
          null,
          null
        );
        const ctIns = xaAirListToVec(cons(copyI, xaAirPtwInstSlice(insts, al_wrap((k + slen)), n, null)));
        const ctBlk = xaAirMkBlk(0n, ctNm, null, ctIns, term, ["cold"]);
        const vnm = xaAirPwfVar(vOp);
        const st1 = mapPut(st, dst, (st.get(vnm) ?? null));
        if ((k === 0n)) {
          const er = xaAirPtwBuildExpBlks(m, xaAirBlkName(blk), ((acc === null) ? b : 0n), pfx, fs, ctNm, null);
          return xaAirPtwSplitColdLoop(ctBlk, b, st1, uses, valtbl, pfx, al_wrap((step + 1n)), xaRevPrepend(cons(head(er), tail(er)), acc));
        } else {
          const enNm = xaAirPtwNmP(pfx, "en", fs);
          const hdBlk = xaAirMkBlk(
            ((acc === null) ? b : 0n),
            xaAirBlkName(blk),
            null,
            xaAirListToVec(xaAirPtwInstSlice(insts, 0n, k, null)),
            xaAirMkTerm("jump", [[sym("blk-ref"), enNm, null]], null, null),
            xaAirBlkAttrs(blk)
          );
          const er = xaAirPtwBuildExpBlks(m, enNm, 0n, pfx, fs, ctNm, null);
          return xaAirPtwSplitColdLoop(ctBlk, b, st1, uses, valtbl, pfx, al_wrap((step + 1n)), xaRevPrepend(cons(hdBlk, cons(head(er), tail(er))), acc));
        }
      }
    }
  }
}

/**
 * Generalized cold FBIP block splitter/expander: handles 1-inst, 4-inst fbox, prefix-sunk, and cfg-dce-merged
 * cold blocks (up to 16 splits/block), returning `(head-blk . extra-blks)` or nil when no expansion applies.
 */
export function xaAirPtwSplitColdBlk(blk: unknown, b: bigint, bSt: unknown, uses: unknown, valtbl: unknown, pfx: unknown, step: bigint): unknown {
  return xaAirPtwSplitColdLoop(blk, b, bSt, uses, valtbl, pfx, step, null);
}

/** Expand all proven cold FBIP blocks across `blocks[b..nb)` using `xa-air-ptw-split-cold-blk`. */
export function xaAirPtwInlineColdBlksEx(blocks: unknown, b: bigint, nb: bigint, nameSt: unknown, uses: unknown, valtbl: unknown, pfx: unknown, acc: unknown, extra: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(xaAppendFast(reverse(acc), extra));
  } else {
    const blk = al_vec_ref(blocks, b);
    const bSt = (nameSt.get(xaAirBlkName(blk)) ?? null);
    const er = xaAirPtwSplitColdBlk(blk, b, bSt, uses, valtbl, pfx, 0n);
    if ((er === null)) {
      return xaAirPtwInlineColdBlksEx(blocks, al_wrap((b + 1n)), nb, nameSt, uses, valtbl, pfx, cons(blk, acc), extra);
    } else {
      return xaAirPtwInlineColdBlksEx(blocks, al_wrap((b + 1n)), nb, nameSt, uses, valtbl, pfx, cons(head(er), acc), xaAppendFast(extra, tail(er)));
    }
  }
}

/** Compute block-name -> entry-state map from converged `exits`, `preds`, `est`, and `deadf`. */
export function xaAirPtwNameEntries(blocks: unknown, i: bigint, nb: bigint, preds: unknown, exits: unknown, est: unknown, deadf: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return acc;
  } else if (deadf.has(i)) {
    return xaAirPtwNameEntries(blocks, al_wrap((i + 1n)), nb, preds, exits, est, deadf, acc);
  } else {
    const blk = al_vec_ref(blocks, i);
    const es = (preds.get(i) ?? null);
    const bps = xaAirBlkParams(blk);
    const st0 = (((i === 0n) && (es === null)) ? est : ((i === 0n) ? tail(xaAirPtwJoinEdges(es, exits, bps, est, new Map(), null, true, deadf)) : (() => {
      const jr = xaAirPtwJoinEdges(es, exits, bps, new Map(), new Map(), true, true, deadf);
      return xaAirR2mMergeMap(mapKeys(tail(jr)), tail(jr), xaAirPtwKillParams(bps, head(jr)));
    })()));
    return xaAirPtwNameEntries(blocks, al_wrap((i + 1n)), nb, preds, exits, est, deadf, ((al_len(st0) > 0n) ? mapPut(acc, xaAirBlkName(blk), st0) : acc));
  }
}

/** Scan one reachable body block `insts[i..n)` for `lv-wdisp` safety, allowing expandable cold FBIP setters. */
// local
function xaAirOptLoopWfScanInsts(insts: unknown, i: bigint, n: bigint, coldP: unknown, uses: unknown, valtbl: unknown, expCalls: unknown, expReqs: unknown, hasExp: unknown): unknown {
  if ((i >= n)) {
    return [true, expCalls, expReqs, hasExp];
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    if (al_truthy(xaAirPwfSafeInstP(ins))) {
      return xaAirOptLoopWfScanInsts(insts, al_wrap((i + 1n)), n, coldP, uses, valtbl, expCalls, expReqs, hasExp);
    } else if ((al_equal(op, "call.rt") &&
      (al_truthy(xaAirPtwTrapRtP(xaAirVCalleeName(args))) ||
        al_truthy(xaAirPtwRoRtP(xaAirVCalleeName(args)))))) {
      return xaAirOptLoopWfScanInsts(insts, al_wrap((i + 1n)), n, coldP, uses, valtbl, expCalls, expReqs, hasExp);
    } else if (al_truthy(coldP)) {
      const fb = xaAirPtwMatchFboxAt(insts, i, n, uses);
      if (((!(fb === null)) && (!(xaAirPwfVar(nth(1n, fb)) === null)))) {
        return xaAirOptLoopWfScanInsts(insts, al_wrap((i + 4n)), n, coldP, uses, valtbl, mapPut(expCalls, nth(4n, fb), nth(1n, fb)), cons(cons(xaAirPwfVar(nth(1n, fb)), nth(0n, fb)), expReqs), true);
      } else {
        const f1 = xaAirPtwMatchFbip1At(insts, i, valtbl);
        if (((!(f1 === null)) && (!(xaAirPwfVar(nth(2n, f1)) === null)))) {
          return xaAirOptLoopWfScanInsts(insts, al_wrap((i + 1n)), n, coldP, uses, valtbl, mapPut(expCalls, nth(5n, f1), nth(2n, f1)), cons(cons(xaAirPwfVar(nth(2n, f1)), nth(1n, f1)), expReqs), true);
        } else {
          return sym("no");
        }
      }
    } else {
      return sym("no");
    }
  }
}

/** True when terminator `term` is safe inside a writable-versioned loop body. */
// local
function xaAirOptLoopWfTermOkP(term: unknown): unknown {
  const top = ((term === null) ? "" : al_str(xaAirTermOp(term)));
  return (
    al_equal(top, "jump") ||
    (
      al_equal(top, "br") ||
      (
        al_equal(top, "switch") ||
        (
          al_equal(top, "ret") ||
          (al_equal(top, "trap") || (al_equal(top, "unreachable") || al_equal(top, "tailcall")))
        )
      )
    )
  );
}

/** Scan all reachable body blocks `ids` for `lv-wdisp` safety + expandable cold FBIP blocks; returns `(exp-blks exp-calls exp-reqs)` or `'no`. */
export function xaAirOptLoopWfScanRs(ids: unknown, blocks: unknown, uses: unknown, valtbl: unknown, expBlks: unknown, expCalls: unknown, expReqs: unknown): unknown {
  if ((ids === null)) {
    return [expBlks, expCalls, expReqs];
  } else {
    const b = head(ids);
    const blk = al_vec_ref(blocks, b);
    const at = xaAirBlkAttrs(blk);
    const coldP = (al_truthy(xaAirVHasAttrP(at, "cold")) ? al_bool((xaAirBlkParams(blk) === null)) : null);
    if ((al_truthy(xaAirVHasAttrP(at, "handler")) ||
      (!al_truthy(xaAirOptLoopWfTermOkP(xaAirBlkTerm(blk)))))) {
      return sym("no");
    } else {
      const insts = xaAirBlkInsts(blk);
      const r = xaAirOptLoopWfScanInsts(insts, 0n, al_len(insts), coldP, uses, valtbl, expCalls, expReqs, null);
      if (al_eq(r, sym("no"))) {
        return sym("no");
      } else {
        return xaAirOptLoopWfScanRs(tail(ids), blocks, uses, valtbl, (al_truthy(nth(3n, r)) ? mapPut(expBlks, b, true) : expBlks), nth(1n, r), nth(2n, r));
      }
    }
  }
}

/** O(N) memoized identity worklist resolving `ws` to one common length-stable header param `hp`, stepping through `exp-calls`. */
// local
function xaAirOptLoopIdentExWl(ws: unknown, lp: unknown, fx_2: unknown, rs: unknown, expCalls: unknown, seen: unknown, hp: unknown, n: bigint): unknown {
  if ((ws === null)) {
    return hp;
  } else if (((n > 256n) || (!al_truthy(xaAirOptLicmVarP(head(ws)))))) {
    return null;
  } else {
    const vn = nth(1n, head(ws));
    if (seen.has(vn)) {
      return xaAirOptLoopIdentExWl(tail(ws), lp, fx_2, rs, expCalls, seen, hp, n);
    } else {
      const site = xaAirOptLicmSite(vn, al_vec_ref(fx_2, 2n), al_vec_ref(fx_2, 0n));
      const b = (pairp(site) ? nth(0n, site) : null);
      const ins = (pairp(site) ? nth(1n, site) : null);
      if ((b === null)) {
        return null;
      } else if ((!(ins === null))) {
        const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
        const args = xaAirInstArgs(ins);
        const ec = (expCalls.get(vn) ?? null);
        if ((!(ec === null))) {
          return xaAirOptLoopIdentExWl(cons(ec, tail(ws)), lp, fx_2, rs, expCalls, mapPut(seen, vn, true), hp, al_wrap((n + 1n)));
        } else if (((al_equal(op, "l.copy") || al_equal(op, "h.refine")) && pairp(args))) {
          return xaAirOptLoopIdentExWl(cons(head(args), tail(ws)), lp, fx_2, rs, expCalls, mapPut(seen, vn, true), hp, al_wrap((n + 1n)));
        } else if ((al_equal(op, "l.select") && (xaListLen(args) === 3n))) {
          return xaAirOptLoopIdentExWl(cons(nth(1n, args), cons(nth(2n, args), tail(ws))), lp, fx_2, rs, expCalls, mapPut(seen, vn, true), hp, al_wrap((n + 1n)));
        } else {
          return null;
        }
      } else if ((b === al_vec_ref(lp, 0n))) {
        if ((!(hp === null))) {
          if (al_equal(hp, vn)) {
            return xaAirOptLoopIdentExWl(tail(ws), lp, fx_2, rs, expCalls, seen, hp, n);
          } else {
            return null;
          }
        } else if (al_truthy(xaAirOptLoopLenstableP(vn, lp, fx_2))) {
          return xaAirOptLoopIdentExWl(tail(ws), lp, fx_2, rs, expCalls, seen, vn, n);
        } else {
          return null;
        }
      } else if ((!((al_vec_ref(lp, 1n)).has(b)))) {
        return null;
      } else {
        const blk = al_vec_ref(al_vec_ref(fx_2, 0n), b);
        const as = xaAirOptLoopInArgs(
          xaAirOptLoopParamIdx(xaAirBlkParams(blk), vn, 0n),
          xaAirOptLicmBodyOrder(((al_vec_ref(fx_2, 3n)).get(b) ?? null), rs, null),
          al_vec_ref(fx_2, 0n),
          xaAirBlkName(blk),
          null
        );
        if ((al_eq(as, sym("no")) || (as === null))) {
          return null;
        } else {
          return xaAirOptLoopIdentExWl(xaAppendFast(as, tail(ws)), lp, fx_2, rs, expCalls, mapPut(seen, vn, true), hp, al_wrap((n + 1n)));
        }
      }
    }
  }
}

/** Resolve every `(vnm . rk)` in `reqs` (setter sites + cold FBIP blocks) to length-stable `hps` (<= 4) with exact kind facts. */
export function xaAirOptLoopWfHpsEx(reqs: unknown, lp: unknown, fx_2: unknown, rs: unknown, expCalls: unknown, acc: unknown, kmap: unknown): unknown {
  if ((reqs === null)) {
    if ((acc === null)) {
      return sym("no");
    } else {
      return cons(acc, kmap);
    }
  } else {
    const req = head(reqs);
    const vnm = head(req);
    const rk = tail(req);
    const kstr = xaAirPtwKindStr(rk);
    const hp = (
      (kstr === null)
        ? null
        : xaAirOptLoopIdentExWl([[sym("var"), vnm]], lp, fx_2, rs, expCalls, new Map(), null, 0n)
    );
    const k = (
      (hp === null)
        ? -1n
        : xaAirOptLoopParamIdx(xaAirBlkParams(al_vec_ref(al_vec_ref(fx_2, 0n), al_vec_ref(lp, 0n))), hp, 0n)
    );
    const la = ((k < 0n) ? null : nth(k, al_vec_ref(lp, 6n)));
    const laOk = (
      (!(hp === null))
        ? (
          al_truthy(xaAirOptLicmVarP(la))
            ? al_equal((
              al_equal(nth(1n, la), hp)
                ? hp
                : xaAirOptLoopIdentExWl([la], lp, fx_2, rs, expCalls, new Map(), null, 0n)
            ), hp)
            : null
        )
        : null
    );
    const kindOk = (
      al_truthy(laOk)
        ? xaAirOptLoopKindP(xaAirOptLicmFactsOf(hp, al_vec_ref(fx_2, 2n)), kstr)
        : null
    );
    const oldK = (al_truthy(kindOk) ? (kmap.get(hp) ?? null) : null);
    if (((!al_truthy(kindOk)) || ((!(oldK === null)) && (!(al_eq(oldK, rk)))))) {
      return sym("no");
    } else if ((!(oldK === null))) {
      return xaAirOptLoopWfHpsEx(tail(reqs), lp, fx_2, rs, expCalls, acc, kmap);
    } else if ((al_len(kmap) >= 4n)) {
      return sym("no");
    } else {
      return xaAirOptLoopWfHpsEx(tail(reqs), lp, fx_2, rs, expCalls, cons(hp, acc), mapPut(kmap, hp, rk));
    }
  }
}

/** Collect `(v . kind)` requirements from setter sites `sites` onto `acc`. */
export function xaAirOptLoopWfSiteReqs(sites: unknown, acc: unknown): unknown {
  if ((sites === null)) {
    return acc;
  } else {
    return xaAirOptLoopWfSiteReqs(tail(sites), cons(cons(nth(4n, head(sites)), nth(5n, head(sites))), acc));
  }
}

/** True when no key in map `m` starts with `pfx`. */
// local
function xaAirOptLoopPfxFreeM(m: unknown, pfx: unknown): unknown {
  return xaAirOptBwPfxFreeM(m, pfx);
}

/** Pick a fresh `"lvw<k>_"` prefix absent from `blkidx`, `valtbl`, and `taken`. */
// local
function xaAirOptLoopLvwPfx(k: bigint, blkidx: unknown, valtbl: unknown, taken: unknown): unknown {
  const p = ("lvw" + (al_str(k) + "_"));
  if ((al_truthy(xaAirOptLoopPfxFreeM(blkidx, p)) &&
    al_truthy(xaAirOptLoopPfxFreeM(valtbl, p)) &&
    al_truthy(xaAirOptLoopPfxFreeM(taken, p)))) {
    return p;
  } else {
    return xaAirOptLoopLvwPfx(al_wrap((k + 1n)), blkidx, valtbl, taken);
  }
}

/** Build cloned `c-bst` (`cloned_v -> (rk . hp)`) from `exp-reqs`, `vmap`, and `kmap`. */
// local
function xaAirOptLoopWfCloneSt(expReqs: unknown, vmap: unknown, lp: unknown, fx_2: unknown, rs: unknown, expCalls: unknown, kmap: unknown, acc: unknown): unknown {
  if ((expReqs === null)) {
    return acc;
  } else {
    const req = head(expReqs);
    const ov = head(req);
    const rk = tail(req);
    const hp = xaAirOptLoopIdentExWl([[sym("var"), ov]], lp, fx_2, rs, expCalls, new Map(), null, 0n);
    const cv0 = (vmap.get(ov) ?? null);
    const cv = ((cv0 === null) ? ov : xaAirPwfVar(cv0));
    return xaAirOptLoopWfCloneSt(tail(expReqs), vmap, lp, fx_2, rs, expCalls, kmap, (
      (stringp(cv) && (!(hp === null)) && al_eq((kmap.get(hp) ?? null), rk))
        ? mapPut(acc, cv, cons(rk, hp))
        : acc
    ));
  }
}

/** Copy `"fix"` facts across `vmap` into cloned `valtbl` so `rt_fbip_i64_vec_set` expansion sees cloned `fix` vars. */
// local
function xaAirOptLoopWfCloneVt(ks: unknown, vmap: unknown, vt0: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const ov = head(ks);
    const cv0 = (vmap.get(ov) ?? null);
    const cv = ((cv0 === null) ? null : xaAirPwfVar(cv0));
    const ent = (vt0.get(ov) ?? null);
    return xaAirOptLoopWfCloneVt(tail(ks), vmap, vt0, ((stringp(cv) && pairp(ent)) ? mapPut(acc, cv, ent) : acc));
  }
}

/** True when any instruction in `blks` still calls an `rt_fbip_*_vec_set` routine (fail-closed expansion check). */
// local
function xaAirOptLoopHasFbipBlksP(blks: unknown): unknown {
  if ((blks === null)) {
    return null;
  } else {
    const ins = xaAirBlkInsts(head(blks));
    const n = al_len(ins);
    if (al_truthy(xaAirOptLoopHasFbipInstsP(ins, 0n, n))) {
      return true;
    } else {
      return xaAirOptLoopHasFbipBlksP(tail(blks));
    }
  }
}

/** True when any instruction in `ins[i..n)` calls an `rt_fbip_*_vec_set` runtime routine. */
// local
function xaAirOptLoopHasFbipInstsP(ins: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const in0 = al_vec_ref(ins, i);
    if ((al_equal(xaAirPwfOp(in0), "call.rt") &&
      al_truthy(xaAirPtwFbipRtP(xaAirVCalleeName(xaAirInstArgs(in0)))))) {
      return true;
    } else {
      return xaAirOptLoopHasFbipInstsP(ins, al_wrap((i + 1n)), n);
    }
  }
}

/** Walk cloned blocks `cblks`, expanding every block in `cm` via `xa-air-ptw-split-cold-blk` (fails closed -> `'fail`). */
// local
function xaAirOptLoopWfExpWalk(cblks: unknown, cm: unknown, cBst: unknown, uses: unknown, vt: unknown, pfx: unknown, bid: bigint, acc: unknown, extra: unknown): unknown {
  if ((cblks === null)) {
    return xaAppendFast(reverse(acc), extra);
  } else {
    const blk = head(cblks);
    const bn = xaAirBlkName(blk);
    if ((!cm.has(bn))) {
      return xaAirOptLoopWfExpWalk(tail(cblks), cm, cBst, uses, vt, pfx, al_wrap((bid + 1n)), cons(blk, acc), extra);
    } else {
      const er = xaAirPtwSplitColdBlk(blk, bid, cBst, uses, vt, pfx, 0n);
      if (((er === null) || al_truthy(xaAirOptLoopHasFbipBlksP(cons(head(er), tail(er)))))) {
        return sym("fail");
      } else {
        return xaAirOptLoopWfExpWalk(tail(cblks), cm, cBst, uses, vt, pfx, al_wrap((bid + 1n)), cons(head(er), acc), xaAppendFast(extra, tail(er)));
      }
    }
  }
}

/** Map original block ids `ids` through `blocks` and `bmap` into a set of cloned block names. */
// local
function xaAirOptLoopWfCloneBset(ids: unknown, blocks: unknown, bmap: unknown, acc: unknown): unknown {
  if ((ids === null)) {
    return acc;
  } else {
    const cn = (bmap.get(xaAirBlkName(al_vec_ref(blocks, head(ids)))) ?? null);
    return xaAirOptLoopWfCloneBset(tail(ids), blocks, bmap, ((cn === null) ? acc : mapPut(acc, cn, true)));
  }
}

/** Expand reachable cold FBIP blocks in fast-clone `cblks` under writable plan `wf`; returns expanded `cblks` or `'fail`. */
export function xaAirOptLoopWfExpandClone(cblks: unknown, wf: unknown, lp: unknown, fx_2: unknown, blocks: unknown, bmap: unknown, vmap: unknown, taken: unknown): unknown {
  const expBlks = nth(4n, wf);
  if (((expBlks === null) || (al_len(expBlks) === 0n))) {
    return cblks;
  } else {
    const cv = xaAirListToVec(cblks);
    const uses = xaAirPwfUses(cv, 0n, al_len(cv), new Map());
    const vt = xaAirOptLoopWfCloneVt(mapKeys(vmap), vmap, al_vec_ref(fx_2, 2n), al_vec_ref(fx_2, 2n));
    const cBst = xaAirOptLoopWfCloneSt(nth(7n, wf), vmap, lp, fx_2, nth(8n, wf), nth(5n, wf), nth(6n, wf), new Map());
    const cm = xaAirOptLoopWfCloneBset(mapKeys(expBlks), blocks, bmap, new Map());
    const pfx = xaAirOptLoopLvwPfx(0n, al_vec_ref(fx_2, 1n), al_vec_ref(fx_2, 2n), taken);
    return xaAirOptLoopWfExpWalk(cblks, cm, cBst, uses, vt, pfx, 0n, null, null);
  }
}

/**
 * True when `fn` is already a whole-function zero-alloc leaf PTW candidate (PTW hoists writability at function entry
 * without duplicating the loop inside the wrapper or blocking `uiv_` induction-variable descaling).
 */
// local
function xaAirOptLoopWbcePtwInstsP(insts: unknown, i: bigint, n: bigint, coldP: unknown, uses: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    if ((al_truthy(xaAirPwfSafeInstP(ins)) || al_truthy(xaAirPtwOvfAluP(op)))) {
      return xaAirOptLoopWbcePtwInstsP(insts, al_wrap((i + 1n)), n, coldP, uses);
    } else if ((al_equal(op, "call.rt") &&
      al_truthy((() => {
        const rtn = xaAirVCalleeName(args);
        return al_or(
          xaAirPtwTrapRtP(rtn),
          () => al_or(
            (
              al_truthy(xaAirPtwFbipRtP(rtn))
                ? al_bool((!(al_eq(xaAirPwfRtKind(rtn), sym("strbuf")))))
                : null
            ),
            () => xaAirPtwRoRtP(rtn)
          )
        );
      })()))) {
      return xaAirOptLoopWbcePtwInstsP(insts, al_wrap((i + 1n)), n, coldP, uses);
    } else if ((al_truthy(coldP) && (!(xaAirPtwMatchFboxAt(insts, i, n, uses) === null)))) {
      return xaAirOptLoopWbcePtwInstsP(insts, al_wrap((i + 4n)), n, coldP, uses);
    } else {
      return null;
    }
  }
}

/** True when every block in `blocks[b..nb)` is a safe zero-alloc leaf block for whole-function PTW hoisting. */
// local
function xaAirOptLoopWbcePtwBlksP(blocks: unknown, b: bigint, nb: bigint, uses: unknown): unknown {
  if ((b >= nb)) {
    return true;
  } else {
    const blk = al_vec_ref(blocks, b);
    const at = xaAirBlkAttrs(blk);
    const tm = xaAirBlkTerm(blk);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const coldP = (al_truthy(xaAirVHasAttrP(at, "cold")) ? al_bool((xaAirBlkParams(blk) === null)) : null);
    if ((al_truthy(xaAirVHasAttrP(at, "handler")) ||
      (!(al_equal(top, "jump") ||
        al_equal(top, "br") ||
        al_equal(top, "switch") ||
        al_equal(top, "ret") ||
        al_equal(top, "trap") ||
        al_equal(top, "unreachable"))))) {
      return null;
    } else {
      const ins = xaAirBlkInsts(blk);
      if (al_truthy(xaAirOptLoopWbcePtwInstsP(ins, 0n, al_len(ins), coldP, uses))) {
        return xaAirOptLoopWbcePtwBlksP(blocks, al_wrap((b + 1n)), nb, uses);
      } else {
        return null;
      }
    }
  }
}

/** Skip pre-PTW `'wbce` loop duplication when `fn` is already a self-contained zero-alloc leaf PTW candidate. */
export function xaAirOptLoopWbceSkipPtwP(fn: unknown): unknown {
  const nm = xaAirFnName(fn);
  const nl = al_len(nm);
  const at = xaAirFnAttrs(fn);
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  return (
    (nb >= 2n)
      ? (
        al_truthy(xaAirVHasAttrP(at, "loop-opt"))
          ? (
            (!(al_truthy(xaAirVHasAttrP(at, "entry"))))
              ? (
                (!(al_truthy(xaAirVHasAttrP(at, "acr-preempt"))))
                  ? (
                    (!(al_truthy(xaAirVHasAttrP(at, "wproof-calls"))))
                      ? (
                        (!(al_truthy(xaAirVHasAttrP(at, "ffi-export"))))
                          ? (
                            (!al_truthy(xaAirPtwForbidAttrP(fn)))
                              ? (
                                (!((nl >= 5n) && al_truthy(stringEqAt(nm, al_wrap((nl - 5n)), "__pwf"))))
                                  ? (
                                    (!al_truthy(xaAirPtwHasPfxP(mapKeys(xaAirFnBlkidx(fn)))))
                                      ? (
                                        (!al_truthy(xaAirPtwHasPfxP(mapKeys(xaAirFnValtbl(fn)))))
                                          ? (
                                            (!(xaAirPtwPickParams(xaAirBlkParams(al_vec_ref(blocks, 0n)), 0n, 8n, null) === null))
                                              ? xaAirOptLoopWbcePtwBlksP(blocks, 0n, nb, xaAirPwfUses(blocks, 0n, nb, new Map()))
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

/**
 * IV-free writable-only loop versioning (`'wbce`) for non-counted/indirect loops: hoists `sandbox != 2`,
 * `rt_w1d_vec_writable`, and pairwise disjointness into one `lv-wdisp` block and expands cold FBIP blocks in the clone.
 */
export function xaAirOptLoopWbce(fn: unknown, fx_2: unknown, lp: unknown): unknown {
  const wf = xaAirOptLoopWfPlan(fx_2, lp, null, null, null);
  if ((wf === null)) {
    return null;
  } else {
    const blocks = al_vec_ref(fx_2, 0n);
    const rg = xaAirOptLoopRegion(lp, fx_2);
    const defs = xaAirOptLoopDefs(tail(rg), blocks, new Map());
    const us = mapKeys(xaAirOptLoopOutUses(blocks, 0n, al_len(blocks), head(rg), defs, new Map()));
    const lc = (
      (us === null)
        ? cons(new Map(), new Map())
        : xaAirOptLoopLcssaMulti(lp, fx_2, rg, defs, new Map())
    );
    if (al_eq(lc, sym("no"))) {
      return null;
    } else {
      const dk = xaAirOptLoopDisp(lp, fx_2, tail(lc));
      const wc = xaAirOptLoopWfConds(wf, al_vec_ref(dk, 2n), xaAirOptLoopMs(al_vec_ref(dk, 3n)), null, fx_2);
      const ok = ((wc === null) ? null : xaAirOptLoopAll(head(wc), tail(wc), fx_2));
      if ((ok === null)) {
        return null;
      } else {
        const ms = tail(ok);
        const cl = xaAirOptLoopClone(
          xaAirOptLoopCurBlks(tail(rg), head(lc), blocks, null),
          fx_2,
          "_lf",
          al_vec_ref(ms, 1n)
        );
        const bmap = al_vec_ref(cl, 1n);
        const hn = al_vec_ref(lp, 5n);
        const fh = (bmap.get(hn) ?? null);
        const cb1 = xaAirOptLoopWfForce(nth(0n, wf), al_vec_ref(cl, 0n), blocks, bmap, nth(3n, wf));
        const cb2 = xaAirOptLoopWfExpandClone(cb1, wf, lp, fx_2, blocks, bmap, al_vec_ref(cl, 2n), al_vec_ref(cl, 3n));
        if (al_eq(cb2, sym("fail"))) {
          return null;
        } else {
          const cb3 = xaAirOptLoopMarkFh(cb2, fh);
          const dps = xaAirSroaParamVars(al_vec_ref(dk, 1n), null);
          const d1 = xaAirMkBlk(
            -1n,
            al_vec_ref(dk, 0n),
            al_vec_ref(dk, 1n),
            xaAirListToVec(reverse(al_vec_ref(ms, 0n))),
            xaAirMkTerm("br", [head(ok), [sym("blk-ref"), fh, dps], [sym("blk-ref"), hn, dps]], null, null),
            ["lv-wdisp"]
          );
          return cons(xaAirOptLoopAssemble(fn, fx_2, lp, head(lc), cons(d1, cb3), al_vec_ref(dk, 0n)), [hn, fh]);
        }
      }
    }
  }
}

/** True when any block in `blocks[b..nb)` has a `"handler"` attribute. */
// local
function xaAirPtwRootHasHandlerP(blocks: unknown, b: bigint, nb: bigint): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(al_vec_ref(blocks, b)), "handler"))) {
    return true;
  } else {
    return xaAirPtwRootHasHandlerP(blocks, al_wrap((b + 1n)), nb);
  }
}

/** True when any instruction or tailcall in `blocks[b..nb)` directly calls a function in `twins`. */
// local
function xaAirPtwRootHasTwinCallP(blocks: unknown, b: bigint, nb: bigint, twins: unknown): unknown {
  if (((b >= nb) || (al_len(twins) === 0n))) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, b);
    const ins = xaAirBlkInsts(blk);
    const tm = xaAirBlkTerm(blk);
    const ta = ((tm === null) ? null : xaAirTermArgs(tm));
    const tcHit = (
      al_bool((!(tm === null))) &&
      (
        al_equal(al_str(xaAirTermOp(tm)), "tailcall") &&
        (
          pairp(ta) &&
          (
            al_eq(xaAirVOpTag(head(ta)), sym("imm-sym")) &&
            al_bool(twins.has(al_str(xaAirVOpArg1(head(ta)))))
          )
        )
      )
    );
    if ((al_truthy(tcHit) || al_truthy(xaAirPtwRootInstsTwinP(ins, 0n, xaAirVNinsts(ins), twins)))) {
      return true;
    } else {
      return xaAirPtwRootHasTwinCallP(blocks, al_wrap((b + 1n)), nb, twins);
    }
  }
}

/** True when any direct `call` in `insts[i..n)` targets a function present in `twins`. */
// local
function xaAirPtwRootInstsTwinP(insts: unknown, i: bigint, n: bigint, twins: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const in0 = xaAirVInstAt(insts, i);
    const as = xaAirInstArgs(in0);
    if ((al_equal(xaAirPwfOp(in0), "call") &&
      pairp(as) &&
      al_eq(xaAirVOpTag(head(as)), sym("imm-sym")) &&
      twins.has(al_str(xaAirVOpArg1(head(as)))))) {
      return true;
    } else {
      return xaAirPtwRootInstsTwinP(insts, al_wrap((i + 1n)), n, twins);
    }
  }
}

/** Discovery-only kill-on-unsafe transfer for root PTW candidates (`env = (twins ro-fns retp ext-tc)`). */
// local
function xaAirPtwRootProvInsts(insts: unknown, i: bigint, n: bigint, coldOk: unknown, st: unknown, env: unknown, uses: unknown, valtbl: unknown): unknown {
  if (((i >= n) || (al_len(st) === 0n))) {
    return st;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    const dst = xaAirPwfDst(ins);
    const twins = nth(0n, env);
    const roFns = nth(1n, env);
    const retp = nth(2n, env);
    const extTc = nth(3n, env);
    const fb = ((al_truthy(coldOk) && (i < 64n)) ? xaAirPtwMatchFboxAt(insts, i, n, uses) : null);
    if ((!(fb === null))) {
      const v = xaAirPwfVar(nth(1n, fb));
      const ve = ((v === null) ? null : (st.get(v) ?? null));
      if ((!(ve === null))) {
        return xaAirPtwRootProvInsts(insts, al_wrap((i + 4n)), n, coldOk, mapPut(st, nth(4n, fb), ve), env, uses, valtbl);
      } else {
        return new Map();
      }
    } else if ((al_equal(op, "l.copy") || al_equal(op, "h.refine"))) {
      const v = (pairp(args) ? xaAirPwfVar(head(args)) : null);
      const vk = ((v === null) ? null : (st.get(v) ?? null));
      return xaAirPtwRootProvInsts(insts, al_wrap((i + 1n)), n, coldOk, ((dst === null) ? st : ((vk === null) ? xaAirPwfKill(st, dst) : mapPut(st, dst, vk))), env, uses, valtbl);
    } else if ((al_equal(op, "l.select") && (xaListLen(args) === 3n) && (!(dst === null)))) {
      const va = xaAirPwfVar(nth(1n, args));
      const vb = xaAirPwfVar(nth(2n, args));
      const mv = (
        ((va === null) || (vb === null))
          ? null
          : xaAirPtwMeetVal((st.get(va) ?? null), (st.get(vb) ?? null))
      );
      return xaAirPtwRootProvInsts(insts, al_wrap((i + 1n)), n, coldOk, ((mv === null) ? xaAirPwfKill(st, dst) : mapPut(st, dst, mv)), env, uses, valtbl);
    } else if ((al_equal(op, "call.rt") && al_truthy(xaAirPtwFbipRtP(xaAirVCalleeName(args))))) {
      const fk = xaAirPwfRtKind(xaAirVCalleeName(args));
      const v = ((pairp(args) && pairp(tail(args))) ? xaAirPwfVar(nth(1n, args)) : null);
      const ve = ((v === null) ? null : (st.get(v) ?? null));
      const expOk = (al_truthy(coldOk) ? al_bool((!(xaAirPtwMatchFbip1At(insts, i, valtbl) === null))) : null);
      const baseSt = (al_eq(fk, sym("strbuf")) ? new Map() : st);
      if ((ve === null)) {
        return new Map();
      } else {
        return xaAirPtwRootProvInsts(insts, al_wrap((i + 1n)), n, expOk, ((dst === null) ? baseSt : mapPut(baseSt, dst, ve)), env, uses, valtbl);
      }
    } else if ((al_truthy(xaAirPwfSafeInstP(ins)) ||
      al_truthy(xaAirPtwOvfAluP(op)) ||
      (al_equal(op, "call.rt") &&
        (al_truthy(xaAirPtwTrapRtP(xaAirVCalleeName(args))) ||
          al_truthy(xaAirPtwRoRtP(xaAirVCalleeName(args))))))) {
      return xaAirPtwRootProvInsts(insts, al_wrap((i + 1n)), n, coldOk, xaAirPtwKillDsts(xaAirInstDsts(ins), st), env, uses, valtbl);
    } else if ((al_equal(op, "call") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
      (!(al_truthy(xaAirVHasAttrP(xaAirInstAttrs(ins), "wproof")))))) {
      const cn = al_str(xaAirVOpArg1(head(args)));
      const cr = (twins.get(cn) ?? null);
      if (((!(cr === null)) && extTc.has(cn))) {
        return new Map();
      } else if ((!(cr === null))) {
        const rk = (retp.get(cn) ?? null);
        const cpl = al_vec_ref(cr, 1n);
        const c0 = (
          ((!(rk === null)) && pairp(cpl) && (tail(cpl) === null))
            ? nth(head(head(cpl)), tail(args))
            : null
        );
        const cv = ((c0 === null) ? null : xaAirPwfVar(c0));
        const ve = ((cv === null) ? null : (st.get(cv) ?? null));
        const baseSt = (al_truthy(xaAirPtwSkHasSbP(al_vec_ref(cr, 3n))) ? new Map() : st);
        const st1 = ((dst === null) ? baseSt : ((!(ve === null)) ? mapPut(baseSt, dst, ve) : xaAirPwfKill(baseSt, dst)));
        return xaAirPtwRootProvInsts(insts, al_wrap((i + 1n)), n, null, st1, env, uses, valtbl);
      } else if (roFns.has(cn)) {
        return xaAirPtwRootProvInsts(insts, al_wrap((i + 1n)), n, null, xaAirPtwKillDsts(xaAirInstDsts(ins), st), env, uses, valtbl);
      } else {
        return new Map();
      }
    } else {
      return new Map();
    }
  }
}

/** Single RPO provenance discovery pass for root PTW candidates. */
// local
function xaAirPtwRootProvPass(rpo: unknown, blocks: unknown, preds: unknown, exits: unknown, est: unknown, env: unknown, uses: unknown, valtbl: unknown): unknown {
  if ((rpo === null)) {
    return exits;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const es = (preds.get(b) ?? null);
    const bps = xaAirBlkParams(blk);
    const coldP = (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")) ? al_bool((bps === null)) : null);
    const st0 = (((b === 0n) && (es === null)) ? est : ((b === 0n) ? tail(xaAirPtwJoinEdges(es, exits, bps, est, new Map(), null, null, new Map())) : (() => {
      const jr = xaAirPtwJoinEdges(es, exits, bps, new Map(), new Map(), true, null, new Map());
      return xaAirR2mMergeMap(mapKeys(tail(jr)), tail(jr), xaAirPtwKillParams(bps, head(jr)));
    })()));
    const insts = xaAirBlkInsts(blk);
    const st1 = xaAirPtwRootProvInsts(insts, 0n, xaAirVNinsts(insts), coldP, st0, env, uses, valtbl);
    return xaAirPtwRootProvPass(tail(rpo), blocks, preds, mapPut(exits, b, st1), est, env, uses, valtbl);
  }
}

/** Collect `kmap` demands from direct twin calls/tailcalls across `blocks[b..nb)` using flattened `prov-m`. */
// local
function xaAirPtwRootCallKmap(blocks: unknown, b: bigint, nb: bigint, twins: unknown, provM: unknown, kmap: unknown): unknown {
  if (((b >= nb) || al_eq(kmap, sym("conflict")))) {
    return kmap;
  } else {
    const blk = al_vec_ref(blocks, b);
    const ins = xaAirBlkInsts(blk);
    const km1 = xaAirPtwRootInstKmap(ins, 0n, xaAirVNinsts(ins), twins, provM, kmap);
    const tm = xaAirBlkTerm(blk);
    const ta = ((tm === null) ? null : xaAirTermArgs(tm));
    const km2 = (
      ((!(al_eq(km1, sym("conflict")))) &&
        (!(tm === null)) &&
        al_equal(al_str(xaAirTermOp(tm)), "tailcall") &&
        pairp(ta) &&
        al_eq(xaAirVOpTag(head(ta)), sym("imm-sym")) &&
        (!(al_truthy(xaAirVHasAttrP(xaAirTermAttrs(tm), "wproof")))))
        ? (() => {
          const cr = (twins.get(al_str(xaAirVOpArg1(head(ta)))) ?? null);
          if ((cr === null)) {
            return km1;
          } else {
            return xaAirPtwPropMergeArgs(al_vec_ref(cr, 1n), tail(ta), al_vec_ref(cr, 3n), provM, km1);
          }
        })()
        : km1
    );
    return xaAirPtwRootCallKmap(blocks, al_wrap((b + 1n)), nb, twins, provM, km2);
  }
}

/** Accumulate `kmap` demands from direct `twins` calls across `insts[i..n)`. */
// local
function xaAirPtwRootInstKmap(insts: unknown, i: bigint, n: bigint, twins: unknown, provM: unknown, kmap: unknown): unknown {
  if (((i >= n) || al_eq(kmap, sym("conflict")))) {
    return kmap;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const args = xaAirInstArgs(ins);
    const cr = (
      (al_equal(xaAirPwfOp(ins), "call") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
        (!(al_truthy(xaAirVHasAttrP(xaAirInstAttrs(ins), "wproof")))))
        ? (twins.get(al_str(xaAirVOpArg1(head(args)))) ?? null)
        : null
    );
    const km1 = (
      (cr === null)
        ? kmap
        : xaAirPtwPropMergeArgs(al_vec_ref(cr, 1n), tail(args), al_vec_ref(cr, 3n), provM, kmap)
    );
    return xaAirPtwRootInstKmap(insts, al_wrap((i + 1n)), n, twins, provM, km1);
  }
}

/**
 * Strict kill-on-unsafe instruction transfer for root PTW verification and call-site retargeting.
 * `cold-ok` stays true only while every earlier op in the cold block is accepted by `xa-air-ptw-cold-step-st`/expander;
 * non-tail calls to `ext-tc` twins retarget the call itself but kill `st1` to `(map)` on return.
 */
// local
function xaAirPtwRootXfer(insts: unknown, i: bigint, n: bigint, coldOk: unknown, st: unknown, env: unknown, uses: unknown, valtbl: unknown, rwP: unknown, nrt: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(st, cons(nrt, acc));
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    const dst = xaAirPwfDst(ins);
    const twins = nth(0n, env);
    const roFns = nth(1n, env);
    const retp = nth(2n, env);
    const extTc = nth(3n, env);
    const fb = (
      (al_truthy(coldOk) && (i < 64n) && (al_len(st) > 0n))
        ? xaAirPtwMatchFboxAt(insts, i, n, uses)
        : null
    );
    if (((!(fb === null)) &&
      al_truthy((() => {
        const v = xaAirPwfVar(nth(1n, fb));
        return (al_bool((!(v === null))) && al_eq(xaAirPtwVk((st.get(v) ?? null)), nth(0n, fb)));
      })()))) {
      const v = xaAirPwfVar(nth(1n, fb));
      const ve = (st.get(v) ?? null);
      const acc1 = (
        al_truthy(rwP)
          ? cons(
            xaAirVInstAt(insts, al_wrap((i + 3n))),
            cons(
              xaAirVInstAt(insts, al_wrap((i + 2n))),
              cons(xaAirVInstAt(insts, al_wrap((i + 1n))), cons(ins, acc))
            )
          )
          : acc
      );
      return xaAirPtwRootXfer(insts, al_wrap((i + 4n)), n, coldOk, mapPut(st, nth(4n, fb), ve), env, uses, valtbl, rwP, nrt, acc1);
    } else if ((al_equal(op, "l.copy") || al_equal(op, "h.refine"))) {
      const v = (pairp(args) ? xaAirPwfVar(head(args)) : null);
      const vk = ((v === null) ? null : (st.get(v) ?? null));
      const st1 = ((dst === null) ? st : ((vk === null) ? xaAirPwfKill(st, dst) : mapPut(st, dst, vk)));
      return xaAirPtwRootXfer(insts, al_wrap((i + 1n)), n, coldOk, st1, env, uses, valtbl, rwP, nrt, (al_truthy(rwP) ? cons(ins, acc) : acc));
    } else if ((al_equal(op, "l.select") && (xaListLen(args) === 3n) && (!(dst === null)))) {
      const va = xaAirPwfVar(nth(1n, args));
      const vb = xaAirPwfVar(nth(2n, args));
      const mv = (
        ((va === null) || (vb === null))
          ? null
          : xaAirPtwMeetVal((st.get(va) ?? null), (st.get(vb) ?? null))
      );
      const st1 = ((mv === null) ? xaAirPwfKill(st, dst) : mapPut(st, dst, mv));
      return xaAirPtwRootXfer(insts, al_wrap((i + 1n)), n, coldOk, st1, env, uses, valtbl, rwP, nrt, (al_truthy(rwP) ? cons(ins, acc) : acc));
    } else if ((al_equal(op, "call.rt") && al_truthy(xaAirPtwFbipRtP(xaAirVCalleeName(args))))) {
      const fk = xaAirPwfRtKind(xaAirVCalleeName(args));
      const v = ((pairp(args) && pairp(tail(args))) ? xaAirPwfVar(nth(1n, args)) : null);
      const ve = ((v === null) ? null : (st.get(v) ?? null));
      const ok = (al_bool((!(v === null))) && al_eq(xaAirPtwVk(ve), fk));
      const expOk = (
        al_truthy(coldOk)
          ? (al_truthy(ok) ? al_bool((!(xaAirPtwMatchFbip1At(insts, i, valtbl) === null))) : null)
          : null
      );
      const baseSt = (al_eq(fk, sym("strbuf")) ? new Map() : st);
      const st1 = (al_truthy(ok) ? ((dst === null) ? baseSt : mapPut(baseSt, dst, ve)) : new Map());
      return xaAirPtwRootXfer(insts, al_wrap((i + 1n)), n, expOk, st1, env, uses, valtbl, rwP, nrt, (al_truthy(rwP) ? cons(ins, acc) : acc));
    } else if ((al_truthy(xaAirPwfSafeInstP(ins)) ||
      al_truthy(xaAirPtwOvfAluP(op)) ||
      (al_equal(op, "call.rt") &&
        (al_truthy(xaAirPtwTrapRtP(xaAirVCalleeName(args))) ||
          al_truthy(xaAirPtwRoRtP(xaAirVCalleeName(args))))))) {
      return xaAirPtwRootXfer(insts, al_wrap((i + 1n)), n, coldOk, xaAirPtwKillDsts(xaAirInstDsts(ins), st), env, uses, valtbl, rwP, nrt, (al_truthy(rwP) ? cons(ins, acc) : acc));
    } else if ((al_equal(op, "call") &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
      (!(al_truthy(xaAirVHasAttrP(xaAirInstAttrs(ins), "wproof")))))) {
      const cn = al_str(xaAirVOpArg1(head(args)));
      const cr = (twins.get(cn) ?? null);
      const ok = (
        (!(cr === null))
          ? xaAirPtwCallArgsOkP(al_vec_ref(cr, 1n), tail(args), st, al_vec_ref(cr, 3n))
          : null
      );
      if (al_truthy(ok)) {
        const rk = (retp.get(cn) ?? null);
        const baseSt = (al_truthy(xaAirPtwSkHasSbP(al_vec_ref(cr, 3n))) ? new Map() : st);
        const st1 = (extTc.has(cn) ? new Map() : ((dst === null) ? baseSt : ((rk === null) ? xaAirPwfKill(baseSt, dst) : mapPut(baseSt, dst, cons(rk, null)))));
        const nins = (
          al_truthy(rwP)
            ? xaAirMkInst(
              xaAirInstDsts(ins),
              xaAirInstOp(ins),
              cons([sym("imm-sym"), (cn + "__pwf")], tail(args)),
              xaAirInstFacts(ins),
              xaAirInstSrc(ins),
              xaAirInstAttrs(ins)
            )
            : ins
        );
        return xaAirPtwRootXfer(insts, al_wrap((i + 1n)), n, null, st1, env, uses, valtbl, rwP, al_wrap((nrt + 1n)), (al_truthy(rwP) ? cons(nins, acc) : acc));
      } else if (roFns.has(cn)) {
        return xaAirPtwRootXfer(insts, al_wrap((i + 1n)), n, null, xaAirPtwKillDsts(xaAirInstDsts(ins), st), env, uses, valtbl, rwP, nrt, (al_truthy(rwP) ? cons(ins, acc) : acc));
      } else {
        return xaAirPtwRootXfer(insts, al_wrap((i + 1n)), n, null, new Map(), env, uses, valtbl, rwP, nrt, (al_truthy(rwP) ? cons(ins, acc) : acc));
      }
    } else {
      return xaAirPtwRootXfer(insts, al_wrap((i + 1n)), n, null, new Map(), env, uses, valtbl, rwP, nrt, (al_truthy(rwP) ? cons(ins, acc) : acc));
    }
  }
}

/** Single RPO pass for strict kill-on-unsafe root PTW verification; returns `(exits . n-retargeted)`. */
// local
function xaAirPtwRootVpass(rpo: unknown, blocks: unknown, preds: unknown, exits: unknown, est: unknown, strictP: unknown, env: unknown, uses: unknown, valtbl: unknown, nrt: bigint): unknown {
  if ((rpo === null)) {
    return cons(exits, nrt);
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const es = (preds.get(b) ?? null);
    const bps = xaAirBlkParams(blk);
    const coldP = (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")) ? al_bool((bps === null)) : null);
    const st0 = (((b === 0n) && (es === null)) ? est : ((b === 0n) ? tail(xaAirPtwJoinEdges(es, exits, bps, est, new Map(), null, strictP, new Map())) : (() => {
      const jr = xaAirPtwJoinEdges(es, exits, bps, new Map(), new Map(), true, strictP, new Map());
      return xaAirR2mMergeMap(mapKeys(tail(jr)), tail(jr), xaAirPtwKillParams(bps, head(jr)));
    })()));
    const insts = xaAirBlkInsts(blk);
    const xr = xaAirPtwRootXfer(insts, 0n, xaAirVNinsts(insts), coldP, st0, env, uses, valtbl, null, 0n, null);
    const st1 = head(xr);
    const nrt1 = al_wrap((nrt + head(tail(xr))));
    const twins = nth(0n, env);
    const tm = xaAirBlkTerm(blk);
    const ta = ((tm === null) ? null : xaAirTermArgs(tm));
    const tcOk = (
      (!(tm === null))
        ? (
          al_equal(al_str(xaAirTermOp(tm)), "tailcall")
            ? (
              pairp(ta)
                ? (
                  al_eq(xaAirVOpTag(head(ta)), sym("imm-sym"))
                    ? (
                      (!(al_truthy(xaAirVHasAttrP(xaAirTermAttrs(tm), "wproof"))))
                        ? (() => {
                          const cr = (twins.get(al_str(xaAirVOpArg1(head(ta)))) ?? null);
                          return (
                            (!(cr === null))
                              ? xaAirPtwCallArgsOkP(al_vec_ref(cr, 1n), tail(ta), st1, al_vec_ref(cr, 3n))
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
    return xaAirPtwRootVpass(tail(rpo), blocks, preds, mapPut(exits, b, st1), est, strictP, env, uses, valtbl, (al_truthy(tcOk) ? al_wrap((nrt1 + 1n)) : nrt1));
  }
}

/** Bounded fixpoint for strict kill-on-unsafe root PTW verification; returns `(exits . n-retargeted)` or nil. */
// local
function xaAirPtwRootVfp(rpo: unknown, blocks: unknown, preds: unknown, est: unknown, exits: unknown, prev: unknown, env: unknown, uses: unknown, valtbl: unknown, rounds: bigint): unknown {
  if ((rounds <= 0n)) {
    return null;
  } else {
    const pr = xaAirPtwRootVpass(rpo, blocks, preds, exits, est, al_bool((!(prev === null))), env, uses, valtbl, 0n);
    const nex = head(pr);
    if (((!(prev === null)) && al_equal(nex, prev))) {
      return pr;
    } else {
      return xaAirPtwRootVfp(rpo, blocks, preds, est, nex, nex, env, uses, valtbl, al_wrap((rounds - 1n)));
    }
  }
}

/** Filter `sites` down to only those proven writable of their required kind at block `h` in `exits`. */
// local
function xaAirPtwRootProvenSites(sites: unknown, exits: unknown, acc: unknown): unknown {
  if ((sites === null)) {
    return reverse(acc);
  } else {
    const s = head(sites);
    const st = (exits.get(nth(0n, s)) ?? null);
    return xaAirPtwRootProvenSites(tail(sites), exits, (
      ((!(st === null)) && al_eq(xaAirPtwVk((st.get(nth(4n, s)) ?? null)), nth(5n, s)))
        ? cons(s, acc)
        : acc
    ));
  }
}

/** Retarget only verified `call`/`tailcall` sites to `twins` in `blocks[b..nb)` using `name-entries` + forward transfer. */
// local
function xaAirPtwRootRetargetBlks(blocks: unknown, b: bigint, nb: bigint, nent: unknown, env: unknown, uses: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const st0 = (nent.get(xaAirBlkName(blk)) ?? null);
    if (((st0 === null) || (al_len(st0) === 0n))) {
      return xaAirPtwRootRetargetBlks(blocks, al_wrap((b + 1n)), nb, nent, env, uses, valtbl, cons(blk, acc));
    } else {
      const insts = xaAirBlkInsts(blk);
      const bps = xaAirBlkParams(blk);
      const coldP = (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")) ? al_bool((bps === null)) : null);
      const xr = xaAirPtwRootXfer(insts, 0n, xaAirVNinsts(insts), coldP, st0, env, uses, valtbl, true, 0n, null);
      const st1 = head(xr);
      const nins = xaAirListToVec(reverse(tail(tail(xr))));
      const twins = nth(0n, env);
      const tm = xaAirBlkTerm(blk);
      const ta = ((tm === null) ? null : xaAirTermArgs(tm));
      const ntm = (
        ((!(tm === null)) &&
          al_equal(al_str(xaAirTermOp(tm)), "tailcall") &&
          pairp(ta) &&
          al_eq(xaAirVOpTag(head(ta)), sym("imm-sym")) &&
          (!(al_truthy(xaAirVHasAttrP(xaAirTermAttrs(tm), "wproof")))))
          ? (() => {
            const cn = al_str(xaAirVOpArg1(head(ta)));
            const cr = (twins.get(cn) ?? null);
            if (((!(cr === null)) &&
              al_truthy(xaAirPtwCallArgsOkP(al_vec_ref(cr, 1n), tail(ta), st1, al_vec_ref(cr, 3n))))) {
              return xaAirMkTerm(
                "tailcall",
                cons([sym("imm-sym"), (cn + "__pwf")], tail(ta)),
                xaAirTermSrc(tm),
                xaAirTermAttrs(tm)
              );
            } else {
              return tm;
            }
          })()
          : tm
      );
      const nblk = xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), bps, nins, ntm, xaAirBlkAttrs(blk));
      return xaAirPtwRootRetargetBlks(blocks, al_wrap((b + 1n)), nb, nent, env, uses, valtbl, cons(nblk, acc));
    }
  }
}

/** Fail-closed check: true when any proven cold block in `blocks[b..nb)` still holds an unexpanded matched `fbox`. */
// local
function xaAirPtwRootUnexpFboxP(blocks: unknown, b: bigint, nb: bigint, nent: unknown, uses: unknown, valtbl: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, b);
    const st = (nent.get(xaAirBlkName(blk)) ?? null);
    const hit = (
      ((!(st === null)) &&
        (al_len(st) > 0n) &&
        al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")) &&
        (xaAirBlkParams(blk) === null))
        ? (() => {
          const ins = xaAirBlkInsts(blk);
          return xaAirPtwFindColdSplit(ins, 0n, xaAirVNinsts(ins), st, uses, valtbl);
        })()
        : null
    );
    if (((!(hit === null)) && al_eq(nth(0n, nth(1n, hit)), sym("fbox")))) {
      return true;
    } else {
      return xaAirPtwRootUnexpFboxP(blocks, al_wrap((b + 1n)), nb, nent, uses, valtbl);
    }
  }
}

/** True when any site in `sites` has kind `'strbuf`. */
// local
function xaAirPtwSitesHasSbP(sites: unknown): unknown {
  if ((sites === null)) {
    return null;
  } else if (al_eq(nth(5n, head(sites)), sym("strbuf"))) {
    return true;
  } else {
    return xaAirPtwSitesHasSbP(tail(sites));
  }
}

/** Analyze one non-`twins` function as a root (exit-allocating) PTW candidate; returns `(rec psites exits nent)` or nil. */
// local
function xaAirPtwRootAnalyze(fn: unknown, allNames: unknown, env: unknown): unknown {
  const twins = nth(0n, env);
  const nm = xaAirFnName(fn);
  const nl = al_len(nm);
  const at = xaAirFnAttrs(fn);
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const elig = (
    (nb >= 2n)
      ? (
        al_truthy(xaAirVHasAttrP(at, "loop-opt"))
          ? (
            (!(al_truthy(xaAirVHasAttrP(at, "opt-size"))))
              ? (
                (!(al_truthy(xaAirVHasAttrP(at, "wasm-compact"))))
                  ? (
                    (!(al_truthy(xaAirVHasAttrP(at, "entry"))))
                      ? (
                        (!(al_truthy(xaAirVHasAttrP(at, "acr-preempt"))))
                          ? (
                            (!(al_truthy(xaAirVHasAttrP(at, "wproof-calls"))))
                              ? (
                                (!(al_truthy(xaAirVHasAttrP(at, "ffi-export"))))
                                  ? (
                                    (!al_truthy(xaAirPtwForbidAttrP(fn)))
                                      ? (
                                        (!((nl >= 5n) && al_truthy(stringEqAt(nm, al_wrap((nl - 5n)), "__pwf"))))
                                          ? (
                                            (!(allNames.has((nm + "__pwf"))))
                                              ? (
                                                (!al_truthy(xaAirPtwHasPfxP(mapKeys(xaAirFnBlkidx(fn)))))
                                                  ? (
                                                    (!al_truthy(xaAirPtwHasPfxP(mapKeys(xaAirFnValtbl(fn)))))
                                                      ? (
                                                        al_truthy(xaAirPtwHasLoopP(blocks, 0n, nb))
                                                          ? (
                                                            (!(al_truthy(xaAirPtwRootHasHandlerP(blocks, 0n, nb))))
                                                              ? al_or(xaAirPwfAnyProbeP(blocks, 0n, nb), () => xaAirPtwRootHasTwinCallP(blocks, 0n, nb, twins))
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
              )
              : null
          )
          : null
      )
      : null
  );
  if ((!al_truthy(elig))) {
    return null;
  } else {
    const vps = xaAirPtwPickParams(xaAirBlkParams(al_vec_ref(blocks, 0n)), 0n, 8n, null);
    if ((vps === null)) {
      return null;
    } else {
      const blkidx = xaAirFnBlkidx(fn);
      const preds = head(xaAirPwfCfg(blocks, 0n, nb, blkidx, new Map(), new Map()));
      const defs = xaAirPwfDefs(blocks, 0n, nb, null, 0n, new Map());
      const uses = xaAirPwfUses(blocks, 0n, nb, new Map());
      const sites = xaAirPwfSites(blocks, 0n, nb, preds, defs, uses, blkidx, null);
      if (((!al_truthy(xaAirPtwSitesKindOkP(sites))) ||
        (al_truthy(xaAirPtwSitesHasSbP(sites)) && (xaListLen(sites) < 4n)) ||
        ((xaListLen(sites) < 2n) && (!(al_truthy(xaAirPtwRootHasTwinCallP(blocks, 0n, nb, twins))))))) {
        return null;
      } else {
        const rr = xaAirOptBlksRpo(blocks, blkidx);
        const rpo = head(rr);
        const vt = xaAirPtwFixwordVt(blocks, 0n, nb, xaAirFnValtbl(fn));
        const pest = xaAirPtwSeedProv(vps, new Map());
        const ex1 = xaAirPtwRootProvPass(rpo, blocks, preds, new Map(), pest, env, uses, vt);
        const pm = xaAirPtwFlatExits(mapKeys(ex1), ex1, xaAirPtwFlatSt(mapKeys(pest), pest, new Map()));
        const kr = ((sites === null) ? cons(new Map(), null) : xaAirPtwSitesKmap(sites, ex1, new Map(), null));
        const km0 = (
          al_eq(kr, sym("conflict"))
            ? sym("conflict")
            : xaAirPtwRootCallKmap(blocks, 0n, nb, twins, pm, head(kr))
        );
        if ((al_eq(km0, sym("conflict")) || (al_len(km0) === 0n))) {
          return null;
        } else {
          const pl = xaAirPtwFilterVps(vps, km0, null);
          const est = (((!(pl === null)) && (xaListLen(pl) <= 4n)) ? xaAirPtwSeedEst(pl, km0, new Map()) : null);
          const vp = (
            (est === null)
              ? null
              : xaAirPtwRootVfp(rpo, blocks, preds, est, new Map(), null, env, uses, vt, 16n)
          );
          if ((vp === null)) {
            return null;
          } else {
            const psites = xaAirPtwRootProvenSites(sites, head(vp), null);
            if ((((xaListLen(psites) < 2n) && (tail(vp) < 1n)) ||
              (al_truthy(xaAirPtwSkHasSbP(km0)) && (xaListLen(psites) < 4n)))) {
              return null;
            } else {
              const nent = xaAirPtwNameEntries(blocks, 0n, nb, preds, head(vp), est, new Map(), new Map());
              const rec = [fn, pl, vps, km0, psites, null, blkidx, rr, preds, new Map(), pm];
              return [rec, psites, head(vp), nent];
            }
          }
        }
      }
    }
  }
}

/** Build a root (exit-allocating) `<fn>__pwf` twin from verified `rinfo`, returning nil fail-closed if any proven `fbox` stays unexpanded. */
// local
function xaAirPtwBuildRootTwin(rinfo: unknown, env: unknown): unknown {
  const rec = nth(0n, rinfo);
  const psites = nth(1n, rinfo);
  const exits = nth(2n, rinfo);
  const nent = nth(3n, rinfo);
  const fn = al_vec_ref(rec, 0n);
  const sk = al_vec_ref(rec, 3n);
  const blocks0 = xaAirFnBlocks(fn);
  const nb = al_len(blocks0);
  const uses0 = xaAirPwfUses(blocks0, 0n, nb, new Map());
  const bv1 = (
    (psites === null)
      ? blocks0
      : (() => {
        const decs = xaAirPtwAllDecs(psites, null);
        const sr = xaAirPwfRwSites(
          decs,
          blocks0,
          uses0,
          [0n, null, xaAirFnValtbl(fn), xaAirFnBlkidx(fn), new Map()],
          new Map(),
          null,
          nb
        );
        return xaAirPwfAssemble(blocks0, 0n, nb, nth(1n, sr), nth(2n, sr), null);
      })()
  );
  const uses1 = xaAirPwfUses(bv1, 0n, al_len(bv1), new Map());
  const vt1 = xaAirPtwFixwordVt(bv1, 0n, al_len(bv1), xaAirFnValtbl(fn));
  const bv2 = xaAirPtwRootRetargetBlks(bv1, 0n, al_len(bv1), nent, env, uses1, vt1, null);
  const tr = xaAirPtwTagPlist(al_vec_ref(rec, 1n), rec, exits, sk, bv2, xaAirFnParams(fn));
  const bv3 = head(tr);
  const nparams = tail(tr);
  const tfn0 = xaAirMkFn(
    (xaAirFnName(fn) + "__pwf"),
    nparams,
    xaAirFnRets(fn),
    xaAirFnEffects(fn),
    xaAirFnCaps(fn),
    bv3,
    new Map(),
    null,
    new Map(),
    xaAirPtwTwinAttrs(xaAirFnAttrs(fn), null)
  );
  const tfn1 = xaAirOptLCfgDce(xaAirOptRebuildFn(tfn0, bv3));
  const b1 = xaAirFnBlocks(tfn1);
  const b1b = xaAirPtwElideLvWdisp(b1, 0n, al_len(b1), nent, null);
  const uses2 = xaAirPwfUses(b1b, 0n, al_len(b1b), new Map());
  const vt2 = xaAirPtwFixwordVt(b1b, 0n, al_len(b1b), xaAirFnValtbl(tfn1));
  const b2 = xaAirPtwInlineColdBlksEx(b1b, 0n, al_len(b1b), nent, uses2, vt2, "ptw_", null, null);
  const uses3 = xaAirPwfUses(b2, 0n, al_len(b2), new Map());
  if (al_truthy(xaAirPtwRootUnexpFboxP(b2, 0n, al_len(b2), nent, uses3, vt2))) {
    return null;
  } else {
    const tfn2 = xaAirOptLFnCore(xaAirOptRebuildFn(tfn1, b2));
    return xaAirOptLCfgDce(xaAirOptBwFn(xaAirOptLicmFn(xaAirOptLFnCore(xaAirOptLCfgDce(tfn2)))));
  }
}

/** Collect root (exit-allocating) PTW candidates across `fns` not already in `twins` or `skip-m` (`env = (twins ro-fns retp ext-tc)`). */
export function xaAirPtwRootCollect(fns: unknown, allNames: unknown, env: unknown, skipM: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    const ri = (((nth(0n, env)).has(nm) || skipM.has(nm)) ? null : xaAirPtwRootAnalyze(fn, allNames, env));
    return xaAirPtwRootCollect(tail(fns), allNames, env, skipM, ((ri === null) ? acc : mapPut(acc, nm, ri)));
  }
}

/** Apply root PTW wrappers + twins across `fns`, appending newly built root twins onto `extra` (fail-closed if twin returns nil). */
export function xaAirPtwRootApply(fns: unknown, roots: unknown, env: unknown, acc: unknown, extra: unknown): unknown {
  if ((fns === null)) {
    return xaAppendFast(reverse(acc), reverse(extra));
  } else {
    const fn = head(fns);
    const ri = (roots.get(xaAirFnName(fn)) ?? null);
    const tw = ((ri === null) ? null : xaAirPtwBuildRootTwin(ri, env));
    if ((tw === null)) {
      return xaAirPtwRootApply(tail(fns), roots, env, cons(fn, acc), extra);
    } else {
      return xaAirPtwRootApply(tail(fns), roots, env, cons(xaAirPtwWrapOrig(nth(0n, ri)), acc), cons(tw, extra));
    }
  }
}

/** True when `s` starts with prefix `pfx`. */
// local
function xaAirPtwCwPfxP(s: unknown, pfx: unknown): unknown {
  const pl = al_len(pfx);
  return (al_bool((al_len(s) >= pl)) && al_equal(al_sub(s, 0n, pl), pfx));
}

/**
 * Packed-vector subtag (`56`/`88`/`136`/`184`/`248`) produced unconditionally as a fresh/writable vector by `nm`, else `0`.
 * Excludes identity-returning no-op ops (`u8_vec_copy`/`u8_vec_fill` on len==0 or self-span), handled via `xa-air-ptw-cw-pass0-sub`.
 */
// local
function xaAirPtwCwRtSub(nm: unknown): unknown {
  if ((al_equal(nm, "rt_b_f64_vec_make") ||
    al_equal(nm, "rt_b_f64_vec_from_list") ||
    al_equal(nm, "rt_b_f64_vec_set") ||
    al_equal(nm, "rt_fbip_f64_vec_set") ||
    al_equal(nm, "rt_w1d_f64v_copy"))) {
    return 56n;
  } else if ((al_equal(nm, "rt_b_f32_vec_make") ||
    al_equal(nm, "rt_b_f32_vec_from_list") ||
    al_equal(nm, "rt_b_f32_vec_set") ||
    al_equal(nm, "rt_fbip_f32_vec_set") ||
    al_equal(nm, "rt_w1d_f32v_copy"))) {
    return 88n;
  } else if ((al_equal(nm, "rt_b_i64_vec_make") ||
    al_equal(nm, "rt_b_i64_vec_from_list") ||
    al_equal(nm, "rt_b_i64_vec_set") ||
    al_equal(nm, "rt_fbip_i64_vec_set") ||
    al_equal(nm, "rt_w1d_i64v_copy"))) {
    return 136n;
  } else if ((al_equal(nm, "rt_b_i32_vec_make") ||
    al_equal(nm, "rt_b_i32_vec_from_list") ||
    al_equal(nm, "rt_b_i32_vec_set") ||
    al_equal(nm, "rt_fbip_i32_vec_set") ||
    al_equal(nm, "rt_w1d_i32v_copy"))) {
    return 184n;
  } else if ((al_equal(nm, "rt_b_u8_vec_make") ||
    al_equal(nm, "rt_b_u8_vec_from_list") ||
    al_equal(nm, "rt_b_u8_vec_set") ||
    al_equal(nm, "rt_fbip_u8_vec_set") ||
    al_equal(nm, "rt_w1d_u8v_copy"))) {
    return 248n;
  } else if (al_truthy(xaSetHas(
    nm,
    " rt_b_strbuf_new rt_b_strbuf_clear rt_b_strbuf_push_byte rt_b_strbuf_push_u16 rt_b_strbuf_push_u32 rt_b_strbuf_push_u56 rt_b_strbuf_push_u64 rt_b_strbuf_push_f32 rt_b_strbuf_push_f64 rt_b_strbuf_push_i64 "
  ))) {
    return 208n;
  } else {
    return 0n;
  }
}

/** Subtag preserved by an identity-on-noop or copy runtime helper `nm` when arg 0 is already proven writable (`-1` = any subtag). */
// local
function xaAirPtwCwPass0Sub(nm: unknown): unknown {
  if (al_equal(nm, "rt_tvec_copy_wasm")) {
    return -1n;
  } else if ((al_equal(nm, "rt_b_u8_vec_copy") ||
    al_equal(nm, "rt_fbip_u8_vec_copy") ||
    al_equal(nm, "rt_b_u8_vec_fill") ||
    al_equal(nm, "rt_fbip_u8_vec_fill"))) {
    return 248n;
  } else if (al_truthy(xaSetHas(
    nm,
    " rt_fbip_strbuf_clear rt_fbip_strbuf_push_byte rt_fbip_strbuf_push_u16 rt_fbip_strbuf_push_u32 rt_fbip_strbuf_push_u56 rt_fbip_strbuf_push_u64 rt_fbip_strbuf_push_f32 rt_fbip_strbuf_push_f64 rt_fbip_strbuf_push_i64 rt_fbip_strbuf_push_str rt_fbip_strbuf_push_slice rt_fbip_strbuf_push_backref rt_b_strbuf_push_str rt_b_strbuf_push_slice rt_b_strbuf_push_backref "
  ))) {
    return 208n;
  } else {
    return 0n;
  }
}

/**
 * True when `nm` can enter an arena, sandbox, multicore/actor/future pool, freeze/LOS-share, or JIT/eval context.
 * Reuses the canonical `xa-air-rt-refs-use-par-p` / `xa-air-rt-refs-use-arena-p` classifiers so concurrency/arena sets never drift.
 */
// local
function xaAirPtwCwForbidRtP(nm: unknown): unknown {
  return al_or(
    xaAirRtRefsUseParP([nm]),
    () => al_or(
      xaAirRtRefsUseArenaP([nm]),
      () => al_or(
        xaAirPtwCwPfxP(nm, "rt_arena_"),
        () => al_or(
          xaAirPtwCwPfxP(nm, "rt_sb_"),
          () => al_or(
            xaAirPtwCwPfxP(nm, "rt_sandbox_"),
            () => al_or(
              xaAirPtwCwPfxP(nm, "rt_b_sandbox_"),
              () => al_or(
                xaAirPtwCwPfxP(nm, "rt_w2s_sb_"),
                () => al_or(
                  xaAirPtwCwPfxP(nm, "rt_w2p_"),
                  () => al_or(
                    xaAirPtwCwPfxP(nm, "rt_par_"),
                    () => al_or(
                      xaAirPtwCwPfxP(nm, "rt_spawn"),
                      () => al_or(
                        xaAirPtwCwPfxP(nm, "rt_actor_"),
                        () => al_or(
                          xaAirPtwCwPfxP(nm, "rt_b_actor"),
                          () => al_or(
                            xaAirPtwCwPfxP(nm, "rt_pmap"),
                            () => al_or(
                              xaAirPtwCwPfxP(nm, "rt_pfold"),
                              () => al_or(
                                xaAirPtwCwPfxP(nm, "rt_b_chan"),
                                () => al_or(
                                  xaAirPtwCwPfxP(nm, "rt_b_thread"),
                                  () => al_or(
                                    xaAirPtwCwPfxP(nm, "rt_freeze_"),
                                    () => al_or(
                                      xaAirPtwCwPfxP(nm, "rt_w1s_freeze_"),
                                      () => al_or(
                                        xaAirPtwCwPfxP(nm, "rt_w1s_los_freeze"),
                                        () => al_or(
                                          xaAirPtwCwPfxP(nm, "rt_b_jit"),
                                          () => al_or(
                                            xaAirPtwCwPfxP(nm, "rt_jit_"),
                                            () => al_or(
                                              xaAirPtwCwPfxP(nm, "rt_b_eval"),
                                              () => al_or(
                                                xaAirPtwCwPfxP(nm, "rt_eval_"),
                                                () => (al_equal(nm, "rt_clone_thread") || al_equal(nm, "rt_pal_posix_spawn"))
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
          )
        )
      )
    )
  );
}

/** Push vector elements `i..n-1` onto atom scan worklist `stk`. */
// local
function xaAirPtwCwPushVec(v: readonly unknown[], i: bigint, n: bigint, stk: unknown): unknown {
  if ((i >= n)) {
    return stk;
  } else {
    return xaAirPtwCwPushVec(v, al_wrap((i + 1n)), n, cons(al_vec_ref(v, i), stk));
  }
}

/** True when no escaped atom or first-class builtin closure (`rt_clo_*` -> `(target arity)` in `bclo-tbl`) in `ks` is forbidden. */
// local
function xaAirPtwCwEscSafeP(ks: unknown, bcloTbl: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else {
    const a = head(ks);
    const hit = (al_truthy(xaAirPtwCwPfxP(a, "rt_clo_")) ? xaSbGetVal(a, bcloTbl) : null);
    const tgt = (pairp(hit) ? head(hit) : null);
    const bad = al_or(
      xaAirPtwCwForbidRtP(a),
      () => al_or(
        (stringp(tgt) ? xaAirPtwCwForbidRtP(tgt) : null),
        () => (
          al_truthy(xaAirPtwCwPfxP(a, "rt_clo_"))
            ? al_or(
              xaAirPtwCwPfxP(a, "rt_clo_par"),
              () => al_or(
                xaAirPtwCwPfxP(a, "rt_clo_pmap"),
                () => al_or(
                  xaAirPtwCwPfxP(a, "rt_clo_pfold"),
                  () => al_or(
                    xaAirPtwCwPfxP(a, "rt_clo_spawn"),
                    () => al_or(
                      xaAirPtwCwPfxP(a, "rt_clo_force"),
                      () => al_or(
                        xaAirPtwCwPfxP(a, "rt_clo_future"),
                        () => al_or(
                          xaAirPtwCwPfxP(a, "rt_clo_actor"),
                          () => al_or(
                            xaAirPtwCwPfxP(a, "rt_clo_send"),
                            () => al_or(
                              xaAirPtwCwPfxP(a, "rt_clo_recv"),
                              () => al_or(
                                xaAirPtwCwPfxP(a, "rt_clo_chan"),
                                () => al_or(
                                  xaAirPtwCwPfxP(a, "rt_clo_node_"),
                                  () => al_or(
                                    xaAirPtwCwPfxP(a, "rt_clo_sandbox"),
                                    () => al_or(
                                      xaAirPtwCwPfxP(a, "rt_clo_eval"),
                                      () => al_or(xaAirPtwCwPfxP(a, "rt_clo_jit"), () => xaAirPtwCwPfxP(a, "rt_clo_arena"))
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
            : null
        )
      )
    );
    if (al_truthy(bad)) {
      return null;
    } else {
      return xaAirPtwCwEscSafeP(tail(ks), bcloTbl);
    }
  }
}

/** True when no canonical builtin closure reference (`h.clo.new` / data / code) in `bclos` targets a forbidden runtime fn. */
// local
function xaAirPtwCwBclosSafeP(bclos: unknown, bcloTbl: unknown): unknown {
  if ((bclos === null)) {
    return true;
  } else {
    const cn = head(bclos);
    const hit = xaSbGetVal(cn, bcloTbl);
    const tgt = (pairp(hit) ? head(hit) : null);
    if ((al_truthy(xaAirPtwCwForbidRtP(cn)) || (stringp(tgt) && al_truthy(xaAirPtwCwForbidRtP(tgt))))) {
      return null;
    } else {
      return xaAirPtwCwBclosSafeP(tail(bclos), bcloTbl);
    }
  }
}

/** Find index of parameter name `want` in block param list `ps`, else `-1`. */
// local
function xaAirPtwCwParamIdx(ps: unknown, want: unknown, k: bigint): unknown {
  if ((ps === null)) {
    return -1n;
  } else if (al_equal(xaAirVParamName(head(ps)), want)) {
    return k;
  } else {
    return xaAirPtwCwParamIdx(tail(ps), want, al_wrap((k + 1n)));
  }
}

/** Find index of `(var want)` inside `args`, else `-1`. */
// local
function xaAirPtwCwArgVarIdx(args: unknown, want: unknown, k: bigint): unknown {
  if ((args === null)) {
    return -1n;
  } else if ((al_eq(xaAirVOpTag(head(args)), sym("var")) && al_equal(xaAirVOpArg1(head(args)), want))) {
    return k;
  } else {
    return xaAirPtwCwArgVarIdx(tail(args), want, al_wrap((k + 1n)));
  }
}

/** True when every arg in `args` is `(var p)` for some parameter `p` of `b0` (`ps`). */
// local
function xaAirPtwCwArgsInPsP(args: unknown, ps: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if ((al_eq(xaAirVOpTag(head(args)), sym("var")) &&
    (xaAirPtwCwParamIdx(ps, xaAirVOpArg1(head(args)), 0n) >= 0n))) {
    return xaAirPtwCwArgsInPsP(tail(args), ps);
  } else {
    return null;
  }
}

/** True when `fn` carries any export/ABI/instrumentation attribute incompatible with private wrapper collapse. */
// local
function xaAirPtwCwFnExportedP(fn: unknown, expM: unknown, topFn: unknown): unknown {
  const nm = xaAirFnName(fn);
  const at = xaAirFnAttrs(fn);
  return (
    al_equal(nm, "main")
      ? true
      : (
        al_equal(nm, "xa-cli-main")
          ? true
          : (
            al_equal(nm, topFn)
              ? true
              : (
                (!((expM.get(nm) ?? null) === null))
                  ? true
                  : al_or(
                    xaAirVHasAttrP(at, "ffi-export"),
                    () => al_or(
                      xaAirVHasAttrP(at, "abi-entry"),
                      () => al_or(
                        xaAirVHasAttrP(at, "export"),
                        () => al_or(
                          xaAirVHasAttrP(at, "prof"),
                          () => al_or(
                            xaAirVHasAttrP(at, "prof-id"),
                            () => al_or(xaAirVHasAttrP(at, "prof-fid"), () => xaAirVHasAttrP(at, "trace"))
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

/** Extract `(list pwf-nm pidx sub-k pwf-pidx)` when `fn` is a private single-writable-param PTW wrapper with matching `__pwf`, else nil. */
// local
function xaAirPtwCwMatchCand(fn: unknown, fnM: unknown, expM: unknown, topFn: unknown): unknown {
  if (((!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "ptw-wrap")))) ||
    al_truthy(xaAirPtwCwFnExportedP(fn, expM, topFn)))) {
    return null;
  } else {
    const bn = xaAirFnName(fn);
    const pwfNm = (bn + "__pwf");
    const pfn = (fnM.get(pwfNm) ?? null);
    const blks = xaAirFnBlocks(fn);
    if (((pfn === null) ||
      al_truthy(xaAirPtwCwFnExportedP(pfn, expM, topFn)) ||
      (!(xaListLen(xaAirFnRets(fn)) === xaListLen(xaAirFnRets(pfn)))) ||
      (!vecp(blks)) ||
      (al_len(blks) < 5n))) {
      return null;
    } else {
      const b0 = al_vec_ref(blks, 0n);
      const b1 = al_vec_ref(blks, 1n);
      const b2 = al_vec_ref(blks, 2n);
      const b3 = al_vec_ref(blks, 3n);
      const b4 = al_vec_ref(blks, 4n);
      const i1 = xaAirBlkInsts(b1);
      const i2 = xaAirBlkInsts(b2);
      const i4 = xaAirBlkInsts(b4);
      const t3 = xaAirBlkTerm(b3);
      const t4 = xaAirBlkTerm(b4);
      if (((!(al_equal(al_str(xaAirBlkName(b0)), "ptw_sb"))) ||
        (!(al_equal(al_str(xaAirBlkName(b1)), "ptw_tg"))) ||
        (!(al_equal(al_str(xaAirBlkName(b2)), "ptw_hd"))) ||
        (!(al_equal(al_str(xaAirBlkName(b3)), "ptw_ow"))) ||
        (!(al_equal(al_str(xaAirBlkName(b4)), "ptw_go"))) ||
        (xaAirVNinsts(i1) < 1n) ||
        (xaAirVNinsts(i2) < 3n) ||
        (!(xaAirVNinsts(i4) === 0n)) ||
        (t3 === null) ||
        (!(al_equal(al_str(xaAirTermOp(t3)), "br"))) ||
        (t4 === null) ||
        (!(al_equal(al_str(xaAirTermOp(t4)), "tailcall"))))) {
        return null;
      } else {
        const in10 = xaAirVInstAt(i1, 0n);
        const in22 = xaAirVInstAt(i2, 2n);
        const b0ps = xaAirBlkParams(b0);
        const pnm = (
          (al_equal(xaAirPwfOp(in10), "l.val.bits") &&
            pairp(xaAirInstArgs(in10)) &&
            al_eq(xaAirVOpTag(head(xaAirInstArgs(in10))), sym("var")))
            ? xaAirVOpArg1(head(xaAirInstArgs(in10)))
            : null
        );
        const pidx = (al_truthy(pnm) ? xaAirPtwCwParamIdx(b0ps, pnm, 0n) : -1n);
        const sub = (
          (al_equal(xaAirPwfOp(in22), "l.eq") &&
            (xaListLen(xaAirInstArgs(in22)) >= 2n) &&
            al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(in22))), sym("imm-i")))
            ? xaAirVOpArg1(nth(1n, xaAirInstArgs(in22)))
            : -1n
        );
        const t3a = xaAirTermArgs(t3);
        const t4a = xaAirTermArgs(t4);
        const pwfPidx = ((al_truthy(pnm) && pairp(t4a)) ? xaAirPtwCwArgVarIdx(tail(t4a), pnm, 0n) : -1n);
        if (((pidx >= 0n) &&
          (pwfPidx >= 0n) &&
          ((sub === 56n) ||
            (sub === 88n) ||
            (sub === 136n) ||
            (sub === 184n) ||
            (sub === 248n) ||
            (sub === 208n)) &&
          (xaListLen(t3a) >= 2n) &&
          al_eq(head(nth(1n, t3a)), sym("blk-ref")) &&
          al_equal(al_str(nth(1n, nth(1n, t3a))), "ptw_go") &&
          pairp(t4a) &&
          al_eq(xaAirVOpTag(head(t4a)), sym("imm-sym")) &&
          al_equal(al_str(xaAirVOpArg1(head(t4a))), pwfNm) &&
          (xaListLen(tail(t4a)) === xaListLen(xaAirFnParams(pfn))) &&
          al_truthy(xaAirPtwCwArgsInPsP(tail(t4a), b0ps)))) {
          return [pwfNm, pidx, sub, pwfPidx];
        } else {
          return null;
        }
      }
    }
  }
}

/** Collect all single-param PTW wrapper candidates across `fns` into `bn -> (list pwf-nm pidx sub)`. */
// local
function xaAirPtwCwCollectCands(fns: unknown, fnM: unknown, expM: unknown, topFn: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const c = xaAirPtwCwMatchCand(fn, fnM, expM, topFn);
    return xaAirPtwCwCollectCands(tail(fns), fnM, expM, topFn, ((c === null) ? acc : mapPut(acc, xaAirFnName(fn), c)));
  }
}

/** Collect all string/symbol atoms appearing anywhere in an arbitrary S-expr/vector worklist `stk` into `acc` (100% tail-recursive). */
// local
function xaAirPtwCwScanAtoms(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (pairp(x)) {
      return xaAirPtwCwScanAtoms(cons(head(x), cons(tail(x), rem)), acc);
    } else if (vecp(x)) {
      return xaAirPtwCwScanAtoms(xaAirPtwCwPushVec(x, 0n, al_len(x), rem), acc);
    } else if (stringp(x)) {
      return xaAirPtwCwScanAtoms(rem, mapPut(acc, x, true));
    } else if ((symbolp(x) && (!(x === null)))) {
      return xaAirPtwCwScanAtoms(rem, mapPut(acc, al_str(x), true));
    } else {
      return xaAirPtwCwScanAtoms(rem, acc);
    }
  }
}

/** Scan instructions `i..n-1` for module-wide forbidden ops/calls and non-direct-call symbol escapes into `(cons ok-p esc-m)`. */
// local
function xaAirPtwCwScanInsts(insts: unknown, i: bigint, n: bigint, esc: unknown): unknown {
  if ((i >= n)) {
    return cons(true, esc);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    if ((al_equal(op, "l.arena.enter") ||
      al_equal(op, "h.arena.enter") ||
      al_equal(op, "l.arena.exit") ||
      al_equal(op, "h.arena.exit") ||
      al_equal(op, "h.eval") ||
      al_equal(op, "l.eval") ||
      (al_equal(op, "l.tc.store") &&
        pairp(tail(args)) &&
        al_truthy((() => {
          const k = al_str(xaAirVOpArg1(nth(1n, args)));
          return (al_equal(k, "sandbox") || (al_equal(k, "arena-base") || al_equal(k, "arena-depth")));
        })())) ||
      (al_equal(op, "call.rt") &&
        pairp(args) &&
        al_truthy(xaAirPtwCwForbidRtP(xaAirVCalleeName(args)))))) {
      return cons(null, esc);
    } else if (al_equal(op, "call")) {
      return xaAirPtwCwScanInsts(insts, al_wrap((i + 1n)), n, xaAirPtwCwScanAtoms(tail(args), esc));
    } else {
      return xaAirPtwCwScanInsts(insts, al_wrap((i + 1n)), n, xaAirPtwCwScanAtoms(args, esc));
    }
  }
}

/** Scan all blocks of one function for module-wide safety and non-direct-call symbol escapes. */
// local
function xaAirPtwCwScanBlks(blks: unknown, bi: bigint, nb: bigint, esc: unknown): unknown {
  if ((bi >= nb)) {
    return cons(true, esc);
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const ir = xaAirPtwCwScanInsts(insts, 0n, xaAirVNinsts(insts), esc);
    if ((!al_truthy(head(ir)))) {
      return ir;
    } else {
      const tm = xaAirBlkTerm(b);
      const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
      const targs = ((tm === null) ? null : xaAirTermArgs(tm));
      if ((al_equal(top, "tailcall.rt") &&
        pairp(targs) &&
        al_truthy(xaAirPtwCwForbidRtP(xaAirVCalleeName(targs))))) {
        return cons(null, tail(ir));
      } else {
        const esc1 = xaAirPtwCwScanAtoms((al_equal(top, "tailcall") ? tail(targs) : targs), tail(ir));
        return xaAirPtwCwScanBlks(blks, al_wrap((bi + 1n)), nb, esc1);
      }
    }
  }
}

/** Scan all functions in `fns` and `mod-data`; returns `(cons safe-p esc-m)`. */
// local
function xaAirPtwCwScanMod(fns: unknown, esc: unknown): unknown {
  if ((fns === null)) {
    return cons(true, esc);
  } else {
    const blks = xaAirFnBlocks(head(fns));
    const r = xaAirPtwCwScanBlks(blks, 0n, al_len(blks), esc);
    if ((!al_truthy(head(r)))) {
      return r;
    } else {
      return xaAirPtwCwScanMod(tail(fns), tail(r));
    }
  }
}

/** Filter `cand-m` dropping any candidate whose `<base>` or `<base>__pwf` appears in `esc-m`. */
// local
function xaAirPtwCwFilterEsc(ks: unknown, candM: unknown, escM: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const bn = head(ks);
    const ci = (candM.get(bn) ?? null);
    const pwfNm = nth(0n, ci);
    return xaAirPtwCwFilterEsc(tail(ks), candM, escM, ((escM.has(bn) || escM.has(pwfNm)) ? acc : mapPut(acc, bn, ci)));
  }
}

/** Resolve callee return provenance from `ret-m` (`('const . sub)` or `('pass pidx sub)`) applied to call `cargs` and `pm`. */
// local
function xaAirPtwCwCallSub(cn: unknown, cargs: unknown, retM: unknown, pm: unknown): unknown {
  const ri = (retM.get(cn) ?? null);
  if ((ri === null)) {
    return 0n;
  } else if (al_eq(head(ri), sym("const"))) {
    return tail(ri);
  } else if (al_eq(head(ri), sym("pass"))) {
    const pidx = nth(1n, ri);
    const want = nth(2n, ri);
    const a = ((pidx < xaListLen(cargs)) ? nth(pidx, cargs) : null);
    const av = ((a === null) ? null : xaAirPwfVar(a));
    if ((al_truthy(av) && al_equal((pm.get(av) ?? null), want))) {
      return want;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Update provenance map `pm` across instructions `i..n-1` of one block. */
// local
function xaAirPtwCwProvInsts(insts: unknown, i: bigint, n: bigint, retM: unknown, pm: unknown): unknown {
  if ((i >= n)) {
    return pm;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const dn = xaAirPwfDst(ins);
    if ((dn === null)) {
      return xaAirPtwCwProvInsts(insts, al_wrap((i + 1n)), n, retM, pm);
    } else {
      const op = xaAirPwfOp(ins);
      const args = xaAirInstArgs(ins);
      const sub = ((al_equal(op, "call.rt") && pairp(args)) ? (() => {
        const rtn = xaAirVCalleeName(args);
        const s0 = xaAirPtwCwRtSub(rtn);
        const ps = ((s0 > 0n) ? 0n : xaAirPtwCwPass0Sub(rtn));
        if ((s0 > 0n)) {
          return s0;
        } else if (((!(ps === 0n)) && pairp(tail(args)))) {
          const v = xaAirPwfVar(nth(1n, args));
          const pv = (al_truthy(v) ? (pm.get(v) ?? null) : null);
          if ((al_truthy(pv) && ((ps < 0n) || (pv === ps)))) {
            return pv;
          } else {
            return 0n;
          }
        } else {
          return 0n;
        }
      })() : ((al_equal(op, "call") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym"))) ? xaAirPtwCwCallSub(al_str(xaAirVOpArg1(head(args))), tail(args), retM, pm) : (((al_equal(op, "h.refine") || al_equal(op, "l.copy")) && pairp(args)) ? (() => {
        const v = xaAirPwfVar(head(args));
        const pv = (al_truthy(v) ? (pm.get(v) ?? null) : null);
        if (al_truthy(pv)) {
          return pv;
        } else {
          return 0n;
        }
      })() : ((al_equal(op, "l.select") && (xaListLen(args) >= 3n)) ? (() => {
        const v1 = xaAirPwfVar(nth(1n, args));
        const v2 = xaAirPwfVar(nth(2n, args));
        const s1 = (al_truthy(v1) ? (pm.get(v1) ?? null) : null);
        const s2 = (al_truthy(v2) ? (pm.get(v2) ?? null) : null);
        if ((al_truthy(s1) && al_truthy(s2) && (s1 === s2))) {
          return s1;
        } else {
          return 0n;
        }
      })() : 0n))));
      return xaAirPtwCwProvInsts(insts, al_wrap((i + 1n)), n, retM, (((sub > 0n) && (!(al_equal((pm.get(dn) ?? null), sub)))) ? mapPut(pm, dn, sub) : pm));
    }
  }
}

/** True when every incoming arg-list in `es` passes a var with exact provenance `want` at index `k`. */
// local
function xaAirPtwCwIncAllSubP(es: unknown, k: bigint, want: bigint, pm: unknown): unknown {
  if ((es === null)) {
    return true;
  } else if (al_truthy((() => {
    const al = head(es);
    const a = ((k < xaListLen(al)) ? nth(k, al) : null);
    const av = (al_truthy(a) ? xaAirPwfVar(a) : null);
    return (al_truthy(av) ? al_equal((pm.get(av) ?? null), want) : null);
  })())) {
    return xaAirPtwCwIncAllSubP(tail(es), k, want, pm);
  } else {
    return null;
  }
}

/** Helper seeding `val`-typed block params `ps` with `want` into `bpm`. */
// local
function xaAirPtwCwOptSeedPs(ps: unknown, want: bigint, bpm: unknown): unknown {
  if ((ps === null)) {
    return bpm;
  } else {
    const p = head(ps);
    return xaAirPtwCwOptSeedPs(tail(ps), want, (al_equal(al_str(xaAirVParamType(p)), "val") ? mapPut(bpm, xaAirVParamName(p), want) : bpm));
  }
}

/** Seed every non-entry, non-handler `val`-typed block parameter in `blks[bi..nb)` with `want` (optimistic GFP init). */
// local
function xaAirPtwCwOptSeedBps(blks: unknown, bi: bigint, nb: bigint, want: bigint, incM: unknown, bpm: unknown): unknown {
  if ((bi >= nb)) {
    return bpm;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = al_str(xaAirBlkName(b));
    const ps = xaAirBlkParams(b);
    const ok = (
      al_bool((bi > 0n)) &&
      (
        pairp(ps) &&
        (
          al_bool((!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler"))))) &&
          al_bool((!((incM.get(bn) ?? null) === null)))
        )
      )
    );
    const bpm1 = (al_truthy(ok) ? xaAirPtwCwOptSeedPs(ps, want, bpm) : bpm);
    return xaAirPtwCwOptSeedBps(blks, al_wrap((bi + 1n)), nb, want, incM, bpm1);
  }
}

/** Merge keys `ks` from `src` into `dst`. */
// local
function xaAirPtwCwMergeBpm(ks: unknown, src: unknown, dst: unknown): unknown {
  if ((ks === null)) {
    return dst;
  } else {
    return xaAirPtwCwMergeBpm(tail(ks), src, mapPut(dst, head(ks), (src.get(head(ks)) ?? null)));
  }
}

/** Evaluate instructions across all blocks `blks[bi..nb)` once starting from `pm`. */
// local
function xaAirPtwCwEvalBlks(blks: unknown, bi: bigint, nb: bigint, retM: unknown, pm: unknown): unknown {
  if ((bi >= nb)) {
    return pm;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, bi));
    return xaAirPtwCwEvalBlks(blks, al_wrap((bi + 1n)), nb, retM, xaAirPtwCwProvInsts(insts, 0n, xaAirVNinsts(insts), retM, pm));
  }
}

/** Iterate `xa-air-ptw-cw-eval-blks` to fixed point (handles arbitrary non-RPO block ordering). */
// local
function xaAirPtwCwEvalFp(blks: unknown, nb: bigint, retM: unknown, pm: unknown, rem: bigint): unknown {
  if ((rem <= 0n)) {
    return pm;
  } else {
    const pm1 = xaAirPtwCwEvalBlks(blks, 0n, nb, retM, pm);
    if ((al_len(pm1) === al_len(pm))) {
      return pm1;
    } else {
      return xaAirPtwCwEvalFp(blks, nb, retM, pm1, al_wrap((rem - 1n)));
    }
  }
}

/** Prune optimistic block params `ps` that have any incoming edge in `es` without exact provenance `want`. */
// local
function xaAirPtwCwPrunePs(ps: unknown, k: bigint, want: bigint, es: unknown, pm: unknown, oldBpm: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const pn = xaAirVParamName(head(ps));
    const keep = (al_equal((oldBpm.get(pn) ?? null), want) ? xaAirPtwCwIncAllSubP(es, k, want, pm) : null);
    return xaAirPtwCwPrunePs(tail(ps), al_wrap((k + 1n)), want, es, pm, oldBpm, (al_truthy(keep) ? mapPut(acc, pn, want) : acc));
  }
}

/** One optimistic GFP pruning pass over all block params in `blks[bi..nb)` (including entry backedges when present). */
// local
function xaAirPtwCwPruneBps(blks: unknown, bi: bigint, nb: bigint, want: bigint, incM: unknown, pm: unknown, oldBpm: unknown, newBpm: unknown): unknown {
  if ((bi >= nb)) {
    return newBpm;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = al_str(xaAirBlkName(b));
    const ps = xaAirBlkParams(b);
    const es = (
      ((ps === null) || al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler")))
        ? null
        : (incM.get(bn) ?? null)
    );
    const nb1 = (((bi === 0n) && (es === null)) ? xaAirPtwCwKeepB0Ps(ps, want, oldBpm, newBpm) : ((es === null) ? newBpm : xaAirPtwCwPrunePs(ps, 0n, want, es, pm, oldBpm, newBpm)));
    return xaAirPtwCwPruneBps(blks, al_wrap((bi + 1n)), nb, want, incM, pm, oldBpm, nb1);
  }
}

/** Preserve entry block params already seeded in `old-bpm` when block 0 has no backedges. */
// local
function xaAirPtwCwKeepB0Ps(ps: unknown, want: bigint, oldBpm: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const pn = xaAirVParamName(head(ps));
    return xaAirPtwCwKeepB0Ps(tail(ps), want, oldBpm, (al_equal((oldBpm.get(pn) ?? null), want) ? mapPut(acc, pn, want) : acc));
  }
}

/** Compute sound optimistic-GFP provenance map `pm` for `fn` on subtag `want` seeded with `pm0` (handles loop phis and b0 backedges). */
// local
function xaAirPtwCwFnProvSub(fn: unknown, want: bigint, retM: unknown, pm0: unknown, rem: bigint): unknown {
  const blks = xaAirFnBlocks(fn);
  const nb = al_len(blks);
  const incM = xaAirR5CollectIncArgs(blks, 0n, nb, new Map());
  const bpm0 = xaAirPtwCwOptSeedBps(blks, 0n, nb, want, incM, pm0);
  return xaAirPtwCwFnProvSubLoop(blks, nb, want, incM, retM, bpm0, rem);
}

/** Iteration helper for optimistic-GFP block-param provenance on `want`; FAILS CLOSED (`(map)`) on budget exhaustion. */
// local
function xaAirPtwCwFnProvSubLoop(blks: unknown, nb: bigint, want: bigint, incM: unknown, retM: unknown, bpm: unknown, rem: bigint): unknown {
  const pm = xaAirPtwCwEvalFp(blks, nb, retM, bpm, 8n);
  if ((al_len(bpm) === 0n)) {
    return pm;
  } else {
    const bpm1 = xaAirPtwCwPruneBps(blks, 0n, nb, want, incM, pm, bpm, new Map());
    if ((al_len(bpm1) === al_len(bpm))) {
      return pm;
    } else if ((rem <= 0n)) {
      return new Map();
    } else {
      return xaAirPtwCwFnProvSubLoop(blks, nb, want, incM, retM, bpm1, al_wrap((rem - 1n)));
    }
  }
}

/** Compute combined provenance map across all candidate subtags `subs` for `fn` seeded with `pm0`. */
// local
function xaAirPtwCwFnProvSubs(fn: unknown, subs: unknown, retM: unknown, pm0: unknown, acc: unknown): unknown {
  if ((subs === null)) {
    return acc;
  } else {
    const pm = xaAirPtwCwFnProvSub(fn, head(subs), retM, pm0, 32n);
    return xaAirPtwCwFnProvSubs(fn, tail(subs), retM, pm0, xaAirPtwCwMergeBpm(mapKeys(pm), pm, acc));
  }
}

/** Check whether EVERY `ret`/`tailcall` in `blks` returns exact provenance `want` (under `pm` and `ret-m`). */
// local
function xaAirPtwCwBlksRetSubP(blks: unknown, bi: bigint, nb: bigint, want: bigint, retM: unknown, pm: unknown): unknown {
  if ((bi >= nb)) {
    return true;
  } else {
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks, bi));
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    if (al_equal(top, "ret")) {
      const v = ((pairp(targs) && (tail(targs) === null)) ? xaAirPwfVar(head(targs)) : null);
      if ((al_truthy(v) && al_equal((pm.get(v) ?? null), want))) {
        return xaAirPtwCwBlksRetSubP(blks, al_wrap((bi + 1n)), nb, want, retM, pm);
      } else {
        return null;
      }
    } else if (al_equal(top, "tailcall")) {
      const cn = (
        (pairp(targs) && al_eq(xaAirVOpTag(head(targs)), sym("imm-sym")))
          ? al_str(xaAirVOpArg1(head(targs)))
          : null
      );
      if ((al_truthy(cn) && (xaAirPtwCwCallSub(cn, tail(targs), retM, pm) === want))) {
        return xaAirPtwCwBlksRetSubP(blks, al_wrap((bi + 1n)), nb, want, retM, pm);
      } else {
        return null;
      }
    } else if (al_equal(top, "tailcall.rt")) {
      const rtn = (pairp(targs) ? xaAirVCalleeName(targs) : null);
      const s0 = (al_truthy(rtn) ? xaAirPtwCwRtSub(rtn) : 0n);
      const ps = (al_truthy(rtn) ? xaAirPtwCwPass0Sub(rtn) : 0n);
      const ok = (
        (s0 === want)
          ? true
          : (
            (!(ps === 0n))
              ? (
                ((ps < 0n) || (ps === want))
                  ? (
                    pairp(tail(targs))
                      ? (() => {
                        const v = xaAirPwfVar(nth(1n, targs));
                        return (al_truthy(v) ? al_equal((pm.get(v) ?? null), want) : null);
                      })()
                      : null
                  )
                  : null
              )
              : null
          )
      );
      if (al_truthy(ok)) {
        return xaAirPtwCwBlksRetSubP(blks, al_wrap((bi + 1n)), nb, want, retM, pm);
      } else {
        return null;
      }
    } else if ((al_equal(top, "jump") ||
      al_equal(top, "br") ||
      al_equal(top, "switch") ||
      al_equal(top, "trap") ||
      al_equal(top, "unreachable"))) {
      return xaAirPtwCwBlksRetSubP(blks, al_wrap((bi + 1n)), nb, want, retM, pm);
    } else {
      return null;
    }
  }
}

/** Infer initial candidate return provenance (`'const` or `'pass 0 sub`) for single-return functions in `fns` (GFP seed). */
// local
function xaAirPtwCwInitRetm(fns: unknown, subs: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    const blks = xaAirFnBlocks(fn);
    const acc1 = (
      ((xaListLen(xaAirFnRets(fn)) === 1n) && (al_len(blks) > 0n))
        ? xaAirPtwCwInitRetmOne(fn, nm, subs, acc)
        : acc
    );
    return xaAirPtwCwInitRetm(tail(fns), subs, acc1);
  }
}

/** Seed `ret-m` for one function `fn`: `'const` if it returns a fresh `sub` without param assumptions, else `'pass` on param 0. */
// local
function xaAirPtwCwInitRetmOne(fn: unknown, nm: unknown, subs: unknown, acc: unknown): unknown {
  if ((subs === null)) {
    return acc;
  } else {
    const sub = head(subs);
    const ps = xaAirBlkParams(xaAirVBlkAt(xaAirFnBlocks(fn), 0n));
    const p0 = (pairp(ps) ? xaAirVParamName(head(ps)) : null);
    const pmC = xaAirPtwCwFnProvSub(fn, sub, mapPut(new Map(), nm, cons(sym("const"), sub)), new Map(), 32n);
    if (al_truthy(xaAirPtwCwBlksRetSubP(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), sub, mapPut(new Map(), nm, cons(sym("const"), sub)), pmC))) {
      return mapPut(acc, nm, cons(sym("const"), sub));
    } else if ((p0 === null)) {
      return xaAirPtwCwInitRetmOne(fn, nm, tail(subs), acc);
    } else {
      const seedM = mapPut(new Map(), nm, [sym("pass"), 0n, sub]);
      const pmP = xaAirPtwCwFnProvSub(fn, sub, seedM, mapPut(new Map(), p0, sub), 32n);
      if (al_truthy(xaAirPtwCwBlksRetSubP(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), sub, seedM, pmP))) {
        return mapPut(acc, nm, [sym("pass"), 0n, sub]);
      } else {
        return xaAirPtwCwInitRetmOne(fn, nm, tail(subs), acc);
      }
    }
  }
}

/** Seed `ret-m` with tentative `'pass pidx sub` entries for all candidates in `cand-m` (and their `__pwf` twins) + single-ret helpers. */
// local
function xaAirPtwCwSeedRetm(fns: unknown, candM: unknown, subs: unknown): unknown {
  const r0 = xaAirPtwCwInitRetm(fns, subs, new Map());
  return xaAirPtwCwSeedCandRetm(mapKeys(candM), candM, r0);
}

/** Add tentative `(list 'pass pidx sub)` to `ret-m` for every candidate `<base>` and `<base>__pwf` not already `'const`. */
// local
function xaAirPtwCwSeedCandRetm(ks: unknown, candM: unknown, r: unknown): unknown {
  if ((ks === null)) {
    return r;
  } else {
    const bn = head(ks);
    const ci = (candM.get(bn) ?? null);
    const pwfNm = nth(0n, ci);
    const pidx = nth(1n, ci);
    const sub = nth(2n, ci);
    const pwfPidx = nth(3n, ci);
    const r1 = (r.has(bn) ? r : mapPut(r, bn, [sym("pass"), pidx, sub]));
    const r2 = (r1.has(pwfNm) ? r1 : mapPut(r1, pwfNm, [sym("pass"), pwfPidx, sub]));
    return xaAirPtwCwSeedCandRetm(tail(ks), candM, r2);
  }
}

/** One greatest-fixpoint pruning pass over `ret-m`, dropping entries whose function fails `xa-air-ptw-cw-blks-ret-sub-p`. */
// local
function xaAirPtwCwPruneRetm(ks: unknown, fnM: unknown, retM: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const nm = head(ks);
    const ri = (retM.get(nm) ?? null);
    const fn = (fnM.get(nm) ?? null);
    const blks = ((fn === null) ? null : xaAirFnBlocks(fn));
    const ok = (
      (!(fn === null))
        ? (
          (xaListLen(xaAirFnRets(fn)) === 1n)
            ? (
              (al_len(blks) > 0n)
                ? (() => {
                  const want = (al_eq(head(ri), sym("const")) ? tail(ri) : nth(2n, ri));
                  const ps = xaAirBlkParams(xaAirVBlkAt(blks, 0n));
                  const pm0 = (
                    al_eq(head(ri), sym("const"))
                      ? new Map()
                      : (() => {
                        const pidx = nth(1n, ri);
                        if ((pidx < xaListLen(ps))) {
                          return mapPut(new Map(), xaAirVParamName(nth(pidx, ps)), want);
                        } else {
                          return new Map();
                        }
                      })()
                  );
                  const pm = xaAirPtwCwFnProvSub(fn, want, retM, pm0, 32n);
                  return xaAirPtwCwBlksRetSubP(blks, 0n, al_len(blks), want, retM, pm);
                })()
                : null
            )
            : null
        )
        : null
    );
    return xaAirPtwCwPruneRetm(tail(ks), fnM, retM, (al_truthy(ok) ? mapPut(acc, nm, ri) : acc));
  }
}

/** Iterate greatest-fixpoint pruning on `ret-m` until stable; FAILS CLOSED (`(map)`) on budget exhaustion. */
// local
function xaAirPtwCwGfpRetm(fnM: unknown, retM: unknown, rem: bigint): unknown {
  if ((al_len(retM) === 0n)) {
    return retM;
  } else {
    const r1 = xaAirPtwCwPruneRetm(mapKeys(retM), fnM, retM, new Map());
    if ((al_len(r1) === al_len(retM))) {
      return r1;
    } else if ((rem <= 0n)) {
      return new Map();
    } else {
      return xaAirPtwCwGfpRetm(fnM, r1, al_wrap((rem - 1n)));
    }
  }
}

/** Check all direct `call`/`tailcall` sites in `fn` against `direct-m`, returning updated `bad-m` of disproved candidates. */
// local
function xaAirPtwCwCheckCallsInsts(insts: unknown, i: bigint, n: bigint, directM: unknown, pm: unknown, badM: unknown): unknown {
  if ((i >= n)) {
    return badM;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    const bad1 = (
      (al_equal(op, "call") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))
        ? xaAirPtwCwCheckOneCall(al_str(xaAirVOpArg1(head(args))), tail(args), directM, pm, badM)
        : badM
    );
    return xaAirPtwCwCheckCallsInsts(insts, al_wrap((i + 1n)), n, directM, pm, bad1);
  }
}

/** Verify one direct call `(cn cargs...)` against `direct-m`; mark `cn` in `bad-m` if arg `pidx` lacks exact `sub`. */
// local
function xaAirPtwCwCheckOneCall(cn: unknown, cargs: unknown, directM: unknown, pm: unknown, badM: unknown): unknown {
  const ci = (directM.get(cn) ?? null);
  if ((ci === null)) {
    return badM;
  } else {
    const pidx = nth(1n, ci);
    const want = nth(2n, ci);
    const a = ((pidx < xaListLen(cargs)) ? nth(pidx, cargs) : null);
    const av = (al_truthy(a) ? xaAirPwfVar(a) : null);
    if ((al_truthy(av) && al_equal((pm.get(av) ?? null), want))) {
      return badM;
    } else {
      return mapPut(badM, cn, true);
    }
  }
}

/** Check all blocks of one caller `fn` against `direct-m` (skipping old wrapper `<base>` bodies whose calls die on collapse). */
// local
function xaAirPtwCwCheckCallerBlks(blks: unknown, bi: bigint, nb: bigint, directM: unknown, pm: unknown, badM: unknown): unknown {
  if ((bi >= nb)) {
    return badM;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const bad1 = xaAirPtwCwCheckCallsInsts(insts, 0n, xaAirVNinsts(insts), directM, pm, badM);
    const tm = xaAirBlkTerm(b);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    const bad2 = (
      (al_equal(top, "tailcall") && pairp(targs) && al_eq(xaAirVOpTag(head(targs)), sym("imm-sym")))
        ? xaAirPtwCwCheckOneCall(al_str(xaAirVOpArg1(head(targs))), tail(targs), directM, pm, bad1)
        : bad1
    );
    return xaAirPtwCwCheckCallerBlks(blks, al_wrap((bi + 1n)), nb, directM, pm, bad2);
  }
}

/** Build `pwf-nm -> base-nm` lookup map for `direct-m`. */
// local
function xaAirPtwCwPwfToBase(ks: unknown, directM: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const bn = head(ks);
    return xaAirPtwCwPwfToBase(tail(ks), directM, mapPut(acc, nth(0n, (directM.get(bn) ?? null)), bn));
  }
}

/** One greatest-fixpoint check pass over all callers in `fns`, returning `bad-m` of candidates with any unproven call site. */
// local
function xaAirPtwCwCheckAllCallers(fns: unknown, directM: unknown, pwf2b: unknown, retM: unknown, subs: unknown, badM: unknown): unknown {
  if ((fns === null)) {
    return badM;
  } else {
    const fn = head(fns);
    const nm = xaAirFnName(fn);
    if (directM.has(nm)) {
      return xaAirPtwCwCheckAllCallers(tail(fns), directM, pwf2b, retM, subs, badM);
    } else {
      const bn = (pwf2b.get(nm) ?? null);
      const ci = (al_truthy(bn) ? (directM.get(bn) ?? null) : null);
      const blks = xaAirFnBlocks(fn);
      const ps = ((al_len(blks) > 0n) ? xaAirBlkParams(xaAirVBlkAt(blks, 0n)) : null);
      const pm0 = (
        (al_truthy(ci) && (nth(3n, ci) < xaListLen(ps)))
          ? mapPut(new Map(), xaAirVParamName(nth(nth(3n, ci), ps)), nth(2n, ci))
          : new Map()
      );
      const pm = xaAirPtwCwFnProvSubs(fn, subs, retM, pm0, new Map());
      const bad1 = xaAirPtwCwCheckCallerBlks(blks, 0n, al_len(blks), directM, pm, badM);
      return xaAirPtwCwCheckAllCallers(tail(fns), directM, pwf2b, retM, subs, bad1);
    }
  }
}

/** Drop keys in `bad-m` from `direct-m`. */
// local
function xaAirPtwCwDropBad(ks: unknown, directM: unknown, badM: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return xaAirPtwCwDropBad(tail(ks), directM, badM, (badM.has(k) ? acc : mapPut(acc, k, (directM.get(k) ?? null))));
  }
}

/** Iterate greatest-fixpoint verification on `direct-m` until every surviving candidate is proven; FAILS CLOSED (`(map)`) on exhaustion. */
// local
function xaAirPtwCwGfpDirect(fns: unknown, directM: unknown, retM: unknown, subs: unknown, rem: bigint): unknown {
  if ((al_len(directM) === 0n)) {
    return directM;
  } else {
    const pwf2b = xaAirPtwCwPwfToBase(mapKeys(directM), directM, new Map());
    const bad = xaAirPtwCwCheckAllCallers(fns, directM, pwf2b, retM, subs, new Map());
    if ((al_len(bad) === 0n)) {
      return directM;
    } else if ((rem <= 0n)) {
      return new Map();
    } else {
      return xaAirPtwCwGfpDirect(fns, xaAirPtwCwDropBad(mapKeys(directM), directM, bad, new Map()), retM, subs, al_wrap((rem - 1n)));
    }
  }
}

/**
 * Collapse every verified `<base>` wrapper in `direct-m` to a single 1-block tailcall trampoline to `<base>__pwf`
 * (dropping `ptw_sb`/`ptw_tg`/`ptw_hd`/`ptw_ow` and the entire dead fallback body while keeping all names/labels intact).
 */
// local
function xaAirPtwCwCollapseOne(fn: unknown): unknown {
  const blks = xaAirFnBlocks(fn);
  const b0 = al_vec_ref(blks, 0n);
  const b4 = al_vec_ref(blks, 4n);
  const nb0 = xaAirMkBlk(0n, "ptw_go", xaAirBlkParams(b0), xaAirBlkInsts(b4), xaAirBlkTerm(b4), null);
  const nblks = xaAirListToVec([nb0]);
  const nfn = xaAirMkFn(
    xaAirFnName(fn),
    xaAirFnParams(fn),
    xaAirFnRets(fn),
    xaAirFnEffects(fn),
    xaAirFnCaps(fn),
    nblks,
    new Map(),
    null,
    new Map(),
    xaAirFnAttrs(fn)
  );
  return xaAirOptRebuildFn(nfn, nblks);
}

/** Apply 1-block `ptw_go` collapse to every verified wrapper in `direct-m` across `fns`. */
// local
function xaAirPtwCwApply(fns: unknown, directM: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    return xaAirPtwCwApply(tail(fns), directM, cons((directM.has(xaAirFnName(fn)) ? xaAirPtwCwCollapseOne(fn) : fn), acc));
  }
}

/** Collect unique candidate subtags from `cand-m`. */
// local
function xaAirPtwCwCandSubs(ks: unknown, candM: unknown, seen: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const s = nth(2n, (candM.get(head(ks)) ?? null));
    if (seen.has(s)) {
      return xaAirPtwCwCandSubs(tail(ks), candM, seen, acc);
    } else {
      return xaAirPtwCwCandSubs(tail(ks), candM, mapPut(seen, s, true), cons(s, acc));
    }
  }
}

/** Convert an optional list or map of exported names `exps` into a fast O(1) lookup map. */
// local
function xaAirPtwCwToMap(exps: unknown, acc: unknown): unknown {
  if (mapp(exps)) {
    return exps;
  } else if ((exps === null)) {
    return acc;
  } else {
    return xaAirPtwCwToMap(tail(exps), mapPut(acc, al_str(head(exps)), true));
  }
}

/** Closed-world post-R4 pass: collapse provably writable single-param PTW wrapper/twin pairs in standalone `lmod`. */
export function xaAirPtwCollapseCwMod(lmod: unknown, expM: unknown, topFn: unknown): unknown {
  const fns = xaAirModFuncs(lmod);
  const em = xaAirPtwCwToMap(expM, new Map());
  const fnM = xaAirWproofFnMapAdd(fns, new Map());
  const c0 = xaAirPtwCwCollectCands(fns, fnM, em, topFn, new Map());
  if ((al_len(c0) === 0n)) {
    return lmod;
  } else {
    const modData = xaAirModData(lmod);
    const sr = xaAirPtwCwScanMod(fns, xaAirPtwCwScanAtoms(modData, new Map()));
    const bcloTbl = xaAirRtBcloTable();
    const br0 = (al_truthy(head(sr)) ? xaAirRtCollectFnsBclos(fns, bcloTbl, new Map(), null) : null);
    const br1 = (al_truthy(head(sr)) ? xaAirRtScanSexpBclos(modData, bcloTbl, head(br0), tail(br0)) : null);
    if (((!al_truthy(head(sr))) ||
      (!(al_truthy(xaAirPtwCwEscSafeP(mapKeys(tail(sr)), bcloTbl)))) ||
      (!(al_truthy(xaAirPtwCwBclosSafeP(tail(br1), bcloTbl)))))) {
      return lmod;
    } else {
      const c1 = xaAirPtwCwFilterEsc(mapKeys(c0), c0, tail(sr), new Map());
      if ((al_len(c1) === 0n)) {
        return lmod;
      } else {
        const subs = xaAirPtwCwCandSubs(mapKeys(c1), c1, new Map(), null);
        const ret0 = xaAirPtwCwSeedRetm(fns, c1, subs);
        const retM = xaAirPtwCwGfpRetm(fnM, ret0, 32n);
        const directM = xaAirPtwCwGfpDirect(fns, c1, retM, subs, 32n);
        if ((al_len(directM) === 0n)) {
          return lmod;
        } else {
          return xaAirMkMod(xaAirModName(lmod), modData, xaAirPtwCwApply(fns, directM, null), xaAirModAttrs(lmod));
        }
      }
    }
  }
}

