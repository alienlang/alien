// [Alien pure view (rust) | 6 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

/// Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`), or nil if invalid.
pub fn xao_t21a_field_name(f: Val) -> Val {
    let n = xao_proper_list_len(f);
    if (n == 3) {
        "val"
    } else if ((n == 4) && al_truthy(&(xao_non_nil_sym_p(nth(3, f))))) {
        let fn_ = string_downcase((nth(3, f)).to_string());
        if ((fn_.len() == 0) || (fn_ == "_") || (fn_ == "p") || al_truthy(&(xao_str_has_slash(fn_)))) {
            None
        } else {
            fn_
        }
    } else {
        None
    }
}

/// Validate the syntactic shape of a `(newtype Hdr Base [field])` declaration and return `#(ok name entry)`.
pub fn xao_t21a_collect_entry(f: Val, seen: Val) -> Vec<Val> {
    let fn_ = xao_t21a_field_name(f);
    if (fn_.is_none() || (!al_truthy(&(xao_type_hdr_valid_p(head(tail(f))))))) {
        vec![None, "", None]
    } else {
        let hdr = head(tail(f));
        let name = string_downcase(xao_type_hdr_name(hdr).to_string());
        let aps = xao_lower_syms_loop(xao_type_hdr_params(hdr), None);
        let ent = vec![sym("nominal"), aps, nth(2, f), sym("newtype")];
        if (al_truthy(&(xao_reserved_type_alias_name_p(name))) ||
            al_truthy(&(xao_str_has_slash(name))) ||
            seen.contains_key(name)) {
            vec![None, "", None]
        } else {
            vec![true, name, ent]
        }
    }
}

/// True when `s` is `!<name>` naming a declared 0-arity newtype in `cur-al` (for affine newtype params like `!Buf`).
pub fn xao_t21a_bang_newtype_p(s: String, cur_al: Val) -> bool {
    if (!cur_al.is_none()) {
        if (s.len() > 1) {
            if (al_at(s, 0) == 33) {
                {
                    let tail_2 = (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    if cur_al.contains_key(tail_2) {
                        {
                            let ent = cur_al.get(tail_2);
                            (
                                vecp(ent) &&
                                (
                                    (ent.len() >= 4) &&
                                    (
                                        al_eq(al_at(ent, 0), sym("nominal")) &&
                                        (al_eq(al_at(ent, 3), sym("newtype")) && (al_at(ent, 1)).is_none())
                                    )
                                )
                            )
                        }
                    } else {
                        None
                    }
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

/// Validate a newtype's base type expression under its header's `(tpset, epset)` and `aliases` scope.
pub fn xao_t21a_validate_base(base: Val, tpset: Val, epset: Val, aliases: Val) -> bool {
    xao_type_expr_loop_eff_ctx(
        vec![vec![base, None, None, HashMap::new(), 0, None]],
        tpset,
        epset,
        true,
        aliases
    )
}

/// Record the type name and generated helpers (`make-<n>`, `<n>-p`, `<n>-<field>`, `<n>-with-<field>`) in the shadow set.
pub fn xao_t21a_shadow_newtype(f: Val, acc: XaoUniqShadowSet) -> XaoUniqShadowSet {
    let sn_sym = xao_type_hdr_name(head(tail(f)));
    let fn_ = xao_t21a_field_name(f);
    if (sn_sym.is_none() || fn_.is_none()) {
        acc
    } else {
        let sn = sn_sym.to_string();
        let m1: XaoUniqShadowSet = xao_put_sym_type(acc, sn_sym);
        let m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol(concat("make-", sn)));
        let m3: XaoUniqShadowSet = xao_put_sym_both(m2, string_to_symbol(concat(sn, "-p")));
        let m4: XaoUniqShadowSet = xao_put_sym_both(m3, string_to_symbol(concat(sn, "-", fn_)));
        xao_put_sym_both(m4, string_to_symbol(concat(sn, "-with-", fn_)))
    }
}

/// Record fail-closed taint on `<n>-<field>` when a newtype's base resolves to `int` or `num`.
pub fn xao_t21a_taint_newtype(f: Val, acc: XaoSymAnyMap, aliases: Val) -> XaoSymAnyMap {
    let sn_sym = xao_type_hdr_name(head(tail(f)));
    let fn_ = xao_t21a_field_name(f);
    if (sn_sym.is_none() || fn_.is_none()) {
        acc
    } else {
        let sn = string_downcase(sn_sym.to_string());
        let kind = xao_decl_result_taint_kind_al(nth(2, f), aliases);
        if kind.is_none() {
            acc
        } else {
            xao_taints_put_sym(acc, string_to_symbol(concat(sn, "-", fn_)), kind)
        }
    }
}

