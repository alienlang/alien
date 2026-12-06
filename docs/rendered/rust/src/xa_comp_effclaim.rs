// [Alien pure view (rust) | 12 fns, 0 structs | 0 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand

/// True when `t0` claims in the NEGATIVE reading: its holder must SUPPLY a value carrying a definite effect contract, so letting it flow into `any` or a bare `fn` hands that obligation to code nothing checks.
pub fn xa_gtyp_eff_claim_neg_p(t0: Val, subst: Val) -> Val {
    (if pairp(t0) { xa_gtyp_eff_claim_pol_p(vec![cons(t0, None)], subst, 0) } else { None })
}

/// Worklist step of `xa-gtyp-any-claim-pair-bad-p`: pushes the paired children of two same-shaped terms.
pub fn xa_gtyp_any_claim_push(a: Val, b: Val, rem: Val) -> Val {
    if (pairp(a).is_none() || pairp(b).is_none()) {
        rem
    } else if ((head(a) == "fn") && (head(b) == "fn") && (xa_list_len(nth(1, a)) == xa_list_len(nth(1, b)))) {
        cons(cons(nth(2, a), nth(2, b)), xa_gtyp_push_pairs(nth(1, a), nth(1, b), rem))
    } else if (((head(a) == "g") || (head(a) == "m")) &&
        ((head(b) == "g") || (head(b) == "m")) &&
        (nth(1, a) == nth(1, b)) &&
        (xa_list_len(nth(2, a)) == xa_list_len(nth(2, b)))) {
        xa_gtyp_push_pairs(nth(2, a), nth(2, b), rem)
    } else if ((head(a) == "?") && (head(b) == "?")) {
        cons(cons(nth(1, a), nth(1, b)), rem)
    } else if ((head(a) == "vn") && (head(b) == "vn")) {
        cons(cons(nth(2, a), nth(2, b)), rem)
    } else if ((head(a) == "u") && (head(b) == "u")) {
        cons(cons(nth(1, a), nth(1, b)), cons(cons(nth(2, a), nth(2, b)), rem))
    } else {
        rem
    }
}

/// True when some `(actual . expected)` pair in `stk` puts a gradual `any` against a claiming type ANYWHERE inside the two terms: `(Sink !e (list any))` versus `(Sink !e (list HO))` hides it one level below the top.
pub fn xa_gtyp_any_claim_pair_bad_p(stk: Val, subst: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let pr = head(stk);
        let a = xa_gtyp_deref(head(pr), subst);
        let b = xa_gtyp_deref(tail(pr), subst);
        let rem = tail(stk);
        let effp = ((pairp(a) && (head(a) == "eff")) || (pairp(b) && (head(b) == "eff")));
        if (n > (4 * xa_gtyp_size_lim())) {
            true
        } else if al_truthy(&(effp)) {
            xa_gtyp_any_claim_pair_bad_p(rem, subst, (n + 1))
        } else if (a.is_none() && al_truthy(&(xa_gtyp_eff_cast_bad_at_p(sym("strict"), b, subst)))) {
            true
        } else if (b.is_none() && al_truthy(&(xa_gtyp_eff_cast_bad_at_p(sym("strict"), a, subst)))) {
            true
        } else if (a.is_none() || b.is_none()) {
            xa_gtyp_any_claim_pair_bad_p(rem, subst, (n + 1))
        } else {
            xa_gtyp_any_claim_pair_bad_p(xa_gtyp_any_claim_push(a, b, rem), subst, (n + 1))
        }
    }
}

/// `xa-gtyp-eff-cast-bad-p` for a type-argument position of variance `m`: an invariant or contravariant position reads both polarities, every other keeps the positive one; the bottom-slot half is unchanged.
pub fn xa_gtyp_eff_cast_bad_at_p(m: Val, t2: Val, subst: Val) -> Val {
    if (!t2.is_none()) {
        if (!(t2 == "__err__")) {
            al_or(
                xa_gtyp_eff_claim_p(vec![t2], subst, 0),
                || al_or(
                    if (al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) {
                        xa_gtyp_eff_claim_neg_p(t2, subst)
                    } else {
                        None
                    },
                    || xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_pol(vec![t2], true, None), subst, 0, None)
                )
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// True when an invariant or contravariant argument position of two same-head generic applications pairs a gradual `any` with a claiming type, which let `(Sink !e any)` forge a `(Sink !e HO)`; a nominal `("eff" ...)` argument is exempt, as in `xa-gtyp-push-g-args`.
pub fn xa_gtyp_claim_any_args_bad_p(name: Val, mode: Val, as_: Val, bs: Val, subst: Val, idx: Val) -> Val {
    if (as_.is_none() || bs.is_none()) {
        None
    } else {
        let m = xa_gtyp_inv_mode_at(name, mode, idx, subst);
        let a = xa_gtyp_deref(head(as_), subst);
        let b = xa_gtyp_deref(head(bs), subst);
        let effp = ((pairp(a) && (head(a) == "eff")) || (pairp(b) && (head(b) == "eff")));
        if ((al_eq(m, sym("strict")) || al_eq(m, sym("contra")) || al_eq(m, sym("inv"))) &&
            effp.is_none() &&
            al_truthy(&(xa_gtyp_any_claim_pair_bad_p(vec![cons(a, b)], subst, 0)))) {
            true
        } else {
            xa_gtyp_claim_any_args_bad_p(name, mode, tail(as_), tail(bs), subst, (idx + 1))
        }
    }
}

/// Per-position variance check of two same-head generic applications plus the guard above (the direct unification and its deferred re-check both apply them).
pub fn xa_gtyp_inv_args_claim_ok_p(name: Val, mode: Val, as_: Val, bs: Val, subst: Val) -> Val {
    if al_truthy(&(xa_gtyp_inv_args_ok_p(name, mode, as_, bs, subst, 0))) {
        (xa_gtyp_claim_any_args_bad_p(name, mode, as_, bs, subst, 0)).is_none()
    } else {
        None
    }
}

/// Pushes a `map` field's type arguments onto the variance worklist: the key is invariant for type parameters (`'invt` keeps a nested effect parameter covariant, Wave-T11 Feature 2), the value keeps the enclosing polarity.
pub fn xa_gtyp_tvar_push_map(args: Val, pol: Val, rem: Val) -> Val {
    let r1 = (if pairp(args) { cons(cons(head(args), sym("invt")), rem) } else { rem });
    if (pairp(args) && pairp(tail(args))) {
        cons(cons(head(tail(args)), pol), r1)
    } else {
        r1
    }
}

/// True when `a` makes a definite effect claim in either polarity.
pub fn xa_gtyp_eff_claim_either_p(a: Val, subst: Val) -> Val {
    al_or(xa_gtyp_eff_claim_p(vec![a], subst, 0), || xa_gtyp_eff_claim_neg_p(a, subst))
}

/// True when one call argument needs no unification: an expected `any` takes any actual that owes no effect obligation, and an unknown actual meets any expected type that claims nothing.
pub fn xa_gtyp_arg_skip_p(ta: Val, tk: Val, dyn_: Val) -> Val {
    (
        (tk.is_none() && (xa_gtyp_eff_claim_neg_p(ta, head(dyn_))).is_none()) ||
        (
            ta.is_none() &&
            (xa_gtyp_eff_cast_bad_p(tk, xa_gtyp_absorb_unk_deep(tk, head(dyn_)))).is_none()
        )
    )
}

/// Join of a gradual `any` with the other branch's type: the claiming side when that side owes an effect obligation (widening it away would drop it), else `any` as before.
pub fn xa_gtyp_join_any_claim(d1: Val, d2: Val, subst: Val) -> Val {
    if (d1.is_none() && al_truthy(&(xa_gtyp_eff_claim_neg_p(d2, subst)))) {
        d2
    } else if (d2.is_none() && al_truthy(&(xa_gtyp_eff_claim_neg_p(d1, subst)))) {
        d1
    } else {
        None
    }
}

/// Refines a surviving closed-union member under a numeric predicate outcome, matching scalar narrowing: a held
/// `fixnump` makes an `int` or `num` member `i64`, a held `integerp` / `numberp` makes a `num` member `int` and a held
/// `f64p` makes it `f64`, while a failed `f64p` leaves a `num` member `int` and a failed `integerp` / `numberp` `f64`.
pub fn xa_gtyp_or_refine_mem(bn: Val, m: Val, truth: Val) -> Val {
    if (al_truthy(&(truth)) && (bn == "fixnump") && ((m == "int") || (m == "num"))) {
        "i64"
    } else if (!(m == "num")) {
        m
    } else if (bn == "f64p") {
        if al_truthy(&(truth)) {
            "f64"
        } else {
            "int"
        }
    } else if ((bn == "integerp") || (bn == "numberp")) {
        if al_truthy(&(truth)) {
            "int"
        } else {
            "f64"
        }
    } else {
        m
    }
}

/// Checks call arguments passed to an all-`any` signature: every actual must owe no negative effect obligation (`xa-gtyp-eff-claim-neg-p`), matching `xa-gtyp-chk-arg-pairs` on expected `nil` slots.
pub fn xa_gtyp_chk_any_args(hn: Val, args: Val, state: Val, dyn_: Val) -> Val {
    if args.is_none() {
        dyn_
    } else {
        let ta = head(args);
        if (pairp(ta) && al_truthy(&(xa_gtyp_eff_claim_neg_p(ta, head(dyn_))))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected any, got ", xa_gtyp_fmt_eval(ta, head(dyn_), None)))))));
        } else {
            xa_gtyp_chk_any_args(hn, tail(args), state, dyn_)
        }
    }
}

