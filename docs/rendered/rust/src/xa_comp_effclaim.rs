// [Alien pure view (rust) | 27 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True when `t0` claims in the NEGATIVE reading: its holder must SUPPLY a value carrying a definite effect contract, so letting it flow into `any` or a bare `fn` hands that obligation to code nothing checks. A bare
/// nominal name claims through the negative table (`xa-gtyp-nom-negclaim-p`).
pub fn xa_gtyp_eff_claim_neg_p(t0: Val, subst: Val) -> Val {
    if stringp(t0) {
        xa_gtyp_nom_negclaim_p(t0, subst)
    } else {
        (if pairp(t0) { xa_gtyp_eff_claim_pol_p(vec![cons(t0, None)], subst, 0) } else { None })
    }
}

/// Worklist step of `xa-gtyp-any-claim-pair-bad-p`: pushes the paired children of two same-shaped terms.
pub fn xa_gtyp_any_claim_push(a: Val, b: Val, rem: Val) -> Val {
    if (pairp(a).is_none() || pairp(b).is_none()) {
        rem
    } else if (al_truthy(&(xa_gtrec_term_p(a))) && al_truthy(&(xa_gtrec_term_p(b)))) {
        xa_gtrec_claim_pairs(a, b, rem)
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

/// True when collapsing `t1` (`("g"/"m" name args)`) to a bare container or nominal name drops a negative effect
/// obligation that its readers would then see as `any`: one owed through a covariant argument or a literal slot
/// (`(list pure-g)` as `list`), or a user nominal's own fields. Invariant and contravariant arguments are left to the
/// either-polarity erasure rule (`xa-gtyp-eff-erase-args-bad-p`), so a typed pure-protocol pid still meets a bare pid.
pub fn xa_gtyp_erase_neg_p(t1: Val, subst: Val) -> Val {
    if pairp(t1) {
        if ((head(t1) == "g") || (head(t1) == "m")) {
            al_or(
                xa_gtyp_nom_negclaim_p(t1, subst),
                || al_or(
                    xa_gtyp_erase_neg_args_p(nth(1, t1), xa_gtyp_inv_mode(nth(1, t1)), nth(2, t1), 0, subst),
                    || xa_gtyp_any_neg_p(xa_nth_safe(3, t1), subst)
                )
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Worker of `xa-gtyp-erase-neg-p` over the type arguments `args` of `name` from position `idx`.
pub fn xa_gtyp_erase_neg_args_p(name: Val, mode: Val, args: Val, idx: Val, subst: Val) -> Val {
    if pairp(args).is_none() {
        None
    } else {
        let m = xa_gtyp_inv_mode_at(name, mode, idx, subst);
        if ((!(al_eq(m, sym("strict")))) &&
            (!(al_eq(m, sym("contra")))) &&
            al_truthy(&(xa_gtyp_eff_claim_neg_p(head(args), subst)))) {
            true
        } else {
            xa_gtyp_erase_neg_args_p(name, mode, tail(args), (idx + 1), subst)
        }
    }
}

/// True when a type of the list `ts` (nil or not a list: none) owes a negative effect obligation.
pub fn xa_gtyp_any_neg_p(ts: Val, subst: Val) -> Val {
    if pairp(ts).is_none() {
        None
    } else if al_truthy(&(xa_gtyp_eff_claim_neg_p(head(ts), subst))) {
        true
    } else {
        xa_gtyp_any_neg_p(tail(ts), subst)
    }
}

/// Join result `r` of two branch types, kept as their closed union when a side owes a negative effect obligation that
/// `r` no longer owes (the gradual join widened it to `any`, a bare `fn` or a bare container): `(if c 1 pure-g)` is no
/// `any` for `funcall` to feed, and `(if c (vec 1 2) (make-Box pure-g))` no bare `vec` for `at` to read. A result
/// demanding bottom where a side owed the obligation (a function meet taking `(Opt __err__)`) accepts nothing there,
/// so it stands.
pub fn xa_gtyp_join_keep_neg(r: Val, d1: Val, d2: Val, subst: Val) -> Val {
    if ((al_truthy(&(xa_gtyp_eff_claim_neg_p(d1, subst))) ||
            al_truthy(&(xa_gtyp_eff_claim_neg_p(d2, subst)))) &&
        (xa_gtyp_eff_claim_neg_p(r, subst)).is_none() &&
        (xa_gtyp_bot_pos_loop(vec![cons(r, None)], subst, 0, None)).is_none()) {
        xa_gtyp_mk_or(vec![d1, d2])
    } else {
        r
    }
}

/// `xa-gtyp-join-keep-neg` over a whole branch join of `t1` and `t2`, whose `(type . dyn)` answer is `res`, so every
/// arm of `xa-gtyp-join-eval` (`values`, fixed-length vectors, failed variable joins included) keeps the obligation.
pub fn xa_gtyp_join_top_keep_neg(t1: Val, t2: Val, res: Val) -> Val {
    let subst = head(tail(res));
    if (al_truthy(&(xa_gtyp_eff_claim_neg_p(t1, subst))) ||
        al_truthy(&(xa_gtyp_eff_claim_neg_p(t2, subst)))) {
        cons(
            xa_gtyp_join_keep_neg(head(res), xa_gtyp_resolve_eval(t1, subst, None), xa_gtyp_resolve_eval(t2, subst, None), subst),
            tail(res)
        )
    } else {
        res
    }
}

/// Element type answer `res` (`(type . dyn)`) of `at`/`vec-ref` on `t0` at index form `idx`, refused when it is `any`
/// while `t0` owes a negative effect obligation: a dynamic index into a `(struct Box (f (fn ((fn (i64) i64 !pure))
/// i64)))`, or an index into a union holding one, would read `f` as `any` for `funcall` to feed an impure callback.
/// Slot 0 of a struct or ADT is its tag, which every generated predicate and accessor reads.
pub fn xa_gtyp_vecref_neg_chk(hn: Val, t0: Val, idx: Val, state: Val, res: Val) -> Val {
    if (head(res).is_none() &&
        (!((idx == 0) && stringp(t0) && al_truthy(&(xa_typ_is_struct_p(t0))))) &&
        al_truthy(&(xa_gtyp_eff_claim_neg_p(t0, head(tail(res)))))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": ", concat(hn, concat(" cannot type an element of ", concat(xa_gtyp_fmt_eval(t0, head(tail(res)), None), concat(", which holds a value owing an effect obligation (give it a precise type, or read a struct field", " with a literal index or its accessor)"))))))));
    } else {
        res
    }
}

/// `(type . dyn1)` of `(at x idx)`, literal `idx >= 1`, on a struct or ADT `t0` the declared-field path does not type
/// (type metadata `tm`): a slot of an ADT owing a negative effect obligation is the closed union of that slot over
/// the variants holding it, so `(at (Live pure-g) 1)` keeps its callback contract; otherwise the slot's base type.
pub fn xa_gtyp_nom_at_type(t0: Val, idx: Val, tm: Val, st0: Val, dyn1: Val) -> Val {
    let nt = if ((!tm.is_none()) &&
            al_truthy(&(nth(3, tm))) &&
            al_truthy(&(xa_gtyp_nom_negclaim_p(t0, head(dyn1))))) {
        xa_gtyp_adt_held_slots(nth(2, tm), idx, xa_gtyp_tm_own_tmap(tm), st0, None)
    } else {
        None
    };
    cons(
        if nt.is_none() {
            xa_gtyp_norm_base(xa_typ_st_field(t0, idx, st0))
        } else {
            xa_gtyp_mk_or(nt)
        },
        dyn1
    )
}

/// Declared types of slot `idx` over the variants `vars` of an ADT that hold it (nil when none does), its own
/// parameters read through `tmap`.
pub fn xa_gtyp_adt_held_slots(vars: Val, idx: Val, tmap: Val, st0: Val, acc: Val) -> Val {
    if vars.is_none() {
        reverse(acc)
    } else if (pairp(head(vars)).is_none() || (xa_list_len(tail(head(vars))) < idx)) {
        xa_gtyp_adt_held_slots(tail(vars), idx, tmap, st0, acc)
    } else {
        xa_gtyp_adt_held_slots(tail(vars), idx, tmap, st0, cons(xa_gtyp_raw_eval(nth((idx - 1), tail(head(vars))), tmap, st0, None), acc))
    }
}

/// At `(apply f a1 ... an xs)` or `(spawn f xs)` with `f` of unknown or bare `fn` type, or a `functionp`-refined type
/// parameter, checks every argument and spread element as one filling an `any` parameter (`xa-gtyp-chk-apply-claims`):
/// nothing checks what such a callee does with a value owing a negative effect obligation, so `(apply f (list
/// pure-g))` is refused as `(id-untyped pure-g)` is.
pub fn xa_gtyp_chk_apply_unk_callee(hn: Val, arg_vals: Val, args_orig: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if (((hn == "apply") || ((hn == "spawn") && (xa_list_len(arg_vals) == 2))) &&
        pairp(arg_vals) &&
        pairp(tail(arg_vals)) &&
        al_truthy(&({
            let ft0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
            (ft0.is_none() || ((ft0 == "fn") || (xa_gtyp_tp_ref_kind(ft0) == "fn")))
        }))) {
        let lo = (if pairp(args_orig) { head(reverse(args_orig)) } else { None });
        let n = (xa_list_len(arg_vals) + (if (pairp(lo) && al_truthy(&(xa_proper_list_p(lo)))) { xa_list_len(lo) } else { 1 }));
        xa_gtyp_chk_apply_claims(
            hn,
            tail(arg_vals),
            (if pairp(args_orig) { tail(args_orig) } else { None }),
            xa_gtyp_any_params(n, None),
            env,
            state,
            dyn_
        )
    } else {
        dyn_
    }
}

/// `n` parameters of unknown type (`any`), as a parameter type list.
pub fn xa_gtyp_any_params(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_gtyp_any_params((n - 1), cons(None, acc))
    }
}

/// Join of a gradual `any` with the other branch's type: the claiming side when that side owes an effect obligation (widening it away would drop it), else `any` as before.
pub fn xa_gtyp_join_any_claim(d1: Val, d2: Val, subst: Val) -> Val {
    if (d1.is_none() && al_truthy(&(xa_gtyp_eff_claim_neg_p(d2, subst)))) {
        xa_gtyp_join_any_keep(d2, subst)
    } else if (d2.is_none() && al_truthy(&(xa_gtyp_eff_claim_neg_p(d1, subst)))) {
        xa_gtyp_join_any_keep(d1, subst)
    } else {
        None
    }
}

/// The claiming side `d` a join with `any` keeps, once message 18 admits the unknown side flowing into it
/// (`xa-nt-gchk-refined-in`): the joined value may be the unknown one, so `(if c x use2)`, with `use2` taking and
/// returning a `Port`, must not read `x`'s result as a `Port`. A `d` that also makes a positive effect claim or holds
/// bottom (`xa-gtyp-eff-cast-bad-p`, a `(Router !pure)` field beside a `Port`-taking one) is refused: keeping it would
/// cast the unknown side into that claim, and widening it to `any` would drop the obligation.
pub fn xa_gtyp_join_any_keep(d: Val, subst: Val) -> Val {
    let _r = xa_nt_gchk_refined_in(None, d, xa_sb_get_val(" ?st0", subst), subst);
    if al_truthy(&(xa_gtyp_eff_cast_bad_p(d, subst))) {
        panic!("{}", concat("Type error: a value of type any cannot be joined with ", concat(xa_gtyp_fmt_eval(d, subst, None), ", which owes an effect obligation and makes an effect claim (give the unknown side a precise type)")));
    } else {
        d
    }
}

/// Result of a fold (`map-fold`, `pfold`) whose initial value or step result `d` meets an unknown other side: `d` when
/// it owes a negative effect obligation (the join with `any` keeps it, `xa-gtyp-join-any-claim`), `any` when it makes a
/// positive claim or holds bottom (the unknown side may be returned), else `d`.
pub fn xa_gtyp_fold_unk_join(d: Val, subst: Val) -> Val {
    if al_truthy(&(xa_gtyp_eff_claim_neg_p(d, subst))) {
        xa_gtyp_join_any_claim(None, d, subst)
    } else if al_truthy(&(xa_gtyp_claim_bot_p(vec![d], subst))) {
        None
    } else {
        d
    }
}

/// Refuses calling (`funcall`, `apply`, `spawn` or a direct call, named `hn`) the `functionp`-refined type parameter
/// `ft` once a generic re-check marks it as owing a negative effect obligation: its instance takes a refined newtype or
/// trusts a pure callback, while neither the arguments nor the result are typed here. Returns t otherwise.
pub fn xa_gtyp_tp_fn_neg_chk(hn: Val, ft: Val, state: Val, subst: Val) -> Val {
    if al_truthy(&(xa_gtyp_eff_claim_neg_p(ft, subst))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": ", concat(hn, concat(" cannot call functionp-refined type parameter of type ", concat(xa_gtyp_fmt_eval(ft, subst, None), ", whose instance owes an effect obligation (give the parameter a precise function type)")))))));
    } else {
        true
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

/// True when `hn` called with one argument is an unmodified compiler-generated struct or ADT predicate
/// (`xa-gtyp-gen-pred-p`): it only tests its argument's tag, so a value owing a negative effect obligation may
/// reach its `any` parameter without escaping, as `(Box-p u)` does when it narrows a `(or str Box)` union.
pub fn xa_gtyp_gen_pred_call_p(hn: Val, argc: Val, state: Val) -> Val {
    let n = (if stringp(hn) { hn.len() } else { 0 });
    if (argc == 1) {
        if (n > 2) {
            if (al_at(hn, al_wrap((n - 2))) == 45) {
                if ((al_at(hn, al_wrap((n - 1))) == 112) || (al_at(hn, al_wrap((n - 1))) == 80)) {
                    {
                        let st0 = state[3];
                        let base = (&string_downcase(hn)[0..al_wrap((n - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                        if al_truthy(&(al_or(xa_sb_has_p(concat("struct:", base), st0), || xa_sb_has_p(concat("data:", base), st0)))) {
                            xa_gtyp_gen_pred_p(hn, base, state[1], st0)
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
    } else {
        None
    }
}

/// Checks call arguments passed to an all-`any` signature: every actual must owe no negative effect obligation (`xa-gtyp-eff-claim-neg-p`), matching `xa-gtyp-chk-arg-pairs` on expected `nil` slots, and no function taking a refined newtype may meet the `any` parameter (message 18, `xa-nt-gchk-refined-unk`); a generated struct or ADT predicate is exempt (`xa-gtyp-gen-pred-call-p`).
pub fn xa_gtyp_chk_any_args(hn: Val, args: Val, state: Val, dyn_: Val) -> Val {
    if al_truthy(&(xa_gtyp_gen_pred_call_p(hn, xa_list_len(args), state))) {
        dyn_
    } else {
        let _nt = xa_nt_gchk_refined_unk(args, state, dyn_);
        xa_gtyp_chk_any_args_loop(hn, args, state, dyn_)
    }
}

/// Worker of `xa-gtyp-chk-any-args` raising the direct call's type error on the first obligated actual.
pub fn xa_gtyp_chk_any_args_loop(hn: Val, args: Val, state: Val, dyn_: Val) -> Val {
    if args.is_none() {
        dyn_
    } else {
        let ta = head(args);
        if al_truthy(&(xa_gtyp_eff_claim_neg_p(ta, head(dyn_)))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected any, got ", xa_gtyp_fmt_eval(ta, head(dyn_), None)))))));
        } else {
            xa_gtyp_chk_any_args_loop(hn, tail(args), state, dyn_)
        }
    }
}

