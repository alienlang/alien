// [Alien pure view (js) | 100 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Pairs an error message with the failure convention the pass uses throughout. */
// local
/** @param {string} msg @returns {[boolean, unknown]} */
function xalT12Err(msg) {
  return cons(null, msg);
}

/** Is this top-level form a function declaration the pass must rewrite? */
// local
/** @param {unknown} f @returns {boolean} */
function xalT12DefunFormP(f) {
  return (
    pairp(f)
      ? (
        al_truthy(xalProperListP(f))
          ? (
            (xalProperListLen(f) >= 4n)
              ? al_or(
                xalnTagP(f, sym("def")),
                () => al_or(
                  xalnTagP(f, sym("def-")),
                  () => al_or(xalnTagP(f, sym("defun")), () => xalnTagP(f, sym("defun-local")))
                )
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Lowercased head name of a top-level form, or the empty string for anything unreadable. */
// local
/** @param {unknown} f @returns {string} */
function xalT12HeadName(f) {
  if ((pairp(f) &&
    al_truthy(xalProperListP(f)) &&
    symbolp(head(f)) &&
    (!(head(f) === null)) &&
    (!(al_eq(head(f), true))))) {
    return stringDowncase(al_str(head(f)));
  } else {
    return "";
  }
}

/**
 * A declaration is pure when it carries no capability spec or an explicitly pure one; only a pure
 * function may ASSUME an implicit precondition, matching the existing literal length-index gate.
 */
// local
/** @param {boolean} hascap @param {unknown} rawcap @returns {boolean} */
function xalT12PureP(hascap, rawcap) {
  if ((hascap === null)) {
    return true;
  } else {
    const cv = xalParseFnCapSpec(rawcap);
    return (al_bool((!(cv === null))) && al_eq(al_at(cv, 0n), sym("pure")));
  }
}

/**
 * Classifies a 0-arity `(type N target)` target as a Wave-T12 declaration: a closed singleton
 * symbol union, a refinement, or nil when the target belongs to the existing alias machinery.
 */
// local
/** @param {unknown} target @param {unknown} tmap @returns {(string | null)} */
function xalT12AliasKind(target, tmap) {
  if ((!(xalT12SymsetKind(target) === null))) {
    return sym("symset");
  } else if (al_truthy(xalT12RefineFormP(target, tmap))) {
    return sym("refine");
  } else {
    return null;
  }
}

/**
 * Collects the Wave-T12 alias declarations, keyed by name, and reports the malformed spellings
 * (a bad quoted datum, a one-arm union, a duplicate member, a zero-predicate refinement).
 */
// local
/** @param {unknown} forms @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} acc @returns {[boolean, unknown]} */
function xalT12CollectAliases(forms, tmap, acc) {
  if ((!pairp(forms))) {
    return cons(true, acc);
  } else {
    const f = head(forms);
    if ((!(al_equal(xalT12HeadName(f), "type") &&
      (xalProperListLen(f) === 3n) &&
      symbolp(head(tail(f))) &&
      (!(head(tail(f)) === null))))) {
      return xalT12CollectAliases(tail(forms), tmap, acc);
    } else {
      const nm = head(tail(f));
      const target = nth(2n, f);
      const serr = xalT12SymtypeError(target);
      const oerr = (al_truthy(xalT12RefineFormP(target, tmap)) ? xalT12RefineOpenError(target) : null);
      if ((!(serr === null))) {
        return xalT12Err(serr);
      } else if (al_truthy(xalT12RefineZeroPredP(target, tmap))) {
        return xalT12Err(("Type error: refinement type alias " + al_str(nm) + " declares a binder but no predicate: " + formatSexp(target)));
      } else if ((!(oerr === null))) {
        return xalT12Err(oerr);
      } else {
        const k = xalT12AliasKind(target, tmap);
        if ((k === null)) {
          return xalT12CollectAliases(tail(forms), tmap, acc);
        } else {
          return xalT12CollectAliases(tail(forms), tmap, mapPut(acc, nm, cons(k, target)));
        }
      }
    }
  }
}

/**
 * Forwards a plain `(type M2 M1)` alias onto M1's Wave-T12 meaning, so a value of type M2 carries
 * the same implicit facts.  Without this a union reached through a second alias would be typed but
 * carry no entry disjunction, which is exactly the hypothesis the `case` translation relies on.
 */
// local
/** @param {unknown} forms @param {ReadonlyMap<unknown, unknown>} acc @param {bigint} n @returns {ReadonlyMap<unknown, unknown>} */
function xalT12ForwardAliases(forms, acc, n) {
  if ((n <= 0n)) {
    return acc;
  } else {
    const next = xalT12ForwardPass(forms, acc);
    if ((al_len(next) === al_len(acc))) {
      return acc;
    } else {
      return xalT12ForwardAliases(forms, next, al_wrap((n - 1n)));
    }
  }
}

/** One forwarding pass over the declaration list. */
// local
/** @param {unknown} forms @param {ReadonlyMap<unknown, unknown>} acc @returns {ReadonlyMap<unknown, unknown>} */
function xalT12ForwardPass(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    if ((al_equal(xalT12HeadName(f), "type") &&
      (xalProperListLen(f) === 3n) &&
      symbolp(head(tail(f))) &&
      (!(head(tail(f)) === null)) &&
      (!acc.has(head(tail(f)))) &&
      symbolp(nth(2n, f)) &&
      (!(nth(2n, f) === null)) &&
      acc.has(nth(2n, f)))) {
      return xalT12ForwardPass(tail(forms), mapPut(acc, head(tail(f)), (acc.get(nth(2n, f)) ?? null)));
    } else if ((al_equal(xalT12HeadName(f), "type") &&
      (xalProperListLen(f) === 3n) &&
      symbolp(head(tail(f))) &&
      (!(head(tail(f)) === null)) &&
      (!acc.has(head(tail(f)))) &&
      pairp(nth(2n, f)) &&
      al_truthy(xalProperListP(nth(2n, f))) &&
      symbolp(head(nth(2n, f))) &&
      al_truthy(xalT18CompoundCtrHeadP(xalUnbangTypeStr(head(nth(2n, f))))) &&
      al_truthy(xalT18HasRefAnywhereP(nth(2n, f), acc, null, 16n)))) {
      return xalT12ForwardPass(tail(forms), mapPut(acc, head(tail(f)), cons(sym("ctr"), nth(2n, f))));
    } else {
      return xalT12ForwardPass(tail(forms), acc);
    }
  }
}

/**
 * Resolves every declared refinement alias eagerly, so a direct or mutual cycle is rejected even
 * when nothing in the program ever uses the alias.
 */
// local
/** @param {unknown} ks @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @returns {(string | null)} */
function xalT12ValidateAliases(ks, amap, tmap) {
  if ((!pairp(ks))) {
    return null;
  } else {
    const k = head(ks);
    const ent = (amap.get(k) ?? null);
    const r = (
      al_eq(head(ent), sym("refine"))
        ? xalT12ResolveRefine(tail(ent), amap, tmap, mapPut(new Map(), k, true), 32n)
        : cons(true, null)
    );
    if ((head(r) === null)) {
      return tail(r);
    } else {
      return xalT12ValidateAliases(tail(ks), amap, tmap);
    }
  }
}

/**
 * Expands one refinement alias chain into `(base . predicates)`, substituting each outer binder
 * into the inherited predicates and rejecting direct or mutual cycles with a clear message.
 */
// local
/** @param {unknown} ty @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, boolean>} active @param {bigint} depth @returns {[boolean, unknown]} */
function xalT12ResolveRefine(ty, amap, tmap, active, depth) {
  if ((depth <= 0n)) {
    return xalT12Err("Type error: refinement type alias expansion depth exceeded");
  } else if ((!(al_truthy(xalT12RefineFormP(ty, tmap))))) {
    return xalT12Err(("Type error: malformed refinement type " + formatSexp(ty)));
  } else {
    const base = head(ty);
    const binder = head(tail(ty));
    const own = tail(tail(ty));
    if (active.has(base)) {
      return xalT12Err(("Type error: cyclic refinement type alias involving " + al_str(base)));
    } else if ((amap.has(base) && al_eq(head((amap.get(base) ?? null)), sym("refine")))) {
      const inner = xalT12ResolveRefine(tail((amap.get(base) ?? null)), amap, tmap, mapPut(active, base, true), al_wrap((depth - 1n)));
      if ((head(inner) === null)) {
        return inner;
      } else {
        const ib = head(tail(inner));
        const ipreds = tail(tail(inner));
        const ibinder = head(tail(tail((amap.get(base) ?? null))));
        const lifted = xalT12SubstList(ipreds, ibinder, binder, null);
        return cons(true, cons(ib, xalAppendFast(lifted, own)));
      }
    } else if (amap.has(base)) {
      return xalT12Err(("Type error: refinement base " + al_str(base) + " is a singleton symbol type, which carries no refinable value"));
    } else {
      return cons(true, cons(base, own));
    }
  }
}

/**
 * Resolves a declared alias name used in a value position into its Wave-T12 meaning:
 * `(symset . <type>)` keeps a type, `(refine base . preds)` erases to the base plus predicates.
 */
// local
/** @param {unknown} ty @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @returns {([unknown, unknown] | null)} */
function xalT12LookupAlias(ty, amap, tmap) {
  if ((symbolp(ty) && (!(ty === null)) && amap.has(ty))) {
    return (amap.get(ty) ?? null);
  } else {
    return null;
  }
}

/**
 * Membership disjunction of a closed singleton symbol union over a subject expression; this is
 * the exact fact `'ok` / `(or 'get 'post)` means, in the form the contract pipeline translates.
 */
// local
/** @param {readonly string[]} members @param {unknown} subject @param {readonly unknown[]} acc @returns {unknown} */
function xalT12SymsetFact(members, subject, acc) {
  if ((members === null)) {
    const xs = reverse(acc);
    if ((xs === null)) {
      return null;
    } else if ((tail(xs) === null)) {
      return head(xs);
    } else {
      return cons(sym("or"), xs);
    }
  } else {
    return xalT12SymsetFact(tail(members), subject, cons([sym("eq"), subject, [sym("quote"), stringToSymbol(head(members))]], acc));
  }
}

/**
 * Rewrites one annotated type and returns `(vec 'ok new-type fact)`, where `fact` is the implicit
 * contract the annotation contributes over `subject` (nil when it contributes none).
 */
// local
/** @param {unknown} ty @param {unknown} subject @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} srefs @returns {readonly unknown[]} */
function xalT12RwType(ty, subject, amap, tmap, srefs) {
  const serr = xalT12SymtypeError(ty);
  const al = xalT12LookupAlias(ty, amap, tmap);
  if ((!(serr === null))) {
    return [null, serr];
  } else if (((!(al === null)) && al_eq(head(al), sym("symset")))) {
    return xalT12SymSubject(tail(al), subject);
  } else if (((!(al === null)) && al_eq(head(al), sym("ctr")))) {
    const cr = xalT18RwContainer(tail(al), subject, amap, tmap);
    if (al_eq(al_at(cr, 0n), sym("none"))) {
      return [sym("ok"), ty, null];
    } else {
      return cr;
    }
  } else if ((!(al === null))) {
    const r = xalT12ResolveRefine(tail(al), amap, tmap, mapPut(new Map(), ty, true), 32n);
    if ((head(r) === null)) {
      return [null, tail(r)];
    } else {
      return [
        sym("ok"),
        head(tail(r)),
        xalT12Conj(xalT12SubstList(tail(tail(r)), head(tail(tail(al))), subject, null))
      ];
    }
  } else if ((pairp(ty) &&
    al_truthy(xalProperListP(ty)) &&
    (xalProperListLen(ty) === 2n) &&
    symbolp(head(ty)) &&
    al_equal(stringDowncase(al_str(head(ty))), "?") &&
    (!(xalT12LookupAlias(head(tail(ty)), amap, tmap) === null)) &&
    al_eq(head(xalT12LookupAlias(head(tail(ty)), amap, tmap)), sym("refine")))) {
    const inner = head(tail(ty));
    const ial = xalT12LookupAlias(inner, amap, tmap);
    const r = xalT12ResolveRefine(tail(ial), amap, tmap, mapPut(new Map(), inner, true), 32n);
    if ((head(r) === null)) {
      return [null, tail(r)];
    } else {
      return [
        sym("ok"),
        [sym("?"), head(tail(r))],
        [
          sym("if"),
          [sym("null"), subject],
          true,
          xalT12Conj(xalT12SubstList(tail(tail(r)), head(tail(tail(ial))), subject, null))
        ]
      ];
    }
  } else if ((!(xalT12SymsetKind(ty) === null))) {
    return xalT12SymSubject(ty, subject);
  } else if (al_truthy(xalT12RefineFormP(ty, tmap))) {
    return [
      null,
      ("Type error: inline refinement type " + formatSexp(ty) + " is not allowed in parameter or return position; declare a (type ...) alias")
    ];
  } else if (al_truthy(xalT12RefineZeroPredP(ty, tmap))) {
    return [null, ("Type error: refinement type declares a binder but no predicate: " + formatSexp(ty))];
  } else if ((!(xalT12StructInvariant(ty, subject, srefs) === null))) {
    return [sym("ok"), ty, xalT12StructInvariant(ty, subject, srefs)];
  } else if ((pairp(ty) &&
    al_truthy(xalProperListP(ty)) &&
    (xalProperListLen(ty) === 2n) &&
    symbolp(head(ty)) &&
    al_equal(stringDowncase(al_str(head(ty))), "?") &&
    (!(xalT12StructInvariant(head(tail(ty)), subject, srefs) === null)))) {
    return [
      sym("ok"),
      ty,
      [sym("if"), [sym("null"), subject], true, xalT12StructInvariant(head(tail(ty)), subject, srefs)]
    ];
  } else {
    const cr = xalT18RwContainer(ty, subject, amap, tmap);
    if (al_eq(al_at(cr, 0n), sym("none"))) {
      return [sym("ok"), ty, null];
    } else {
      return cr;
    }
  }
}

/** Keeps a closed singleton symbol union as a type and pairs it with its membership disjunction. */
// local
/** @param {unknown} ty @param {unknown} subject @returns {readonly unknown[]} */
function xalT12SymSubject(ty, subject) {
  const k = xalT12SymsetKind(ty);
  if ((k === null)) {
    return [null, ("Type error: not a closed singleton symbol union: " + formatSexp(ty))];
  } else {
    return [sym("ok"), ty, xalT12SymsetFact(xalT12SymsetMembers(k), subject, null)];
  }
}

/**
 * Conjoins every refined-field invariant of a declared struct or ADT, instantiated at the
 * accessors of one subject value, so the invariant travels with the value through contracts.
 */
/** @param {unknown} ty @param {unknown} subject @param {ReadonlyMap<unknown, unknown>} srefs @returns {unknown} */
function xalT12StructInvariant(ty, subject, srefs) {
  if ((!(symbolp(ty) && (!(ty === null)) && srefs.has(ty)))) {
    return null;
  } else {
    return xalT12Conj(xalT12FieldFacts((srefs.get(ty) ?? null), subject, null));
  }
}

/** Instantiates each `(accessor . predicates)` entry of a type's invariant list at `subject`. */
/** @param {unknown} entries @param {unknown} subject @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT12FieldFacts(entries, subject, acc) {
  if ((!pairp(entries))) {
    return reverse(acc);
  } else {
    const e = head(entries);
    const accSym = head(e);
    const binder = head(tail(e));
    const preds = tail(tail(e));
    const term = [accSym, subject];
    return xalT12FieldFacts(tail(entries), subject, xalRevAppend(reverse(xalT12SubstList(preds, binder, term, null)), acc));
  }
}

/**
 * Fresh binder for a field invariant derived from a symbol-union field type, which has no
 * user-written binder of its own.
 */
// local
/** @returns {string} */
function xalT12FieldBinder() {
  return sym("__xal_t12_fv");
}

/**
 * Rewrites one field type and yields `(vec 'ok new-type binder preds)`; `binder` is nil when the
 * field carries no Wave-T12 invariant.
 */
// local
/** @param {unknown} ty @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @returns {readonly unknown[]} */
function xalT12RwFieldType(ty, amap, tmap) {
  const b = xalT12FieldBinder();
  const ntHit = (al_truthy(xalT21aNtbaseP(ty)) ? null : xalT21aFieldNtref(ty, amap, b));
  const serr = xalT12SymtypeError(ty);
  const al = xalT12LookupAlias(ty, amap, tmap);
  if (al_truthy(xalT21aNtbaseP(ty))) {
    return xalT21aRwNtbase(ty, amap, tmap);
  } else if ((!(ntHit === null))) {
    return ntHit;
  } else if ((!(serr === null))) {
    return [null, serr];
  } else if (((!(al === null)) && al_eq(head(al), sym("symset")))) {
    return [
      sym("ok"),
      tail(al),
      b,
      [xalT12SymsetFact(xalT12SymsetMembers(xalT12SymsetKind(tail(al))), b, null)]
    ];
  } else if (((!(al === null)) && al_eq(head(al), sym("ctr")))) {
    return [
      null,
      ("Lean verify error: refined container " + al_str(ty) + " is only modelled at function parameter and return boundaries")
    ];
  } else if ((!(al === null))) {
    const r = xalT12ResolveRefine(tail(al), amap, tmap, mapPut(new Map(), ty, true), 32n);
    if ((head(r) === null)) {
      return [null, tail(r)];
    } else {
      return [sym("ok"), head(tail(r)), head(tail(tail(al))), tail(tail(r))];
    }
  } else if ((pairp(ty) &&
    al_truthy(xalProperListP(ty)) &&
    (xalProperListLen(ty) === 2n) &&
    symbolp(head(ty)) &&
    al_equal(stringDowncase(al_str(head(ty))), "?") &&
    (!(xalT12LookupAlias(head(tail(ty)), amap, tmap) === null)) &&
    al_eq(head(xalT12LookupAlias(head(tail(ty)), amap, tmap)), sym("refine")))) {
    const inner = head(tail(ty));
    const ial = xalT12LookupAlias(inner, amap, tmap);
    const r = xalT12ResolveRefine(tail(ial), amap, tmap, mapPut(new Map(), inner, true), 32n);
    if ((head(r) === null)) {
      return [null, tail(r)];
    } else {
      return [
        sym("ok"),
        [sym("?"), head(tail(r))],
        head(tail(tail(ial))),
        [[sym("if"), [sym("null"), head(tail(tail(ial)))], true, xalT12Conj(tail(tail(r)))]]
      ];
    }
  } else if ((!(xalT12SymsetKind(ty) === null))) {
    return [sym("ok"), ty, b, [xalT12SymsetFact(xalT12SymsetMembers(xalT12SymsetKind(ty)), b, null)]];
  } else if ((al_truthy(xalT12RefineFormP(ty, tmap)) &&
    (!(xalT12LookupAlias(head(ty), amap, tmap) === null)) &&
    al_eq(head(xalT12LookupAlias(head(ty), amap, tmap)), sym("refine")))) {
    return [
      null,
      ("Type error: inline refined field may not refine the refinement alias " + al_str(head(ty)) + "; declare a named (type ...) chain instead")
    ];
  } else if ((al_truthy(xalT12RefineFormP(ty, tmap)) && (!(xalT12RefineOpenError(ty) === null)))) {
    return [null, xalT12RefineOpenError(ty)];
  } else if (al_truthy(xalT12RefineFormP(ty, tmap))) {
    const r = xalT12ResolveRefine(ty, amap, tmap, new Map(), 32n);
    if ((head(r) === null)) {
      return [null, tail(r)];
    } else {
      return [sym("ok"), head(tail(r)), head(tail(ty)), tail(tail(r))];
    }
  } else if (al_truthy(xalT12RefineZeroPredP(ty, tmap))) {
    return [null, ("Type error: refined field declares a binder but no predicate: " + formatSexp(ty))];
  } else if ((!(xalT18CheckFieldCtr(ty, amap, tmap) === null))) {
    return [null, xalT18CheckFieldCtr(ty, amap, tmap)];
  } else {
    return [sym("ok"), ty, null, null];
  }
}

/** Rewrites fields for constructor checks, retaining their proofs only in the ADT model. */
// local
/** @param {unknown} fs @param {bigint} idx @param {((a0: unknown) => unknown)} accfn @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {boolean} adt @param {readonly unknown[]} facc @param {readonly unknown[]} iacc @param {readonly unknown[]} cacc @returns {[boolean, unknown]} */
function xalT12RwFields(fs, idx, accfn, amap, tmap, adt, facc, iacc, cacc) {
  if ((!pairp(fs))) {
    return cons(true, [reverse(facc), reverse(iacc), reverse(cacc)]);
  } else {
    const fld = head(fs);
    if ((!(pairp(fld) &&
      al_truthy(xalProperListP(fld)) &&
      (xalProperListLen(fld) === 2n) &&
      symbolp(head(fld)) &&
      (!(head(fld) === null))))) {
      return xalT12RwFields(tail(fs), al_wrap((idx + 1n)), accfn, amap, tmap, adt, cons(fld, facc), iacc, cacc);
    } else {
      const r = xalT12RwFieldType(head(tail(fld)), amap, tmap);
      if ((al_at(r, 0n) === null)) {
        return xalT12Err(al_at(r, 1n));
      } else if ((al_at(r, 2n) === null)) {
        return xalT12RwFields(tail(fs), al_wrap((idx + 1n)), accfn, amap, tmap, adt, cons(fld, facc), iacc, cacc);
      } else {
        const base = al_at(r, 1n);
        const binder = al_at(r, 2n);
        const preds = al_at(r, 3n);
        const ty = (al_truthy(adt) ? xalT14RefType(base, binder, preds) : base);
        const nf = [head(fld), ty];
        const ent = cons(accfn(head(fld)), cons(binder, preds));
        const cent = cons(idx, cons(binder, preds));
        return xalT12RwFields(tail(fs), al_wrap((idx + 1n)), accfn, amap, tmap, adt, cons(nf, facc), cons(ent, iacc), cons(cent, cacc));
      }
    }
  }
}

/**
 * Rewrites a `struct` declaration, recording its accessor invariants (for parameter and return
 * positions) and its constructor and `-with-` obligations.
 */
// local
/** @param {unknown} f @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} srefs @param {ReadonlyMap<unknown, unknown>} crefs @returns {[boolean, unknown]} */
function xalT12RwStruct(f, amap, tmap, srefs, crefs) {
  const hdr = (pairp(tail(f)) ? xalParseTypeHeader(head(tail(f))) : null);
  if ((hdr === null)) {
    return cons(true, [f, srefs, crefs]);
  } else {
    const sn = al_at(hdr, 0n);
    const fields = xalDefstructRawFieldsWith(tail(tail(f)), tmap, al_at(hdr, 2n));
    const r = xalT12RwFields(fields, 0n, ((fn) => {
      return xalStructOpSymGet(sn, fn);
    }), xalT12AmapMinusTparams(amap, al_at(hdr, 1n)), tmap, null, null, null, null);
    if ((head(r) === null)) {
      return r;
    } else {
      const info = tail(r);
      const nfs = al_at(info, 0n);
      const ents = al_at(info, 1n);
      const cents = al_at(info, 2n);
      const nf = (
        (pairp(nfs) && (tail(nfs) === null) && pairp(head(nfs)) && pairp(head(head(nfs))))
          ? [head(f), head(tail(f)), nfs]
          : cons(head(f), cons(head(tail(f)), nfs))
      );
      if ((ents === null)) {
        return cons(true, [f, srefs, crefs]);
      } else {
        return cons(
          true,
          [
            nf,
            mapPut(srefs, sn, ents),
            xalT12AddSetterRefs(sn, cents, mapPut(crefs, xalStructOpSymMake(sn), cents), nfs)
          ]
        );
      }
    }
  }
}

/**
 * A declaration's own type parameters shadow same-named aliases inside its fields, as in the compiler: `a` in
 * `(data (G a) (Mk (v a)))` is the parameter even when `(type a ...)` declares a refinement.
 */
// local
/** @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tps @returns {ReadonlyMap<unknown, unknown>} */
function xalT12AmapMinusTparams(amap, tps) {
  if ((!pairp(tps))) {
    return amap;
  } else if ((symbolp(head(tps)) && amap.has(head(tps)))) {
    return xalT12AmapMinusTparams(mapDel(amap, head(tps)), tail(tps));
  } else {
    return xalT12AmapMinusTparams(amap, tail(tps));
  }
}

/**
 * Registers the `-with-<field>` obligation of every refined field: the setter takes the record
 * first, so the checked argument sits at index 1.
 */
// local
/** @param {unknown} sn @param {unknown} cents @param {ReadonlyMap<unknown, unknown>} crefs @param {unknown} nfs @returns {ReadonlyMap<unknown, unknown>} */
function xalT12AddSetterRefs(sn, cents, crefs, nfs) {
  if ((!pairp(cents))) {
    return crefs;
  } else {
    const e = head(cents);
    const fidx = head(e);
    const fld = nth(fidx, nfs);
    const setter = xalStructOpSymSet(sn, head(fld));
    return xalT12AddSetterRefs(sn, tail(cents), mapPut(crefs, setter, [cons(1n, tail(e))]), nfs);
  }
}

/** Rewrites one `data` variant, registering its constructor obligations under the variant name. */
// local
/** @param {unknown} v @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} crefs @param {readonly unknown[]} acc @returns {[boolean, unknown]} */
function xalT12RwVariant(v, amap, tmap, crefs, acc) {
  if ((!(pairp(v) && al_truthy(xalProperListP(v)) && symbolp(head(v)) && (!(head(v) === null))))) {
    return cons(true, cons(cons(v, acc), crefs));
  } else {
    const vn = head(v);
    const r = xalT12RwFields(tail(v), 0n, ((fn) => {
      return xalSymPerm((al_str(vn) + "-" + al_str(fn)));
    }), amap, tmap, true, null, null, null);
    if ((head(r) === null)) {
      return r;
    } else {
      const info = tail(r);
      const cents = al_at(info, 2n);
      const nv = ((cents === null) ? v : cons(vn, al_at(info, 0n)));
      return cons(true, cons(cons(nv, acc), ((cents === null) ? crefs : mapPut(crefs, vn, cents))));
    }
  }
}

/** Rewrites every variant of a `data` declaration in order. */
// local
/** @param {unknown} vs @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} crefs @param {readonly unknown[]} acc @returns {[boolean, unknown]} */
function xalT12RwVariants(vs, amap, tmap, crefs, acc) {
  if ((!pairp(vs))) {
    return cons(true, cons(reverse(acc), crefs));
  } else {
    const r = xalT12RwVariant(head(vs), amap, tmap, crefs, acc);
    if ((head(r) === null)) {
      return r;
    } else {
      return xalT12RwVariants(tail(vs), amap, tmap, tail(tail(r)), head(tail(r)));
    }
  }
}

/**
 * Rewrites a `data` declaration's refined variant fields and collects the constructor obligations.
 * The original form is kept untouched when no variant field carried a Wave-T12 annotation.
 */
// local
/** @param {unknown} f @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} crefs @returns {[boolean, unknown]} */
function xalT12RwData(f, amap, tmap, crefs) {
  const hdr = (pairp(tail(f)) ? xalParseTypeHeader(head(tail(f))) : null);
  const r = xalT12RwVariants(tail(tail(f)), xalT12AmapMinusTparams(amap, ((hdr === null) ? null : al_at(hdr, 1n))), tmap, crefs, null);
  if ((head(r) === null)) {
    return r;
  } else if (al_equal(tail(tail(r)), crefs)) {
    return cons(true, cons(f, crefs));
  } else {
    return cons(true, cons(cons(head(f), cons(head(tail(f)), head(tail(r)))), tail(tail(r))));
  }
}

/**
 * Rewrites a raw parameter list element by element, preserving the `(x T)` / `(x T pred)` /
 * bare-symbol / `&rest` spellings and accumulating one implicit fact per Wave-T12 annotation.
 */
// local
/** @param {unknown} ps @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} srefs @param {readonly unknown[]} pacc @param {readonly unknown[]} facts @returns {[boolean, unknown]} */
function xalT12RwParams(ps, amap, tmap, srefs, pacc, facts) {
  if ((ps === null)) {
    return cons(true, cons(reverse(pacc), reverse(facts)));
  } else if ((!pairp(ps))) {
    return cons(true, cons(xalAppendFast(reverse(pacc), ps), reverse(facts)));
  } else if (al_truthy(xalRestSymP(head(ps)))) {
    if (al_truthy(xalT12RestHasT12P(tail(ps), amap, tmap))) {
      return xalT12Err("Type error: a Wave-T12 refinement or singleton symbol type is not allowed on a &rest parameter");
    } else {
      return cons(true, cons(xalAppendFast(reverse(pacc), ps), reverse(facts)));
    }
  } else {
    const p = head(ps);
    if ((!(pairp(p) &&
      al_truthy(xalProperListP(p)) &&
      ((xalProperListLen(p) === 2n) || (xalProperListLen(p) === 3n)) &&
      symbolp(head(p)) &&
      (!(head(p) === null))))) {
      return xalT12RwParams(tail(ps), amap, tmap, srefs, cons(p, pacc), facts);
    } else {
      const r = xalT12RwType(head(tail(p)), head(p), amap, tmap, srefs);
      if ((al_at(r, 0n) === null)) {
        return xalT12Err(al_at(r, 1n));
      } else {
        const np = ((xalProperListLen(p) === 2n) ? [head(p), al_at(r, 1n)] : [head(p), al_at(r, 1n), nth(2n, p)]);
        return xalT12RwParams(tail(ps), amap, tmap, srefs, cons(np, pacc), ((al_at(r, 2n) === null) ? facts : cons(al_at(r, 2n), facts)));
      }
    }
  }
}

/**
 * Does a `&rest` tail carry a Wave-T12 annotation the pass cannot model? Such a parameter is
 * rejected rather than silently losing its refinement.
 */
// local
/** @param {unknown} rest @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @returns {boolean} */
function xalT12RestHasT12P(rest, amap, tmap) {
  if ((!pairp(rest))) {
    return null;
  } else if ((pairp(head(rest)) &&
    al_truthy(xalProperListP(head(rest))) &&
    (xalProperListLen(head(rest)) === 2n))) {
    const ty = head(tail(head(rest)));
    return (
      (!(xalT12LookupAlias(ty, amap, tmap) === null))
        ? true
        : ((!(xalT12SymsetKind(ty) === null)) ? true : xalT12RefineFormP(ty, tmap))
    );
  } else {
    return null;
  }
}

/** Rewrites a declared return type into its base plus the implicit `ensures` obligation on `result`. */
// local
/** @param {unknown} rawret @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} srefs @returns {readonly unknown[]} */
function xalT12RwRet(rawret, amap, tmap, srefs) {
  if ((rawret === null)) {
    return [sym("ok"), rawret, null];
  } else {
    return xalT12RwType(rawret, sym("result"), amap, tmap, srefs);
  }
}

/**
 * Reports a length index that is not at the TOP LEVEL of a parameter or return type; nested
 * occurrences stay rejected exactly as they are for a literal index.
 */
// local
/** @param {unknown} ty @param {boolean} topP @param {unknown} tparams @returns {boolean} */
function xalT12NestedLenvarP(ty, topP, tparams) {
  if ((!pairp(ty))) {
    return null;
  } else if ((!al_truthy(xalProperListP(ty)))) {
    return null;
  } else if (((!al_truthy(topP)) &&
    ((!(xalT12TypeLenvar(ty, tparams) === null)) ||
      al_truthy((() => {
        const p = xalT12VecTypeParts(ty);
        return ((!(p === null)) ? xalT21cLinShapeP(tail(p)) : null);
      })())))) {
    return true;
  } else {
    return xalT12NestedLenvarList(tail(ty), tparams);
  }
}

/** Walks the type-argument list looking for a nested length index. */
// local
/** @param {unknown} xs @param {unknown} tparams @returns {boolean} */
function xalT12NestedLenvarList(xs, tparams) {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT12NestedLenvarP(head(xs), null, tparams))) {
    return true;
  } else {
    return xalT12NestedLenvarList(tail(xs), tparams);
  }
}

/**
 * Collects the parameters whose top-level type carries length variable `lv` on a MODELLED base,
 * in declaration order; float lanes contribute nothing, so they never become an anchor.
 */
// local
/** @param {unknown} names @param {unknown} types @param {unknown} lv @param {unknown} tparams @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT12LenvarParams(names, types, lv, tparams, acc) {
  if (((!pairp(names)) || (!pairp(types)))) {
    return reverse(acc);
  } else {
    const ty = head(types);
    return xalT12LenvarParams(tail(names), tail(types), lv, tparams, (
      (al_eq(xalT12TypeLenvar(ty, tparams), lv) && (!(xalT12LenTerm(ty, head(names)) === null)))
        ? cons(cons(head(names), ty), acc)
        : acc
    ));
  }
}

/**
 * Emits one relational entry precondition per non-anchor parameter sharing a length variable.
 * Only the EQUALITY is assumed, never an absolute length, which mirrors the compiled entry guard.
 */
// local
/** @param {readonly unknown[]} ps @param {unknown} anchor @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT12LenvarReqs(ps, anchor, acc) {
  if ((!pairp(ps))) {
    return reverse(acc);
  } else {
    const p = head(ps);
    const lt = xalT12LenTerm(tail(p), head(p));
    const at0 = xalT12LenTerm(tail(anchor), head(anchor));
    return xalT12LenvarReqs(tail(ps), anchor, cons([sym("="), lt, at0], acc));
  }
}

/**
 * Builds the implicit length facts of one length variable: the entry preconditions for its
 * parameters and, when the return type carries it, the length-preserving proof obligation.
 */
// local
/** @param {unknown} lv @param {unknown} names @param {unknown} types @param {unknown} rawret @param {unknown} tparams @returns {readonly unknown[]} */
function xalT12LenvarFacts(lv, names, types, rawret, tparams) {
  const ps = xalT12LenvarParams(names, types, lv, tparams, null);
  const retHas = al_eq(xalT12TypeLenvar(rawret, tparams), lv);
  const retModelled = (al_truthy(retHas) ? al_bool((!(xalT12LenTerm(rawret, sym("result")) === null))) : null);
  if ((al_truthy(retHas) && (retModelled === null))) {
    return [
      null,
      ("Type error: length variable " + al_str(lv) + " appears in an unmodelled float-lane return type, which carries no provable " + "length obligation")
    ];
  } else if ((al_truthy(retHas) && (ps === null))) {
    return [
      null,
      ("Type error: length variable " + al_str(lv) + " appears in the return type with no modelled anchor parameter to discharge it")
    ];
  } else if ((ps === null)) {
    return [sym("ok"), null, null];
  } else {
    const anchor = head(ps);
    const reqs = xalT12LenvarReqs(tail(ps), anchor, null);
    const ens = (
      al_truthy(retModelled)
        ? [[sym("="), xalT12LenTerm(rawret, sym("result")), xalT12LenTerm(tail(anchor), head(anchor))]]
        : null
    );
    return [sym("ok"), reqs, ens];
  }
}

/**
 * Rejects a header parameter used as a length variable and an element type variable at once, in
 * ANY position: a bare `(b N)` parameter, a nested `(vec (list N) N)` element, or a `-> N` return.
 */
// local
/** @param {unknown} types @param {unknown} lv @param {unknown} rawret @returns {boolean} */
function xalT12LenvarElemClash(types, lv, rawret) {
  if ((!pairp(types))) {
    return xalT12TyNonlenMentionsP(rawret, lv);
  } else if (al_truthy(xalT12TyNonlenMentionsP(head(types), lv))) {
    return true;
  } else {
    return xalT12LenvarElemClash(tail(types), lv, rawret);
  }
}

/** Walks every header type parameter, validating it and accumulating its implicit length facts. */
// local
/** @param {unknown} tps @param {unknown} names @param {unknown} types @param {unknown} rawret @param {unknown} tparams @param {readonly unknown[]} racc @param {readonly unknown[]} eacc @returns {[boolean, unknown]} */
function xalT12LenvarLoop(tps, names, types, rawret, tparams, racc, eacc) {
  if ((!pairp(tps))) {
    return cons(true, cons(reverse(racc), reverse(eacc)));
  } else {
    const lv = head(tps);
    if (((xalT12LenvarParams(names, types, lv, tparams, null) === null) &&
      (!(al_eq(xalT12TypeLenvar(rawret, tparams), lv))) &&
      (xalT12LenvarAnyP(types, lv, tparams) === null))) {
      return xalT12LenvarLoop(tail(tps), names, types, rawret, tparams, racc, eacc);
    } else if (al_truthy(xalT12LenvarElemClash(types, lv, rawret))) {
      return xalT12Err(("Type error: header parameter " + al_str(lv) + " is used as both a length variable and an element type variable"));
    } else {
      const r = xalT12LenvarFacts(lv, names, types, rawret, tparams);
      if ((al_at(r, 0n) === null)) {
        return xalT12Err(al_at(r, 1n));
      } else {
        return xalT12LenvarLoop(tail(tps), names, types, rawret, tparams, xalRevAppend(reverse(al_at(r, 1n)), racc), xalRevAppend(reverse(al_at(r, 2n)), eacc));
      }
    }
  }
}

/** Does any parameter type mention `lv` in its top-level length slot, modelled lane or not? */
// local
/** @param {unknown} types @param {unknown} lv @param {unknown} tparams @returns {boolean} */
function xalT12LenvarAnyP(types, lv, tparams) {
  if ((!pairp(types))) {
    return null;
  } else if (al_eq(xalT12TypeLenvar(head(types), tparams), lv)) {
    return true;
  } else {
    return xalT12LenvarAnyP(tail(types), lv, tparams);
  }
}

/** Rejects a free (header-unbound) length symbol and a nested length index anywhere in a signature. */
// local
/** @param {unknown} types @param {unknown} rawret @param {unknown} tparams @returns {(string | null)} */
function xalT12CheckLenShapes(types, rawret, tparams) {
  if (pairp(types)) {
    const fv = xalT12FreeLenvar(head(types), tparams);
    if ((!(fv === null))) {
      return ("Type error: free length variable " + al_str(fv) + " is not bound by the enclosing generic header");
    } else if (al_truthy(xalT12NestedLenvarP(head(types), true, tparams))) {
      return "Type error: a length index is only allowed at the top level of a parameter or return type";
    } else {
      return xalT12CheckLenShapes(tail(types), rawret, tparams);
    }
  } else {
    const fv = xalT12FreeLenvar(rawret, tparams);
    if ((!(fv === null))) {
      return ("Type error: free length variable " + al_str(fv) + " is not bound by the enclosing generic header");
    } else if (al_truthy(xalT12NestedLenvarP(rawret, true, tparams))) {
      return "Type error: a length index is only allowed at the top level of a parameter or return type";
    } else {
      return null;
    }
  }
}

/**
 * Is this expression a `case` form? Its key lists are DATUM lists, never calls, so the walker
 * must not descend into them.
 */
// local
/** @param {unknown} e @returns {boolean} */
function xalT12CaseFormP(e) {
  return (
    pairp(e)
      ? (
        al_truthy(xalProperListP(e))
          ? (al_bool((xalProperListLen(e) >= 2n)) && al_eq(head(e), sym("case")))
          : null
      )
      : null
  );
}

/** Pushes the scrutinee and every clause BODY of a `case` onto the walk stack, skipping the keys. */
// local
/** @param {unknown} cls @param {readonly unknown[]} stk @returns {readonly unknown[]} */
function xalT12PushCase(cls, stk) {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const cl = head(cls);
    return xalT12PushCase(tail(cls), ((pairp(cl) && pairp(tail(cl))) ? xalRevAppend(tail(cl), stk) : stk));
  }
}

/**
 * Is this expression a `match` form?  Its PATTERNS are binder syntax, not calls: `(Wrap m)` names a
 * constructor pattern, so descending into it would read a constructor application that is not there.
 */
// local
/** @param {unknown} e @returns {boolean} */
function xalT12MatchFormP(e) {
  return (
    pairp(e)
      ? (
        al_truthy(xalProperListP(e))
          ? (
            al_bool((xalProperListLen(e) >= 2n)) &&
            (al_eq(head(e), sym("match")) || al_eq(head(e), sym("recv-match")))
          )
          : null
      )
      : null
  );
}

/** Pushes only the guard and body of every `match` clause, never its pattern. */
// local
/** @param {unknown} cls @param {readonly unknown[]} stk @returns {readonly unknown[]} */
function xalT12PushMatch(cls, stk) {
  if ((!pairp(cls))) {
    return stk;
  } else {
    const sr = xalSplitMatchClause(head(cls));
    return xalT12PushMatch(tail(cls), (
      (al_at(sr, 0n) === null)
        ? stk
        : xalRevAppend(al_at(sr, 4n), (al_truthy(al_at(sr, 2n)) ? cons(al_at(sr, 3n), stk) : stk))
    ));
  }
}

/**
 * Collects every compound subexpression of a body, treating `case` key lists and `match` patterns
 * as opaque data so a key or pattern named like an operator can never be mistaken for a call.
 */
// local
/** @param {readonly unknown[]} stk @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT12Walk(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if (al_truthy(xalT12CaseFormP(e))) {
      return xalT12Walk(cons(head(tail(e)), xalT12PushCase(tail(tail(e)), rem)), cons(e, acc));
    } else if (al_truthy(xalT12MatchFormP(e))) {
      return xalT12Walk(cons(head(tail(e)), xalT12PushMatch(tail(tail(e)), rem)), acc);
    } else if ((pairp(e) && al_truthy(xalProperListP(e)) && symbolp(head(e)) && (!(head(e) === null)))) {
      return xalT12Walk(xalRevAppend(tail(e), rem), cons(e, acc));
    } else if (pairp(e)) {
      return xalT12Walk(cons(head(e), cons(tail(e), rem)), acc);
    } else {
      return xalT12Walk(rem, acc);
    }
  }
}

/** Every compound node of a function body, in an unspecified but stable order. */
// local
/** @param {unknown} body @returns {readonly unknown[]} */
function xalT12BodyNodes(body) {
  return xalT12Walk([body], null);
}

/**
 * Is every symbol occurring in an argument position of this expression a function parameter?
 * Only such an expression can be lifted into a contract, where no local binding is in scope.
 */
// local
/** @param {unknown} e @param {ReadonlyMap<unknown, boolean>} pset @returns {boolean} */
function xalT12ParamsOnlyP(e, pset) {
  if (al_truthy(xalT12QuoteFormP(e))) {
    return true;
  } else if ((symbolp(e) && (!(e === null)) && (!(al_eq(e, true))))) {
    return al_bool(pset.has(e));
  } else if ((!pairp(e))) {
    return true;
  } else if ((!al_truthy(xalProperListP(e)))) {
    return null;
  } else if (symbolp(head(e))) {
    return xalT12ParamsOnlyList(tail(e), pset);
  } else {
    return null;
  }
}

/** Applies the parameter-scope test across an argument list. */
// local
/** @param {unknown} xs @param {ReadonlyMap<unknown, boolean>} pset @returns {boolean} */
function xalT12ParamsOnlyList(xs, pset) {
  if ((!pairp(xs))) {
    return true;
  } else if (al_truthy(xalT12ParamsOnlyP(head(xs), pset))) {
    return xalT12ParamsOnlyList(tail(xs), pset);
  } else {
    return null;
  }
}

/**
 * Turns one constructor entry into the obligation its argument must satisfy, or reports that the
 * argument is not expressible as a contract term in parameter scope.
 */
// local
/** @param {unknown} ents @param {unknown} args @param {ReadonlyMap<unknown, boolean>} pset @param {string} what @param {readonly unknown[]} acc @returns {[boolean, unknown]} */
function xalT12CtorObls(ents, args, pset, what, acc) {
  if ((!pairp(ents))) {
    return cons(true, reverse(acc));
  } else {
    const e = head(ents);
    const idx = head(e);
    const binder = head(tail(e));
    const preds = tail(tail(e));
    if ((idx >= xalProperListLen(args))) {
      return cons(true, reverse(acc));
    } else {
      const a = nth(idx, args);
      if ((!(al_truthy(xalT12ParamsOnlyP(a, pset))))) {
        return xalT12Err(("Lean verify error: cannot discharge the field invariant of " + what + " because argument " + formatSexp(a) + " is not expressible over the function parameters"));
      } else {
        return xalT12CtorObls(tail(ents), args, pset, what, xalRevAppend(reverse(xalT12SubstList(preds, binder, a, null)), acc));
      }
    }
  }
}

/**
 * Collects the field-invariant obligations of every constructor and `-with-` call in a body, so a
 * value that would violate its declared invariant is refuted by the kernel instead of accepted.
 */
// local
/** @param {readonly unknown[]} nodes @param {ReadonlyMap<unknown, unknown>} crefs @param {ReadonlyMap<unknown, boolean>} pset @param {readonly unknown[]} acc @returns {[boolean, unknown]} */
function xalT12CollectCtorEns(nodes, crefs, pset, acc) {
  if ((nodes === null)) {
    return cons(true, reverse(acc));
  } else {
    const e = head(nodes);
    if ((!(pairp(e) && al_truthy(xalProperListP(e)) && symbolp(head(e)) && crefs.has(head(e))))) {
      return xalT12CollectCtorEns(tail(nodes), crefs, pset, acc);
    } else {
      const r = xalT12CtorObls((crefs.get(head(e)) ?? null), tail(e), pset, al_str(head(e)), null);
      if ((head(r) === null)) {
        return r;
      } else {
        return xalT12CollectCtorEns(tail(nodes), crefs, pset, xalRevAppend(reverse(tail(r)), acc));
      }
    }
  }
}

/**
 * A raw positional vector write could install a field value violating a declared invariant, so it
 * is rejected on any value whose static type is a declared `struct` or `data` type.
 */
// local
/** @param {readonly unknown[]} nodes @param {ReadonlyMap<unknown, unknown>} tyof @param {ReadonlyMap<unknown, boolean>} decls @returns {(string | null)} */
function xalT12CheckVecSet(nodes, tyof, decls) {
  if ((nodes === null)) {
    return null;
  } else {
    const e = head(nodes);
    if ((!(pairp(e) &&
      al_truthy(xalProperListP(e)) &&
      (xalProperListLen(e) >= 2n) &&
      symbolp(head(e)) &&
      (al_eq(head(e), sym("vec-set")) ||
        al_eq(head(e), sym("vec-set!")) ||
        al_eq(head(e), sym("pvec-set")) ||
        al_eq(head(e), sym("put"))) &&
      symbolp(head(tail(e))) &&
      tyof.has(head(tail(e))) &&
      decls.has((tyof.get(head(tail(e))) ?? null))))) {
      return xalT12CheckVecSet(tail(nodes), tyof, decls);
    } else {
      return ("Lean verify error: " + al_str(head(e)) + " on a value of declared type " + al_str((tyof.get(head(tail(e))) ?? null)) + " is rejected: a raw positional write could violate a field invariant");
    }
  }
}

/**
 * Validates one `case` arm key against a symbol-kinded scrutinee, returning the key's name or an
 * error.  A quoted key is the two-element datum `(quote s)`, which `h.equal` never matches
 * against a symbol, so it is rejected rather than silently translated.
 */
// local
/** @param {unknown} k @param {unknown} members @param {boolean} closed @returns {[boolean, unknown]} */
function xalT12CaseKey(k, members, closed) {
  if (al_truthy(xalT12QuoteFormP(k))) {
    return xalT12Err(("Lean verify error: quoted-symbol case key " + formatSexp(k) + " can never match a symbol scrutinee; write the bare key (" + formatSexp(head(tail(k))) + ")"));
  } else if ((!al_truthy(xalT12SymOkP(k)))) {
    if (al_truthy(closed)) {
      return xalT12Err(("Lean verify error: unreachable case key " + formatSexp(k) + " against a closed singleton symbol union"));
    } else {
      return cons(true, null);
    }
  } else if ((al_truthy(closed) && (xalT12MemberP(al_str(k), members) === null))) {
    return xalT12Err(("Lean verify error: unreachable case key " + al_str(k) + " is not a member of the closed singleton symbol union"));
  } else {
    return cons(true, al_str(k));
  }
}

/** Walks one arm's key list, rejecting duplicates within the arm and across arms. */
// local
/** @param {unknown} ks @param {unknown} members @param {boolean} closed @param {ReadonlyMap<string, boolean>} seen @returns {[boolean, unknown]} */
function xalT12CaseKeys(ks, members, closed, seen) {
  if ((!pairp(ks))) {
    return cons(true, seen);
  } else {
    const r = xalT12CaseKey(head(ks), members, closed);
    if ((head(r) === null)) {
      return r;
    } else if ((tail(r) === null)) {
      return xalT12CaseKeys(tail(ks), members, closed, seen);
    } else if (seen.has(tail(r))) {
      return xalT12Err(("Lean verify error: duplicate case key " + tail(r) + " in a case over a symbol scrutinee"));
    } else {
      return xalT12CaseKeys(tail(ks), members, closed, mapPut(seen, tail(r), true));
    }
  }
}

/**
 * Validates every arm of one `case`, returning the set of covered members and whether a `t`/`else`
 * catch-all arm is present.  A catch-all always satisfies coverage and is never redundant.
 */
// local
/** @param {unknown} cls @param {unknown} members @param {boolean} closed @param {ReadonlyMap<string, boolean>} seen @param {boolean} catchAll @returns {[boolean, unknown]} */
function xalT12CaseArms(cls, members, closed, seen, catchAll) {
  if ((!pairp(cls))) {
    return cons(true, cons(seen, catchAll));
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && pairp(tail(cl))))) {
      return xalT12CaseArms(tail(cls), members, closed, seen, catchAll);
    } else {
      const keys = head(cl);
      if ((al_eq(keys, true) || al_eq(keys, sym("else")))) {
        return xalT12CaseArms(tail(cls), members, closed, seen, true);
      } else {
        const r = xalT12CaseKeys(((pairp(keys) && al_truthy(xalProperListP(keys))) ? keys : [keys]), members, closed, seen);
        if ((head(r) === null)) {
          return r;
        } else {
          return xalT12CaseArms(tail(cls), members, closed, tail(r), catchAll);
        }
      }
    }
  }
}

/** Names the first union member no arm covers, so the diagnostic points at the missing arm. */
// local
/** @param {unknown} members @param {ReadonlyMap<string, boolean>} seen @returns {(string | null)} */
function xalT12FirstUncovered(members, seen) {
  if ((!pairp(members))) {
    return null;
  } else if (seen.has(head(members))) {
    return xalT12FirstUncovered(tail(members), seen);
  } else {
    return head(members);
  }
}

/**
 * Checks one `case` whose scrutinee is a symbol-kinded local: a closed union must be covered by its arms
 * or by a catch-all, and a plain `sym` scrutinee always needs a catch-all. A narrowed closed union (`inf` = t)
 * stays open under a catch-all while enforcing exact coverage without one.
 */
// local
/** @param {unknown} e @param {unknown} members @param {boolean} closed @param {boolean} inf @returns {(string | null)} */
function xalT12CheckOneCase(e, members, closed, inf) {
  const hasdef = xalT12CaseHasDefaultP(tail(tail(e)));
  const strictKeys = (al_truthy(closed) ? al_bool((!(al_truthy(hasdef) && al_truthy(inf)))) : null);
  const r = xalT12CaseArms(tail(tail(e)), members, strictKeys, new Map(), null);
  if ((head(r) === null)) {
    return tail(r);
  } else if (al_truthy(tail(tail(r)))) {
    return null;
  } else if ((!al_truthy(closed))) {
    return ("Lean verify error: case on the plain sym scrutinee " + formatSexp(head(tail(e))) + " needs a t/else arm; a bare sym is not a closed union");
  } else {
    const miss = xalT12FirstUncovered(members, head(tail(r)));
    if ((miss === null)) {
      return null;
    } else {
      return ("Lean verify error: case over a closed singleton symbol union does not cover member " + miss + " and has no t/else arm");
    }
  }
}

/** True when any clause of a `case` form is a `t`/`else` catch-all. */
// local
/** @param {unknown} cls @returns {boolean} */
function xalT12CaseHasDefaultP(cls) {
  if ((!pairp(cls))) {
    return null;
  } else if ((pairp(head(cls)) && (al_eq(head(head(cls)), true) || al_eq(head(head(cls)), sym("else"))))) {
    return true;
  } else {
    return xalT12CaseHasDefaultP(tail(cls));
  }
}

/** Narrows `symof` (mapping local -> `(vec closed-p members inf-p)`) under a branch condition and polarity. */
// local
/** @param {unknown} condE @param {boolean} pol @param {ReadonlyMap<unknown, unknown>} symof @returns {ReadonlyMap<unknown, unknown>} */
function xalT12NarrowSymof(condE, pol, symof) {
  if ((!(pairp(condE) && al_truthy(xalProperListP(condE)) && symbolp(head(condE))))) {
    return symof;
  } else {
    const hd = head(condE);
    const args = tail(condE);
    const n = xalProperListLen(tail(condE));
    if ((al_eq(hd, sym("not")) && (n === 1n))) {
      return xalT12NarrowSymof(head(args), al_bool((!al_truthy(pol))), symof);
    } else if ((al_eq(hd, sym("and")) && al_truthy(pol))) {
      return xalT12NarrowSymofList(args, true, symof);
    } else if ((al_eq(hd, sym("or")) && (!al_truthy(pol)))) {
      return xalT12NarrowSymofList(args, null, symof);
    } else if (((al_eq(hd, sym("eq")) || al_eq(hd, sym("equal"))) && (n === 2n))) {
      const a = nth(0n, args);
      const b = nth(1n, args);
      const an = xalT12SymlitName(a);
      const bn = xalT12SymlitName(b);
      const v = ((symbolp(a) && (!(bn === null))) ? a : ((symbolp(b) && (!(an === null))) ? b : null));
      const nm = ((an === null) ? bn : an);
      if (((v === null) || (nm === null) || (!symof.has(v)))) {
        return symof;
      } else {
        const ent = (symof.get(v) ?? null);
        if ((al_at(ent, 0n) === null)) {
          if (al_truthy(pol)) {
            return mapPut(symof, v, [true, [nm], true]);
          } else {
            return symof;
          }
        } else {
          const ms = al_at(ent, 1n);
          if (al_truthy(pol)) {
            if (al_truthy(xalT12MemberP(nm, ms))) {
              return mapPut(symof, v, [true, [nm], true]);
            } else {
              return symof;
            }
          } else {
            const rest = xalT12DropMember(nm, ms, null);
            if ((rest === null)) {
              return symof;
            } else {
              return mapPut(symof, v, [true, rest, true]);
            }
          }
        }
      }
    } else {
      return symof;
    }
  }
}

/** Folds `xal-t12-narrow-symof` across a list of conjuncts or negated disjuncts. */
// local
/** @param {unknown} cs @param {boolean} pol @param {ReadonlyMap<unknown, unknown>} symof @returns {ReadonlyMap<unknown, unknown>} */
function xalT12NarrowSymofList(cs, pol, symof) {
  if ((!pairp(cs))) {
    return symof;
  } else {
    return xalT12NarrowSymofList(tail(cs), pol, xalT12NarrowSymof(head(cs), pol, symof));
  }
}

/** Walks an expression list validating every `case` with flow-sensitive `symof` narrowing. */
// local
/** @param {unknown} es @param {ReadonlyMap<unknown, unknown>} symof @returns {(string | null)} */
function xalT12CheckCasesList(es, symof) {
  if ((!pairp(es))) {
    return null;
  } else {
    const m = xalT12CheckCasesExpr(head(es), symof);
    if ((m === null)) {
      return xalT12CheckCasesList(tail(es), symof);
    } else {
      return m;
    }
  }
}

/** Walks `cond` clauses sequentially, propagating negated test narrowings to subsequent clauses. */
// local
/** @param {unknown} cls @param {ReadonlyMap<unknown, unknown>} symof @returns {(string | null)} */
function xalT12CheckCasesCond(cls, symof) {
  if ((!pairp(cls))) {
    return null;
  } else {
    const cl = head(cls);
    if ((!pairp(cl))) {
      return xalT12CheckCasesCond(tail(cls), symof);
    } else {
      const test = head(cl);
      const m1 = xalT12CheckCasesExpr(test, symof);
      if ((!(m1 === null))) {
        return m1;
      } else {
        const m2 = xalT12CheckCasesList(tail(cl), xalT12NarrowSymof(test, true, symof));
        if ((!(m2 === null))) {
          return m2;
        } else {
          return xalT12CheckCasesCond(tail(cls), xalT12NarrowSymof(test, null, symof));
        }
      }
    }
  }
}

/** Walks `case` clause bodies without descending into datum key lists. */
// local
/** @param {unknown} cls @param {ReadonlyMap<unknown, unknown>} symof @returns {(string | null)} */
function xalT12CheckCasesCls(cls, symof) {
  if ((!pairp(cls))) {
    return null;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && pairp(tail(cl)))) {
      const m = xalT12CheckCasesList(tail(cl), symof);
      if ((m === null)) {
        return xalT12CheckCasesCls(tail(cls), symof);
      } else {
        return m;
      }
    } else {
      return xalT12CheckCasesCls(tail(cls), symof);
    }
  }
}

/** Walks `match` clause guards and bodies, skipping patterns. */
// local
/** @param {unknown} cls @param {ReadonlyMap<unknown, unknown>} symof @returns {(string | null)} */
function xalT12CheckCasesMatch(cls, symof) {
  if ((!pairp(cls))) {
    return null;
  } else {
    const sr = xalSplitMatchClause(head(cls));
    if ((al_at(sr, 0n) === null)) {
      return xalT12CheckCasesMatch(tail(cls), symof);
    } else {
      const m1 = (al_truthy(al_at(sr, 2n)) ? xalT12CheckCasesExpr(al_at(sr, 3n), symof) : null);
      if ((!(m1 === null))) {
        return m1;
      } else {
        const m2 = xalT12CheckCasesList(al_at(sr, 4n), symof);
        if ((m2 === null)) {
          return xalT12CheckCasesMatch(tail(cls), symof);
        } else {
          return m2;
        }
      }
    }
  }
}

/** Flow-sensitive `case` audit over one expression, narrowing `symof` across `if`, `cond`, `and` and `or`. */
// local
/** @param {unknown} e @param {ReadonlyMap<unknown, unknown>} symof @returns {(string | null)} */
function xalT12CheckCasesExpr(e, symof) {
  if ((!(pairp(e) && al_truthy(xalProperListP(e))))) {
    return null;
  } else {
    const hd = head(e);
    const args = tail(e);
    if ((!symbolp(hd))) {
      return xalT12CheckCasesList(e, symof);
    } else if (al_eq(hd, sym("quote"))) {
      return null;
    } else if ((al_eq(hd, sym("if")) && (xalProperListLen(args) >= 2n))) {
      const c = nth(0n, args);
      const m1 = xalT12CheckCasesExpr(c, symof);
      if ((!(m1 === null))) {
        return m1;
      } else {
        const m2 = xalT12CheckCasesExpr(nth(1n, args), xalT12NarrowSymof(c, true, symof));
        if ((!(m2 === null))) {
          return m2;
        } else if ((xalProperListLen(args) >= 3n)) {
          return xalT12CheckCasesExpr(nth(2n, args), xalT12NarrowSymof(c, null, symof));
        } else {
          return null;
        }
      }
    } else if (al_eq(hd, sym("cond"))) {
      return xalT12CheckCasesCond(args, symof);
    } else if (al_truthy(xalT12CaseFormP(e))) {
      const m1 = xalT12CheckCasesExpr(head(tail(e)), symof);
      if ((!(m1 === null))) {
        return m1;
      } else {
        const m2 = (
          (symbolp(head(tail(e))) && symof.has(head(tail(e))))
            ? (() => {
              const ent = (symof.get(head(tail(e))) ?? null);
              return xalT12CheckOneCase(e, al_at(ent, 1n), al_at(ent, 0n), al_at(ent, 2n));
            })()
            : null
        );
        if ((!(m2 === null))) {
          return m2;
        } else {
          return xalT12CheckCasesCls(tail(tail(e)), symof);
        }
      }
    } else if (al_truthy(xalT12MatchFormP(e))) {
      const m1 = xalT12CheckCasesExpr(head(tail(e)), symof);
      if ((m1 === null)) {
        return xalT12CheckCasesMatch(tail(tail(e)), symof);
      } else {
        return m1;
      }
    } else {
      return xalT12CheckCasesList(args, symof);
    }
  }
}

/**
 * Statically known length descriptor of one argument: `(lit . k)` when the caller's declared type
 * carries a literal length, `(var . M)` for a rigid caller length variable, nil when unknown.
 */
// local
/** @param {unknown} a @param {ReadonlyMap<unknown, unknown>} tyof @param {unknown} tparams @returns {unknown} */
function xalT12ArgLenDesc(a, tyof, tparams) {
  if ((!(symbolp(a) && tyof.has(a)))) {
    return null;
  } else {
    const ty = (tyof.get(a) ?? null);
    const parts = xalT12VecTypeParts(ty);
    if ((parts === null)) {
      return null;
    } else if ((!(xalVecLenLitP(tail(parts)) === null))) {
      return cons(sym("lit"), tail(parts));
    } else if ((!(xalT12TypeLenvar(ty, tparams) === null))) {
      return cons(sym("var"), tail(parts));
    } else {
      return null;
    }
  }
}

/** Prints a length descriptor for the rejection message. */
// local
/** @param {unknown} d @returns {string} */
function xalT12DescStr(d) {
  if (al_eq(head(d), sym("lit"))) {
    return al_str(tail(d));
  } else {
    return ("rigid " + al_str(tail(d)));
  }
}

/**
 * Compares the caller-side descriptors bound to ONE callee length variable, rejecting a call that
 * would instantiate it two different ways.
 */
// local
/** @param {unknown} descs @param {unknown} args @param {unknown} lv @param {unknown} callee @param {ReadonlyMap<unknown, unknown>} tyof @param {unknown} tparams @param {unknown} known @param {boolean} modelled @param {boolean} unknown @returns {(string | null)} */
function xalT12CheckOneLv(descs, args, lv, callee, tyof, tparams, known, modelled, unknown) {
  if ((!pairp(descs))) {
    if ((al_truthy(unknown) && (modelled === null))) {
      return ("Type error: call to " + al_str(callee) + " cannot pin length variable " + al_str(lv) + " on an unmodelled float lane; no proof obligation would check it");
    } else {
      return null;
    }
  } else {
    const d = head(descs);
    const a = (pairp(args) ? head(args) : null);
    const hit = (pairp(d) && al_eq(head(d), lv));
    const cur = (al_truthy(hit) ? xalT12ArgLenDesc(a, tyof, tparams) : null);
    const rest = (pairp(args) ? tail(args) : null);
    const mod2 = (al_truthy(modelled) ? modelled : (al_truthy(hit) ? tail(d) : null));
    const unk2 = (al_truthy(unknown) ? unknown : (al_truthy(hit) ? al_bool((cur === null)) : null));
    if ((cur === null)) {
      return xalT12CheckOneLv(tail(descs), rest, lv, callee, tyof, tparams, known, mod2, unk2);
    } else if ((known === null)) {
      return xalT12CheckOneLv(tail(descs), rest, lv, callee, tyof, tparams, cur, mod2, unk2);
    } else if (al_equal(known, cur)) {
      return xalT12CheckOneLv(tail(descs), rest, lv, callee, tyof, tparams, known, mod2, unk2);
    } else {
      return ("Type error: call to " + al_str(callee) + " instantiates length variable " + al_str(lv) + " as both " + xalT12DescStr(known) + " and " + xalT12DescStr(cur));
    }
  }
}

/** Checks every length variable a callee binds, at one call site. */
// local
/** @param {unknown} lvs @param {unknown} descs @param {unknown} args @param {unknown} callee @param {ReadonlyMap<unknown, unknown>} tyof @param {unknown} tparams @returns {(string | null)} */
function xalT12CheckCallLvs(lvs, descs, args, callee, tyof, tparams) {
  if ((!pairp(lvs))) {
    return null;
  } else {
    const msg = xalT12CheckOneLv(descs, args, head(lvs), callee, tyof, tparams, null, null, null);
    if ((msg === null)) {
      return xalT12CheckCallLvs(tail(lvs), descs, args, callee, tyof, tparams);
    } else {
      return msg;
    }
  }
}

/** Validates length agreement at every call to a length-indexed callee inside one body. */
// local
/** @param {readonly unknown[]} nodes @param {ReadonlyMap<unknown, unknown>} lvsigs @param {ReadonlyMap<unknown, unknown>} tyof @param {unknown} tparams @returns {(string | null)} */
function xalT12CheckCalls(nodes, lvsigs, tyof, tparams) {
  if ((nodes === null)) {
    return null;
  } else {
    const e = head(nodes);
    if ((!(pairp(e) && al_truthy(xalProperListP(e)) && symbolp(head(e)) && lvsigs.has(head(e))))) {
      return xalT12CheckCalls(tail(nodes), lvsigs, tyof, tparams);
    } else {
      const sig = (lvsigs.get(head(e)) ?? null);
      const msg = xalT12CheckCallLvs(head(sig), tail(sig), tail(e), head(e), tyof, tparams);
      if ((msg === null)) {
        return xalT12CheckCalls(tail(nodes), lvsigs, tyof, tparams);
      } else {
        return msg;
      }
    }
  }
}

/**
 * Builds `name -> declared type` for the fixed parameters, used by the length-descriptor and
 * raw-positional-write checks.
 */
// local
/** @param {unknown} names @param {unknown} types @param {ReadonlyMap<unknown, unknown>} acc @returns {ReadonlyMap<unknown, unknown>} */
function xalT12TypeEnv(names, types, acc) {
  if (((!pairp(names)) || (!pairp(types)))) {
    return acc;
  } else {
    return xalT12TypeEnv(tail(names), tail(types), ((head(types) === null) ? acc : mapPut(acc, head(names), head(types))));
  }
}

/**
 * Resolves one parameter's symbol-kind entry: `(vec t members nil)` for a closed singleton symbol
 * union, `(vec nil nil nil)` for a plain `sym`, nil when the parameter is not symbol-kinded.
 */
// local
/** @param {unknown} ty @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @returns {unknown} */
function xalT12SymEntry(ty, amap, tmap) {
  const al = xalT12LookupAlias(ty, amap, tmap);
  const eff = (((!(al === null)) && al_eq(head(al), sym("symset"))) ? tail(al) : ty);
  const k = xalT12SymsetKind(eff);
  if ((!(k === null))) {
    return [true, xalT12SymsetMembers(k), null];
  } else if ((symbolp(ty) &&
    (!(ty === null)) &&
    al_truthy((() => {
      const s = xalUnbangTypeStr(ty);
      return (al_equal(s, "sym") || al_equal(s, "symbol"));
    })()))) {
    return [null, null, null];
  } else {
    return null;
  }
}

/** Builds the symbol-scrutinee environment the `case` audit consults. */
// local
/** @param {unknown} names @param {unknown} types @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} acc @returns {ReadonlyMap<unknown, unknown>} */
function xalT12SymEnv(names, types, amap, tmap, acc) {
  if (((!pairp(names)) || (!pairp(types)))) {
    return acc;
  } else {
    const e = xalT12SymEntry(head(types), amap, tmap);
    return xalT12SymEnv(tail(names), tail(types), amap, tmap, ((e === null) ? acc : mapPut(acc, head(names), e)));
  }
}

/** Maps a parameter name to its declared type SYMBOL, for the declared-struct/ADT write guard. */
// local
/** @param {unknown} names @param {unknown} types @param {ReadonlyMap<unknown, unknown>} acc @returns {ReadonlyMap<unknown, unknown>} */
function xalT12DeclEnv(names, types, acc) {
  if (((!pairp(names)) || (!pairp(types)))) {
    return acc;
  } else {
    return xalT12DeclEnv(tail(names), tail(types), (
      (symbolp(head(types)) && (!(head(types) === null)))
        ? mapPut(acc, head(names), head(types))
        : acc
    ));
  }
}

/** Wraps a list of contract expressions as `(requires ...)` or `(ensures ...)` forms. */
// local
/** @param {string} kw @param {unknown} xs @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT12ContractForms(kw, xs, acc) {
  if ((!pairp(xs))) {
    return reverse(acc);
  } else {
    return xalT12ContractForms(kw, tail(xs), cons([kw, head(xs)], acc));
  }
}

/**
 * Runs the three body audits of one function: flow-sensitive `case` well-formedness over symbol scrutinees,
 * the raw positional write guard, and static call-site length agreement.
 */
// local
/** @param {unknown} bforms @param {readonly unknown[]} nodes @param {ReadonlyMap<unknown, unknown>} symof @param {ReadonlyMap<unknown, unknown>} tyof @param {ReadonlyMap<unknown, boolean>} decls @param {ReadonlyMap<unknown, unknown>} lvsigs @param {unknown} tparams @param {ReadonlyMap<unknown, unknown>} denv @returns {(string | null)} */
function xalT12BodyAudits(bforms, nodes, symof, tyof, decls, lvsigs, tparams, denv) {
  const m1 = xalT12CheckCasesList(bforms, symof);
  if ((!(m1 === null))) {
    return m1;
  } else {
    const m2 = xalT12CheckVecSet(nodes, denv, decls);
    if ((!(m2 === null))) {
      return m2;
    } else {
      return xalT12CheckCalls(nodes, lvsigs, tyof, tparams);
    }
  }
}

/**
 * Rewrites one `def`/`def-`/`defun`/`defun-local`: erases Wave-T12 annotations to their base
 * types and prepends the implicit `requires` (pure functions only) and `ensures` they denote.
 */
// local
/** @param {unknown} f @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} srefs @param {ReadonlyMap<unknown, unknown>} crefs @param {ReadonlyMap<unknown, boolean>} decls @param {ReadonlyMap<unknown, unknown>} lvsigs @returns {[boolean, unknown]} */
function xalT12RwDefun(f, amap, tmap, srefs, crefs, decls, lvsigs) {
  const hres = xalParseDefunHeaderChecked(head(tail(f)));
  const praw = nth(2n, f);
  if (((head(hres) === null) || (!al_truthy(xalProperListP(praw))))) {
    return cons(true, f);
  } else {
    const hr = tail(hres);
    const tparams = al_at(hr, 1n);
    const sig = xalModSplitDefunSig(tail(tail(tail(f))));
    const hasret = al_at(sig, 0n);
    const rawret = al_at(sig, 1n);
    const hascap = al_at(sig, 2n);
    const rawcap = al_at(sig, 3n);
    const bforms = al_at(sig, 4n);
    const pinfo = xalParseParamListWith(praw, true);
    if ((head(pinfo) === null)) {
      return cons(true, f);
    } else {
      const info = tail(pinfo);
      const names = al_at(info, 0n);
      const types = al_at(info, 1n);
      const hasCmp = xalT21cSigHasCompoundP(types, (al_truthy(hasret) ? rawret : null));
      const shapeMsg = (
        al_truthy(hasCmp)
          ? null
          : xalT12CheckLenShapes(types, (al_truthy(hasret) ? rawret : null), tparams)
      );
      if ((!(shapeMsg === null))) {
        return xalT12Err(shapeMsg);
      } else {
        return xalT12RwDefunIn(f, hr, praw, tparams, hasret, rawret, hascap, rawcap, bforms, names, types, amap, tmap, srefs, crefs, decls, lvsigs);
      }
    }
  }
}

/** Second half of the function rewrite: fact generation, body audits and reassembly. */
// local
/** @param {unknown} f @param {unknown} hr @param {unknown} praw @param {unknown} tparams @param {boolean} hasret @param {unknown} rawret @param {boolean} hascap @param {unknown} rawcap @param {unknown} bforms @param {unknown} names @param {unknown} types @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} srefs @param {ReadonlyMap<unknown, unknown>} crefs @param {ReadonlyMap<unknown, boolean>} decls @param {ReadonlyMap<unknown, unknown>} lvsigs @returns {[boolean, unknown]} */
function xalT12RwDefunIn(f, hr, praw, tparams, hasret, rawret, hascap, rawcap, bforms, names, types, amap, tmap, srefs, crefs, decls, lvsigs) {
  const lvr = (
    al_truthy(xalT21cSigHasCompoundP(types, (al_truthy(hasret) ? rawret : null)))
      ? xalT21cVlenSigFacts(
        names,
        types,
        (al_truthy(hasret) ? rawret : null),
        tparams,
        al_str(al_at(hr, 0n))
      )
      : xalT12LenvarLoop(tparams, names, types, (al_truthy(hasret) ? rawret : null), tparams, null, null)
  );
  const pr = xalT12RwParams(praw, amap, tmap, srefs, null, null);
  const rr = xalT12RwRet((al_truthy(hasret) ? rawret : null), amap, tmap, srefs);
  if ((head(lvr) === null)) {
    return lvr;
  } else if ((head(pr) === null)) {
    return pr;
  } else if ((al_at(rr, 0n) === null)) {
    return xalT12Err(al_at(rr, 1n));
  } else {
    const scope = xalT12ScopeInfo(bforms);
    const counts = head(scope);
    const als = tail(scope);
    const pset = xalT12DropShadowed(mapKeys(counts), xalT12SymsLoop([names], new Map()), counts);
    const nodes = xalT12BodyNodes(bforms);
    const tyof = xalT12ScopeEnv(xalT12TypeEnv(names, types, new Map()), counts, als, 4n);
    const denv = xalT12ScopeEnv(xalT12DeclEnv(names, types, new Map()), counts, als, 4n);
    const symof = xalT12ScopeEnv(xalT12SymEnv(names, types, amap, tmap, new Map()), counts, als, 4n);
    const audit = xalT12BodyAudits(bforms, nodes, symof, tyof, decls, lvsigs, tparams, denv);
    const ctor = ((audit === null) ? xalT12CollectCtorEns(nodes, crefs, pset, null) : cons(true, null));
    if ((!(audit === null))) {
      return xalT12Err(audit);
    } else if ((head(ctor) === null)) {
      return ctor;
    } else {
      const pureP = xalT12PureP(hascap, rawcap);
      const reqs = (al_truthy(pureP) ? xalAppendFast(tail(tail(pr)), head(tail(lvr))) : null);
      const ens = xalAppendFast(
        ((al_at(rr, 2n) === null) ? null : [al_at(rr, 2n)]),
        xalAppendFast(tail(tail(lvr)), tail(ctor))
      );
      const cforms = xalAppendFast(
        xalT12ContractForms(sym("requires"), reqs, null),
        xalT12ContractForms(sym("ensures"), ens, null)
      );
      const tail_2 = xalAppendFast(cforms, bforms);
      const withcap = (al_truthy(hascap) ? cons(rawcap, tail_2) : tail_2);
      const nrest = (al_truthy(hasret) ? cons(sym("->"), cons(al_at(rr, 1n), withcap)) : withcap);
      return cons(true, cons(head(f), cons(head(tail(f)), cons(head(tail(pr)), nrest))));
    }
  }
}

/**
 * `xal-collect-type-names-loop` pre-scans only `struct` and `data`, so the pass adds the 0-arity
 * `(type ...)` alias names itself: a refinement may chain on another refined alias, and a binder
 * may not shadow a declared type name.
 */
// local
/** @param {unknown} forms @param {unknown} tmap @returns {unknown} */
function xalT12AddAliasNames(forms, tmap) {
  if ((!pairp(forms))) {
    return tmap;
  } else {
    const f = head(forms);
    if ((al_equal(xalT12HeadName(f), "type") &&
      (xalProperListLen(f) >= 3n) &&
      symbolp(head(tail(f))) &&
      (!(head(tail(f)) === null)) &&
      (!(al_eq(head(tail(f)), true))))) {
      return xalT12AddAliasNames(tail(forms), mapPut(tmap, head(tail(f)), 0n));
    } else {
      return xalT12AddAliasNames(tail(forms), tmap);
    }
  }
}

/**
 * Collects the names of every declared `struct` and `data` type, whose values may only be built
 * through their generated constructors.
 */
// local
/** @param {unknown} forms @param {ReadonlyMap<unknown, boolean>} acc @returns {ReadonlyMap<unknown, boolean>} */
function xalT12CollectDecls(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    const hn = xalT12HeadName(f);
    if (((al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data")) &&
      (xalProperListLen(f) >= 2n))) {
      const hdr = xalParseTypeHeader(head(tail(f)));
      return xalT12CollectDecls(tail(forms), ((hdr === null) ? acc : mapPut(acc, al_at(hdr, 0n), true)));
    } else {
      return xalT12CollectDecls(tail(forms), acc);
    }
  }
}

/**
 * Per-parameter length-variable descriptor list of one signature (nil where a parameter carries
 * no length variable), paired with the distinct length variables the signature binds.
 */
// local
/** @param {unknown} types @param {unknown} tparams @param {readonly unknown[]} acc @param {readonly unknown[]} lvs @returns {[unknown, unknown]} */
function xalT12SigDescs(types, tparams, acc, lvs) {
  if ((!pairp(types))) {
    return cons(reverse(lvs), reverse(acc));
  } else {
    const lv = xalT12TypeLenvar(head(types), tparams);
    return xalT12SigDescs(tail(types), tparams, cons(
      ((lv === null) ? null : cons(lv, al_bool((!(xalT12LenTerm(head(types), sym("x")) === null))))),
      acc
    ), (((lv === null) || (!(member(lv, lvs) === null))) ? lvs : cons(lv, lvs)));
  }
}

/** Builds the table of length-indexed callee signatures the call-site agreement check consults. */
// local
/** @param {unknown} forms @param {ReadonlyMap<unknown, unknown>} acc @returns {ReadonlyMap<unknown, unknown>} */
function xalT12CollectLvsigs(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    if ((!al_truthy(xalT12DefunFormP(f)))) {
      return xalT12CollectLvsigs(tail(forms), acc);
    } else {
      const hres = xalParseDefunHeaderChecked(head(tail(f)));
      const pinfo = (
        al_truthy(xalProperListP(nth(2n, f)))
          ? xalParseParamListWith(nth(2n, f), true)
          : cons(null, null)
      );
      if (((head(hres) === null) || (head(pinfo) === null) || (al_at(tail(hres), 1n) === null))) {
        return xalT12CollectLvsigs(tail(forms), acc);
      } else {
        const hr = tail(hres);
        const sd = xalT12SigDescs(al_at(tail(pinfo), 1n), al_at(hr, 1n), null, null);
        return xalT12CollectLvsigs(tail(forms), ((head(sd) === null) ? acc : mapPut(acc, al_at(hr, 0n), sd)));
      }
    }
  }
}

/**
 * First rewriting pass: `struct` and `data` declarations, which must be known before any function
 * can reference their field invariants.
 */
// local
/** @param {unknown} forms @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {readonly unknown[]} acc @param {ReadonlyMap<unknown, unknown>} srefs @param {ReadonlyMap<unknown, unknown>} crefs @returns {[boolean, unknown]} */
function xalT12PassDecls(forms, amap, tmap, acc, srefs, crefs) {
  if ((!pairp(forms))) {
    return cons(true, [reverse(acc), srefs, crefs]);
  } else {
    const f = head(forms);
    const hn = xalT12HeadName(f);
    if (((al_equal(hn, "struct") || al_equal(hn, "defstruct")) && (xalProperListLen(f) >= 2n))) {
      const r = xalT12RwStruct(f, amap, tmap, srefs, crefs);
      if ((head(r) === null)) {
        return r;
      } else {
        return xalT12PassDecls(tail(forms), amap, tmap, cons(al_at(tail(r), 0n), acc), al_at(tail(r), 1n), al_at(tail(r), 2n));
      }
    } else if ((al_equal(hn, "data") && (xalProperListLen(f) >= 2n))) {
      const r = xalT12RwData(f, amap, tmap, crefs);
      if ((head(r) === null)) {
        return r;
      } else {
        return xalT12PassDecls(tail(forms), amap, tmap, cons(head(tail(r)), acc), srefs, tail(tail(r)));
      }
    } else {
      return xalT12PassDecls(tail(forms), amap, tmap, cons(f, acc), srefs, crefs);
    }
  }
}

/**
 * Second rewriting pass: every function declaration, plus removal of the consumed Wave-T12
 * `(type ...)` alias forms, which have no meaning left once their targets are inlined.
 */
// local
/** @param {unknown} forms @param {ReadonlyMap<unknown, unknown>} amap @param {unknown} tmap @param {ReadonlyMap<unknown, unknown>} srefs @param {ReadonlyMap<unknown, unknown>} crefs @param {ReadonlyMap<unknown, boolean>} decls @param {ReadonlyMap<unknown, unknown>} lvsigs @param {readonly unknown[]} acc @returns {[boolean, unknown]} */
function xalT12PassDefuns(forms, amap, tmap, srefs, crefs, decls, lvsigs, acc) {
  if ((!pairp(forms))) {
    return cons(true, reverse(acc));
  } else {
    const f = head(forms);
    if ((al_equal(xalT12HeadName(f), "type") &&
      (xalProperListLen(f) === 3n) &&
      symbolp(head(tail(f))) &&
      amap.has(head(tail(f))) &&
      al_eq(head((amap.get(head(tail(f))) ?? null)), sym("refine")))) {
      const r = xalT12RwFieldType(head(tail(f)), amap, tmap);
      if ((al_at(r, 0n) === null)) {
        return xalT12Err(al_at(r, 1n));
      } else {
        return xalT12PassDefuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons([sym("type"), head(tail(f)), xalT14RefType(al_at(r, 1n), al_at(r, 2n), al_at(r, 3n))], acc));
      }
    } else if ((al_equal(xalT12HeadName(f), "type") &&
      (xalProperListLen(f) === 3n) &&
      symbolp(head(tail(f))) &&
      amap.has(head(tail(f))) &&
      al_eq(head((amap.get(head(tail(f))) ?? null)), sym("ctr")))) {
      const cr = xalT18RwContainer(tail((amap.get(head(tail(f))) ?? null)), sym("__xal_a"), amap, tmap);
      if (al_eq(al_at(cr, 0n), sym("ok"))) {
        return xalT12PassDefuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons([sym("type"), head(tail(f)), al_at(cr, 1n)], acc));
      } else {
        return xalT12Err(al_at(cr, 1n));
      }
    } else if (al_truthy(xalT12DefunFormP(f))) {
      const r = xalT12RwDefun(f, amap, tmap, srefs, crefs, decls, lvsigs);
      if ((head(r) === null)) {
        return r;
      } else {
        return xalT12PassDefuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons(tail(r), acc));
      }
    } else {
      return xalT12PassDefuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons(f, acc));
    }
  }
}

/**
 * Rejects a singleton symbol literal left in a container, map, option or any other nested type
 * position, where nothing can discharge its membership fact.
 */
// local
/** @param {unknown} forms @returns {(string | null)} */
function xalT12CheckNested(forms) {
  if ((!pairp(forms))) {
    return null;
  } else {
    const f = head(forms);
    if ((al_equal(xalT12HeadName(f), "type") &&
      (xalProperListLen(f) === 3n) &&
      al_truthy(xalT12NestedSymlitP(nth(2n, f), true)))) {
      return ("Type error: singleton symbol type is only valid in parameter, return, field and " + "alias positions, not nested in " + formatSexp(nth(2n, f)));
    } else {
      return xalT12CheckNested(tail(forms));
    }
  }
}

/**
 * Entry point: desugars Wave-T12 features #4, #5 and #6 into the existing implicit-contract
 * pipeline, leaving every other form untouched.  Runs before type-alias expansion, so the rest of
 * the extractor only ever sees syntax it already models.
 */
/** @param {unknown} forms @returns {[boolean, unknown]} */
function xalT12DesugarForms(forms) {
  const tmap = xalT12AddAliasNames(forms, xalCollectTypeNamesLoop(forms, new Map()));
  return xalLetOk(
    (amap0(xalT12CollectAliases(forms, tmap, new Map())))(),
    (() => {
      const amap = xalT12ForwardAliases(forms, amap0, 8n);
      const nested = xalT12CheckNested(forms);
      const cyc = xalT12ValidateAliases(mapKeys(amap), amap, tmap);
      const hyg = (
        (nested === null)
          ? xalT12CheckBinders(forms, tmap, xalT12CollectBlocked(forms, new Map()))
          : null
      );
      const pre = ((!(nested === null)) ? nested : ((!(cyc === null)) ? cyc : hyg));
      if ((!(pre === null))) {
        return xalT12Err(pre);
      } else {
        return xalLetOk(
          (d1(xalT12PassDecls(forms, xalT21aWithNtrefs(forms, amap, tmap), tmap, null, new Map(), new Map())))(),
          (() => {
            const forms1 = al_at(d1, 0n);
            const srefs = al_at(d1, 1n);
            const crefs = al_at(d1, 2n);
            return xalT12PassDefuns(forms1, amap, tmap, srefs, crefs, xalT12CollectDecls(forms1, new Map()), xalT12CollectLvsigs(forms1, new Map()), null);
          })()
        );
      }
    })()
  );
}

/**
 * Binder names introduced by one `let`-style binding list, paired with the bare symbol each is
 * bound to when there is one, which is what makes an alias resolvable.
 */
// local
/** @param {unknown} binds @param {ReadonlyMap<unknown, bigint>} counts @param {ReadonlyMap<unknown, unknown>} als @returns {[unknown, unknown]} */
function xalT12LetBinders(binds, counts, als) {
  if ((!pairp(binds))) {
    return cons(counts, als);
  } else {
    const b = head(binds);
    const lp = ((pairp(b) && (xalProperListLen(b) === 2n)) ? xalLetLhsParts(head(b)) : null);
    if ((lp === null)) {
      return xalT12LetBinders(tail(binds), (pairp(b) ? xalT12Bump(counts, xalLetLhsSym(head(b))) : counts), als);
    } else {
      const v = al_at(lp, 0n);
      const rhs = head(tail(b));
      return xalT12LetBinders(tail(binds), xalT12Bump(counts, v), ((symbolp(rhs) && (!(rhs === null)) && (!(al_eq(rhs, true)))) ? mapPut(als, v, rhs) : als));
    }
  }
}

/** Counts one more lexical binding of a name; a name bound more than once never yields an alias. */
// local
/** @param {ReadonlyMap<unknown, bigint>} counts @param {unknown} v @returns {ReadonlyMap<unknown, bigint>} */
function xalT12Bump(counts, v) {
  if ((!(symbolp(v) && (!(v === null)) && (!(al_eq(v, true)))))) {
    return counts;
  } else {
    return mapPut(counts, v, al_wrap((1n + al_map_get_or(counts, v, 0n))));
  }
}

/**
 * Counts every symbol appearing in a binder region (a `bind` variable list, a lambda parameter
 * list or a `match` pattern), deliberately over-collecting so shadowing is never missed.
 */
// local
/** @param {unknown} e @param {ReadonlyMap<unknown, bigint>} counts @returns {ReadonlyMap<unknown, bigint>} */
function xalT12BumpAll(e, counts) {
  return xalT12BumpKeys(mapKeys(xalT12SymsLoop([e], new Map())), counts);
}

/** Folds a collected symbol set into the shadowing counts. */
// local
/** @param {unknown} ks @param {ReadonlyMap<unknown, bigint>} counts @returns {ReadonlyMap<unknown, bigint>} */
function xalT12BumpKeys(ks, counts) {
  if ((!pairp(ks))) {
    return counts;
  } else {
    return xalT12BumpKeys(tail(ks), xalT12Bump(counts, head(ks)));
  }
}

/**
 * Walks a body recording every lexically bound name and every single-binding `let` alias of a
 * bare symbol.  The constructor, `case` and call-site audits all read this, so a parameter whose
 * name is shadowed anywhere loses its meaning and an alias of a parameter gains it.
 */
// local
/** @param {readonly unknown[]} stk @param {ReadonlyMap<unknown, bigint>} counts @param {ReadonlyMap<unknown, unknown>} als @returns {[unknown, unknown]} */
function xalT12ScopeLoop(stk, counts, als) {
  if ((stk === null)) {
    return cons(counts, als);
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((!pairp(e))) {
      return xalT12ScopeLoop(rem, counts, als);
    } else if ((!al_truthy(xalProperListP(e)))) {
      return xalT12ScopeLoop(cons(head(e), cons(tail(e), rem)), counts, als);
    } else if ((symbolp(head(e)) &&
      (xalProperListLen(e) >= 2n) &&
      (al_eq(head(e), sym("let")) || al_eq(head(e), sym("let*")) || al_eq(head(e), sym("par-let"))) &&
      al_truthy(xalProperListP(head(tail(e)))))) {
      const r = xalT12LetBinders(head(tail(e)), counts, als);
      return xalT12ScopeLoop(xalRevAppend(tail(e), rem), head(r), tail(r));
    } else if ((symbolp(head(e)) &&
      (xalProperListLen(e) >= 2n) &&
      (al_eq(head(e), sym("bind")) || al_eq(head(e), sym("mv-let")) || al_eq(head(e), sym("lambda"))))) {
      return xalT12ScopeLoop(xalRevAppend(tail(tail(e)), rem), xalT12BumpAll(head(tail(e)), counts), als);
    } else if (al_truthy(xalT12MatchFormP(e))) {
      return xalT12ScopeLoop(xalRevAppend(tail(tail(e)), cons(head(tail(e)), rem)), xalT12BumpAll(xalT12MatchPats(tail(tail(e)), null), counts), als);
    } else {
      return xalT12ScopeLoop((pairp(head(e)) ? cons(head(e), xalRevAppend(tail(e), rem)) : xalRevAppend(tail(e), rem)), counts, als);
    }
  }
}

/** Collects every `match` clause pattern of one form, for the shadowing count. */
// local
/** @param {unknown} cls @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT12MatchPats(cls, acc) {
  if ((!pairp(cls))) {
    return reverse(acc);
  } else {
    const sr = xalSplitMatchClause(head(cls));
    return xalT12MatchPats(tail(cls), (al_truthy(al_at(sr, 0n)) ? cons(al_at(sr, 1n), acc) : acc));
  }
}

/** Scope summary of one function body. */
// local
/** @param {unknown} body @returns {[unknown, unknown]} */
function xalT12ScopeInfo(body) {
  return xalT12ScopeLoop([body], new Map(), new Map());
}

/**
 * Drops every shadowed name from an environment: inside the body that name no longer denotes the
 * parameter, so no fact about the parameter may be attached to it.
 */
// local
/** @param {unknown} ks @param {ReadonlyMap<unknown, unknown>} env @param {ReadonlyMap<unknown, bigint>} counts @returns {ReadonlyMap<unknown, unknown>} */
function xalT12DropShadowed(ks, env, counts) {
  if ((!pairp(ks))) {
    return env;
  } else {
    return xalT12DropShadowed(tail(ks), (counts.has(head(ks)) ? mapDel(env, head(ks)) : env), counts);
  }
}

/**
 * Extends an environment with the `let` aliases that resolve to an entry already in it, so a
 * `(let ((x m)) ...)` alias of a parameter is audited exactly as the parameter is.
 */
// local
/** @param {unknown} ks @param {ReadonlyMap<unknown, unknown>} env @param {ReadonlyMap<unknown, unknown>} als @param {ReadonlyMap<unknown, bigint>} counts @returns {ReadonlyMap<unknown, unknown>} */
function xalT12AddAliases(ks, env, als, counts) {
  if ((!pairp(ks))) {
    return env;
  } else {
    const k = head(ks);
    const src = (als.get(k) ?? null);
    return xalT12AddAliases(tail(ks), (
      ((al_map_get_or(counts, k, 0n) === 1n) && env.has(src))
        ? mapPut(env, k, (env.get(src) ?? null))
        : env
    ), als, counts);
  }
}

/** Applies shadowing and aliasing to one environment, repeated so a chain of aliases resolves. */
// local
/** @param {ReadonlyMap<unknown, unknown>} env @param {ReadonlyMap<unknown, bigint>} counts @param {ReadonlyMap<unknown, unknown>} als @param {bigint} n @returns {ReadonlyMap<unknown, unknown>} */
function xalT12ScopeEnv(env, counts, als, n) {
  const e0 = xalT12DropShadowed(mapKeys(counts), env, counts);
  return xalT12ScopeEnvLoop(e0, als, counts, n);
}

/** Iterates alias resolution to a fixed depth so `(let ((x m) (y x)) ...)` resolves `y` too. */
// local
/** @param {ReadonlyMap<unknown, unknown>} env @param {ReadonlyMap<unknown, unknown>} als @param {ReadonlyMap<unknown, bigint>} counts @param {bigint} n @returns {ReadonlyMap<unknown, unknown>} */
function xalT12ScopeEnvLoop(env, als, counts, n) {
  if ((n <= 0n)) {
    return env;
  } else {
    return xalT12ScopeEnvLoop(xalT12AddAliases(mapKeys(als), env, als, counts), als, counts, al_wrap((n - 1n)));
  }
}

/**
 * Names a refinement binder may not shadow: declared nominal `struct`/`data` names plus every
 * `data` variant name. Type aliases are per-declaration and do not block binders in sibling aliases.
 */
// local
/** @param {unknown} forms @param {ReadonlyMap<unknown, boolean>} acc @returns {ReadonlyMap<unknown, boolean>} */
function xalT12CollectBlocked(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    const hn = xalT12HeadName(f);
    if ((!((xalProperListLen(f) >= 2n) &&
      (al_equal(hn, "struct") || al_equal(hn, "defstruct") || al_equal(hn, "data"))))) {
      return xalT12CollectBlocked(tail(forms), acc);
    } else {
      const hdr = xalParseTypeHeader(head(tail(f)));
      const a1 = ((hdr === null) ? acc : mapPut(acc, al_at(hdr, 0n), true));
      return xalT12CollectBlocked(tail(forms), (al_equal(hn, "data") ? xalT12AddVariantNames(tail(tail(f)), a1) : a1));
    }
  }
}

/** Adds every `data` variant name to the blocked-binder set. */
// local
/** @param {unknown} vs @param {ReadonlyMap<unknown, boolean>} acc @returns {ReadonlyMap<unknown, boolean>} */
function xalT12AddVariantNames(vs, acc) {
  if ((!pairp(vs))) {
    return acc;
  } else {
    const v = head(vs);
    return xalT12AddVariantNames(tail(vs), ((symbolp(v) && (!(v === null)) && (!(al_eq(v, true)))) ? mapPut(acc, v, true) : ((pairp(v) && symbolp(head(v)) && (!(head(v) === null))) ? mapPut(acc, head(v), true) : acc)));
  }
}

/**
 * Walks one declaration for refinement shapes, checking binder hygiene and the predicate cap.
 * `self` is the enclosing alias name, the one name a binder is allowed to shadow.
 */
// local
/** @param {readonly unknown[]} stk @param {unknown} tmap @param {ReadonlyMap<unknown, boolean>} blocked @param {unknown} self @returns {(string | null)} */
function xalT12BinderScan(stk, tmap, blocked, self) {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((!pairp(e))) {
      return xalT12BinderScan(rem, tmap, blocked, self);
    } else if ((!al_truthy(xalProperListP(e)))) {
      return xalT12BinderScan(cons(head(e), cons(tail(e), rem)), tmap, blocked, self);
    } else if (al_truthy(xalT12RefineFormP(e, tmap))) {
      const msg = xalT12BinderScanOne(e, tmap, blocked, self);
      if ((msg === null)) {
        return xalT12BinderScan(rem, tmap, blocked, self);
      } else {
        return msg;
      }
    } else {
      return xalT12BinderScan(xalRevAppend(e, rem), tmap, blocked, self);
    }
  }
}

/** Hygiene and cap verdict for one refinement shape. */
// local
/** @param {unknown} e @param {unknown} tmap @param {ReadonlyMap<unknown, boolean>} blocked @param {unknown} self @returns {(string | null)} */
function xalT12BinderScanOne(e, tmap, blocked, self) {
  const hyg = xalT12BinderHygieneError(head(tail(e)), blocked, self);
  const cap = xalT12PredCapError(e);
  if ((hyg === null)) {
    return cap;
  } else {
    return hyg;
  }
}

/**
 * Checks every alias target and every struct or ADT field of the program for binder hygiene and
 * the shared predicate cap, before any rewriting happens.
 */
// local
/** @param {unknown} forms @param {unknown} tmap @param {ReadonlyMap<unknown, boolean>} blocked @returns {(string | null)} */
function xalT12CheckBinders(forms, tmap, blocked) {
  if ((!pairp(forms))) {
    return null;
  } else {
    const f = head(forms);
    const hn = xalT12HeadName(f);
    const self = (
      (al_equal(hn, "type") && (xalProperListLen(f) >= 3n) && symbolp(head(tail(f))))
        ? head(tail(f))
        : null
    );
    const msg = (
      ((!(self === null)) ||
        al_equal(hn, "struct") ||
        al_equal(hn, "defstruct") ||
        al_equal(hn, "data"))
        ? xalT12BinderScan([tail(tail(f))], tmap, blocked, self)
        : null
    );
    if ((msg === null)) {
      return xalT12CheckBinders(tail(forms), tmap, blocked);
    } else {
      return msg;
    }
  }
}

/**
 * Constructor, struct maker and `-with-` updater names whose arguments carry a Wave-T12 field obligation, keyed for
 * the Wave-T14-1 fail-closed scan of code the Lean model never extracts. Malformed declarations yield an empty set;
 * the main pass reports them.
 */
/** @param {unknown} forms @returns {ReadonlyMap<unknown, boolean>} */
function xalT12CtorRefNames(forms) {
  const tmap = xalT12AddAliasNames(forms, xalCollectTypeNamesLoop(forms, new Map()));
  const ar = xalT12CollectAliases(forms, tmap, new Map());
  if ((head(ar) === null)) {
    return new Map();
  } else {
    const d1 = xalT12PassDecls(forms, xalT21aWithNtrefs(forms, xalT12ForwardAliases(forms, tail(ar), 8n), tmap), tmap, null, new Map(), new Map());
    if ((head(d1) === null)) {
      return new Map();
    } else {
      return xalT12KeysSet(mapKeys(al_at(tail(d1), 2n)), new Map());
    }
  }
}

/** Folds a key list into a name set. */
// local
/** @param {readonly unknown[]} ks @param {ReadonlyMap<unknown, boolean>} acc @returns {ReadonlyMap<unknown, boolean>} */
function xalT12KeysSet(ks, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    return xalT12KeysSet(tail(ks), mapPut(acc, head(ks), true));
  }
}

