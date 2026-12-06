# [Alien pure view (python) | 69 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Byte-wise `<` on two strings, used to canonicalize symbol-union member lists so
# two spellings of one closed union produce the identical internal kind.
# local
def xal_t12_str_lt_loop(a: str, b: str, i: int, na: int, nb: int) -> bool:
    if (i >= na):
        return al_bool((nb > na))
    elif (i >= nb):
        return None
    else:
        ca = al_at(a, i)
        cb = al_at(b, i)
        if (ca < cb):
            return True
        elif (ca > cb):
            return None
        else:
            return xal_t12_str_lt_loop(a, b, al_wrap((i + 1)), na, nb)

# Total order on member names; `xal-t12-sort-strs` relies on it for a canonical kind.
# local
def xal_t12_str_lt_p(a: str, b: str) -> bool:
    return xal_t12_str_lt_loop(a, b, 0, al_len(a), al_len(b))

# Inserts one name into an already sorted list, keeping the ascending order.
# local
def xal_t12_insert_str(x: str, xs: list[str], acc: list[str]) -> list[str]:
    if (xs is None):
        return xal_rev_append(acc, [x])
    elif al_truthy(xal_t12_str_lt_p(x, head(xs))):
        return xal_rev_append(acc, cons(x, xs))
    else:
        return xal_t12_insert_str(x, tail(xs), cons(head(xs), acc))

# Insertion-sorts member names; unions are tiny, so the quadratic cost is irrelevant.
# local
def xal_t12_sort_strs(xs: list[str], acc: list[str]) -> list[str]:
    if (xs is None):
        return acc
    else:
        return xal_t12_sort_strs(tail(xs), xal_t12_insert_str(head(xs), acc, None))

# Reports the first name repeated in a sorted list, so a duplicate union arm is rejected
# instead of being silently de-duplicated.
# local
def xal_t12_sorted_dup(xs: list[str]) -> str | None:
    if (xs is None):
        return None
    elif (tail(xs) is None):
        return None
    elif al_equal(head(xs), head(tail(xs))):
        return head(xs)
    else:
        return xal_t12_sorted_dup(tail(xs))

# A singleton symbol literal names a REAL symbol: `'nil`, `'t` and an empty name are not types.
# local
def xal_t12_sym_ok_p(s: Any) -> bool:
    return (
        symbolp(s) and
        (
            al_bool((not (s is None))) and
            (al_bool((not al_eq(s, True))) and al_bool((al_len(str(s)) > 0)))
        )
    )

# Recognizes the reader form of `'x`, whatever the quoted datum turns out to be.
# local
def xal_t12_quote_form_p(ty: Any) -> bool:
    return (
        (
            (al_bool(al_num_eq(xal_proper_list_len(ty), 2)) and al_eq(head(ty), sym("quote")))
            if al_truthy(xal_proper_list_p(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Interned name of a valid singleton symbol literal type, or nil when the quoted datum is
# not a real symbol (`'nil`, `'t`, `'(a b)`, `'"s"`, `'3` all yield nil).
def xal_t12_symlit_name(ty: Any) -> str | None:
    if (al_truthy(xal_t12_quote_form_p(ty)) and al_truthy(xal_t12_sym_ok_p(head(tail(ty))))):
        return str(head(tail(ty)))
    else:
        return None

# Collects member names of a union whose arms are ALL singleton symbol literals;
# nil as soon as one arm is an ordinary type, which marks the union as mixed, not closed.
# local
def xal_t12_union_names(xs: Any, acc: list[str]) -> list[str] | None:
    if (xs is None):
        return reverse(acc)
    elif (not pairp(xs)):
        return None
    else:
        nm = xal_t12_symlit_name(head(xs))
        if (nm is None):
            return None
        else:
            return xal_t12_union_names(tail(xs), cons(nm, acc))

# Is this type expression an `(or ...)` head, under any accepted spelling?
# local
def xal_t12_or_head_p(ty: Any) -> bool:
    return (
        (
            (
                symbolp(head(ty)) and
                (
                    al_bool((not (head(ty) is None))) and
                    (al_bool((not al_eq(head(ty), True))) and al_equal(string_downcase(str(head(ty))), "or"))
                )
            )
            if al_truthy(xal_proper_list_p(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Raw (unsorted, possibly duplicated) member names of a closed singleton symbol union,
# covering both the one-member spelling `'ok` and `(or 'get 'post)`.
# local
def xal_t12_raw_symset(ty: Any) -> list[str] | None:
    one = xal_t12_symlit_name(ty)
    if (not (one is None)):
        return [one]
    elif al_truthy(xal_t12_or_head_p(ty)):
        return xal_t12_union_names(tail(ty), None)
    else:
        return None

# Drops repeated names from an already sorted list, so the canonical kind really is duplicate
# free (the duplicate-preserving sort is what `xal-t12-symtype-error` needs to REPORT them).
# local
def xal_t12_dedup_sorted(xs: list[str], acc: list[str]) -> list[str]:
    if (xs is None):
        return reverse(acc)
    elif (pairp(acc) and al_equal(head(xs), head(acc))):
        return xal_t12_dedup_sorted(tail(xs), acc)
    else:
        return xal_t12_dedup_sorted(tail(xs), cons(head(xs), acc))

# Cross-tool parity caps from the shared SPEC: at most 512 arms in a closed symbol union and at
# most 64 predicates in a refinement, so no tool can be driven past another's limit.
def xal_t12_max_union_arms() -> int:
    return 512

# Predicate-count cap of one refinement, shared with `alien-verify` and `alien-opt`.
def xal_t12_max_preds() -> int:
    return 64

# Canonical internal kind `(symset "a" "b" ...)` of a closed singleton symbol union, with
# members sorted and de-duplicated; nil for every other type expression (a mixed union
# included, since only a closed union drives `case` exhaustiveness).
def xal_t12_symset_kind(ty: Any) -> Any:
    raw = xal_t12_raw_symset(ty)
    if (raw is None):
        return None
    else:
        return cons(sym("symset"), xal_t12_dedup_sorted(xal_t12_sort_strs(raw, None), None))

# Does this internal kind descriptor carry a closed singleton symbol union?
def xal_t12_symset_kind_p(k: Any) -> bool:
    return (
        (
            (al_eq(head(k), sym("symset")) and pairp(tail(k)))
            if al_truthy(xal_proper_list_p(k))
            else None
        )
        if pairp(k)
        else None
    )

# Member name list of a `(symset ...)` kind.
def xal_t12_symset_members(k: Any) -> list[str]:
    if al_truthy(xal_t12_symset_kind_p(k)):
        return tail(k)
    else:
        return None

# Is `x` one of the member names? Membership drives both `case` reachability and subkinding.
def xal_t12_member_p(x: str, xs: list[str]) -> bool:
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xal_t12_member_p(x, tail(xs))

# `(symset A)` flows into `(symset B)` exactly when A is a subset of B; plain `sym` never does.
def xal_t12_symset_subset_p(a: list[str], b: list[str]) -> bool:
    if (a is None):
        return True
    elif al_truthy(xal_t12_member_p(head(a), b)):
        return xal_t12_symset_subset_p(tail(a), b)
    else:
        return None

# Keeps a typed call site that passes a symbol literal (or a branch over several) to a
# closed-symbol-union position on the typed lane instead of dropping the caller to the AVal
# model. Every receiving position of a closed union carries its membership as a kernel-checked
# obligation (a parameter as `_h_reqN`, a return or a constructor field as a `_spec` conjunct),
# so a member argument is discharged and a non-member such as `'delete` is REFUTED by the Lean
# kernel rather than silently skipped. Membership is deliberately not pre-filtered here: the
# kernel, not this classifier, is what decides it.
def xal_t12_symset_flow_ok_p(actual: Any, expected: Any) -> bool:
    return (xal_t12_symset_kind_p(expected) if al_truthy(xal_t12_symset_kind_p(actual)) else None)

# Least upper bound of two closed-symbol-union kinds at a control-flow merge, so
# `(if c 'get 'post)` is kinded `(symset "get" "post")` rather than failing to join two
# one-member kinds; members stay sorted and de-duplicated to keep kinds comparable with `equal`.
def xal_t12_symset_join(a: Any, b: Any) -> Any:
    if (not (al_truthy(xal_t12_symset_kind_p(a)) and al_truthy(xal_t12_symset_kind_p(b)))):
        return None
    else:
        return cons(
            sym("symset"),
            xal_t12_dedup_sorted(xal_t12_sort_strs(xal_append_fast(xal_t12_symset_members(a), xal_t12_symset_members(b)), None), None)
        )

# Rejects the malformed singleton-symbol spellings with a precise message; nil when the type
# expression is either a well-formed closed union or simply not a symbol-literal type at all.
def xal_t12_symtype_error(ty: Any) -> str | None:
    if (al_truthy(xal_t12_quote_form_p(ty)) and (xal_t12_symlit_name(ty) is None)):
        return ("Type error: singleton symbol literal type must quote a real symbol, not " + format_sexp(head(tail(ty))))
    elif (al_truthy(xal_t12_or_head_p(ty)) and
        (xal_proper_list_len(tail(ty)) > xal_t12_max_union_arms())):
        return ("Type error: singleton symbol union exceeds the " + str(xal_t12_max_union_arms()) + " arm cap")
    elif (not al_truthy(xal_t12_or_head_p(ty))):
        return None
    elif (al_truthy(xal_t12_union_has_nested_or_p(tail(ty))) and
        al_truthy(xal_t12_mentions_symlit_p(ty))):
        return ("Type error: nested union " + format_sexp(ty) + " may not carry singleton symbol literals; write one flat (or ...)")
    elif (not (xal_t12_union_dup_error(ty) is None)):
        return xal_t12_union_dup_error(ty)
    else:
        raw = xal_t12_raw_symset(ty)
        if (raw is None):
            return None
        elif al_num_eq(xal_proper_list_len(raw), 1):
            return ("Type error: one-arm singleton symbol union " + format_sexp(ty) + " is not a union; write " + format_sexp(head(tail(ty))))
        else:
            dup = xal_t12_sorted_dup(xal_t12_sort_strs(raw, None))
            if (dup is None):
                return None
            else:
                return ("Type error: duplicate member '" + dup + " in singleton symbol union " + format_sexp(ty))

# Message naming a symbol-literal arm repeated in a union, whether or not the union is closed.
# local
def xal_t12_union_dup_error(ty: Any) -> str | None:
    dup = xal_t12_sorted_dup(xal_t12_sort_strs(xal_t12_union_symlits(tail(ty), None), None))
    if (dup is None):
        return None
    else:
        return ("Type error: duplicate member '" + dup + " in singleton symbol union " + format_sexp(ty))

# Member names of the singleton symbol arms of a union, ordinary type arms skipped.  A duplicate
# among them is rejected whether or not the union is closed.
# local
def xal_t12_union_symlits(xs: Any, acc: list[str]) -> list[str]:
    if (not pairp(xs)):
        return reverse(acc)
    else:
        nm = xal_t12_symlit_name(head(xs))
        return xal_t12_union_symlits(tail(xs), (acc if (nm is None) else cons(nm, acc)))

# Is one of this union's arms itself an `(or ...)`?  A nested union carrying symbol literals is
# rejected rather than flattened, so both tools read one flat member list.
# local
def xal_t12_union_has_nested_or_p(xs: Any) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xal_t12_or_head_p(head(xs))):
        return True
    else:
        return xal_t12_union_has_nested_or_p(tail(xs))

# Does a type expression mention a singleton symbol literal anywhere?
# local
def xal_t12_mentions_symlit_p(ty: Any) -> bool:
    if (not (xal_t12_symlit_name(ty) is None)):
        return True
    elif (not pairp(ty)):
        return None
    elif (not al_truthy(xal_proper_list_p(ty))):
        return None
    else:
        return xal_t12_mentions_symlit_list(tail(ty))

# Scans a type-argument list for a singleton symbol literal.
# local
def xal_t12_mentions_symlit_list(xs: Any) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xal_t12_mentions_symlit_p(head(xs))):
        return True
    else:
        return xal_t12_mentions_symlit_list(tail(xs))

# Does any nested position of a type expression hold a quoted symbol? A singleton symbol type
# is only valid in parameter, return, field and alias-target position, so a nested one is rejected.
def xal_t12_nested_symlit_p(ty: Any, top_p: bool) -> bool:
    if al_truthy(xal_t12_quote_form_p(ty)):
        return al_bool((not al_truthy(top_p)))
    elif (not pairp(ty)):
        return None
    elif (not al_truthy(xal_proper_list_p(ty))):
        return None
    elif (al_truthy(top_p) and al_truthy(xal_t12_or_head_p(ty))):
        return xal_t12_nested_symlit_top_list(tail(ty))
    else:
        return xal_t12_nested_symlit_list(tail(ty))

# Applies the nested-position test to union arms, which inherit the union's own position.
def xal_t12_nested_symlit_top_list(xs: Any) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xal_t12_nested_symlit_p(head(xs), True)):
        return True
    else:
        return xal_t12_nested_symlit_top_list(tail(xs))

# Scans a type-argument list for a quoted symbol in a position nothing can discharge.
def xal_t12_nested_symlit_list(xs: Any) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xal_t12_nested_symlit_p(head(xs), None)):
        return True
    else:
        return xal_t12_nested_symlit_list(tail(xs))

# A binder must be a real symbol that is not a builtin type name.  It deliberately does NOT have
# to differ from a declared type name: Alien folds symbol case, so `(type P (i64 p ...))` reads as
# `(type p (i64 p ...))`, and there the binder SHADOWS the alias inside the predicate.  The base is
# constrained separately by `xal-t12-atomic-base-p`, so nothing is confused by allowing this.
# local
def xal_t12_binder_ok_p(b: Any, tmap: Any) -> bool:
    return (
        symbolp(b) and
        (
            al_bool((not (b is None))) and
            (
                al_bool((not al_eq(b, True))) and
                (
                    al_bool((not al_eq(b, sym("_")))) and
                    (
                        al_bool((al_len(str(b)) > 0)) and
                        (al_bool((not al_truthy(xal_known_type_sym_p(b)))) and (True or al_bool((tmap is None))))
                    )
                )
            )
        )
    )

# Binder hygiene: a refinement binder may not shadow a declared type, struct, ADT or variant name,
# nor a builtin operation.  The alias's OWN name is the one exemption, because Alien folds symbol
# case and module flattening qualifies a binder and its alias to the same symbol, so
# `(type P (i64 p (>= p 1)))` is a legitimate shadow of the alias inside its own predicate.
def xal_t12_binder_hygiene_error(b: Any, blocked: dict[Any, bool], self: Any) -> str | None:
    if ((not (self is None)) and al_eq(b, self)):
        return None
    elif (b in blocked):
        return ("Type error: refinement binder " + str(b) + " shadows a declared type, struct, ADT or variant name")
    elif (al_truthy(xal_pure_builtin_p(b)) or al_truthy(xal_impure_op_p(b))):
        return ("Type error: refinement binder " + str(b) + " shadows the builtin operation " + str(b))
    else:
        return None

# Reports a refinement that declares more predicates than the shared cross-tool cap allows.
def xal_t12_pred_cap_error(ty: Any) -> str | None:
    if (xal_proper_list_len(tail(tail(ty))) <= xal_t12_max_preds()):
        return None
    else:
        return ("Type error: refinement " + format_sexp(head(ty)) + " exceeds the " + str(xal_t12_max_preds()) + " predicate cap")

# The builtin scalar bases an INLINE refinement may refine.  An inline refinement may not chain on
# another refinement alias: `alien-verify` does not model that shape, so both tools require a named
# `(type ...)` chain instead and reject the inline spelling fail closed.
def xal_t12_builtin_base_p(b: Any) -> bool:
    if (not (symbolp(b) and (not (b is None)) and (not al_eq(b, True)))):
        return None
    else:
        s = string_downcase(str(b))
        return (
            al_equal(s, "i64") or
            (
                al_equal(s, "int") or
                (
                    al_equal(s, "integer") or
                    (
                        al_equal(s, "fixnum") or
                        (
                            al_equal(s, "f64") or
                            (
                                al_equal(s, "float") or
                                (
                                    al_equal(s, "bool") or
                                    (
                                        al_equal(s, "boolean") or
                                        (
                                            al_equal(s, "str") or
                                            (
                                                al_equal(s, "string") or
                                                (al_equal(s, "sym") or (al_equal(s, "symbol") or (al_equal(s, "num") or al_equal(s, "number"))))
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

# A refinement base must name an ATOMIC type: a builtin scalar, or a declared 0-arity user type or
# refinement alias.  Container and length-indexed heads are excluded, so `(i64-vec N)` and
# `(map a (> a 1))` keep their ordinary readings instead of being parsed as refinements.
# local
def xal_t12_atomic_base_p(b: Any, tmap: Any) -> bool:
    if (not (symbolp(b) and (not (b is None)) and (not al_eq(b, True)))):
        return None
    else:
        s = string_downcase(str(b))
        return (
            True
            if al_equal(s, "i64")
            else (
                True
                if al_equal(s, "int")
                else (
                    True
                    if al_equal(s, "integer")
                    else (
                        True
                        if al_equal(s, "fixnum")
                        else (
                            True
                            if al_equal(s, "f64")
                            else (
                                True
                                if al_equal(s, "float")
                                else (
                                    True
                                    if al_equal(s, "bool")
                                    else (
                                        True
                                        if al_equal(s, "boolean")
                                        else (
                                            True
                                            if al_equal(s, "str")
                                            else (
                                                True
                                                if al_equal(s, "string")
                                                else (
                                                    True
                                                    if al_equal(s, "sym")
                                                    else (
                                                        True
                                                        if al_equal(s, "symbol")
                                                        else (
                                                            True
                                                            if al_equal(s, "num")
                                                            else (
                                                                True
                                                                if al_equal(s, "number")
                                                                else (
                                                                    (
                                                                        (xal_tmap_entry_is_zero_p(tmap.get(b)) if (b in tmap) else None)
                                                                        if (not (tmap is None))
                                                                        else None
                                                                    )
                                                                    if (not al_truthy(xal_known_type_sym_p(b)))
                                                                    else None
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

# Recognizes the GRAMMAR-LOCKed refinement shape: a proper list of length >= 3 whose head is a
# symbol naming a base type, whose second element is a fresh binder and whose remaining
# elements are all pairs (pure boolean contract expressions over the binder).
def xal_t12_refine_form_p(ty: Any, tmap: Any) -> bool:
    return (
        (
            (
                (
                    (
                        xal_t12_all_pairs_p(tail(tail(ty)))
                        if al_truthy(xal_t12_binder_ok_p(head(tail(ty)), tmap))
                        else None
                    )
                    if al_truthy(xal_t12_atomic_base_p(head(ty), tmap))
                    else None
                )
                if (xal_proper_list_len(ty) >= 3)
                else None
            )
            if al_truthy(xal_proper_list_p(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Every predicate of a refinement must be a compound form; a bare symbol or literal is not one.
def xal_t12_all_pairs_p(xs: Any) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif (not pairp(head(xs))):
        return None
    else:
        return xal_t12_all_pairs_p(tail(xs))

# Flags the length-2 spelling `(i64 p)`, which carries no predicate and is therefore rejected
# rather than silently treated as an ordinary alias with a stray binder.
def xal_t12_refine_zero_pred_p(ty: Any, tmap: Any) -> bool:
    return (
        (
            (
                (
                    xal_t12_binder_ok_p(head(tail(ty)), tmap)
                    if al_truthy(xal_t12_atomic_base_p(head(ty), tmap))
                    else None
                )
                if al_num_eq(xal_proper_list_len(ty), 2)
                else None
            )
            if al_truthy(xal_proper_list_p(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Collects every symbol occurring anywhere in a form, used to build the parameter and
# lexically-bound name sets the pass compares against.
def xal_t12_syms_loop(work: list[Any], acc: dict[Any, bool]) -> dict[Any, bool]:
    if (work is None):
        return acc
    else:
        e = head(work)
        rem = tail(work)
        if (symbolp(e) and (not (e is None)) and (not al_eq(e, True))):
            return xal_t12_syms_loop(rem, map_put(acc, e, True))
        elif pairp(e):
            return xal_t12_syms_loop(cons(head(e), cons(tail(e), rem)), acc)
        else:
            return xal_t12_syms_loop(rem, acc)

# Is every value position of a refinement predicate either the binder itself or a literal?  A
# predicate that mentions ANY other name is REJECTED: substituting the subject for the binder
# would otherwise capture that name at the use site and yield a vacuous hypothesis such as
# `x < x`, from which the kernel proves anything.  Operator heads are not value positions.
def xal_t12_pred_closed_p(e: Any, binder: Any) -> bool:
    if al_truthy(xal_t12_quote_form_p(e)):
        return True
    elif (symbolp(e) and (not (e is None)) and (not al_eq(e, True))):
        return al_eq(e, binder)
    elif (not pairp(e)):
        return True
    elif (not al_truthy(xal_proper_list_p(e))):
        return None
    elif (symbolp(head(e)) and (not (head(e) is None)) and (not al_eq(head(e), True))):
        return xal_t12_pred_closed_list(tail(e), binder)
    else:
        return None

# Applies the closed-predicate test across an argument or predicate list.
def xal_t12_pred_closed_list(xs: Any, binder: Any) -> bool:
    if (not pairp(xs)):
        return True
    elif al_truthy(xal_t12_pred_closed_p(head(xs), binder)):
        return xal_t12_pred_closed_list(tail(xs), binder)
    else:
        return None

# Reports the refinement whose predicates are not closed over their own binder, naming the
# offending type so the author can see which predicate leaks a free name.
def xal_t12_refine_open_error(ty: Any) -> str | None:
    if al_truthy(xal_t12_pred_closed_list(tail(tail(ty)), head(tail(ty)))):
        return None
    else:
        return ("Type error: refinement predicate in " + format_sexp(ty) + " mentions a name other than its " + "binder " + str(head(tail(ty))) + "; a refinement predicate must be closed over its binder")

# Rewrites every occurrence of the refinement binder to the concrete subject expression.
# Quoted data is rewritten too only when it is not a `quote` form, so `'p` keeps its meaning.
def xal_t12_subst(e: Any, from_: Any, to: Any) -> Any:
    if al_eq(e, from_):
        return to
    elif al_truthy(xal_t12_quote_form_p(e)):
        return e
    elif pairp(e):
        return cons(xal_t12_subst(head(e), from_, to), xal_t12_subst(tail(e), from_, to))
    else:
        return e

# Substitutes the binder across a whole predicate list.
def xal_t12_subst_list(xs: Any, from_: Any, to: Any, acc: list[Any]) -> list[Any]:
    if (not pairp(xs)):
        return reverse(acc)
    else:
        return xal_t12_subst_list(tail(xs), from_, to, cons(xal_t12_subst(head(xs), from_, to), acc))

# Folds a predicate list into one contract expression: a single predicate stays as written and
# several become the implicit conjunction the grammar lock prescribes.
def xal_t12_conj(preds: Any) -> Any:
    if (not pairp(preds)):
        return None
    elif (tail(preds) is None):
        return head(preds)
    else:
        return cons(sym("and"), preds)

# The six Wave-T9B length-indexed families and nothing else: `(vec T N)` plus the five packed
# lanes.  Returns the canonical family name for a type head, or nil.
def xal_t12_vec_family(hd: Any) -> str | None:
    if (not symbolp(hd)):
        return None
    else:
        s = xal_unbang_type_str(hd)
        if (al_equal(s, "vec") or al_equal(s, "vector")):
            return "vec"
        elif al_equal(s, "i64-vec"):
            return "i64-vec"
        elif al_equal(s, "i32-vec"):
            return "i32-vec"
        elif al_equal(s, "u8-vec"):
            return "u8-vec"
        elif al_equal(s, "f32-vec"):
            return "f32-vec"
        elif al_equal(s, "f64-vec"):
            return "f64-vec"
        else:
            return None

# Length operator the verifier MODELS for a family; nil for the two float lanes, whose length
# is unmodelled and therefore contributes neither an assumption nor an obligation.
def xal_t12_family_lenop(fam: str) -> str | None:
    if al_equal(fam, "vec"):
        return sym("vec-len")
    elif al_equal(fam, "i64-vec"):
        return sym("i64-vec-len")
    elif al_equal(fam, "i32-vec"):
        return sym("i32-vec-len")
    elif al_equal(fam, "u8-vec"):
        return sym("u8-vec-len")
    else:
        return None

# Index position of the length slot for a family: `(vec T N)` carries it second, the packed
# lanes first.  Returns -1 when the arity does not match a length-indexed spelling.
# local
def xal_t12_len_slot(fam: str, nargs: int) -> int:
    if (al_equal(fam, "vec") and al_num_eq(nargs, 2)):
        return 1
    elif ((not al_equal(fam, "vec")) and al_num_eq(nargs, 1)):
        return 0
    else:
        return -1

# Splits a top-level length-indexed vector type into `(family . length-expression)`, or nil when
# the type is not one of the six families applied with a length slot.
def xal_t12_vec_type_parts(ty: Any) -> Any:
    if (not (pairp(ty) and al_truthy(xal_proper_list_p(ty)) and symbolp(head(ty)))):
        return None
    else:
        fam = xal_t12_vec_family(head(ty))
        args = tail(ty)
        n = xal_proper_list_len(args)
        if (fam is None):
            return None
        else:
            slot = xal_t12_len_slot(fam, n)
            if (slot < 0):
                return None
            else:
                return cons(fam, nth(slot, args))

# The element type of a `(vec T N)`, needed to reject `N` used as length AND element variable.
def xal_t12_vec_elem_type(ty: Any) -> Any:
    if (pairp(ty) and
        al_truthy(xal_proper_list_p(ty)) and
        symbolp(head(ty)) and
        al_equal(xal_t12_vec_family(head(ty)), "vec") and
        al_num_eq(xal_proper_list_len(tail(ty)), 2)):
        return head(tail(ty))
    else:
        return None

# Length variable carried at the top level of a type, when that symbol is bound by the enclosing
# generic header.  A literal length, an unbound symbol and a non-vector type all yield nil.
def xal_t12_type_lenvar(ty: Any, tparams: Any) -> str | None:
    parts = xal_t12_vec_type_parts(ty)
    if (parts is None):
        return None
    else:
        lv = tail(parts)
        if (symbolp(lv) and
            (not (lv is None)) and
            (not al_eq(lv, True)) and
            (not (member(lv, tparams) is None))):
            return lv
        else:
            return None

# A length slot holding a symbol the enclosing header does NOT bind is a free length variable and
# must be rejected fail closed rather than read as an element type or ignored.
def xal_t12_free_lenvar(ty: Any, tparams: Any) -> str | None:
    parts = xal_t12_vec_type_parts(ty)
    if (parts is None):
        return None
    else:
        lv = tail(parts)
        if (symbolp(lv) and
            (not (lv is None)) and
            (not al_eq(lv, True)) and
            (not al_eq(lv, sym("_"))) and
            (member(lv, tparams) is None) and
            (xal_vec_len_lit_p(lv) is None)):
            return lv
        else:
            return None

# Type arguments of a length-indexed type with its LENGTH slot removed, so a length variable can
# be looked for in every other position of the same type.
# local
def xal_t12_vec_nonlen_args(ty: Any, idx: int, slot: int, acc: list[Any]) -> list[Any]:
    if (not pairp(ty)):
        return reverse(acc)
    else:
        return xal_t12_vec_nonlen_args(tail(ty), al_wrap((idx + 1)), slot, (acc if al_num_eq(idx, slot) else cons(head(ty), acc)))

# Does a type mention `lv` anywhere OTHER than in its own top-level length slot?  A header
# parameter is either a length variable or an element type variable, never both, so any such
# mention is a clash and is rejected fail closed.
def xal_t12_ty_nonlen_mentions_p(ty: Any, lv: Any) -> bool:
    if al_eq(ty, lv):
        return True
    elif (not pairp(ty)):
        return None
    elif (not al_truthy(xal_proper_list_p(ty))):
        return None
    else:
        parts = xal_t12_vec_type_parts(ty)
        if (parts is None):
            return xal_t12_ty_nonlen_list(tail(ty), lv)
        else:
            return xal_t12_ty_nonlen_list(xal_t12_vec_nonlen_args(tail(ty), 0, xal_t12_len_slot_of(ty), None), lv)

# Scans a type-argument list for a non-length mention of a length variable.
def xal_t12_ty_nonlen_list(xs: Any, lv: Any) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xal_t12_ty_nonlen_mentions_p(head(xs), lv)):
        return True
    else:
        return xal_t12_ty_nonlen_list(tail(xs), lv)

# Argument index of the length slot of a length-indexed type (`-1` when it has none).
def xal_t12_len_slot_of(ty: Any) -> int:
    if (not (pairp(ty) and al_truthy(xal_proper_list_p(ty)) and symbolp(head(ty)))):
        return -1
    else:
        fam = xal_t12_vec_family(head(ty))
        if (fam is None):
            return -1
        else:
            return xal_t12_len_slot(fam, xal_proper_list_len(tail(ty)))

# Builds the modelled length term `(<lenop> subject)` for a length-indexed type, or nil on an
# unmodelled float lane.
def xal_t12_len_term(ty: Any, subject: Any) -> Any:
    parts = xal_t12_vec_type_parts(ty)
    if (parts is None):
        return None
    else:
        op = xal_t12_family_lenop(head(parts))
        if (op is None):
            return None
        else:
            return [op, subject]

# Could this length slot hold a symbolic length variable? Used where the enclosing header is not
# available; the signature audit still rejects a symbol the header does not bind.
def xal_t12_len_sym_p(n: Any) -> bool:
    return (
        symbolp(n) and
        (
            al_bool((not (n is None))) and
            (
                al_bool((not al_eq(n, True))) and
                (al_bool((not al_eq(n, sym("_")))) and al_bool((not al_truthy(xal_known_type_sym_p(n)))))
            )
        )
    )

# Accepts a length slot that is either a literal within the existing cap or a symbol the type
# environment binds as a 0-arity parameter, so a genuinely free symbol stays rejected.
def xal_t12_vlen_slot_ok_p(n: Any, tmap: Any) -> bool:
    return (
        True
        if (not (xal_vec_len_lit_p(n) is None))
        else (
            (
                (xal_tmap_entry_is_zero_p(tmap.get(n)) if (n in tmap) else None)
                if (not (tmap is None))
                else None
            )
            if al_truthy(xal_t12_len_sym_p(n))
            else None
        )
    )

# Is this internal kind a symbol-valued one? Both plain `sym` and a closed `(symset ...)` are
# `AVal` in Lean, so equality between them is ordinary AVal equality.
def xal_t12_symish_p(k: Any) -> bool:
    return (True if al_eq(k, sym("sym")) else xal_t12_symset_kind_p(k))

# Are two operand kinds admissible for `eq` / `equal` as symbol values? `AVal` has decidable
# equality in the prelude and the runtime compares interned symbols by value, so the model agrees.
def xal_t12_sym_cmp_ok_p(a: Any, b: Any) -> bool:
    return (xal_t12_symish_p(b) if al_truthy(xal_t12_symish_p(a)) else None)

# Every bare-symbol key of one `case` arm, or nil when the arm carries a key the closed-union
# translation cannot turn into an `AVal.sym` test.
# local
def xal_t12_arm_key_names(ks: Any, acc: list[str]) -> list[str] | None:
    if (not pairp(ks)):
        return reverse(acc)
    elif al_truthy(xal_t12_sym_ok_p(head(ks))):
        return xal_t12_arm_key_names(tail(ks), cons(str(head(ks)), acc))
    else:
        return None

# Accumulates the member names an arm list covers; nil as soon as an arm is a catch-all or carries
# a key that is not a bare symbol, since neither case needs the last-arm rewrite.
# local
def xal_t12_cover_loop(cls: Any, acc: dict[str, bool]) -> dict[str, bool] | None:
    if (not pairp(cls)):
        return acc
    else:
        cl = head(cls)
        if (not (pairp(cl) and pairp(tail(cl)))):
            return None
        elif (al_eq(head(cl), True) or al_eq(head(cl), sym("else"))):
            return None
        else:
            keys = head(cl)
            nms = xal_t12_arm_key_names((keys if (pairp(keys) and al_truthy(xal_proper_list_p(keys))) else [keys]), None)
            if (nms is None):
                return None
            else:
                return xal_t12_cover_loop(tail(cls), xal_t12_put_names(nms, acc))

# Adds a list of covered member names to the coverage set.
# local
def xal_t12_put_names(nms: list[str], acc: dict[str, bool]) -> dict[str, bool]:
    if (nms is None):
        return acc
    else:
        return xal_t12_put_names(tail(nms), map_put(acc, head(nms), True))

# Is every member of the closed union covered by the accumulated arm keys?
# local
def xal_t12_covers_all_p(members: list[str], seen: dict[str, bool]) -> bool:
    if (members is None):
        return True
    elif (head(members) in seen):
        return xal_t12_covers_all_p(tail(members), seen)
    else:
        return None

# Replaces the key list of the final clause with `else`.
# local
def xal_t12_last_as_else(cls: Any, acc: list[Any]) -> Any:
    if (not pairp(cls)):
        return reverse(acc)
    elif (tail(cls) is None):
        return xal_rev_append(acc, [cons(sym("else"), tail(head(cls)))])
    else:
        return xal_t12_last_as_else(tail(cls), cons(head(cls), acc))

# Drops one member name from a sorted singleton-symbol member list, used by false-branch `(eq x 's)` narrowing.
def xal_t12_drop_member(nm: str, xs: list[str], acc: list[str]) -> list[str]:
    if (xs is None):
        return reverse(acc)
    elif al_equal(head(xs), nm):
        return xal_t12_drop_member(nm, tail(xs), acc)
    else:
        return xal_t12_drop_member(nm, tail(xs), cons(head(xs), acc))

# Narrows a `(symset ...)` or `sym` variable in `vt` under an `(eq x 's)` / `(equal 's x)` test and polarity.
def xal_t12_vt_narrow_sym_eq(a: Any, b: Any, truth: bool, vt: dict[Any, Any]) -> dict[Any, Any]:
    an = xal_t12_symlit_name(a)
    bn = xal_t12_symlit_name(b)
    v = (a if (symbolp(a) and (not (bn is None))) else (b if (symbolp(b) and (not (an is None))) else None))
    nm = (bn if (an is None) else an)
    if ((v is None) or (nm is None) or (not (v in vt))):
        return vt
    else:
        k = vt.get(v)
        if al_truthy(xal_t12_symset_kind_p(k)):
            ms = xal_t12_symset_members(k)
            if al_truthy(truth):
                if al_truthy(xal_t12_member_p(nm, ms)):
                    return map_put(vt, v, [sym("symset"), nm])
                else:
                    return vt
            else:
                rest = xal_t12_drop_member(nm, ms, None)
                if (rest is None):
                    return vt
                else:
                    return map_put(vt, v, cons(sym("symset"), rest))
        elif (al_truthy(truth) and al_eq(k, sym("sym"))):
            return map_put(vt, v, [sym("symset"), nm])
        else:
            return vt

# Turns the LAST arm of a `case` that is exhaustive over a closed singleton symbol union into the
# final `else` branch.  Sound only because the audit pass statically enforces exhaustiveness and
# the entry membership disjunction is a hypothesis on every theorem about the definition; the
# clause list is returned unchanged whenever either condition is not met, which fails closed.
def xal_t12_case_exhaustive_else(clauses: Any, sk: Any) -> Any:
    if (not al_truthy(xal_t12_symset_kind_p(sk))):
        return clauses
    else:
        seen = xal_t12_cover_loop(clauses, {})
        if ((not (seen is None)) and al_truthy(xal_t12_covers_all_p(xal_t12_symset_members(sk), seen))):
            return xal_t12_last_as_else(clauses, None)
        else:
            return clauses

