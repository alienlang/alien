// [Alien pure view (js) | 69 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Byte-wise `<` on two strings, used to canonicalize symbol-union member lists so
 * two spellings of one closed union produce the identical internal kind.
 */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} na @param {bigint} nb @returns {boolean} */
function xalT12StrLtLoop(a, b, i, na, nb) {
  if ((i >= na)) {
    return al_bool((nb > na));
  } else if ((i >= nb)) {
    return null;
  } else {
    const ca = al_at(a, i);
    const cb = al_at(b, i);
    if ((ca < cb)) {
      return true;
    } else if ((ca > cb)) {
      return null;
    } else {
      return xalT12StrLtLoop(a, b, al_wrap((i + 1n)), na, nb);
    }
  }
}

/** Total order on member names; `xal-t12-sort-strs` relies on it for a canonical kind. */
// local
/** @param {string} a @param {string} b @returns {boolean} */
function xalT12StrLtP(a, b) {
  return xalT12StrLtLoop(a, b, 0n, al_len(a), al_len(b));
}

/** Inserts one name into an already sorted list, keeping the ascending order. */
// local
/** @param {string} x @param {readonly string[]} xs @param {readonly string[]} acc @returns {readonly string[]} */
function xalT12InsertStr(x, xs, acc) {
  if ((xs === null)) {
    return xalRevAppend(acc, [x]);
  } else if (al_truthy(xalT12StrLtP(x, head(xs)))) {
    return xalRevAppend(acc, cons(x, xs));
  } else {
    return xalT12InsertStr(x, tail(xs), cons(head(xs), acc));
  }
}

/** Insertion-sorts member names; unions are tiny, so the quadratic cost is irrelevant. */
// local
/** @param {readonly string[]} xs @param {readonly string[]} acc @returns {readonly string[]} */
function xalT12SortStrs(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalT12SortStrs(tail(xs), xalT12InsertStr(head(xs), acc, null));
  }
}

/**
 * Reports the first name repeated in a sorted list, so a duplicate union arm is rejected
 * instead of being silently de-duplicated.
 */
// local
/** @param {readonly string[]} xs @returns {(string | null)} */
function xalT12SortedDup(xs) {
  if ((xs === null)) {
    return null;
  } else if ((tail(xs) === null)) {
    return null;
  } else if (al_equal(head(xs), head(tail(xs)))) {
    return head(xs);
  } else {
    return xalT12SortedDup(tail(xs));
  }
}

/** A singleton symbol literal names a REAL symbol: `'nil`, `'t` and an empty name are not types. */
// local
/** @param {unknown} s @returns {boolean} */
function xalT12SymOkP(s) {
  return (
    symbolp(s) &&
    (
      al_bool((!(s === null))) &&
      (al_bool((!(al_eq(s, true)))) && al_bool((al_len(al_str(s)) > 0n)))
    )
  );
}

/** Recognizes the reader form of `'x`, whatever the quoted datum turns out to be. */
// local
/** @param {unknown} ty @returns {boolean} */
function xalT12QuoteFormP(ty) {
  return (
    pairp(ty)
      ? (
        al_truthy(xalProperListP(ty))
          ? (al_bool((xalProperListLen(ty) === 2n)) && al_eq(head(ty), sym("quote")))
          : null
      )
      : null
  );
}

/**
 * Interned name of a valid singleton symbol literal type, or nil when the quoted datum is
 * not a real symbol (`'nil`, `'t`, `'(a b)`, `'"s"`, `'3` all yield nil).
 */
/** @param {unknown} ty @returns {(string | null)} */
function xalT12SymlitName(ty) {
  if ((al_truthy(xalT12QuoteFormP(ty)) && al_truthy(xalT12SymOkP(head(tail(ty)))))) {
    return al_str(head(tail(ty)));
  } else {
    return null;
  }
}

/**
 * Collects member names of a union whose arms are ALL singleton symbol literals;
 * nil as soon as one arm is an ordinary type, which marks the union as mixed, not closed.
 */
// local
/** @param {unknown} xs @param {readonly string[]} acc @returns {(readonly string[] | null)} */
function xalT12UnionNames(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((!pairp(xs))) {
    return null;
  } else {
    const nm = xalT12SymlitName(head(xs));
    if ((nm === null)) {
      return null;
    } else {
      return xalT12UnionNames(tail(xs), cons(nm, acc));
    }
  }
}

/** Is this type expression an `(or ...)` head, under any accepted spelling? */
// local
/** @param {unknown} ty @returns {boolean} */
function xalT12OrHeadP(ty) {
  return (
    pairp(ty)
      ? (
        al_truthy(xalProperListP(ty))
          ? (
            symbolp(head(ty)) &&
            (
              al_bool((!(head(ty) === null))) &&
              (al_bool((!(al_eq(head(ty), true)))) && al_equal(stringDowncase(al_str(head(ty))), "or"))
            )
          )
          : null
      )
      : null
  );
}

/**
 * Raw (unsorted, possibly duplicated) member names of a closed singleton symbol union,
 * covering both the one-member spelling `'ok` and `(or 'get 'post)`.
 */
// local
/** @param {unknown} ty @returns {(readonly string[] | null)} */
function xalT12RawSymset(ty) {
  const one = xalT12SymlitName(ty);
  if ((!(one === null))) {
    return [one];
  } else if (al_truthy(xalT12OrHeadP(ty))) {
    return xalT12UnionNames(tail(ty), null);
  } else {
    return null;
  }
}

/**
 * Drops repeated names from an already sorted list, so the canonical kind really is duplicate
 * free (the duplicate-preserving sort is what `xal-t12-symtype-error` needs to REPORT them).
 */
// local
/** @param {readonly string[]} xs @param {readonly string[]} acc @returns {readonly string[]} */
function xalT12DedupSorted(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(acc) && al_equal(head(xs), head(acc)))) {
    return xalT12DedupSorted(tail(xs), acc);
  } else {
    return xalT12DedupSorted(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Cross-tool parity caps from the shared SPEC: at most 512 arms in a closed symbol union and at
 * most 64 predicates in a refinement, so no tool can be driven past another's limit.
 */
/** @returns {bigint} */
function xalT12MaxUnionArms() {
  return 512n;
}

/** Predicate-count cap of one refinement, shared with `alien-verify` and `alien-opt`. */
/** @returns {bigint} */
function xalT12MaxPreds() {
  return 64n;
}

/**
 * Canonical internal kind `(symset "a" "b" ...)` of a closed singleton symbol union, with
 * members sorted and de-duplicated; nil for every other type expression (a mixed union
 * included, since only a closed union drives `case` exhaustiveness).
 */
/** @param {unknown} ty @returns {unknown} */
function xalT12SymsetKind(ty) {
  const raw = xalT12RawSymset(ty);
  if ((raw === null)) {
    return null;
  } else {
    return cons(sym("symset"), xalT12DedupSorted(xalT12SortStrs(raw, null), null));
  }
}

/** Does this internal kind descriptor carry a closed singleton symbol union? */
/** @param {unknown} k @returns {boolean} */
function xalT12SymsetKindP(k) {
  return (
    pairp(k)
      ? (al_truthy(xalProperListP(k)) ? (al_eq(head(k), sym("symset")) && pairp(tail(k))) : null)
      : null
  );
}

/** Member name list of a `(symset ...)` kind. */
/** @param {unknown} k @returns {readonly string[]} */
function xalT12SymsetMembers(k) {
  if (al_truthy(xalT12SymsetKindP(k))) {
    return tail(k);
  } else {
    return null;
  }
}

/** Is `x` one of the member names? Membership drives both `case` reachability and subkinding. */
/** @param {string} x @param {readonly string[]} xs @returns {boolean} */
function xalT12MemberP(x, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xalT12MemberP(x, tail(xs));
  }
}

/** `(symset A)` flows into `(symset B)` exactly when A is a subset of B; plain `sym` never does. */
/** @param {readonly string[]} a @param {readonly string[]} b @returns {boolean} */
function xalT12SymsetSubsetP(a, b) {
  if ((a === null)) {
    return true;
  } else if (al_truthy(xalT12MemberP(head(a), b))) {
    return xalT12SymsetSubsetP(tail(a), b);
  } else {
    return null;
  }
}

/**
 * Keeps a typed call site that passes a symbol literal (or a branch over several) to a
 * closed-symbol-union position on the typed lane instead of dropping the caller to the AVal
 * model. Every receiving position of a closed union carries its membership as a kernel-checked
 * obligation (a parameter as `_h_reqN`, a return or a constructor field as a `_spec` conjunct),
 * so a member argument is discharged and a non-member such as `'delete` is REFUTED by the Lean
 * kernel rather than silently skipped. Membership is deliberately not pre-filtered here: the
 * kernel, not this classifier, is what decides it.
 */
/** @param {unknown} actual @param {unknown} expected @returns {boolean} */
function xalT12SymsetFlowOkP(actual, expected) {
  return (al_truthy(xalT12SymsetKindP(actual)) ? xalT12SymsetKindP(expected) : null);
}

/**
 * Least upper bound of two closed-symbol-union kinds at a control-flow merge, so
 * `(if c 'get 'post)` is kinded `(symset "get" "post")` rather than failing to join two
 * one-member kinds; members stay sorted and de-duplicated to keep kinds comparable with `equal`.
 */
/** @param {unknown} a @param {unknown} b @returns {unknown} */
function xalT12SymsetJoin(a, b) {
  if ((!(al_truthy(xalT12SymsetKindP(a)) && al_truthy(xalT12SymsetKindP(b))))) {
    return null;
  } else {
    return cons(
      sym("symset"),
      xalT12DedupSorted(xalT12SortStrs(xalAppendFast(xalT12SymsetMembers(a), xalT12SymsetMembers(b)), null), null)
    );
  }
}

/**
 * Rejects the malformed singleton-symbol spellings with a precise message; nil when the type
 * expression is either a well-formed closed union or simply not a symbol-literal type at all.
 */
/** @param {unknown} ty @returns {(string | null)} */
function xalT12SymtypeError(ty) {
  if ((al_truthy(xalT12QuoteFormP(ty)) && (xalT12SymlitName(ty) === null))) {
    return ("Type error: singleton symbol literal type must quote a real symbol, not " + formatSexp(head(tail(ty))));
  } else if ((al_truthy(xalT12OrHeadP(ty)) && (xalProperListLen(tail(ty)) > xalT12MaxUnionArms()))) {
    return ("Type error: singleton symbol union exceeds the " + al_str(xalT12MaxUnionArms()) + " arm cap");
  } else if ((!al_truthy(xalT12OrHeadP(ty)))) {
    return null;
  } else if ((al_truthy(xalT12UnionHasNestedOrP(tail(ty))) && al_truthy(xalT12MentionsSymlitP(ty)))) {
    return ("Type error: nested union " + formatSexp(ty) + " may not carry singleton symbol literals; write one flat (or ...)");
  } else if ((!(xalT12UnionDupError(ty) === null))) {
    return xalT12UnionDupError(ty);
  } else {
    const raw = xalT12RawSymset(ty);
    if ((raw === null)) {
      return null;
    } else if ((xalProperListLen(raw) === 1n)) {
      return ("Type error: one-arm singleton symbol union " + formatSexp(ty) + " is not a union; write " + formatSexp(head(tail(ty))));
    } else {
      const dup = xalT12SortedDup(xalT12SortStrs(raw, null));
      if ((dup === null)) {
        return null;
      } else {
        return ("Type error: duplicate member '" + dup + " in singleton symbol union " + formatSexp(ty));
      }
    }
  }
}

/** Message naming a symbol-literal arm repeated in a union, whether or not the union is closed. */
// local
/** @param {unknown} ty @returns {(string | null)} */
function xalT12UnionDupError(ty) {
  const dup = xalT12SortedDup(xalT12SortStrs(xalT12UnionSymlits(tail(ty), null), null));
  if ((dup === null)) {
    return null;
  } else {
    return ("Type error: duplicate member '" + dup + " in singleton symbol union " + formatSexp(ty));
  }
}

/**
 * Member names of the singleton symbol arms of a union, ordinary type arms skipped.  A duplicate
 * among them is rejected whether or not the union is closed.
 */
// local
/** @param {unknown} xs @param {readonly string[]} acc @returns {readonly string[]} */
function xalT12UnionSymlits(xs, acc) {
  if ((!pairp(xs))) {
    return reverse(acc);
  } else {
    const nm = xalT12SymlitName(head(xs));
    return xalT12UnionSymlits(tail(xs), ((nm === null) ? acc : cons(nm, acc)));
  }
}

/**
 * Is one of this union's arms itself an `(or ...)`?  A nested union carrying symbol literals is
 * rejected rather than flattened, so both tools read one flat member list.
 */
// local
/** @param {unknown} xs @returns {boolean} */
function xalT12UnionHasNestedOrP(xs) {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT12OrHeadP(head(xs)))) {
    return true;
  } else {
    return xalT12UnionHasNestedOrP(tail(xs));
  }
}

/** Does a type expression mention a singleton symbol literal anywhere? */
// local
/** @param {unknown} ty @returns {boolean} */
function xalT12MentionsSymlitP(ty) {
  if ((!(xalT12SymlitName(ty) === null))) {
    return true;
  } else if ((!pairp(ty))) {
    return null;
  } else if ((!al_truthy(xalProperListP(ty)))) {
    return null;
  } else {
    return xalT12MentionsSymlitList(tail(ty));
  }
}

/** Scans a type-argument list for a singleton symbol literal. */
// local
/** @param {unknown} xs @returns {boolean} */
function xalT12MentionsSymlitList(xs) {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT12MentionsSymlitP(head(xs)))) {
    return true;
  } else {
    return xalT12MentionsSymlitList(tail(xs));
  }
}

/**
 * Does any nested position of a type expression hold a quoted symbol? A singleton symbol type
 * is only valid in parameter, return, field and alias-target position, so a nested one is rejected.
 */
/** @param {unknown} ty @param {boolean} topP @returns {boolean} */
function xalT12NestedSymlitP(ty, topP) {
  if (al_truthy(xalT12QuoteFormP(ty))) {
    return al_bool((!al_truthy(topP)));
  } else if ((!pairp(ty))) {
    return null;
  } else if ((!al_truthy(xalProperListP(ty)))) {
    return null;
  } else if ((al_truthy(topP) && al_truthy(xalT12OrHeadP(ty)))) {
    return xalT12NestedSymlitTopList(tail(ty));
  } else {
    return xalT12NestedSymlitList(tail(ty));
  }
}

/** Applies the nested-position test to union arms, which inherit the union's own position. */
/** @param {unknown} xs @returns {boolean} */
function xalT12NestedSymlitTopList(xs) {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT12NestedSymlitP(head(xs), true))) {
    return true;
  } else {
    return xalT12NestedSymlitTopList(tail(xs));
  }
}

/** Scans a type-argument list for a quoted symbol in a position nothing can discharge. */
/** @param {unknown} xs @returns {boolean} */
function xalT12NestedSymlitList(xs) {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT12NestedSymlitP(head(xs), null))) {
    return true;
  } else {
    return xalT12NestedSymlitList(tail(xs));
  }
}

/**
 * A binder must be a real symbol that is not a builtin type name.  It deliberately does NOT have
 * to differ from a declared type name: Alien folds symbol case, so `(type P (i64 p ...))` reads as
 * `(type p (i64 p ...))`, and there the binder SHADOWS the alias inside the predicate.  The base is
 * constrained separately by `xal-t12-atomic-base-p`, so nothing is confused by allowing this.
 */
// local
/** @param {unknown} b @param {unknown} tmap @returns {boolean} */
function xalT12BinderOkP(b, tmap) {
  return (
    symbolp(b) &&
    (
      al_bool((!(b === null))) &&
      (
        al_bool((!(al_eq(b, true)))) &&
        (
          al_bool((!(al_eq(b, sym("_"))))) &&
          (
            al_bool((al_len(al_str(b)) > 0n)) &&
            (al_bool((!al_truthy(xalKnownTypeSymP(b)))) && (true || al_bool((tmap === null))))
          )
        )
      )
    )
  );
}

/**
 * Binder hygiene: a refinement binder may not shadow a declared type, struct, ADT or variant name,
 * nor a builtin operation.  The alias's OWN name is the one exemption, because Alien folds symbol
 * case and module flattening qualifies a binder and its alias to the same symbol, so
 * `(type P (i64 p (>= p 1)))` is a legitimate shadow of the alias inside its own predicate.
 */
/** @param {unknown} b @param {ReadonlyMap<unknown, boolean>} blocked @param {unknown} self @returns {(string | null)} */
function xalT12BinderHygieneError(b, blocked, self) {
  if (((!(self === null)) && al_eq(b, self))) {
    return null;
  } else if (blocked.has(b)) {
    return ("Type error: refinement binder " + al_str(b) + " shadows a declared type, struct, ADT or variant name");
  } else if ((al_truthy(xalPureBuiltinP(b)) || al_truthy(xalImpureOpP(b)))) {
    return ("Type error: refinement binder " + al_str(b) + " shadows the builtin operation " + al_str(b));
  } else {
    return null;
  }
}

/** Reports a refinement that declares more predicates than the shared cross-tool cap allows. */
/** @param {unknown} ty @returns {(string | null)} */
function xalT12PredCapError(ty) {
  if ((xalProperListLen(tail(tail(ty))) <= xalT12MaxPreds())) {
    return null;
  } else {
    return ("Type error: refinement " + formatSexp(head(ty)) + " exceeds the " + al_str(xalT12MaxPreds()) + " predicate cap");
  }
}

/**
 * The builtin scalar bases an INLINE refinement may refine.  An inline refinement may not chain on
 * another refinement alias: `alien-verify` does not model that shape, so both tools require a named
 * `(type ...)` chain instead and reject the inline spelling fail closed.
 */
/** @param {unknown} b @returns {boolean} */
function xalT12BuiltinBaseP(b) {
  if ((!(symbolp(b) && (!(b === null)) && (!(al_eq(b, true)))))) {
    return null;
  } else {
    const s = stringDowncase(al_str(b));
    return (
      al_equal(s, "i64") ||
      (
        al_equal(s, "int") ||
        (
          al_equal(s, "integer") ||
          (
            al_equal(s, "fixnum") ||
            (
              al_equal(s, "f64") ||
              (
                al_equal(s, "float") ||
                (
                  al_equal(s, "bool") ||
                  (
                    al_equal(s, "boolean") ||
                    (
                      al_equal(s, "str") ||
                      (
                        al_equal(s, "string") ||
                        (al_equal(s, "sym") || (al_equal(s, "symbol") || (al_equal(s, "num") || al_equal(s, "number"))))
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
}

/**
 * A refinement base must name an ATOMIC type: a builtin scalar, or a declared 0-arity user type or
 * refinement alias.  Container and length-indexed heads are excluded, so `(i64-vec N)` and
 * `(map a (> a 1))` keep their ordinary readings instead of being parsed as refinements.
 */
// local
/** @param {unknown} b @param {unknown} tmap @returns {boolean} */
function xalT12AtomicBaseP(b, tmap) {
  if ((!(symbolp(b) && (!(b === null)) && (!(al_eq(b, true)))))) {
    return null;
  } else {
    const s = stringDowncase(al_str(b));
    return (
      al_equal(s, "i64")
        ? true
        : (
          al_equal(s, "int")
            ? true
            : (
              al_equal(s, "integer")
                ? true
                : (
                  al_equal(s, "fixnum")
                    ? true
                    : (
                      al_equal(s, "f64")
                        ? true
                        : (
                          al_equal(s, "float")
                            ? true
                            : (
                              al_equal(s, "bool")
                                ? true
                                : (
                                  al_equal(s, "boolean")
                                    ? true
                                    : (
                                      al_equal(s, "str")
                                        ? true
                                        : (
                                          al_equal(s, "string")
                                            ? true
                                            : (
                                              al_equal(s, "sym")
                                                ? true
                                                : (
                                                  al_equal(s, "symbol")
                                                    ? true
                                                    : (
                                                      al_equal(s, "num")
                                                        ? true
                                                        : (
                                                          al_equal(s, "number")
                                                            ? true
                                                            : (
                                                              (!al_truthy(xalKnownTypeSymP(b)))
                                                                ? ((!(tmap === null)) ? (tmap.has(b) ? xalTmapEntryIsZeroP(tmap.get(b)) : null) : null)
                                                                : null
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
}

/**
 * Recognizes the GRAMMAR-LOCKed refinement shape: a proper list of length >= 3 whose head is a
 * symbol naming a base type, whose second element is a fresh binder and whose remaining
 * elements are all pairs (pure boolean contract expressions over the binder).
 */
/** @param {unknown} ty @param {unknown} tmap @returns {boolean} */
function xalT12RefineFormP(ty, tmap) {
  return (
    pairp(ty)
      ? (
        al_truthy(xalProperListP(ty))
          ? (
            (xalProperListLen(ty) >= 3n)
              ? (
                al_truthy(xalT12AtomicBaseP(head(ty), tmap))
                  ? (al_truthy(xalT12BinderOkP(head(tail(ty)), tmap)) ? xalT12AllPairsP(tail(tail(ty))) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Every predicate of a refinement must be a compound form; a bare symbol or literal is not one. */
/** @param {unknown} xs @returns {boolean} */
function xalT12AllPairsP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((!pairp(xs))) {
    return null;
  } else if ((!pairp(head(xs)))) {
    return null;
  } else {
    return xalT12AllPairsP(tail(xs));
  }
}

/**
 * Flags the length-2 spelling `(i64 p)`, which carries no predicate and is therefore rejected
 * rather than silently treated as an ordinary alias with a stray binder.
 */
/** @param {unknown} ty @param {unknown} tmap @returns {boolean} */
function xalT12RefineZeroPredP(ty, tmap) {
  return (
    pairp(ty)
      ? (
        al_truthy(xalProperListP(ty))
          ? (
            (xalProperListLen(ty) === 2n)
              ? (al_truthy(xalT12AtomicBaseP(head(ty), tmap)) ? xalT12BinderOkP(head(tail(ty)), tmap) : null)
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Collects every symbol occurring anywhere in a form, used to build the parameter and
 * lexically-bound name sets the pass compares against.
 */
/** @param {readonly unknown[]} work @param {ReadonlyMap<unknown, boolean>} acc @returns {ReadonlyMap<unknown, boolean>} */
function xalT12SymsLoop(work, acc) {
  if ((work === null)) {
    return acc;
  } else {
    const e = head(work);
    const rem = tail(work);
    if ((symbolp(e) && (!(e === null)) && (!(al_eq(e, true))))) {
      return xalT12SymsLoop(rem, mapPut(acc, e, true));
    } else if (pairp(e)) {
      return xalT12SymsLoop(cons(head(e), cons(tail(e), rem)), acc);
    } else {
      return xalT12SymsLoop(rem, acc);
    }
  }
}

/**
 * Is every value position of a refinement predicate either the binder itself or a literal?  A
 * predicate that mentions ANY other name is REJECTED: substituting the subject for the binder
 * would otherwise capture that name at the use site and yield a vacuous hypothesis such as
 * `x < x`, from which the kernel proves anything.  Operator heads are not value positions.
 */
/** @param {unknown} e @param {unknown} binder @returns {boolean} */
function xalT12PredClosedP(e, binder) {
  if (al_truthy(xalT12QuoteFormP(e))) {
    return true;
  } else if ((symbolp(e) && (!(e === null)) && (!(al_eq(e, true))))) {
    return al_eq(e, binder);
  } else if ((!pairp(e))) {
    return true;
  } else if ((!al_truthy(xalProperListP(e)))) {
    return null;
  } else if ((symbolp(head(e)) && (!(head(e) === null)) && (!(al_eq(head(e), true))))) {
    return xalT12PredClosedList(tail(e), binder);
  } else {
    return null;
  }
}

/** Applies the closed-predicate test across an argument or predicate list. */
/** @param {unknown} xs @param {unknown} binder @returns {boolean} */
function xalT12PredClosedList(xs, binder) {
  if ((!pairp(xs))) {
    return true;
  } else if (al_truthy(xalT12PredClosedP(head(xs), binder))) {
    return xalT12PredClosedList(tail(xs), binder);
  } else {
    return null;
  }
}

/**
 * Reports the refinement whose predicates are not closed over their own binder, naming the
 * offending type so the author can see which predicate leaks a free name.
 */
/** @param {unknown} ty @returns {(string | null)} */
function xalT12RefineOpenError(ty) {
  if (al_truthy(xalT12PredClosedList(tail(tail(ty)), head(tail(ty))))) {
    return null;
  } else {
    return ("Type error: refinement predicate in " + formatSexp(ty) + " mentions a name other than its " + "binder " + al_str(head(tail(ty))) + "; a refinement predicate must be closed over its binder");
  }
}

/**
 * Rewrites every occurrence of the refinement binder to the concrete subject expression.
 * Quoted data is rewritten too only when it is not a `quote` form, so `'p` keeps its meaning.
 */
/** @param {unknown} e @param {unknown} from @param {unknown} to_2 @returns {unknown} */
function xalT12Subst(e, from, to_2) {
  if (al_eq(e, from)) {
    return to_2;
  } else if (al_truthy(xalT12QuoteFormP(e))) {
    return e;
  } else if (pairp(e)) {
    return cons(xalT12Subst(head(e), from, to_2), xalT12Subst(tail(e), from, to_2));
  } else {
    return e;
  }
}

/** Substitutes the binder across a whole predicate list. */
/** @param {unknown} xs @param {unknown} from @param {unknown} to_2 @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT12SubstList(xs, from, to_2, acc) {
  if ((!pairp(xs))) {
    return reverse(acc);
  } else {
    return xalT12SubstList(tail(xs), from, to_2, cons(xalT12Subst(head(xs), from, to_2), acc));
  }
}

/**
 * Folds a predicate list into one contract expression: a single predicate stays as written and
 * several become the implicit conjunction the grammar lock prescribes.
 */
/** @param {unknown} preds @returns {unknown} */
function xalT12Conj(preds) {
  if ((!pairp(preds))) {
    return null;
  } else if ((tail(preds) === null)) {
    return head(preds);
  } else {
    return cons(sym("and"), preds);
  }
}

/**
 * The six Wave-T9B length-indexed families and nothing else: `(vec T N)` plus the five packed
 * lanes.  Returns the canonical family name for a type head, or nil.
 */
/** @param {unknown} hd @returns {(string | null)} */
function xalT12VecFamily(hd) {
  if ((!symbolp(hd))) {
    return null;
  } else {
    const s = xalUnbangTypeStr(hd);
    if ((al_equal(s, "vec") || al_equal(s, "vector"))) {
      return "vec";
    } else if (al_equal(s, "i64-vec")) {
      return "i64-vec";
    } else if (al_equal(s, "i32-vec")) {
      return "i32-vec";
    } else if (al_equal(s, "u8-vec")) {
      return "u8-vec";
    } else if (al_equal(s, "f32-vec")) {
      return "f32-vec";
    } else if (al_equal(s, "f64-vec")) {
      return "f64-vec";
    } else {
      return null;
    }
  }
}

/**
 * Length operator the verifier MODELS for a family; nil for the two float lanes, whose length
 * is unmodelled and therefore contributes neither an assumption nor an obligation.
 */
/** @param {string} fam @returns {(string | null)} */
function xalT12FamilyLenop(fam) {
  if (al_equal(fam, "vec")) {
    return sym("vec-len");
  } else if (al_equal(fam, "i64-vec")) {
    return sym("i64-vec-len");
  } else if (al_equal(fam, "i32-vec")) {
    return sym("i32-vec-len");
  } else if (al_equal(fam, "u8-vec")) {
    return sym("u8-vec-len");
  } else {
    return null;
  }
}

/**
 * Index position of the length slot for a family: `(vec T N)` carries it second, the packed
 * lanes first.  Returns -1 when the arity does not match a length-indexed spelling.
 */
// local
/** @param {string} fam @param {bigint} nargs @returns {bigint} */
function xalT12LenSlot(fam, nargs) {
  if ((al_equal(fam, "vec") && (nargs === 2n))) {
    return 1n;
  } else if (((!(al_equal(fam, "vec"))) && (nargs === 1n))) {
    return 0n;
  } else {
    return -1n;
  }
}

/**
 * Splits a top-level length-indexed vector type into `(family . length-expression)`, or nil when
 * the type is not one of the six families applied with a length slot.
 */
/** @param {unknown} ty @returns {unknown} */
function xalT12VecTypeParts(ty) {
  if ((!(pairp(ty) && al_truthy(xalProperListP(ty)) && symbolp(head(ty))))) {
    return null;
  } else {
    const fam = xalT12VecFamily(head(ty));
    const args = tail(ty);
    const n = xalProperListLen(args);
    if ((fam === null)) {
      return null;
    } else {
      const slot = xalT12LenSlot(fam, n);
      if ((slot < 0n)) {
        return null;
      } else {
        return cons(fam, nth(slot, args));
      }
    }
  }
}

/** The element type of a `(vec T N)`, needed to reject `N` used as length AND element variable. */
/** @param {unknown} ty @returns {unknown} */
function xalT12VecElemType(ty) {
  if ((pairp(ty) &&
    al_truthy(xalProperListP(ty)) &&
    symbolp(head(ty)) &&
    al_equal(xalT12VecFamily(head(ty)), "vec") &&
    (xalProperListLen(tail(ty)) === 2n))) {
    return head(tail(ty));
  } else {
    return null;
  }
}

/**
 * Length variable carried at the top level of a type, when that symbol is bound by the enclosing
 * generic header.  A literal length, an unbound symbol and a non-vector type all yield nil.
 */
/** @param {unknown} ty @param {unknown} tparams @returns {(string | null)} */
function xalT12TypeLenvar(ty, tparams) {
  const parts = xalT12VecTypeParts(ty);
  if ((parts === null)) {
    return null;
  } else {
    const lv = tail(parts);
    if ((symbolp(lv) && (!(lv === null)) && (!(al_eq(lv, true))) && (!(member(lv, tparams) === null)))) {
      return lv;
    } else {
      return null;
    }
  }
}

/**
 * A length slot holding a symbol the enclosing header does NOT bind is a free length variable and
 * must be rejected fail closed rather than read as an element type or ignored.
 */
/** @param {unknown} ty @param {unknown} tparams @returns {(string | null)} */
function xalT12FreeLenvar(ty, tparams) {
  const parts = xalT12VecTypeParts(ty);
  if ((parts === null)) {
    return null;
  } else {
    const lv = tail(parts);
    if ((symbolp(lv) &&
      (!(lv === null)) &&
      (!(al_eq(lv, true))) &&
      (!(al_eq(lv, sym("_")))) &&
      (member(lv, tparams) === null) &&
      (xalVecLenLitP(lv) === null))) {
      return lv;
    } else {
      return null;
    }
  }
}

/**
 * Type arguments of a length-indexed type with its LENGTH slot removed, so a length variable can
 * be looked for in every other position of the same type.
 */
// local
/** @param {unknown} ty @param {bigint} idx @param {bigint} slot @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalT12VecNonlenArgs(ty, idx, slot, acc) {
  if ((!pairp(ty))) {
    return reverse(acc);
  } else {
    return xalT12VecNonlenArgs(tail(ty), al_wrap((idx + 1n)), slot, ((idx === slot) ? acc : cons(head(ty), acc)));
  }
}

/**
 * Does a type mention `lv` anywhere OTHER than in its own top-level length slot?  A header
 * parameter is either a length variable or an element type variable, never both, so any such
 * mention is a clash and is rejected fail closed.
 */
/** @param {unknown} ty @param {unknown} lv @returns {boolean} */
function xalT12TyNonlenMentionsP(ty, lv) {
  if (al_eq(ty, lv)) {
    return true;
  } else if ((!pairp(ty))) {
    return null;
  } else if ((!al_truthy(xalProperListP(ty)))) {
    return null;
  } else {
    const parts = xalT12VecTypeParts(ty);
    if ((parts === null)) {
      return xalT12TyNonlenList(tail(ty), lv);
    } else {
      return xalT12TyNonlenList(xalT12VecNonlenArgs(tail(ty), 0n, xalT12LenSlotOf(ty), null), lv);
    }
  }
}

/** Scans a type-argument list for a non-length mention of a length variable. */
/** @param {unknown} xs @param {unknown} lv @returns {boolean} */
function xalT12TyNonlenList(xs, lv) {
  if ((!pairp(xs))) {
    return null;
  } else if (al_truthy(xalT12TyNonlenMentionsP(head(xs), lv))) {
    return true;
  } else {
    return xalT12TyNonlenList(tail(xs), lv);
  }
}

/** Argument index of the length slot of a length-indexed type (`-1` when it has none). */
/** @param {unknown} ty @returns {bigint} */
function xalT12LenSlotOf(ty) {
  if ((!(pairp(ty) && al_truthy(xalProperListP(ty)) && symbolp(head(ty))))) {
    return -1n;
  } else {
    const fam = xalT12VecFamily(head(ty));
    if ((fam === null)) {
      return -1n;
    } else {
      return xalT12LenSlot(fam, xalProperListLen(tail(ty)));
    }
  }
}

/**
 * Builds the modelled length term `(<lenop> subject)` for a length-indexed type, or nil on an
 * unmodelled float lane.
 */
/** @param {unknown} ty @param {unknown} subject @returns {unknown} */
function xalT12LenTerm(ty, subject) {
  const parts = xalT12VecTypeParts(ty);
  if ((parts === null)) {
    return null;
  } else {
    const op = xalT12FamilyLenop(head(parts));
    if ((op === null)) {
      return null;
    } else {
      return [op, subject];
    }
  }
}

/**
 * Could this length slot hold a symbolic length variable? Used where the enclosing header is not
 * available; the signature audit still rejects a symbol the header does not bind.
 */
/** @param {unknown} n @returns {boolean} */
function xalT12LenSymP(n) {
  return (
    symbolp(n) &&
    (
      al_bool((!(n === null))) &&
      (
        al_bool((!(al_eq(n, true)))) &&
        (al_bool((!(al_eq(n, sym("_"))))) && al_bool((!al_truthy(xalKnownTypeSymP(n)))))
      )
    )
  );
}

/**
 * Accepts a length slot that is either a literal within the existing cap or a symbol the type
 * environment binds as a 0-arity parameter, so a genuinely free symbol stays rejected.
 */
/** @param {unknown} n @param {unknown} tmap @returns {boolean} */
function xalT12VlenSlotOkP(n, tmap) {
  return (
    (!(xalVecLenLitP(n) === null))
      ? true
      : (
        al_truthy(xalT12LenSymP(n))
          ? ((!(tmap === null)) ? (tmap.has(n) ? xalTmapEntryIsZeroP(tmap.get(n)) : null) : null)
          : null
      )
  );
}

/**
 * Is this internal kind a symbol-valued one? Both plain `sym` and a closed `(symset ...)` are
 * `AVal` in Lean, so equality between them is ordinary AVal equality.
 */
/** @param {unknown} k @returns {boolean} */
function xalT12SymishP(k) {
  return (al_eq(k, sym("sym")) ? true : xalT12SymsetKindP(k));
}

/**
 * Are two operand kinds admissible for `eq` / `equal` as symbol values? `AVal` has decidable
 * equality in the prelude and the runtime compares interned symbols by value, so the model agrees.
 */
/** @param {unknown} a @param {unknown} b @returns {boolean} */
function xalT12SymCmpOkP(a, b) {
  return (al_truthy(xalT12SymishP(a)) ? xalT12SymishP(b) : null);
}

/**
 * Every bare-symbol key of one `case` arm, or nil when the arm carries a key the closed-union
 * translation cannot turn into an `AVal.sym` test.
 */
// local
/** @param {unknown} ks @param {readonly string[]} acc @returns {(readonly string[] | null)} */
function xalT12ArmKeyNames(ks, acc) {
  if ((!pairp(ks))) {
    return reverse(acc);
  } else if (al_truthy(xalT12SymOkP(head(ks)))) {
    return xalT12ArmKeyNames(tail(ks), cons(al_str(head(ks)), acc));
  } else {
    return null;
  }
}

/**
 * Accumulates the member names an arm list covers; nil as soon as an arm is a catch-all or carries
 * a key that is not a bare symbol, since neither case needs the last-arm rewrite.
 */
// local
/** @param {unknown} cls @param {ReadonlyMap<string, boolean>} acc @returns {(ReadonlyMap<string, boolean> | null)} */
function xalT12CoverLoop(cls, acc) {
  if ((!pairp(cls))) {
    return acc;
  } else {
    const cl = head(cls);
    if ((!(pairp(cl) && pairp(tail(cl))))) {
      return null;
    } else if ((al_eq(head(cl), true) || al_eq(head(cl), sym("else")))) {
      return null;
    } else {
      const keys = head(cl);
      const nms = xalT12ArmKeyNames(((pairp(keys) && al_truthy(xalProperListP(keys))) ? keys : [keys]), null);
      if ((nms === null)) {
        return null;
      } else {
        return xalT12CoverLoop(tail(cls), xalT12PutNames(nms, acc));
      }
    }
  }
}

/** Adds a list of covered member names to the coverage set. */
// local
/** @param {readonly string[]} nms @param {ReadonlyMap<string, boolean>} acc @returns {ReadonlyMap<string, boolean>} */
function xalT12PutNames(nms, acc) {
  if ((nms === null)) {
    return acc;
  } else {
    return xalT12PutNames(tail(nms), mapPut(acc, head(nms), true));
  }
}

/** Is every member of the closed union covered by the accumulated arm keys? */
// local
/** @param {readonly string[]} members @param {ReadonlyMap<string, boolean>} seen @returns {boolean} */
function xalT12CoversAllP(members, seen) {
  if ((members === null)) {
    return true;
  } else if (seen.has(head(members))) {
    return xalT12CoversAllP(tail(members), seen);
  } else {
    return null;
  }
}

/** Replaces the key list of the final clause with `else`. */
// local
/** @param {unknown} cls @param {readonly unknown[]} acc @returns {unknown} */
function xalT12LastAsElse(cls, acc) {
  if ((!pairp(cls))) {
    return reverse(acc);
  } else if ((tail(cls) === null)) {
    return xalRevAppend(acc, [cons(sym("else"), tail(head(cls)))]);
  } else {
    return xalT12LastAsElse(tail(cls), cons(head(cls), acc));
  }
}

/** Drops one member name from a sorted singleton-symbol member list, used by false-branch `(eq x 's)` narrowing. */
/** @param {string} nm @param {readonly string[]} xs @param {readonly string[]} acc @returns {readonly string[]} */
function xalT12DropMember(nm, xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if (al_equal(head(xs), nm)) {
    return xalT12DropMember(nm, tail(xs), acc);
  } else {
    return xalT12DropMember(nm, tail(xs), cons(head(xs), acc));
  }
}

/** Narrows a `(symset ...)` or `sym` variable in `vt` under an `(eq x 's)` / `(equal 's x)` test and polarity. */
/** @param {unknown} a @param {unknown} b @param {boolean} truth @param {ReadonlyMap<unknown, unknown>} vt @returns {ReadonlyMap<unknown, unknown>} */
function xalT12VtNarrowSymEq(a, b, truth, vt) {
  const an = xalT12SymlitName(a);
  const bn = xalT12SymlitName(b);
  const v = ((symbolp(a) && (!(bn === null))) ? a : ((symbolp(b) && (!(an === null))) ? b : null));
  const nm = ((an === null) ? bn : an);
  if (((v === null) || (nm === null) || (!vt.has(v)))) {
    return vt;
  } else {
    const k = vt.get(v);
    if (al_truthy(xalT12SymsetKindP(k))) {
      const ms = xalT12SymsetMembers(k);
      if (al_truthy(truth)) {
        if (al_truthy(xalT12MemberP(nm, ms))) {
          return mapPut(vt, v, [sym("symset"), nm]);
        } else {
          return vt;
        }
      } else {
        const rest = xalT12DropMember(nm, ms, null);
        if ((rest === null)) {
          return vt;
        } else {
          return mapPut(vt, v, cons(sym("symset"), rest));
        }
      }
    } else if ((al_truthy(truth) && al_eq(k, sym("sym")))) {
      return mapPut(vt, v, [sym("symset"), nm]);
    } else {
      return vt;
    }
  }
}

/**
 * Turns the LAST arm of a `case` that is exhaustive over a closed singleton symbol union into the
 * final `else` branch.  Sound only because the audit pass statically enforces exhaustiveness and
 * the entry membership disjunction is a hypothesis on every theorem about the definition; the
 * clause list is returned unchanged whenever either condition is not met, which fails closed.
 */
/** @param {unknown} clauses @param {unknown} sk @returns {unknown} */
function xalT12CaseExhaustiveElse(clauses, sk) {
  if ((!al_truthy(xalT12SymsetKindP(sk)))) {
    return clauses;
  } else {
    const seen = xalT12CoverLoop(clauses, new Map());
    if (((!(seen === null)) && al_truthy(xalT12CoversAllP(xalT12SymsetMembers(sk), seen)))) {
      return xalT12LastAsElse(clauses, null);
    } else {
      return clauses;
    }
  }
}

