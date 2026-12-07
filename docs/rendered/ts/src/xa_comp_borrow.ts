// [Alien pure view (ts) | 81 fns, 0 structs | 0 effectful]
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
      al_truthy(xaProperListP(bang))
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

/** True when a uniqueness list holds at least one borrow slot. */
export function xaBorAnyP(pu: unknown): unknown {
  if ((pu === null)) {
    return null;
  } else if (al_truthy(xaBorSlotP(head(pu)))) {
    return true;
  } else {
    return xaBorAnyP(tail(pu));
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
  return (
    stringp(fname)
      ? xaStrIn(
        fname,
        "cons",
        "list",
        "list*",
        "vec",
        "map",
        "make-map",
        "pvec",
        "pvec-conj",
        "pvec-set",
        "append",
        "put",
        "map-put",
        "vec-set",
        "vec-set!",
        "vec-push",
        "vec-make",
        "__xa_par_vec",
        "make-vec",
        "hash-set",
        "send",
        "spawn",
        "atom",
        "reset!",
        "box",
        "set-box!"
      )
      : null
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

/** Extracts the list of branch body expressions from a validated `__xa_par_vec` thunk list. */
export function xaBorpThunkBodies(ths: unknown, acc: unknown): unknown {
  if ((ths === null)) {
    return reverse(acc);
  } else {
    return xaBorpThunkBodies(tail(ths), cons(nth(2n, head(ths)), acc));
  }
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

/** Raises one of the exact Pillar B diagnostics (B1, B2, B3, B4) for a branch index or function name. */
export function xaBorpErr(kind: unknown, ctx: unknown, vnm: unknown): unknown {
  throw new Error((al_eq(kind, sym("b1")) ? ("Borrow error: par-let branch " + (al_str(ctx) + (" cannot return the borrowed variable " + vnm))) : (al_eq(kind, sym("b2")) ? ("Borrow error: par-let branch " + (al_str(ctx) + (" cannot consume or update the outer unique variable " + (vnm + "; par-let branches may only read it")))) : (al_eq(kind, sym("b3")) ? ("Borrow error: par-let branch " + (al_str(ctx) + (" cannot assign the outer variable " + vnm))) : ("Borrow error: par-let in " + (ctx + (" reads the outer unique variable " + (vnm + ", which is not yet supported under --acr"))))))));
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
    const bodies = xaBorpThunkBodies(tail(head(args)), null);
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

/** Pushes every expression of `xs` paired with `uenv` onto `stk`. */
export function xaBorpAcrPushAll(xs: unknown, uenv: unknown, stk: unknown): unknown {
  if ((!pairp(xs))) {
    return stk;
  } else {
    return xaBorpAcrPushAll(tail(xs), uenv, cons(cons(head(xs), uenv), stk));
  }
}

/** Pushes every clause expression list of `cond` (`cls`) paired with `uenv` onto `stk`. */
export function xaBorpAcrPushCond(cls: unknown, uenv: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    return xaBorpAcrPushCond(tail(cls), uenv, (pairp(cl) ? xaBorpAcrPushAll(cl, uenv, stk) : stk));
  }
}

/** Pushes every clause body of `case` (`cls`, skipping literal datum heads) paired with `uenv` onto `stk`. */
export function xaBorpAcrPushCase(cls: unknown, uenv: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    return xaBorpAcrPushCase(tail(cls), uenv, ((pairp(cl) && pairp(tail(cl))) ? xaBorpAcrPushAll(tail(cl), uenv, stk) : stk));
  }
}

/** Shadows every symbol name in `syms` to `val` inside `uenv`. */
export function xaBorpAcrSetSyms(syms: unknown, val: unknown, uenv: unknown): unknown {
  if ((!pairp(syms))) {
    return uenv;
  } else {
    return xaBorpAcrSetSyms(tail(syms), val, xaSbPut(al_str(head(syms)), val, uenv));
  }
}

/** Shadows every binder of a `let` binding list to `nil` inside `uenv`. */
export function xaBorpAcrShadowBnds(bnds: unknown, uenv: unknown): unknown {
  if ((!pairp(bnds))) {
    return uenv;
  } else {
    const b = head(bnds);
    return xaBorpAcrShadowBnds(tail(bnds), (pairp(b) ? xaSbPut(al_str(xaMacBndVar(b)), null, uenv) : uenv));
  }
}

/** Pushes every initializer RHS of a `let` binding list paired with `uenv` onto `stk`. */
export function xaBorpAcrPushRhss(bnds: unknown, uenv: unknown, stk: unknown): unknown {
  if ((!pairp(bnds))) {
    return stk;
  } else {
    const b = head(bnds);
    return xaBorpAcrPushRhss(tail(bnds), uenv, ((pairp(b) && pairp(tail(b))) ? cons(cons(nth(1n, b), uenv), stk) : stk));
  }
}

/** Last element of a non-empty proper list, or `nil`. */
export function xaBorpAcrLast(xs: unknown): unknown {
  if ((!pairp(xs))) {
    return null;
  } else if ((!pairp(tail(xs)))) {
    return head(xs);
  } else {
    return xaBorpAcrLast(tail(xs));
  }
}

/** Pushes the result expression of each `cond` clause onto `stk` for borrow-alias propagation. */
export function xaBorpAcrBorCond(cls: unknown, uenv: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    return xaBorpAcrBorCond(tail(cls), uenv, (
      pairp(cl)
        ? cons(cons((pairp(tail(cl)) ? xaBorpAcrLast(tail(cl)) : head(cl)), uenv), stk)
        : stk
    ));
  }
}

/** Pushes the result expression of each `case` clause onto `stk` for borrow-alias propagation. */
export function xaBorpAcrBorCase(cls: unknown, uenv: unknown, stk: unknown): unknown {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    return xaBorpAcrBorCase(tail(cls), uenv, ((pairp(cl) && pairp(tail(cl))) ? cons(cons(xaBorpAcrLast(tail(cl)), uenv), stk) : stk));
  }
}

/** Updates `uenv` for one `let` / `let*` binding in borrow-alias propagation (keeping `'bor` for borrowed aliases). */
export function xaBorpAcrBorBnds(bnds: unknown, baseUenv: unknown, curUenv: unknown, starP: unknown): unknown {
  if ((!pairp(bnds))) {
    return curUenv;
  } else {
    const b = head(bnds);
    if ((!(pairp(b) && pairp(tail(b))))) {
      return xaBorpAcrBorBnds(tail(bnds), baseUenv, curUenv, starP);
    } else {
      const vn = al_str(xaMacBndVar(b));
      const rhs = nth(1n, b);
      const lu = (al_truthy(starP) ? curUenv : baseUenv);
      const isb = ((!(lu === null)) ? xaBorpAcrBorStk([cons(rhs, lu)]) : null);
      return xaBorpAcrBorBnds(tail(bnds), baseUenv, xaSbPut(vn, (al_truthy(isb) ? sym("bor") : null), curUenv), starP);
    }
  }
}

/** Updates `uenv` for an `mv-let` inside borrow-alias propagation (propagating `'bor` when the producer can return a borrow). */
export function xaBorpAcrBorMvlet(vars: unknown, prod: unknown, uenv: unknown): unknown {
  const isb = ((!(uenv === null)) ? xaBorpAcrBorStk([cons(prod, uenv)]) : null);
  return xaBorpAcrSetSyms(xaPureParamNames(vars, null), (al_truthy(isb) ? sym("bor") : null), uenv);
}

/** Explicit-stack predicate: true when `expr` can evaluate to a borrowed alias of a `'bor` variable in `uenv`. */
export function xaBorpAcrBorStk(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(head(stk));
    const uenv = tail(head(stk));
    const rem = tail(stk);
    if ((uenv === null)) {
      return xaBorpAcrBorStk(rem);
    } else if (symbolp(e)) {
      if (al_eq(xaSbGetVal(al_str(e), uenv), sym("bor"))) {
        return true;
      } else {
        return xaBorpAcrBorStk(rem);
      }
    } else if ((!(pairp(e) && symbolp(head(e))))) {
      return xaBorpAcrBorStk(rem);
    } else {
      const hn = al_str(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") ||
        al_equal(hn, "__xa_vec_lit") ||
        al_equal(hn, "lambda") ||
        al_equal(hn, "function"))) {
        return xaBorpAcrBorStk(rem);
      } else if (al_equal(hn, "__xa_uniq")) {
        if ((pairp(args) && (head(args) === null) && pairp(tail(args)))) {
          return xaBorpAcrBorStk(cons(cons(nth(1n, args), uenv), rem));
        } else {
          return xaBorpAcrBorStk(rem);
        }
      } else if ((al_equal(hn, "progn") || al_equal(hn, "with-arena"))) {
        return xaBorpAcrBorStk((pairp(args) ? cons(cons(xaBorpAcrLast(args), uenv), rem) : rem));
      } else if (al_equal(hn, "if")) {
        const s1 = (pairp(tail(args)) ? cons(cons(nth(1n, args), uenv), rem) : rem);
        const s2 = ((pairp(tail(args)) && pairp(tail(tail(args)))) ? cons(cons(nth(2n, args), uenv), s1) : s1);
        return xaBorpAcrBorStk(s2);
      } else if (al_equal(hn, "cond")) {
        return xaBorpAcrBorStk(xaBorpAcrBorCond(args, uenv, rem));
      } else if (al_equal(hn, "case")) {
        return xaBorpAcrBorStk((pairp(args) ? xaBorpAcrBorCase(tail(args), uenv, rem) : rem));
      } else if (al_equal(hn, "and")) {
        return xaBorpAcrBorStk((pairp(args) ? cons(cons(xaBorpAcrLast(args), uenv), rem) : rem));
      } else if (al_equal(hn, "or")) {
        return xaBorpAcrBorStk(xaBorpAcrPushAll(args, uenv, rem));
      } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
        if ((pairp(args) && pairp(tail(args)))) {
          const u2 = xaBorpAcrBorBnds(head(args), uenv, uenv, al_equal(hn, "let*"));
          return xaBorpAcrBorStk(cons(cons(xaBorpAcrLast(tail(args)), u2), rem));
        } else {
          return xaBorpAcrBorStk(rem);
        }
      } else if (al_equal(hn, "mv-let")) {
        if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
          const u2 = xaBorpAcrBorMvlet(head(args), nth(1n, args), uenv);
          return xaBorpAcrBorStk(cons(cons(xaBorpAcrLast(tail(tail(args))), u2), rem));
        } else {
          return xaBorpAcrBorStk(rem);
        }
      } else {
        return xaBorpAcrBorStk(rem);
      }
    }
  }
}

/** True when `rhs` is a `(__xa_uniq non-nil ...)` unique binding wrapper. */
export function xaBorpAcrUniqRhsP(rhs: unknown): unknown {
  return (
    pairp(rhs) &&
    (
      symbolp(head(rhs)) &&
      (
        al_equal(al_str(head(rhs)), "__xa_uniq") &&
        (pairp(tail(rhs)) && al_bool((!(head(tail(rhs)) === null))))
      )
    )
  );
}

/** Ownership tag (`'uniq`, `'bor`, or `nil`) for a binding initialized by `rhs` under `uenv`. */
export function xaBorpAcrRhsTag(rhs: unknown, uenv: unknown): unknown {
  if (al_truthy(xaBorpAcrUniqRhsP(rhs))) {
    return sym("uniq");
  } else if (((!(uenv === null)) && al_truthy(xaBorpAcrBorStk([cons(rhs, uenv)])))) {
    return sym("bor");
  } else {
    return null;
  }
}

/** Builds the post-binding `uenv` for a parallel `let` binding list. */
export function xaBorpAcrBindLet(bnds: unknown, outerUenv: unknown, curUenv: unknown): unknown {
  if ((!pairp(bnds))) {
    return curUenv;
  } else {
    const b = head(bnds);
    if ((!pairp(b))) {
      return xaBorpAcrBindLet(tail(bnds), outerUenv, curUenv);
    } else {
      const vn = al_str(xaMacBndVar(b));
      const tag = (pairp(tail(b)) ? xaBorpAcrRhsTag(nth(1n, b), outerUenv) : null);
      return xaBorpAcrBindLet(tail(bnds), outerUenv, xaSbPut(vn, tag, curUenv));
    }
  }
}

/** Pushes `let*` initializers and body with sequential `uenv` updates (`shadow-only` shadows to `nil` inside thunks). */
export function xaBorpAcrPushLetstar(bnds: unknown, body: unknown, uenv: unknown, stk: unknown, shadowOnly: unknown): unknown {
  if ((!pairp(bnds))) {
    return xaBorpAcrPushAll(body, uenv, stk);
  } else {
    const b = head(bnds);
    if ((!pairp(b))) {
      return xaBorpAcrPushLetstar(tail(bnds), body, uenv, stk, shadowOnly);
    } else {
      const vn = al_str(xaMacBndVar(b));
      const hasr = pairp(tail(b));
      const stk1 = (al_truthy(hasr) ? cons(cons(nth(1n, b), uenv), stk) : stk);
      const tag = ((al_truthy(shadowOnly) || (hasr === null)) ? null : xaBorpAcrRhsTag(nth(1n, b), uenv));
      return xaBorpAcrPushLetstar(tail(bnds), body, xaSbPut(vn, tag, uenv), stk1, shadowOnly);
    }
  }
}

/** Explicit-stack scan over a `par-let` thunk body raising B4 on any unshadowed reference to a variable in `uenv`. */
export function xaBorpAcrThunkStk(stk: unknown, fn: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(head(stk));
    const uenv = tail(head(stk));
    const rem = tail(stk);
    if ((uenv === null)) {
      return xaBorpAcrThunkStk(rem, fn);
    } else if (symbolp(e)) {
      if ((!(xaSbGetVal(al_str(e), uenv) === null))) {
        return xaBorpErr(sym("b4"), fn, al_str(e));
      } else {
        return xaBorpAcrThunkStk(rem, fn);
      }
    } else if ((!pairp(e))) {
      return xaBorpAcrThunkStk(rem, fn);
    } else if ((!symbolp(head(e)))) {
      return xaBorpAcrThunkStk(cons(cons(head(e), uenv), xaBorpAcrPushAll(tail(e), uenv, rem)), fn);
    } else {
      const hn = al_str(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, "function"))) {
        return xaBorpAcrThunkStk(rem, fn);
      } else if (al_equal(hn, "__xa_uniq")) {
        return xaBorpAcrThunkStk(((pairp(args) && pairp(tail(args))) ? cons(cons(nth(1n, args), uenv), rem) : rem), fn);
      } else if (al_equal(hn, "let")) {
        if ((pairp(args) && pairp(tail(args)))) {
          const u2 = xaBorpAcrShadowBnds(head(args), uenv);
          const s1 = xaBorpAcrPushAll(tail(args), u2, rem);
          return xaBorpAcrThunkStk(xaBorpAcrPushRhss(head(args), uenv, s1), fn);
        } else {
          return xaBorpAcrThunkStk(rem, fn);
        }
      } else if (al_equal(hn, "let*")) {
        if ((pairp(args) && pairp(tail(args)))) {
          return xaBorpAcrThunkStk(xaBorpAcrPushLetstar(head(args), tail(args), uenv, rem, true), fn);
        } else {
          return xaBorpAcrThunkStk(rem, fn);
        }
      } else if (al_equal(hn, "mv-let")) {
        if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
          const u2 = xaBorpAcrSetSyms(xaPureParamNames(head(args), null), null, uenv);
          const s1 = xaBorpAcrPushAll(tail(tail(args)), u2, rem);
          return xaBorpAcrThunkStk(cons(cons(nth(1n, args), uenv), s1), fn);
        } else {
          return xaBorpAcrThunkStk(rem, fn);
        }
      } else if (al_equal(hn, "lambda")) {
        if (pairp(args)) {
          const lh = xaParseLambdaHdr(args);
          const u2 = xaBorpAcrSetSyms(nth(1n, lh), null, uenv);
          return xaBorpAcrThunkStk(xaBorpAcrPushAll(nth(4n, lh), u2, rem), fn);
        } else {
          return xaBorpAcrThunkStk(rem, fn);
        }
      } else if (al_equal(hn, "case")) {
        if (pairp(args)) {
          return xaBorpAcrThunkStk(cons(cons(head(args), uenv), xaBorpAcrPushCase(tail(args), uenv, rem)), fn);
        } else {
          return xaBorpAcrThunkStk(rem, fn);
        }
      } else if (al_equal(hn, "cond")) {
        return xaBorpAcrThunkStk(xaBorpAcrPushCond(args, uenv, rem), fn);
      } else if (al_equal(hn, "__xa_setq")) {
        const _chk = (
          (pairp(args) && symbolp(head(args)) && (!(xaSbGetVal(al_str(head(args)), uenv) === null)))
            ? xaBorpErr(sym("b4"), fn, al_str(head(args)))
            : true
        );
        return xaBorpAcrThunkStk(((pairp(args) && pairp(tail(args))) ? cons(cons(nth(1n, args), uenv), rem) : rem), fn);
      } else if (al_truthy(xaStrIn(
        hn,
        "progn",
        "with-arena",
        "__xa_while",
        "if",
        "and",
        "or",
        "catch-return",
        "return-val",
        "values"
      ))) {
        return xaBorpAcrThunkStk(xaBorpAcrPushAll(args, uenv, rem), fn);
      } else {
        const _hchk = (
          ((xaBiAliasP(hn) === null) && (!(xaSbGetVal(hn, uenv) === null)))
            ? xaBorpErr(sym("b4"), fn, hn)
            : true
        );
        return xaBorpAcrThunkStk(xaBorpAcrPushAll(args, uenv, rem), fn);
      }
    }
  }
}

/** Checks every thunk of a `par-let` for references to outer unique/borrowed vars in `uenv`. */
export function xaBorpAcrChkThunks(ths: unknown, uenv: unknown, fn: unknown): unknown {
  if (((ths === null) || (uenv === null))) {
    return true;
  } else {
    const _ok = xaBorpAcrThunkStk([cons(nth(2n, head(ths)), uenv)], fn);
    return xaBorpAcrChkThunks(tail(ths), uenv, fn);
  }
}

/** Explicit-stack walker over a function body or top-level form tracking `!T`/`&T` bindings and checking every `par-let`. */
export function xaBorpAcrWalk(stk: unknown, fn: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const e = head(head(stk));
    const uenv = tail(head(stk));
    const rem = tail(stk);
    if ((!pairp(e))) {
      return xaBorpAcrWalk(rem, fn);
    } else if ((!symbolp(head(e)))) {
      return xaBorpAcrWalk(cons(cons(head(e), uenv), xaBorpAcrPushAll(tail(e), uenv, rem)), fn);
    } else {
      const hn = al_str(head(e));
      const args = tail(e);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit") || al_equal(hn, "function"))) {
        return xaBorpAcrWalk(rem, fn);
      } else if ((al_equal(hn, "__xa_par_run") && al_truthy(xaBorpShapeP(args)))) {
        const ths = tail(head(args));
        const _chk = xaBorpAcrChkThunks(ths, uenv, fn);
        const bodies = xaBorpThunkBodies(ths, null);
        return xaBorpAcrWalk(xaBorpAcrPushAll(bodies, null, rem), fn);
      } else if (al_equal(hn, "__xa_uniq")) {
        return xaBorpAcrWalk(((pairp(args) && pairp(tail(args))) ? cons(cons(nth(1n, args), uenv), rem) : rem), fn);
      } else if (al_equal(hn, "let")) {
        if ((pairp(args) && pairp(tail(args)))) {
          const u2 = xaBorpAcrBindLet(head(args), uenv, uenv);
          const s1 = xaBorpAcrPushAll(tail(args), u2, rem);
          return xaBorpAcrWalk(xaBorpAcrPushRhss(head(args), uenv, s1), fn);
        } else {
          return xaBorpAcrWalk(rem, fn);
        }
      } else if (al_equal(hn, "let*")) {
        if ((pairp(args) && pairp(tail(args)))) {
          return xaBorpAcrWalk(xaBorpAcrPushLetstar(head(args), tail(args), uenv, rem, null), fn);
        } else {
          return xaBorpAcrWalk(rem, fn);
        }
      } else if (al_equal(hn, "mv-let")) {
        if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
          const isb = ((!(uenv === null)) ? xaBorpAcrBorStk([cons(nth(1n, args), uenv)]) : null);
          const u2 = xaBorpAcrSetSyms(xaPureParamNames(head(args), null), (al_truthy(isb) ? sym("bor") : null), uenv);
          const s1 = xaBorpAcrPushAll(tail(tail(args)), u2, rem);
          return xaBorpAcrWalk(cons(cons(nth(1n, args), uenv), s1), fn);
        } else {
          return xaBorpAcrWalk(rem, fn);
        }
      } else if (al_equal(hn, "lambda")) {
        if (pairp(args)) {
          const lh = xaParseLambdaHdr(args);
          return xaBorpAcrWalk(xaBorpAcrPushAll(nth(4n, lh), null, rem), fn);
        } else {
          return xaBorpAcrWalk(rem, fn);
        }
      } else if (al_equal(hn, "case")) {
        if (pairp(args)) {
          return xaBorpAcrWalk(cons(cons(head(args), uenv), xaBorpAcrPushCase(tail(args), uenv, rem)), fn);
        } else {
          return xaBorpAcrWalk(rem, fn);
        }
      } else if (al_equal(hn, "cond")) {
        return xaBorpAcrWalk(xaBorpAcrPushCond(args, uenv, rem), fn);
      } else if (al_equal(hn, "__xa_setq")) {
        return xaBorpAcrWalk(((pairp(args) && pairp(tail(args))) ? cons(cons(nth(1n, args), uenv), rem) : rem), fn);
      } else {
        return xaBorpAcrWalk(xaBorpAcrPushAll(args, uenv, rem), fn);
      }
    }
  }
}

/** Seeds a function's `!T` and `&T` parameters into its initial ACR scan environment. */
export function xaBorpAcrSeedParams(params: unknown, pu: unknown, uenv: unknown): unknown {
  if (((!pairp(params)) || (!pairp(pu)))) {
    return uenv;
  } else {
    const slot = head(pu);
    const tag = (stringp(slot) ? sym("uniq") : (al_truthy(xaBorSlotP(slot)) ? sym("bor") : null));
    const u1 = ((tag === null) ? uenv : xaSbPut(al_str(head(params)), tag, uenv));
    return xaBorpAcrSeedParams(tail(params), tail(pu), u1);
  }
}

/** Scans every function body in `names` for `xa-borp-acr-scan`. */
export function xaBorpAcrScanFuns(names: unknown, funs: unknown, utbl: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if (((frec === null) || (nth(3n, frec) === null))) {
      return xaBorpAcrScanFuns(tail(names), funs, utbl);
    } else {
      const uhit = xaUqUtblGet(fn, utbl);
      const pu = (((uhit === null) || (tail(uhit) === null)) ? null : head(tail(uhit)));
      const uenv = xaBorpAcrSeedParams(nth(2n, frec), pu, null);
      const _ok = xaBorpAcrWalk(xaBorpAcrPushAll(nth(3n, frec), uenv, null), fn);
      return xaBorpAcrScanFuns(tail(names), funs, utbl);
    }
  }
}

/** Walks every function body and top-level form of a module for `xa-borp-acr-reject`. */
export function xaBorpAcrScan(names: unknown, funs: unknown, utbl: unknown, tops: unknown): unknown {
  const _ok = xaBorpAcrScanFuns(names, funs, utbl);
  return xaBorpAcrWalk(xaBorpAcrPushAll(tops, null, null), "<top-level>");
}

/**
 * Pure post-preparation ACR scan rejecting any `par-let` that reads an outer `!T` or `&T` variable with B4.
 * Fast-skips modules with no unique/borrow signatures or uses; mutates nothing.
 */
export function xaBorpAcrReject(mod: unknown): unknown {
  const names = xaCmodXcmfunord(mod);
  const funs = xaCmodXcmfuns(mod);
  const globs = xaCmodXcmglobs(mod);
  const utbl = xaUqBuildTbl(funs, xaCmodUtbl(mod), globs);
  const tops = xaCmodXcmtops(mod);
  if (((xaUqUtblNonemptyP(utbl) === null) &&
    al_truthy((
      al_truthy(xaSbHasP(" ?saw_uq_scan", utbl))
        ? al_bool((xaSbHasP(" ?has_uniq_use", utbl) === null))
        : (al_bool((xaUqScanFunsUsesP(names, funs) === null)) && al_bool((xaUqScanExprsP(tops) === null)))
    )))) {
    return true;
  } else {
    return xaBorpAcrScan(names, funs, utbl, tops);
  }
}

