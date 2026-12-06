// [Alien pure view (rust) | 69 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Byte-wise `<` on two strings, used to canonicalize symbol-union member lists so
/// two spellings of one closed union produce the identical internal kind.
// local
fn xal_t12_str_lt_loop(a: String, b: String, i: i64, na: i64, nb: i64) -> bool {
    if (i >= na) {
        (nb > na)
    } else if (i >= nb) {
        None
    } else {
        let ca = al_at(a, i);
        let cb = al_at(b, i);
        if (ca < cb) {
            true
        } else if (ca > cb) {
            None
        } else {
            xal_t12_str_lt_loop(a, b, al_wrap((i + 1)), na, nb)
        }
    }
}

/// Total order on member names; `xal-t12-sort-strs` relies on it for a canonical kind.
// local
fn xal_t12_str_lt_p(a: String, b: String) -> bool {
    xal_t12_str_lt_loop(a, b, 0, a.len(), b.len())
}

/// Inserts one name into an already sorted list, keeping the ascending order.
// local
fn xal_t12_insert_str(x: String, xs: Vec<String>, acc: Vec<String>) -> Vec<String> {
    if xs.is_none() {
        xal_rev_append(acc, vec![x])
    } else if al_truthy(&(xal_t12_str_lt_p(x, head(xs)))) {
        xal_rev_append(acc, cons(x, xs))
    } else {
        xal_t12_insert_str(x, tail(xs), cons(head(xs), acc))
    }
}

/// Insertion-sorts member names; unions are tiny, so the quadratic cost is irrelevant.
// local
fn xal_t12_sort_strs(xs: Vec<String>, acc: Vec<String>) -> Vec<String> {
    if xs.is_none() {
        acc
    } else {
        xal_t12_sort_strs(tail(xs), xal_t12_insert_str(head(xs), acc, None))
    }
}

/// Reports the first name repeated in a sorted list, so a duplicate union arm is rejected
/// instead of being silently de-duplicated.
// local
fn xal_t12_sorted_dup(xs: Vec<String>) -> Option<String> {
    if xs.is_none() {
        None
    } else if tail(xs).is_none() {
        None
    } else if (head(xs) == head(tail(xs))) {
        head(xs)
    } else {
        xal_t12_sorted_dup(tail(xs))
    }
}

/// A singleton symbol literal names a REAL symbol: `'nil`, `'t` and an empty name are not types.
// local
fn xal_t12_sym_ok_p(s: Val) -> bool {
    (symbolp(s) && ((!s.is_none()) && ((!(al_eq(s, true))) && (s.to_string().len() > 0))))
}

/// Recognizes the reader form of `'x`, whatever the quoted datum turns out to be.
// local
fn xal_t12_quote_form_p(ty: Val) -> bool {
    if pairp(ty) {
        if al_truthy(&(xal_proper_list_p(ty))) {
            ((xal_proper_list_len(ty) == 2) && al_eq(head(ty), sym("quote")))
        } else {
            None
        }
    } else {
        None
    }
}

/// Interned name of a valid singleton symbol literal type, or nil when the quoted datum is
/// not a real symbol (`'nil`, `'t`, `'(a b)`, `'"s"`, `'3` all yield nil).
pub fn xal_t12_symlit_name(ty: Val) -> Option<String> {
    if (al_truthy(&(xal_t12_quote_form_p(ty))) && al_truthy(&(xal_t12_sym_ok_p(head(tail(ty)))))) {
        head(tail(ty)).to_string()
    } else {
        None
    }
}

/// Collects member names of a union whose arms are ALL singleton symbol literals;
/// nil as soon as one arm is an ordinary type, which marks the union as mixed, not closed.
// local
fn xal_t12_union_names(xs: Val, acc: Vec<String>) -> Option<Vec<String>> {
    if xs.is_none() {
        reverse(acc)
    } else if (!pairp(xs)) {
        None
    } else {
        let nm = xal_t12_symlit_name(head(xs));
        if nm.is_none() {
            None
        } else {
            xal_t12_union_names(tail(xs), cons(nm, acc))
        }
    }
}

/// Is this type expression an `(or ...)` head, under any accepted spelling?
// local
fn xal_t12_or_head_p(ty: Val) -> bool {
    if pairp(ty) {
        if al_truthy(&(xal_proper_list_p(ty))) {
            (
                symbolp(head(ty)) &&
                (
                    (!head(ty).is_none()) &&
                    ((!(al_eq(head(ty), true))) && (string_downcase(head(ty).to_string()) == "or"))
                )
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Raw (unsorted, possibly duplicated) member names of a closed singleton symbol union,
/// covering both the one-member spelling `'ok` and `(or 'get 'post)`.
// local
fn xal_t12_raw_symset(ty: Val) -> Option<Vec<String>> {
    let one = xal_t12_symlit_name(ty);
    if (!one.is_none()) {
        vec![one]
    } else if al_truthy(&(xal_t12_or_head_p(ty))) {
        xal_t12_union_names(tail(ty), None)
    } else {
        None
    }
}

/// Drops repeated names from an already sorted list, so the canonical kind really is duplicate
/// free (the duplicate-preserving sort is what `xal-t12-symtype-error` needs to REPORT them).
// local
fn xal_t12_dedup_sorted(xs: Vec<String>, acc: Vec<String>) -> Vec<String> {
    if xs.is_none() {
        reverse(acc)
    } else if (pairp(acc) && (head(xs) == head(acc))) {
        xal_t12_dedup_sorted(tail(xs), acc)
    } else {
        xal_t12_dedup_sorted(tail(xs), cons(head(xs), acc))
    }
}

/// Cross-tool parity caps from the shared SPEC: at most 512 arms in a closed symbol union and at
/// most 64 predicates in a refinement, so no tool can be driven past another's limit.
pub fn xal_t12_max_union_arms() -> i64 {
    512
}

/// Predicate-count cap of one refinement, shared with `alien-verify` and `alien-opt`.
pub fn xal_t12_max_preds() -> i64 {
    64
}

/// Canonical internal kind `(symset "a" "b" ...)` of a closed singleton symbol union, with
/// members sorted and de-duplicated; nil for every other type expression (a mixed union
/// included, since only a closed union drives `case` exhaustiveness).
pub fn xal_t12_symset_kind(ty: Val) -> Val {
    let raw = xal_t12_raw_symset(ty);
    if raw.is_none() {
        None
    } else {
        cons(sym("symset"), xal_t12_dedup_sorted(xal_t12_sort_strs(raw, None), None))
    }
}

/// Does this internal kind descriptor carry a closed singleton symbol union?
pub fn xal_t12_symset_kind_p(k: Val) -> bool {
    if pairp(k) {
        if al_truthy(&(xal_proper_list_p(k))) {
            (al_eq(head(k), sym("symset")) && pairp(tail(k)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Member name list of a `(symset ...)` kind.
pub fn xal_t12_symset_members(k: Val) -> Vec<String> {
    if al_truthy(&(xal_t12_symset_kind_p(k))) {
        tail(k)
    } else {
        None
    }
}

/// Is `x` one of the member names? Membership drives both `case` reachability and subkinding.
pub fn xal_t12_member_p(x: String, xs: Vec<String>) -> bool {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xal_t12_member_p(x, tail(xs))
    }
}

/// `(symset A)` flows into `(symset B)` exactly when A is a subset of B; plain `sym` never does.
pub fn xal_t12_symset_subset_p(a: Vec<String>, b: Vec<String>) -> bool {
    if a.is_none() {
        true
    } else if al_truthy(&(xal_t12_member_p(head(a), b))) {
        xal_t12_symset_subset_p(tail(a), b)
    } else {
        None
    }
}

/// Keeps a typed call site that passes a symbol literal (or a branch over several) to a
/// closed-symbol-union position on the typed lane instead of dropping the caller to the AVal
/// model. Every receiving position of a closed union carries its membership as a kernel-checked
/// obligation (a parameter as `_h_reqN`, a return or a constructor field as a `_spec` conjunct),
/// so a member argument is discharged and a non-member such as `'delete` is REFUTED by the Lean
/// kernel rather than silently skipped. Membership is deliberately not pre-filtered here: the
/// kernel, not this classifier, is what decides it.
pub fn xal_t12_symset_flow_ok_p(actual: Val, expected: Val) -> bool {
    if al_truthy(&(xal_t12_symset_kind_p(actual))) {
        xal_t12_symset_kind_p(expected)
    } else {
        None
    }
}

/// Least upper bound of two closed-symbol-union kinds at a control-flow merge, so
/// `(if c 'get 'post)` is kinded `(symset "get" "post")` rather than failing to join two
/// one-member kinds; members stay sorted and de-duplicated to keep kinds comparable with `equal`.
pub fn xal_t12_symset_join(a: Val, b: Val) -> Val {
    if (!(al_truthy(&(xal_t12_symset_kind_p(a))) && al_truthy(&(xal_t12_symset_kind_p(b))))) {
        None
    } else {
        cons(
            sym("symset"),
            xal_t12_dedup_sorted(xal_t12_sort_strs(xal_append_fast(xal_t12_symset_members(a), xal_t12_symset_members(b)), None), None)
        )
    }
}

/// Rejects the malformed singleton-symbol spellings with a precise message; nil when the type
/// expression is either a well-formed closed union or simply not a symbol-literal type at all.
pub fn xal_t12_symtype_error(ty: Val) -> Option<String> {
    if (al_truthy(&(xal_t12_quote_form_p(ty))) && xal_t12_symlit_name(ty).is_none()) {
        concat("Type error: singleton symbol literal type must quote a real symbol, not ", format_sexp(head(tail(ty))))
    } else if (al_truthy(&(xal_t12_or_head_p(ty))) &&
        (xal_proper_list_len(tail(ty)) > xal_t12_max_union_arms())) {
        concat("Type error: singleton symbol union exceeds the ", xal_t12_max_union_arms().to_string(), " arm cap")
    } else if (!al_truthy(&(xal_t12_or_head_p(ty)))) {
        None
    } else if (al_truthy(&(xal_t12_union_has_nested_or_p(tail(ty)))) &&
        al_truthy(&(xal_t12_mentions_symlit_p(ty)))) {
        concat("Type error: nested union ", format_sexp(ty), " may not carry singleton symbol literals; write one flat (or ...)")
    } else if (!xal_t12_union_dup_error(ty).is_none()) {
        xal_t12_union_dup_error(ty)
    } else {
        let raw = xal_t12_raw_symset(ty);
        if raw.is_none() {
            None
        } else if (xal_proper_list_len(raw) == 1) {
            concat("Type error: one-arm singleton symbol union ", format_sexp(ty), " is not a union; write ", format_sexp(head(tail(ty))))
        } else {
            let dup = xal_t12_sorted_dup(xal_t12_sort_strs(raw, None));
            if dup.is_none() {
                None
            } else {
                concat("Type error: duplicate member '", dup, " in singleton symbol union ", format_sexp(ty))
            }
        }
    }
}

/// Message naming a symbol-literal arm repeated in a union, whether or not the union is closed.
// local
fn xal_t12_union_dup_error(ty: Val) -> Option<String> {
    let dup = xal_t12_sorted_dup(xal_t12_sort_strs(xal_t12_union_symlits(tail(ty), None), None));
    if dup.is_none() {
        None
    } else {
        concat("Type error: duplicate member '", dup, " in singleton symbol union ", format_sexp(ty))
    }
}

/// Member names of the singleton symbol arms of a union, ordinary type arms skipped.  A duplicate
/// among them is rejected whether or not the union is closed.
// local
fn xal_t12_union_symlits(xs: Val, acc: Vec<String>) -> Vec<String> {
    if (!pairp(xs)) {
        reverse(acc)
    } else {
        let nm = xal_t12_symlit_name(head(xs));
        xal_t12_union_symlits(tail(xs), (if nm.is_none() { acc } else { cons(nm, acc) }))
    }
}

/// Is one of this union's arms itself an `(or ...)`?  A nested union carrying symbol literals is
/// rejected rather than flattened, so both tools read one flat member list.
// local
fn xal_t12_union_has_nested_or_p(xs: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t12_or_head_p(head(xs)))) {
        true
    } else {
        xal_t12_union_has_nested_or_p(tail(xs))
    }
}

/// Does a type expression mention a singleton symbol literal anywhere?
// local
fn xal_t12_mentions_symlit_p(ty: Val) -> bool {
    if (!xal_t12_symlit_name(ty).is_none()) {
        true
    } else if (!pairp(ty)) {
        None
    } else if (!al_truthy(&(xal_proper_list_p(ty)))) {
        None
    } else {
        xal_t12_mentions_symlit_list(tail(ty))
    }
}

/// Scans a type-argument list for a singleton symbol literal.
// local
fn xal_t12_mentions_symlit_list(xs: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t12_mentions_symlit_p(head(xs)))) {
        true
    } else {
        xal_t12_mentions_symlit_list(tail(xs))
    }
}

/// Does any nested position of a type expression hold a quoted symbol? A singleton symbol type
/// is only valid in parameter, return, field and alias-target position, so a nested one is rejected.
pub fn xal_t12_nested_symlit_p(ty: Val, top_p: bool) -> bool {
    if al_truthy(&(xal_t12_quote_form_p(ty))) {
        (!al_truthy(&(top_p)))
    } else if (!pairp(ty)) {
        None
    } else if (!al_truthy(&(xal_proper_list_p(ty)))) {
        None
    } else if (al_truthy(&(top_p)) && al_truthy(&(xal_t12_or_head_p(ty)))) {
        xal_t12_nested_symlit_top_list(tail(ty))
    } else {
        xal_t12_nested_symlit_list(tail(ty))
    }
}

/// Applies the nested-position test to union arms, which inherit the union's own position.
pub fn xal_t12_nested_symlit_top_list(xs: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t12_nested_symlit_p(head(xs), true))) {
        true
    } else {
        xal_t12_nested_symlit_top_list(tail(xs))
    }
}

/// Scans a type-argument list for a quoted symbol in a position nothing can discharge.
pub fn xal_t12_nested_symlit_list(xs: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t12_nested_symlit_p(head(xs), None))) {
        true
    } else {
        xal_t12_nested_symlit_list(tail(xs))
    }
}

/// A binder must be a real symbol that is not a builtin type name.  It deliberately does NOT have
/// to differ from a declared type name: Alien folds symbol case, so `(type P (i64 p ...))` reads as
/// `(type p (i64 p ...))`, and there the binder SHADOWS the alias inside the predicate.  The base is
/// constrained separately by `xal-t12-atomic-base-p`, so nothing is confused by allowing this.
// local
fn xal_t12_binder_ok_p(b: Val, tmap: Val) -> bool {
    (
        symbolp(b) &&
        (
            (!b.is_none()) &&
            (
                (!(al_eq(b, true))) &&
                (
                    (!(al_eq(b, sym("_")))) &&
                    (
                        (b.to_string().len() > 0) &&
                        ((!al_truthy(&(xal_known_type_sym_p(b)))) && (true || tmap.is_none()))
                    )
                )
            )
        )
    )
}

/// Binder hygiene: a refinement binder may not shadow a declared type, struct, ADT or variant name,
/// nor a builtin operation.  The alias's OWN name is the one exemption, because Alien folds symbol
/// case and module flattening qualifies a binder and its alias to the same symbol, so
/// `(type P (i64 p (>= p 1)))` is a legitimate shadow of the alias inside its own predicate.
pub fn xal_t12_binder_hygiene_error(b: Val, blocked: HashMap<Val, bool>, self_: Val) -> Option<String> {
    if ((!self_.is_none()) && al_eq(b, self_)) {
        None
    } else if blocked.contains_key(b) {
        concat("Type error: refinement binder ", b.to_string(), " shadows a declared type, struct, ADT or variant name")
    } else if (al_truthy(&(xal_pure_builtin_p(b))) || al_truthy(&(xal_impure_op_p(b)))) {
        concat("Type error: refinement binder ", b.to_string(), " shadows the builtin operation ", b.to_string())
    } else {
        None
    }
}

/// Reports a refinement that declares more predicates than the shared cross-tool cap allows.
pub fn xal_t12_pred_cap_error(ty: Val) -> Option<String> {
    if (xal_proper_list_len(tail(tail(ty))) <= xal_t12_max_preds()) {
        None
    } else {
        concat("Type error: refinement ", format_sexp(head(ty)), " exceeds the ", xal_t12_max_preds().to_string(), " predicate cap")
    }
}

/// The builtin scalar bases an INLINE refinement may refine.  An inline refinement may not chain on
/// another refinement alias: `alien-verify` does not model that shape, so both tools require a named
/// `(type ...)` chain instead and reject the inline spelling fail closed.
pub fn xal_t12_builtin_base_p(b: Val) -> bool {
    if (!(symbolp(b) && (!b.is_none()) && (!(al_eq(b, true))))) {
        None
    } else {
        let s = string_downcase(b.to_string());
        (
            (s == "i64") ||
            (
                (s == "int") ||
                (
                    (s == "integer") ||
                    (
                        (s == "fixnum") ||
                        (
                            (s == "f64") ||
                            (
                                (s == "float") ||
                                (
                                    (s == "bool") ||
                                    (
                                        (s == "boolean") ||
                                        (
                                            (s == "str") ||
                                            ((s == "string") || ((s == "sym") || ((s == "symbol") || ((s == "num") || (s == "number")))))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    }
}

/// A refinement base must name an ATOMIC type: a builtin scalar, or a declared 0-arity user type or
/// refinement alias.  Container and length-indexed heads are excluded, so `(i64-vec N)` and
/// `(map a (> a 1))` keep their ordinary readings instead of being parsed as refinements.
// local
fn xal_t12_atomic_base_p(b: Val, tmap: Val) -> bool {
    if (!(symbolp(b) && (!b.is_none()) && (!(al_eq(b, true))))) {
        None
    } else {
        let s = string_downcase(b.to_string());
        if (s == "i64") {
            true
        } else {
            if (s == "int") {
                true
            } else {
                if (s == "integer") {
                    true
                } else {
                    if (s == "fixnum") {
                        true
                    } else {
                        if (s == "f64") {
                            true
                        } else {
                            if (s == "float") {
                                true
                            } else {
                                if (s == "bool") {
                                    true
                                } else {
                                    if (s == "boolean") {
                                        true
                                    } else {
                                        if (s == "str") {
                                            true
                                        } else {
                                            if (s == "string") {
                                                true
                                            } else {
                                                if (s == "sym") {
                                                    true
                                                } else {
                                                    if (s == "symbol") {
                                                        true
                                                    } else {
                                                        if (s == "num") {
                                                            true
                                                        } else {
                                                            if (s == "number") {
                                                                true
                                                            } else {
                                                                if (!al_truthy(&(xal_known_type_sym_p(b)))) {
                                                                    if (!tmap.is_none()) {
                                                                        (if tmap.contains_key(b) { xal_tmap_entry_is_zero_p(tmap.get(b)) } else { None })
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Recognizes the GRAMMAR-LOCKed refinement shape: a proper list of length >= 3 whose head is a
/// symbol naming a base type, whose second element is a fresh binder and whose remaining
/// elements are all pairs (pure boolean contract expressions over the binder).
pub fn xal_t12_refine_form_p(ty: Val, tmap: Val) -> bool {
    if pairp(ty) {
        if al_truthy(&(xal_proper_list_p(ty))) {
            if (xal_proper_list_len(ty) >= 3) {
                if al_truthy(&(xal_t12_atomic_base_p(head(ty), tmap))) {
                    if al_truthy(&(xal_t12_binder_ok_p(head(tail(ty)), tmap))) {
                        xal_t12_all_pairs_p(tail(tail(ty)))
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Every predicate of a refinement must be a compound form; a bare symbol or literal is not one.
pub fn xal_t12_all_pairs_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if (!pairp(head(xs))) {
        None
    } else {
        xal_t12_all_pairs_p(tail(xs))
    }
}

/// Flags the length-2 spelling `(i64 p)`, which carries no predicate and is therefore rejected
/// rather than silently treated as an ordinary alias with a stray binder.
pub fn xal_t12_refine_zero_pred_p(ty: Val, tmap: Val) -> bool {
    if pairp(ty) {
        if al_truthy(&(xal_proper_list_p(ty))) {
            if (xal_proper_list_len(ty) == 2) {
                if al_truthy(&(xal_t12_atomic_base_p(head(ty), tmap))) {
                    xal_t12_binder_ok_p(head(tail(ty)), tmap)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Collects every symbol occurring anywhere in a form, used to build the parameter and
/// lexically-bound name sets the pass compares against.
pub fn xal_t12_syms_loop(work: Vec<Val>, acc: HashMap<Val, bool>) -> HashMap<Val, bool> {
    if work.is_none() {
        acc
    } else {
        let e = head(work);
        let rem = tail(work);
        if (symbolp(e) && (!e.is_none()) && (!(al_eq(e, true)))) {
            xal_t12_syms_loop(rem, map_put(acc, e, true))
        } else if pairp(e) {
            xal_t12_syms_loop(cons(head(e), cons(tail(e), rem)), acc)
        } else {
            xal_t12_syms_loop(rem, acc)
        }
    }
}

/// Is every value position of a refinement predicate either the binder itself or a literal?  A
/// predicate that mentions ANY other name is REJECTED: substituting the subject for the binder
/// would otherwise capture that name at the use site and yield a vacuous hypothesis such as
/// `x < x`, from which the kernel proves anything.  Operator heads are not value positions.
pub fn xal_t12_pred_closed_p(e: Val, binder: Val) -> bool {
    if al_truthy(&(xal_t12_quote_form_p(e))) {
        true
    } else if (symbolp(e) && (!e.is_none()) && (!(al_eq(e, true)))) {
        al_eq(e, binder)
    } else if (!pairp(e)) {
        true
    } else if (!al_truthy(&(xal_proper_list_p(e)))) {
        None
    } else if (symbolp(head(e)) && (!head(e).is_none()) && (!(al_eq(head(e), true)))) {
        xal_t12_pred_closed_list(tail(e), binder)
    } else {
        None
    }
}

/// Applies the closed-predicate test across an argument or predicate list.
pub fn xal_t12_pred_closed_list(xs: Val, binder: Val) -> bool {
    if (!pairp(xs)) {
        true
    } else if al_truthy(&(xal_t12_pred_closed_p(head(xs), binder))) {
        xal_t12_pred_closed_list(tail(xs), binder)
    } else {
        None
    }
}

/// Reports the refinement whose predicates are not closed over their own binder, naming the
/// offending type so the author can see which predicate leaks a free name.
pub fn xal_t12_refine_open_error(ty: Val) -> Option<String> {
    if al_truthy(&(xal_t12_pred_closed_list(tail(tail(ty)), head(tail(ty))))) {
        None
    } else {
        concat("Type error: refinement predicate in ", format_sexp(ty), " mentions a name other than its ", "binder ", head(tail(ty)).to_string(), "; a refinement predicate must be closed over its binder")
    }
}

/// Rewrites every occurrence of the refinement binder to the concrete subject expression.
/// Quoted data is rewritten too only when it is not a `quote` form, so `'p` keeps its meaning.
pub fn xal_t12_subst(e: Val, from: Val, to: Val) -> Val {
    if al_eq(e, from) {
        to
    } else if al_truthy(&(xal_t12_quote_form_p(e))) {
        e
    } else if pairp(e) {
        cons(xal_t12_subst(head(e), from, to), xal_t12_subst(tail(e), from, to))
    } else {
        e
    }
}

/// Substitutes the binder across a whole predicate list.
pub fn xal_t12_subst_list(xs: Val, from: Val, to: Val, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(xs)) {
        reverse(acc)
    } else {
        xal_t12_subst_list(tail(xs), from, to, cons(xal_t12_subst(head(xs), from, to), acc))
    }
}

/// Folds a predicate list into one contract expression: a single predicate stays as written and
/// several become the implicit conjunction the grammar lock prescribes.
pub fn xal_t12_conj(preds: Val) -> Val {
    if (!pairp(preds)) {
        None
    } else if tail(preds).is_none() {
        head(preds)
    } else {
        cons(sym("and"), preds)
    }
}

/// The six Wave-T9B length-indexed families and nothing else: `(vec T N)` plus the five packed
/// lanes.  Returns the canonical family name for a type head, or nil.
pub fn xal_t12_vec_family(hd: Val) -> Option<String> {
    if (!symbolp(hd)) {
        None
    } else {
        let s = xal_unbang_type_str(hd);
        if ((s == "vec") || (s == "vector")) {
            "vec"
        } else if (s == "i64-vec") {
            "i64-vec"
        } else if (s == "i32-vec") {
            "i32-vec"
        } else if (s == "u8-vec") {
            "u8-vec"
        } else if (s == "f32-vec") {
            "f32-vec"
        } else if (s == "f64-vec") {
            "f64-vec"
        } else {
            None
        }
    }
}

/// Length operator the verifier MODELS for a family; nil for the two float lanes, whose length
/// is unmodelled and therefore contributes neither an assumption nor an obligation.
pub fn xal_t12_family_lenop(fam: String) -> Option<Symbol> {
    if (fam == "vec") {
        sym("vec-len")
    } else if (fam == "i64-vec") {
        sym("i64-vec-len")
    } else if (fam == "i32-vec") {
        sym("i32-vec-len")
    } else if (fam == "u8-vec") {
        sym("u8-vec-len")
    } else {
        None
    }
}

/// Index position of the length slot for a family: `(vec T N)` carries it second, the packed
/// lanes first.  Returns -1 when the arity does not match a length-indexed spelling.
// local
fn xal_t12_len_slot(fam: String, nargs: i64) -> i64 {
    if ((fam == "vec") && (nargs == 2)) {
        1
    } else if ((!(fam == "vec")) && (nargs == 1)) {
        0
    } else {
        -1
    }
}

/// Splits a top-level length-indexed vector type into `(family . length-expression)`, or nil when
/// the type is not one of the six families applied with a length slot.
pub fn xal_t12_vec_type_parts(ty: Val) -> Val {
    if (!(pairp(ty) && al_truthy(&(xal_proper_list_p(ty))) && symbolp(head(ty)))) {
        None
    } else {
        let fam = xal_t12_vec_family(head(ty));
        let args = tail(ty);
        let n = xal_proper_list_len(args);
        if fam.is_none() {
            None
        } else {
            let slot = xal_t12_len_slot(fam, n);
            if (slot < 0) {
                None
            } else {
                cons(fam, nth(slot, args))
            }
        }
    }
}

/// The element type of a `(vec T N)`, needed to reject `N` used as length AND element variable.
pub fn xal_t12_vec_elem_type(ty: Val) -> Val {
    if (pairp(ty) &&
        al_truthy(&(xal_proper_list_p(ty))) &&
        symbolp(head(ty)) &&
        (xal_t12_vec_family(head(ty)) == "vec") &&
        (xal_proper_list_len(tail(ty)) == 2)) {
        head(tail(ty))
    } else {
        None
    }
}

/// Length variable carried at the top level of a type, when that symbol is bound by the enclosing
/// generic header.  A literal length, an unbound symbol and a non-vector type all yield nil.
pub fn xal_t12_type_lenvar(ty: Val, tparams: Val) -> Option<Symbol> {
    let parts = xal_t12_vec_type_parts(ty);
    if parts.is_none() {
        None
    } else {
        let lv = tail(parts);
        if (symbolp(lv) && (!lv.is_none()) && (!(al_eq(lv, true))) && (!(member(lv, tparams)).is_none())) {
            lv
        } else {
            None
        }
    }
}

/// A length slot holding a symbol the enclosing header does NOT bind is a free length variable and
/// must be rejected fail closed rather than read as an element type or ignored.
pub fn xal_t12_free_lenvar(ty: Val, tparams: Val) -> Option<Symbol> {
    let parts = xal_t12_vec_type_parts(ty);
    if parts.is_none() {
        None
    } else {
        let lv = tail(parts);
        if (symbolp(lv) &&
            (!lv.is_none()) &&
            (!(al_eq(lv, true))) &&
            (!(al_eq(lv, sym("_")))) &&
            (member(lv, tparams)).is_none() &&
            xal_vec_len_lit_p(lv).is_none()) {
            lv
        } else {
            None
        }
    }
}

/// Type arguments of a length-indexed type with its LENGTH slot removed, so a length variable can
/// be looked for in every other position of the same type.
// local
fn xal_t12_vec_nonlen_args(ty: Val, idx: i64, slot: i64, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(ty)) {
        reverse(acc)
    } else {
        xal_t12_vec_nonlen_args(tail(ty), al_wrap((idx + 1)), slot, (if (idx == slot) { acc } else { cons(head(ty), acc) }))
    }
}

/// Does a type mention `lv` anywhere OTHER than in its own top-level length slot?  A header
/// parameter is either a length variable or an element type variable, never both, so any such
/// mention is a clash and is rejected fail closed.
pub fn xal_t12_ty_nonlen_mentions_p(ty: Val, lv: Val) -> bool {
    if al_eq(ty, lv) {
        true
    } else if (!pairp(ty)) {
        None
    } else if (!al_truthy(&(xal_proper_list_p(ty)))) {
        None
    } else {
        let parts = xal_t12_vec_type_parts(ty);
        if parts.is_none() {
            xal_t12_ty_nonlen_list(tail(ty), lv)
        } else {
            xal_t12_ty_nonlen_list(xal_t12_vec_nonlen_args(tail(ty), 0, xal_t12_len_slot_of(ty), None), lv)
        }
    }
}

/// Scans a type-argument list for a non-length mention of a length variable.
pub fn xal_t12_ty_nonlen_list(xs: Val, lv: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t12_ty_nonlen_mentions_p(head(xs), lv))) {
        true
    } else {
        xal_t12_ty_nonlen_list(tail(xs), lv)
    }
}

/// Argument index of the length slot of a length-indexed type (`-1` when it has none).
pub fn xal_t12_len_slot_of(ty: Val) -> i64 {
    if (!(pairp(ty) && al_truthy(&(xal_proper_list_p(ty))) && symbolp(head(ty)))) {
        -1
    } else {
        let fam = xal_t12_vec_family(head(ty));
        if fam.is_none() {
            -1
        } else {
            xal_t12_len_slot(fam, xal_proper_list_len(tail(ty)))
        }
    }
}

/// Builds the modelled length term `(<lenop> subject)` for a length-indexed type, or nil on an
/// unmodelled float lane.
pub fn xal_t12_len_term(ty: Val, subject: Val) -> Val {
    let parts = xal_t12_vec_type_parts(ty);
    if parts.is_none() {
        None
    } else {
        let op = xal_t12_family_lenop(head(parts));
        if op.is_none() {
            None
        } else {
            vec![op, subject]
        }
    }
}

/// Could this length slot hold a symbolic length variable? Used where the enclosing header is not
/// available; the signature audit still rejects a symbol the header does not bind.
pub fn xal_t12_len_sym_p(n: Val) -> bool {
    (
        symbolp(n) &&
        (
            (!n.is_none()) &&
            ((!(al_eq(n, true))) && ((!(al_eq(n, sym("_")))) && (!al_truthy(&(xal_known_type_sym_p(n))))))
        )
    )
}

/// Accepts a length slot that is either a literal within the existing cap or a symbol the type
/// environment binds as a 0-arity parameter, so a genuinely free symbol stays rejected.
pub fn xal_t12_vlen_slot_ok_p(n: Val, tmap: Val) -> bool {
    if (!xal_vec_len_lit_p(n).is_none()) {
        true
    } else {
        if al_truthy(&(xal_t12_len_sym_p(n))) {
            if (!tmap.is_none()) {
                (if tmap.contains_key(n) { xal_tmap_entry_is_zero_p(tmap.get(n)) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Is this internal kind a symbol-valued one? Both plain `sym` and a closed `(symset ...)` are
/// `AVal` in Lean, so equality between them is ordinary AVal equality.
pub fn xal_t12_symish_p(k: Val) -> bool {
    (if al_eq(k, sym("sym")) { true } else { xal_t12_symset_kind_p(k) })
}

/// Are two operand kinds admissible for `eq` / `equal` as symbol values? `AVal` has decidable
/// equality in the prelude and the runtime compares interned symbols by value, so the model agrees.
pub fn xal_t12_sym_cmp_ok_p(a: Val, b: Val) -> bool {
    (if al_truthy(&(xal_t12_symish_p(a))) { xal_t12_symish_p(b) } else { None })
}

/// Every bare-symbol key of one `case` arm, or nil when the arm carries a key the closed-union
/// translation cannot turn into an `AVal.sym` test.
// local
fn xal_t12_arm_key_names(ks: Val, acc: Vec<String>) -> Option<Vec<String>> {
    if (!pairp(ks)) {
        reverse(acc)
    } else if al_truthy(&(xal_t12_sym_ok_p(head(ks)))) {
        xal_t12_arm_key_names(tail(ks), cons(head(ks).to_string(), acc))
    } else {
        None
    }
}

/// Accumulates the member names an arm list covers; nil as soon as an arm is a catch-all or carries
/// a key that is not a bare symbol, since neither case needs the last-arm rewrite.
// local
fn xal_t12_cover_loop(cls: Val, acc: HashMap<String, bool>) -> Option<HashMap<String, bool>> {
    if (!pairp(cls)) {
        acc
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && pairp(tail(cl)))) {
            None
        } else if (al_eq(head(cl), true) || al_eq(head(cl), sym("else"))) {
            None
        } else {
            let keys = head(cl);
            let nms = xal_t12_arm_key_names((if (pairp(keys) && al_truthy(&(xal_proper_list_p(keys)))) { keys } else { vec![keys] }), None);
            if nms.is_none() {
                None
            } else {
                xal_t12_cover_loop(tail(cls), xal_t12_put_names(nms, acc))
            }
        }
    }
}

/// Adds a list of covered member names to the coverage set.
// local
fn xal_t12_put_names(nms: Vec<String>, acc: HashMap<String, bool>) -> HashMap<String, bool> {
    if nms.is_none() {
        acc
    } else {
        xal_t12_put_names(tail(nms), map_put(acc, head(nms), true))
    }
}

/// Is every member of the closed union covered by the accumulated arm keys?
// local
fn xal_t12_covers_all_p(members: Vec<String>, seen: HashMap<String, bool>) -> bool {
    if members.is_none() {
        true
    } else if seen.contains_key(head(members)) {
        xal_t12_covers_all_p(tail(members), seen)
    } else {
        None
    }
}

/// Replaces the key list of the final clause with `else`.
// local
fn xal_t12_last_as_else(cls: Val, acc: Vec<Val>) -> Val {
    if (!pairp(cls)) {
        reverse(acc)
    } else if tail(cls).is_none() {
        xal_rev_append(acc, vec![cons(sym("else"), tail(head(cls)))])
    } else {
        xal_t12_last_as_else(tail(cls), cons(head(cls), acc))
    }
}

/// Drops one member name from a sorted singleton-symbol member list, used by false-branch `(eq x 's)` narrowing.
pub fn xal_t12_drop_member(nm: String, xs: Vec<String>, acc: Vec<String>) -> Vec<String> {
    if xs.is_none() {
        reverse(acc)
    } else if (head(xs) == nm) {
        xal_t12_drop_member(nm, tail(xs), acc)
    } else {
        xal_t12_drop_member(nm, tail(xs), cons(head(xs), acc))
    }
}

/// Narrows a `(symset ...)` or `sym` variable in `vt` under an `(eq x 's)` / `(equal 's x)` test and polarity.
pub fn xal_t12_vt_narrow_sym_eq(a: Val, b: Val, truth: bool, vt: HashMap<Val, Val>) -> HashMap<Val, Val> {
    let an = xal_t12_symlit_name(a);
    let bn = xal_t12_symlit_name(b);
    let v = (if (symbolp(a) && (!bn.is_none())) { a } else { (if (symbolp(b) && (!an.is_none())) { b } else { None }) });
    let nm = (if an.is_none() { bn } else { an });
    if (v.is_none() || nm.is_none() || (!vt.contains_key(v))) {
        vt
    } else {
        let k = vt.get(v);
        if al_truthy(&(xal_t12_symset_kind_p(k))) {
            let ms = xal_t12_symset_members(k);
            if al_truthy(&(truth)) {
                if al_truthy(&(xal_t12_member_p(nm, ms))) {
                    map_put(vt, v, vec![sym("symset"), nm])
                } else {
                    vt
                }
            } else {
                let rest = xal_t12_drop_member(nm, ms, None);
                if rest.is_none() {
                    vt
                } else {
                    map_put(vt, v, cons(sym("symset"), rest))
                }
            }
        } else if (al_truthy(&(truth)) && al_eq(k, sym("sym"))) {
            map_put(vt, v, vec![sym("symset"), nm])
        } else {
            vt
        }
    }
}

/// Turns the LAST arm of a `case` that is exhaustive over a closed singleton symbol union into the
/// final `else` branch.  Sound only because the audit pass statically enforces exhaustiveness and
/// the entry membership disjunction is a hypothesis on every theorem about the definition; the
/// clause list is returned unchanged whenever either condition is not met, which fails closed.
pub fn xal_t12_case_exhaustive_else(clauses: Val, sk: Val) -> Val {
    if (!al_truthy(&(xal_t12_symset_kind_p(sk)))) {
        clauses
    } else {
        let seen = xal_t12_cover_loop(clauses, HashMap::new());
        if ((!seen.is_none()) && al_truthy(&(xal_t12_covers_all_p(xal_t12_symset_members(sk), seen)))) {
            xal_t12_last_as_else(clauses, None)
        } else {
            clauses
        }
    }
}

