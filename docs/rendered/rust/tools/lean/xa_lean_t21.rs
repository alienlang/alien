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

/// Closed-world dyn elimination for alien-lean: thread forms are expanded first (the Lean front end expands them
/// only after the trait pass), the reach set honours `--roots`, and `pre` is the program before module flattening.
pub fn xal_t21_dyn_desugar(forms: Val, pre: Val, roots: Val) -> Val {
    if (!al_truthy(&(xat21_has_dyn_p(vec![forms])))) {
        cons(true, forms)
    } else {
        xal_let_ok(
            xf(xal_expand_thread_forms(forms))(),
            xat21_dyn_desugar(xf, pre, xal_t18b_compute_reach(xf, roots))
        )
    }
}

/// True for a `(dyn spec)` type form.
pub fn xal_t21_dyn_type_p(e: Val) -> bool {
    if pairp(e) {
        (if al_truthy(&(xat21_is(head(e), "dyn"))) { (xat21_plen(e) == 2) } else { None })
    } else {
        None
    }
}

/// Module rewriting of a `dyn` spec: the trait head names a definition (traits live in the module's definition
/// map, not its type map), so it is qualified like a function name; the rest of the spec is rewritten as types.
pub fn xal_t21_rw_dyn_spec(spec: Val, tpset: Val, env: Val) -> Val {
    if al_truthy(&(xat21_name_p(spec))) {
        xal_mod_rw_sym(spec, None, None, env)
    } else if (pairp(spec) && al_truthy(&(xat21_name_p(head(spec))))) {
        xal_let_ok(
            (hd(xal_mod_rw_sym(head(spec), None, None, env)))(tl(xal_mod_rw_type(tail(spec), tpset, env))),
            cons(true, cons(hd, tl))
        )
    } else {
        xal_mod_rw_type(spec, tpset, env)
    }
}

/// Module rewriting of a `(dyn spec)` type form.
pub fn xal_t21_rw_dyn_type(e: Val, tpset: Val, env: Val) -> Val {
    xal_let_ok((sp(xal_t21_rw_dyn_spec(nth(1, e), tpset, env)))(), cons(true, vec![head(e), sp]))
}

/// Scope-aware closedness (Section 5.5 rule 1): `xal-t12-pred-closed-p` delegates here.
pub fn xal_t21_pred_closed_p(e: Val, binder: Val) -> bool {
    (xat21_pred_free_bad(vec![e], vec![binder])).is_none()
}

/// Refinement front end for alien-lean (Sections 5.4 and 5.5), run on the raw program.
pub fn xal_t21_refine_desugar(forms: Val) -> Val {
    xat21_refine_desugar(forms)
}

