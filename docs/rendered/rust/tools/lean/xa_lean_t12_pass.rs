// [Alien pure view (rust) | 100 fns, 0 structs | 0 effectful]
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

/// Pairs an error message with the failure convention the pass uses throughout.
// local
fn xal_t12_err(msg: String) -> (bool, Val) {
    cons(None, msg)
}

/// Is this top-level form a function declaration the pass must rewrite?
// local
fn xal_t12_defun_form_p(f: Val) -> bool {
    if pairp(f) {
        if al_truthy(&(xal_proper_list_p(f))) {
            if (xal_proper_list_len(f) >= 4) {
                al_or(
                    xaln_tag_p(f, sym("def")),
                    || al_or(
                        xaln_tag_p(f, sym("def-")),
                        || al_or(xaln_tag_p(f, sym("defun")), || xaln_tag_p(f, sym("defun-local")))
                    )
                )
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

/// Lowercased head name of a top-level form, or the empty string for anything unreadable.
// local
fn xal_t12_head_name(f: Val) -> String {
    if (pairp(f) &&
        al_truthy(&(xal_proper_list_p(f))) &&
        symbolp(head(f)) &&
        (!head(f).is_none()) &&
        (!(al_eq(head(f), true)))) {
        string_downcase(head(f).to_string())
    } else {
        ""
    }
}

/// A declaration is pure when it carries no capability spec or an explicitly pure one; only a pure
/// function may ASSUME an implicit precondition, matching the existing literal length-index gate.
// local
fn xal_t12_pure_p(hascap: bool, rawcap: Val) -> bool {
    if hascap.is_none() {
        true
    } else {
        let cv = xal_parse_fn_cap_spec(rawcap);
        ((!cv.is_none()) && al_eq(al_at(cv, 0), sym("pure")))
    }
}

/// Classifies a 0-arity `(type N target)` target as a Wave-T12 declaration: a closed singleton
/// symbol union, a refinement, or nil when the target belongs to the existing alias machinery.
// local
fn xal_t12_alias_kind(target: Val, tmap: Val) -> Option<Symbol> {
    if (!xal_t12_symset_kind(target).is_none()) {
        sym("symset")
    } else if al_truthy(&(xal_t12_refine_form_p(target, tmap))) {
        sym("refine")
    } else {
        None
    }
}

/// Collects the Wave-T12 alias declarations, keyed by name, and reports the malformed spellings
/// (a bad quoted datum, a one-arm union, a duplicate member, a zero-predicate refinement).
// local
fn xal_t12_collect_aliases(forms: Val, tmap: Val, acc: HashMap<Val, Val>) -> (bool, Val) {
    if (!pairp(forms)) {
        cons(true, acc)
    } else {
        let f = head(forms);
        if (!((xal_t12_head_name(f) == "type") &&
            (xal_proper_list_len(f) == 3) &&
            symbolp(head(tail(f))) &&
            (!head(tail(f)).is_none()))) {
            xal_t12_collect_aliases(tail(forms), tmap, acc)
        } else {
            let nm = head(tail(f));
            let target = nth(2, f);
            let serr = xal_t12_symtype_error(target);
            let oerr = if al_truthy(&(xal_t12_refine_form_p(target, tmap))) {
                xal_t12_refine_open_error(target)
            } else {
                None
            };
            if (!serr.is_none()) {
                xal_t12_err(serr)
            } else if al_truthy(&(xal_t12_refine_zero_pred_p(target, tmap))) {
                xal_t12_err(concat("Type error: refinement type alias ", nm.to_string(), " declares a binder but no predicate: ", format_sexp(target)))
            } else if (!oerr.is_none()) {
                xal_t12_err(oerr)
            } else {
                let k = xal_t12_alias_kind(target, tmap);
                if k.is_none() {
                    xal_t12_collect_aliases(tail(forms), tmap, acc)
                } else {
                    xal_t12_collect_aliases(tail(forms), tmap, map_put(acc, nm, cons(k, target)))
                }
            }
        }
    }
}

/// Forwards a plain `(type M2 M1)` alias onto M1's Wave-T12 meaning, so a value of type M2 carries
/// the same implicit facts.  Without this a union reached through a second alias would be typed but
/// carry no entry disjunction, which is exactly the hypothesis the `case` translation relies on.
// local
fn xal_t12_forward_aliases(forms: Val, acc: HashMap<Val, Val>, n: i64) -> HashMap<Val, Val> {
    if (n <= 0) {
        acc
    } else {
        let next = xal_t12_forward_pass(forms, acc);
        if (next.len() == acc.len()) {
            acc
        } else {
            xal_t12_forward_aliases(forms, next, al_wrap((n - 1)))
        }
    }
}

/// One forwarding pass over the declaration list.
// local
fn xal_t12_forward_pass(forms: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        if ((xal_t12_head_name(f) == "type") &&
            (xal_proper_list_len(f) == 3) &&
            symbolp(head(tail(f))) &&
            (!head(tail(f)).is_none()) &&
            (!acc.contains_key(head(tail(f)))) &&
            symbolp(nth(2, f)) &&
            (!((nth(2, f)).is_none())) &&
            acc.contains_key(nth(2, f))) {
            xal_t12_forward_pass(tail(forms), map_put(acc, head(tail(f)), acc.get(nth(2, f))))
        } else if ((xal_t12_head_name(f) == "type") &&
            (xal_proper_list_len(f) == 3) &&
            symbolp(head(tail(f))) &&
            (!head(tail(f)).is_none()) &&
            (!acc.contains_key(head(tail(f)))) &&
            pairp(nth(2, f)) &&
            al_truthy(&(xal_proper_list_p(nth(2, f)))) &&
            symbolp(head(nth(2, f))) &&
            al_truthy(&(xal_t18_compound_ctr_head_p(xal_unbang_type_str(head(nth(2, f)))))) &&
            al_truthy(&(xal_t18_has_ref_anywhere_p(nth(2, f), acc, None, 16)))) {
            xal_t12_forward_pass(tail(forms), map_put(acc, head(tail(f)), cons(sym("ctr"), nth(2, f))))
        } else {
            xal_t12_forward_pass(tail(forms), acc)
        }
    }
}

/// Resolves every declared refinement alias eagerly, so a direct or mutual cycle is rejected even
/// when nothing in the program ever uses the alias.
// local
fn xal_t12_validate_aliases(ks: Val, amap: HashMap<Val, Val>, tmap: Val) -> Option<String> {
    if (!pairp(ks)) {
        None
    } else {
        let k = head(ks);
        let ent = amap.get(k);
        let r = if al_eq(head(ent), sym("refine")) {
            xal_t12_resolve_refine(tail(ent), amap, tmap, map_put(HashMap::new(), k, true), 32)
        } else {
            cons(true, None)
        };
        if head(r).is_none() {
            tail(r)
        } else {
            xal_t12_validate_aliases(tail(ks), amap, tmap)
        }
    }
}

/// Expands one refinement alias chain into `(base . predicates)`, substituting each outer binder
/// into the inherited predicates and rejecting direct or mutual cycles with a clear message.
// local
fn xal_t12_resolve_refine(ty: Val, amap: HashMap<Val, Val>, tmap: Val, active: HashMap<Val, bool>, depth: i64) -> (bool, Val) {
    if (depth <= 0) {
        xal_t12_err("Type error: refinement type alias expansion depth exceeded")
    } else if (!(al_truthy(&(xal_t12_refine_form_p(ty, tmap))))) {
        xal_t12_err(concat("Type error: malformed refinement type ", format_sexp(ty)))
    } else {
        let base = head(ty);
        let binder = head(tail(ty));
        let own = tail(tail(ty));
        if active.contains_key(base) {
            xal_t12_err(concat("Type error: cyclic refinement type alias involving ", base.to_string()))
        } else if (amap.contains_key(base) && al_eq(head(amap.get(base)), sym("refine"))) {
            let inner = xal_t12_resolve_refine(tail(amap.get(base)), amap, tmap, map_put(active, base, true), al_wrap((depth - 1)));
            if head(inner).is_none() {
                inner
            } else {
                let ib = head(tail(inner));
                let ipreds = tail(tail(inner));
                let ibinder = head(tail(tail(amap.get(base))));
                let lifted = xal_t12_subst_list(ipreds, ibinder, binder, None);
                cons(true, cons(ib, xal_append_fast(lifted, own)))
            }
        } else if amap.contains_key(base) {
            xal_t12_err(concat("Type error: refinement base ", base.to_string(), " is a singleton symbol type, which carries no refinable value"))
        } else {
            cons(true, cons(base, own))
        }
    }
}

/// Resolves a declared alias name used in a value position into its Wave-T12 meaning:
/// `(symset . <type>)` keeps a type, `(refine base . preds)` erases to the base plus predicates.
// local
fn xal_t12_lookup_alias(ty: Val, amap: HashMap<Val, Val>, tmap: Val) -> Option<(Val, Val)> {
    if (symbolp(ty) && (!ty.is_none()) && amap.contains_key(ty)) {
        amap.get(ty)
    } else {
        None
    }
}

/// Membership disjunction of a closed singleton symbol union over a subject expression; this is
/// the exact fact `'ok` / `(or 'get 'post)` means, in the form the contract pipeline translates.
// local
fn xal_t12_symset_fact(members: Vec<String>, subject: Val, acc: Vec<Val>) -> Val {
    if members.is_none() {
        let xs = reverse(acc);
        if xs.is_none() {
            None
        } else if tail(xs).is_none() {
            head(xs)
        } else {
            cons(sym("or"), xs)
        }
    } else {
        xal_t12_symset_fact(tail(members), subject, cons(vec![sym("eq"), subject, vec![sym("quote"), string_to_symbol(head(members))]], acc))
    }
}

/// Rewrites one annotated type and returns `(vec 'ok new-type fact)`, where `fact` is the implicit
/// contract the annotation contributes over `subject` (nil when it contributes none).
// local
fn xal_t12_rw_type(ty: Val, subject: Val, amap: HashMap<Val, Val>, tmap: Val, srefs: HashMap<Val, Val>) -> Vec<Val> {
    let serr = xal_t12_symtype_error(ty);
    let al = xal_t12_lookup_alias(ty, amap, tmap);
    if (!serr.is_none()) {
        vec![None, serr]
    } else if ((!al.is_none()) && al_eq(head(al), sym("symset"))) {
        xal_t12_sym_subject(tail(al), subject)
    } else if ((!al.is_none()) && al_eq(head(al), sym("ctr"))) {
        let cr = xal_t18_rw_container(tail(al), subject, amap, tmap);
        if al_eq(al_at(cr, 0), sym("none")) {
            vec![sym("ok"), ty, None]
        } else {
            cr
        }
    } else if (!al.is_none()) {
        let r = xal_t12_resolve_refine(tail(al), amap, tmap, map_put(HashMap::new(), ty, true), 32);
        if head(r).is_none() {
            vec![None, tail(r)]
        } else {
            vec![
                sym("ok"),
                head(tail(r)),
                xal_t12_conj(xal_t12_subst_list(tail(tail(r)), head(tail(tail(al))), subject, None))
            ]
        }
    } else if (pairp(ty) &&
        al_truthy(&(xal_proper_list_p(ty))) &&
        (xal_proper_list_len(ty) == 2) &&
        symbolp(head(ty)) &&
        (string_downcase(head(ty).to_string()) == "?") &&
        (!((xal_t12_lookup_alias(head(tail(ty)), amap, tmap)).is_none())) &&
        al_eq(head(xal_t12_lookup_alias(head(tail(ty)), amap, tmap)), sym("refine"))) {
        let inner = head(tail(ty));
        let ial = xal_t12_lookup_alias(inner, amap, tmap);
        let r = xal_t12_resolve_refine(tail(ial), amap, tmap, map_put(HashMap::new(), inner, true), 32);
        if head(r).is_none() {
            vec![None, tail(r)]
        } else {
            vec![
                sym("ok"),
                vec![sym("?"), head(tail(r))],
                vec![
                    sym("if"),
                    vec![sym("null"), subject],
                    true,
                    xal_t12_conj(xal_t12_subst_list(tail(tail(r)), head(tail(tail(ial))), subject, None))
                ]
            ]
        }
    } else if (!xal_t12_symset_kind(ty).is_none()) {
        xal_t12_sym_subject(ty, subject)
    } else if al_truthy(&(xal_t12_refine_form_p(ty, tmap))) {
        vec![
            None,
            concat("Type error: inline refinement type ", format_sexp(ty), " is not allowed in parameter or return position; declare a (type ...) alias")
        ]
    } else if al_truthy(&(xal_t12_refine_zero_pred_p(ty, tmap))) {
        vec![
            None,
            concat("Type error: refinement type declares a binder but no predicate: ", format_sexp(ty))
        ]
    } else if (!((xal_t12_struct_invariant(ty, subject, srefs)).is_none())) {
        vec![sym("ok"), ty, xal_t12_struct_invariant(ty, subject, srefs)]
    } else if (pairp(ty) &&
        al_truthy(&(xal_proper_list_p(ty))) &&
        (xal_proper_list_len(ty) == 2) &&
        symbolp(head(ty)) &&
        (string_downcase(head(ty).to_string()) == "?") &&
        (!((xal_t12_struct_invariant(head(tail(ty)), subject, srefs)).is_none()))) {
        vec![
            sym("ok"),
            ty,
            vec![
                sym("if"),
                vec![sym("null"), subject],
                true,
                xal_t12_struct_invariant(head(tail(ty)), subject, srefs)
            ]
        ]
    } else {
        let cr = xal_t18_rw_container(ty, subject, amap, tmap);
        if al_eq(al_at(cr, 0), sym("none")) {
            vec![sym("ok"), ty, None]
        } else {
            cr
        }
    }
}

/// Keeps a closed singleton symbol union as a type and pairs it with its membership disjunction.
// local
fn xal_t12_sym_subject(ty: Val, subject: Val) -> Vec<Val> {
    let k = xal_t12_symset_kind(ty);
    if k.is_none() {
        vec![None, concat("Type error: not a closed singleton symbol union: ", format_sexp(ty))]
    } else {
        vec![sym("ok"), ty, xal_t12_symset_fact(xal_t12_symset_members(k), subject, None)]
    }
}

/// Conjoins every refined-field invariant of a declared struct or ADT, instantiated at the
/// accessors of one subject value, so the invariant travels with the value through contracts.
pub fn xal_t12_struct_invariant(ty: Val, subject: Val, srefs: HashMap<Val, Val>) -> Val {
    if (!(symbolp(ty) && (!ty.is_none()) && srefs.contains_key(ty))) {
        None
    } else {
        xal_t12_conj(xal_t12_field_facts(srefs.get(ty), subject, None))
    }
}

/// Instantiates each `(accessor . predicates)` entry of a type's invariant list at `subject`.
pub fn xal_t12_field_facts(entries: Val, subject: Val, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(entries)) {
        reverse(acc)
    } else {
        let e = head(entries);
        let acc_sym = head(e);
        let binder = head(tail(e));
        let preds = tail(tail(e));
        let term = vec![acc_sym, subject];
        xal_t12_field_facts(tail(entries), subject, xal_rev_append(reverse(xal_t12_subst_list(preds, binder, term, None)), acc))
    }
}

/// Fresh binder for a field invariant derived from a symbol-union field type, which has no
/// user-written binder of its own.
// local
fn xal_t12_field_binder() -> Symbol {
    sym("__xal_t12_fv")
}

/// Rewrites one field type and yields `(vec 'ok new-type binder preds)`; `binder` is nil when the
/// field carries no Wave-T12 invariant.
// local
fn xal_t12_rw_field_type(ty: Val, amap: HashMap<Val, Val>, tmap: Val) -> Vec<Val> {
    let b = xal_t12_field_binder();
    let nt_hit = (if al_truthy(&(xal_t21a_ntbase_p(ty))) { None } else { xal_t21a_field_ntref(ty, amap, b) });
    let serr = xal_t12_symtype_error(ty);
    let al = xal_t12_lookup_alias(ty, amap, tmap);
    if al_truthy(&(xal_t21a_ntbase_p(ty))) {
        xal_t21a_rw_ntbase(ty, amap, tmap)
    } else if (!nt_hit.is_none()) {
        nt_hit
    } else if (!serr.is_none()) {
        vec![None, serr]
    } else if ((!al.is_none()) && al_eq(head(al), sym("symset"))) {
        vec![
            sym("ok"),
            tail(al),
            b,
            vec![xal_t12_symset_fact(xal_t12_symset_members(xal_t12_symset_kind(tail(al))), b, None)]
        ]
    } else if ((!al.is_none()) && al_eq(head(al), sym("ctr"))) {
        vec![
            None,
            concat("Lean verify error: refined container ", ty.to_string(), " is only modelled at function parameter and return boundaries")
        ]
    } else if (!al.is_none()) {
        let r = xal_t12_resolve_refine(tail(al), amap, tmap, map_put(HashMap::new(), ty, true), 32);
        if head(r).is_none() {
            vec![None, tail(r)]
        } else {
            vec![sym("ok"), head(tail(r)), head(tail(tail(al))), tail(tail(r))]
        }
    } else if (pairp(ty) &&
        al_truthy(&(xal_proper_list_p(ty))) &&
        (xal_proper_list_len(ty) == 2) &&
        symbolp(head(ty)) &&
        (string_downcase(head(ty).to_string()) == "?") &&
        (!((xal_t12_lookup_alias(head(tail(ty)), amap, tmap)).is_none())) &&
        al_eq(head(xal_t12_lookup_alias(head(tail(ty)), amap, tmap)), sym("refine"))) {
        let inner = head(tail(ty));
        let ial = xal_t12_lookup_alias(inner, amap, tmap);
        let r = xal_t12_resolve_refine(tail(ial), amap, tmap, map_put(HashMap::new(), inner, true), 32);
        if head(r).is_none() {
            vec![None, tail(r)]
        } else {
            vec![
                sym("ok"),
                vec![sym("?"), head(tail(r))],
                head(tail(tail(ial))),
                vec![vec![sym("if"), vec![sym("null"), head(tail(tail(ial)))], true, xal_t12_conj(tail(tail(r)))]]
            ]
        }
    } else if (!xal_t12_symset_kind(ty).is_none()) {
        vec![
            sym("ok"),
            ty,
            b,
            vec![xal_t12_symset_fact(xal_t12_symset_members(xal_t12_symset_kind(ty)), b, None)]
        ]
    } else if (al_truthy(&(xal_t12_refine_form_p(ty, tmap))) &&
        (!((xal_t12_lookup_alias(head(ty), amap, tmap)).is_none())) &&
        al_eq(head(xal_t12_lookup_alias(head(ty), amap, tmap)), sym("refine"))) {
        vec![
            None,
            concat("Type error: inline refined field may not refine the refinement alias ", head(ty).to_string(), "; declare a named (type ...) chain instead")
        ]
    } else if (al_truthy(&(xal_t12_refine_form_p(ty, tmap))) && (!xal_t12_refine_open_error(ty).is_none())) {
        vec![None, xal_t12_refine_open_error(ty)]
    } else if al_truthy(&(xal_t12_refine_form_p(ty, tmap))) {
        let r = xal_t12_resolve_refine(ty, amap, tmap, HashMap::new(), 32);
        if head(r).is_none() {
            vec![None, tail(r)]
        } else {
            vec![sym("ok"), head(tail(r)), head(tail(ty)), tail(tail(r))]
        }
    } else if al_truthy(&(xal_t12_refine_zero_pred_p(ty, tmap))) {
        vec![
            None,
            concat("Type error: refined field declares a binder but no predicate: ", format_sexp(ty))
        ]
    } else if (!((xal_t18_check_field_ctr(ty, amap, tmap)).is_none())) {
        vec![None, xal_t18_check_field_ctr(ty, amap, tmap)]
    } else {
        vec![sym("ok"), ty, None, None]
    }
}

/// Rewrites fields for constructor checks, retaining their proofs only in the ADT model.
// local
fn xal_t12_rw_fields(fs: Val, idx: i64, accfn: impl Fn(Val) -> Val, amap: HashMap<Val, Val>, tmap: Val, adt: bool, facc: Vec<Val>, iacc: Vec<Val>, cacc: Vec<Val>) -> (bool, Val) {
    if (!pairp(fs)) {
        cons(true, vec![reverse(facc), reverse(iacc), reverse(cacc)])
    } else {
        let fld = head(fs);
        if (!(pairp(fld) &&
            al_truthy(&(xal_proper_list_p(fld))) &&
            (xal_proper_list_len(fld) == 2) &&
            symbolp(head(fld)) &&
            (!head(fld).is_none()))) {
            xal_t12_rw_fields(tail(fs), al_wrap((idx + 1)), accfn, amap, tmap, adt, cons(fld, facc), iacc, cacc)
        } else {
            let r = xal_t12_rw_field_type(head(tail(fld)), amap, tmap);
            if (al_at(r, 0)).is_none() {
                xal_t12_err(al_at(r, 1))
            } else if (al_at(r, 2)).is_none() {
                xal_t12_rw_fields(tail(fs), al_wrap((idx + 1)), accfn, amap, tmap, adt, cons(fld, facc), iacc, cacc)
            } else {
                let base = al_at(r, 1);
                let binder = al_at(r, 2);
                let preds = al_at(r, 3);
                let ty = (if al_truthy(&(adt)) { xal_t14_ref_type(base, binder, preds) } else { base });
                let nf = vec![head(fld), ty];
                let ent = cons(accfn(head(fld)), cons(binder, preds));
                let cent = cons(idx, cons(binder, preds));
                xal_t12_rw_fields(tail(fs), al_wrap((idx + 1)), accfn, amap, tmap, adt, cons(nf, facc), cons(ent, iacc), cons(cent, cacc))
            }
        }
    }
}

/// Rewrites a `struct` declaration, recording its accessor invariants (for parameter and return
/// positions) and its constructor and `-with-` obligations.
// local
fn xal_t12_rw_struct(f: Val, amap: HashMap<Val, Val>, tmap: Val, srefs: HashMap<Val, Val>, crefs: HashMap<Val, Val>) -> (bool, Val) {
    let hdr = (if pairp(tail(f)) { xal_parse_type_header(head(tail(f))) } else { None });
    if hdr.is_none() {
        cons(true, vec![f, srefs, crefs])
    } else {
        let sn = al_at(hdr, 0);
        let fields = xal_defstruct_raw_fields_with(tail(tail(f)), tmap, al_at(hdr, 2));
        let r = xal_t12_rw_fields(fields, 0, (|fn_| {
            xal_struct_op_sym_get(sn, fn_)
        }), xal_t12_amap_minus_tparams(amap, al_at(hdr, 1)), tmap, None, None, None, None);
        if head(r).is_none() {
            r
        } else {
            let info = tail(r);
            let nfs = al_at(info, 0);
            let ents = al_at(info, 1);
            let cents = al_at(info, 2);
            let nf = if (pairp(nfs) && tail(nfs).is_none() && pairp(head(nfs)) && pairp(head(head(nfs)))) {
                vec![head(f), head(tail(f)), nfs]
            } else {
                cons(head(f), cons(head(tail(f)), nfs))
            };
            if ents.is_none() {
                cons(true, vec![f, srefs, crefs])
            } else {
                cons(
                    true,
                    vec![
                        nf,
                        map_put(srefs, sn, ents),
                        xal_t12_add_setter_refs(sn, cents, map_put(crefs, xal_struct_op_sym_make(sn), cents), nfs)
                    ]
                )
            }
        }
    }
}

/// A declaration's own type parameters shadow same-named aliases inside its fields, as in the compiler: `a` in
/// `(data (G a) (Mk (v a)))` is the parameter even when `(type a ...)` declares a refinement.
// local
fn xal_t12_amap_minus_tparams(amap: HashMap<Val, Val>, tps: Val) -> HashMap<Val, Val> {
    if (!pairp(tps)) {
        amap
    } else if (symbolp(head(tps)) && amap.contains_key(head(tps))) {
        xal_t12_amap_minus_tparams(map_del(amap, head(tps)), tail(tps))
    } else {
        xal_t12_amap_minus_tparams(amap, tail(tps))
    }
}

/// Registers the `-with-<field>` obligation of every refined field: the setter takes the record
/// first, so the checked argument sits at index 1.
// local
fn xal_t12_add_setter_refs(sn: Val, cents: Val, crefs: HashMap<Val, Val>, nfs: Val) -> HashMap<Val, Val> {
    if (!pairp(cents)) {
        crefs
    } else {
        let e = head(cents);
        let fidx = head(e);
        let fld = nth(fidx, nfs);
        let setter = xal_struct_op_sym_set(sn, head(fld));
        xal_t12_add_setter_refs(sn, tail(cents), map_put(crefs, setter, vec![cons(1, tail(e))]), nfs)
    }
}

/// Rewrites one `data` variant, registering its constructor obligations under the variant name.
// local
fn xal_t12_rw_variant(v: Val, amap: HashMap<Val, Val>, tmap: Val, crefs: HashMap<Val, Val>, acc: Vec<Val>) -> (bool, Val) {
    if (!(pairp(v) && al_truthy(&(xal_proper_list_p(v))) && symbolp(head(v)) && (!head(v).is_none()))) {
        cons(true, cons(cons(v, acc), crefs))
    } else {
        let vn = head(v);
        let r = xal_t12_rw_fields(tail(v), 0, (|fn_| {
            xal_sym_perm(concat(vn.to_string(), "-", fn_.to_string()))
        }), amap, tmap, true, None, None, None);
        if head(r).is_none() {
            r
        } else {
            let info = tail(r);
            let cents = al_at(info, 2);
            let nv = (if cents.is_none() { v } else { cons(vn, al_at(info, 0)) });
            cons(true, cons(cons(nv, acc), (if cents.is_none() { crefs } else { map_put(crefs, vn, cents) })))
        }
    }
}

/// Rewrites every variant of a `data` declaration in order.
// local
fn xal_t12_rw_variants(vs: Val, amap: HashMap<Val, Val>, tmap: Val, crefs: HashMap<Val, Val>, acc: Vec<Val>) -> (bool, Val) {
    if (!pairp(vs)) {
        cons(true, cons(reverse(acc), crefs))
    } else {
        let r = xal_t12_rw_variant(head(vs), amap, tmap, crefs, acc);
        if head(r).is_none() {
            r
        } else {
            xal_t12_rw_variants(tail(vs), amap, tmap, tail(tail(r)), head(tail(r)))
        }
    }
}

/// Rewrites a `data` declaration's refined variant fields and collects the constructor obligations.
/// The original form is kept untouched when no variant field carried a Wave-T12 annotation.
// local
fn xal_t12_rw_data(f: Val, amap: HashMap<Val, Val>, tmap: Val, crefs: HashMap<Val, Val>) -> (bool, Val) {
    let hdr = (if pairp(tail(f)) { xal_parse_type_header(head(tail(f))) } else { None });
    let r = xal_t12_rw_variants(tail(tail(f)), xal_t12_amap_minus_tparams(amap, (if hdr.is_none() { None } else { al_at(hdr, 1) })), tmap, crefs, None);
    if head(r).is_none() {
        r
    } else if (tail(tail(r)) == crefs) {
        cons(true, cons(f, crefs))
    } else {
        cons(true, cons(cons(head(f), cons(head(tail(f)), head(tail(r)))), tail(tail(r))))
    }
}

/// Rewrites a raw parameter list element by element, preserving the `(x T)` / `(x T pred)` /
/// bare-symbol / `&rest` spellings and accumulating one implicit fact per Wave-T12 annotation.
// local
fn xal_t12_rw_params(ps: Val, amap: HashMap<Val, Val>, tmap: Val, srefs: HashMap<Val, Val>, pacc: Vec<Val>, facts: Vec<Val>) -> (bool, Val) {
    if ps.is_none() {
        cons(true, cons(reverse(pacc), reverse(facts)))
    } else if (!pairp(ps)) {
        cons(true, cons(xal_append_fast(reverse(pacc), ps), reverse(facts)))
    } else if al_truthy(&(xal_rest_sym_p(head(ps)))) {
        if al_truthy(&(xal_t12_rest_has_t12_p(tail(ps), amap, tmap))) {
            xal_t12_err("Type error: a Wave-T12 refinement or singleton symbol type is not allowed on a &rest parameter")
        } else {
            cons(true, cons(xal_append_fast(reverse(pacc), ps), reverse(facts)))
        }
    } else {
        let p = head(ps);
        if (!(pairp(p) &&
            al_truthy(&(xal_proper_list_p(p))) &&
            ((xal_proper_list_len(p) == 2) || (xal_proper_list_len(p) == 3)) &&
            symbolp(head(p)) &&
            (!head(p).is_none()))) {
            xal_t12_rw_params(tail(ps), amap, tmap, srefs, cons(p, pacc), facts)
        } else {
            let r = xal_t12_rw_type(head(tail(p)), head(p), amap, tmap, srefs);
            if (al_at(r, 0)).is_none() {
                xal_t12_err(al_at(r, 1))
            } else {
                let np = if (xal_proper_list_len(p) == 2) {
                    vec![head(p), al_at(r, 1)]
                } else {
                    vec![head(p), al_at(r, 1), nth(2, p)]
                };
                xal_t12_rw_params(tail(ps), amap, tmap, srefs, cons(np, pacc), (if (al_at(r, 2)).is_none() { facts } else { cons(al_at(r, 2), facts) }))
            }
        }
    }
}

/// Does a `&rest` tail carry a Wave-T12 annotation the pass cannot model? Such a parameter is
/// rejected rather than silently losing its refinement.
// local
fn xal_t12_rest_has_t12_p(rest: Val, amap: HashMap<Val, Val>, tmap: Val) -> bool {
    if (!pairp(rest)) {
        None
    } else if (pairp(head(rest)) &&
        al_truthy(&(xal_proper_list_p(head(rest)))) &&
        (xal_proper_list_len(head(rest)) == 2)) {
        let ty = head(tail(head(rest)));
        if (!((xal_t12_lookup_alias(ty, amap, tmap)).is_none())) {
            true
        } else {
            (if (!xal_t12_symset_kind(ty).is_none()) { true } else { xal_t12_refine_form_p(ty, tmap) })
        }
    } else {
        None
    }
}

/// Rewrites a declared return type into its base plus the implicit `ensures` obligation on `result`.
// local
fn xal_t12_rw_ret(rawret: Val, amap: HashMap<Val, Val>, tmap: Val, srefs: HashMap<Val, Val>) -> Vec<Val> {
    if rawret.is_none() {
        vec![sym("ok"), rawret, None]
    } else {
        xal_t12_rw_type(rawret, sym("result"), amap, tmap, srefs)
    }
}

/// Reports a length index that is not at the TOP LEVEL of a parameter or return type; nested
/// occurrences stay rejected exactly as they are for a literal index.
// local
fn xal_t12_nested_lenvar_p(ty: Val, top_p: bool, tparams: Val) -> bool {
    if (!pairp(ty)) {
        None
    } else if (!al_truthy(&(xal_proper_list_p(ty)))) {
        None
    } else if ((!al_truthy(&(top_p))) &&
        ((!((xal_t12_type_lenvar(ty, tparams)).is_none())) ||
            al_truthy(&({
                let p = xal_t12_vec_type_parts(ty);
                (if (!p.is_none()) { xal_t21c_lin_shape_p(tail(p)) } else { None })
            })))) {
        true
    } else {
        xal_t12_nested_lenvar_list(tail(ty), tparams)
    }
}

/// Walks the type-argument list looking for a nested length index.
// local
fn xal_t12_nested_lenvar_list(xs: Val, tparams: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t12_nested_lenvar_p(head(xs), None, tparams))) {
        true
    } else {
        xal_t12_nested_lenvar_list(tail(xs), tparams)
    }
}

/// Collects the parameters whose top-level type carries length variable `lv` on a MODELLED base,
/// in declaration order; float lanes contribute nothing, so they never become an anchor.
// local
fn xal_t12_lenvar_params(names: Val, types: Val, lv: Val, tparams: Val, acc: Vec<Val>) -> Vec<Val> {
    if ((!pairp(names)) || (!pairp(types))) {
        reverse(acc)
    } else {
        let ty = head(types);
        xal_t12_lenvar_params(tail(names), tail(types), lv, tparams, if (al_eq(xal_t12_type_lenvar(ty, tparams), lv) &&
                (!((xal_t12_len_term(ty, head(names))).is_none()))) {
            cons(cons(head(names), ty), acc)
        } else {
            acc
        })
    }
}

/// Emits one relational entry precondition per non-anchor parameter sharing a length variable.
/// Only the EQUALITY is assumed, never an absolute length, which mirrors the compiled entry guard.
// local
fn xal_t12_lenvar_reqs(ps: Vec<Val>, anchor: Val, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(ps)) {
        reverse(acc)
    } else {
        let p = head(ps);
        let lt = xal_t12_len_term(tail(p), head(p));
        let at0 = xal_t12_len_term(tail(anchor), head(anchor));
        xal_t12_lenvar_reqs(tail(ps), anchor, cons(vec![sym("="), lt, at0], acc))
    }
}

/// Builds the implicit length facts of one length variable: the entry preconditions for its
/// parameters and, when the return type carries it, the length-preserving proof obligation.
// local
fn xal_t12_lenvar_facts(lv: Val, names: Val, types: Val, rawret: Val, tparams: Val) -> Vec<Val> {
    let ps = xal_t12_lenvar_params(names, types, lv, tparams, None);
    let ret_has = al_eq(xal_t12_type_lenvar(rawret, tparams), lv);
    let ret_modelled = if al_truthy(&(ret_has)) {
        (!((xal_t12_len_term(rawret, sym("result"))).is_none()))
    } else {
        None
    };
    if (al_truthy(&(ret_has)) && ret_modelled.is_none()) {
        vec![
            None,
            concat("Type error: length variable ", lv.to_string(), " appears in an unmodelled float-lane return type, which carries no provable ", "length obligation")
        ]
    } else if (al_truthy(&(ret_has)) && ps.is_none()) {
        vec![
            None,
            concat("Type error: length variable ", lv.to_string(), " appears in the return type with no modelled anchor parameter to discharge it")
        ]
    } else if ps.is_none() {
        vec![sym("ok"), None, None]
    } else {
        let anchor = head(ps);
        let reqs = xal_t12_lenvar_reqs(tail(ps), anchor, None);
        let ens = if al_truthy(&(ret_modelled)) {
            vec![
                vec![
                    sym("="),
                    xal_t12_len_term(rawret, sym("result")),
                    xal_t12_len_term(tail(anchor), head(anchor))
                ]
            ]
        } else {
            None
        };
        vec![sym("ok"), reqs, ens]
    }
}

/// Rejects a header parameter used as a length variable and an element type variable at once, in
/// ANY position: a bare `(b N)` parameter, a nested `(vec (list N) N)` element, or a `-> N` return.
// local
fn xal_t12_lenvar_elem_clash(types: Val, lv: Val, rawret: Val) -> bool {
    if (!pairp(types)) {
        xal_t12_ty_nonlen_mentions_p(rawret, lv)
    } else if al_truthy(&(xal_t12_ty_nonlen_mentions_p(head(types), lv))) {
        true
    } else {
        xal_t12_lenvar_elem_clash(tail(types), lv, rawret)
    }
}

/// Walks every header type parameter, validating it and accumulating its implicit length facts.
// local
fn xal_t12_lenvar_loop(tps: Val, names: Val, types: Val, rawret: Val, tparams: Val, racc: Vec<Val>, eacc: Vec<Val>) -> (bool, Val) {
    if (!pairp(tps)) {
        cons(true, cons(reverse(racc), reverse(eacc)))
    } else {
        let lv = head(tps);
        if ((xal_t12_lenvar_params(names, types, lv, tparams, None)).is_none() &&
            (!(al_eq(xal_t12_type_lenvar(rawret, tparams), lv))) &&
            (xal_t12_lenvar_any_p(types, lv, tparams)).is_none()) {
            xal_t12_lenvar_loop(tail(tps), names, types, rawret, tparams, racc, eacc)
        } else if al_truthy(&(xal_t12_lenvar_elem_clash(types, lv, rawret))) {
            xal_t12_err(concat("Type error: header parameter ", lv.to_string(), " is used as both a length variable and an element type variable"))
        } else {
            let r = xal_t12_lenvar_facts(lv, names, types, rawret, tparams);
            if (al_at(r, 0)).is_none() {
                xal_t12_err(al_at(r, 1))
            } else {
                xal_t12_lenvar_loop(tail(tps), names, types, rawret, tparams, xal_rev_append(reverse(al_at(r, 1)), racc), xal_rev_append(reverse(al_at(r, 2)), eacc))
            }
        }
    }
}

/// Does any parameter type mention `lv` in its top-level length slot, modelled lane or not?
// local
fn xal_t12_lenvar_any_p(types: Val, lv: Val, tparams: Val) -> bool {
    if (!pairp(types)) {
        None
    } else if al_eq(xal_t12_type_lenvar(head(types), tparams), lv) {
        true
    } else {
        xal_t12_lenvar_any_p(tail(types), lv, tparams)
    }
}

/// Rejects a free (header-unbound) length symbol and a nested length index anywhere in a signature.
// local
fn xal_t12_check_len_shapes(types: Val, rawret: Val, tparams: Val) -> Option<String> {
    if pairp(types) {
        let fv = xal_t12_free_lenvar(head(types), tparams);
        if (!fv.is_none()) {
            concat("Type error: free length variable ", fv.to_string(), " is not bound by the enclosing generic header")
        } else if al_truthy(&(xal_t12_nested_lenvar_p(head(types), true, tparams))) {
            "Type error: a length index is only allowed at the top level of a parameter or return type"
        } else {
            xal_t12_check_len_shapes(tail(types), rawret, tparams)
        }
    } else {
        let fv = xal_t12_free_lenvar(rawret, tparams);
        if (!fv.is_none()) {
            concat("Type error: free length variable ", fv.to_string(), " is not bound by the enclosing generic header")
        } else if al_truthy(&(xal_t12_nested_lenvar_p(rawret, true, tparams))) {
            "Type error: a length index is only allowed at the top level of a parameter or return type"
        } else {
            None
        }
    }
}

/// Is this expression a `case` form? Its key lists are DATUM lists, never calls, so the walker
/// must not descend into them.
// local
fn xal_t12_case_form_p(e: Val) -> bool {
    if pairp(e) {
        if al_truthy(&(xal_proper_list_p(e))) {
            ((xal_proper_list_len(e) >= 2) && al_eq(head(e), sym("case")))
        } else {
            None
        }
    } else {
        None
    }
}

/// Pushes the scrutinee and every clause BODY of a `case` onto the walk stack, skipping the keys.
// local
fn xal_t12_push_case(cls: Val, stk: Vec<Val>) -> Vec<Val> {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        xal_t12_push_case(tail(cls), (if (pairp(cl) && pairp(tail(cl))) { xal_rev_append(tail(cl), stk) } else { stk }))
    }
}

/// Is this expression a `match` form?  Its PATTERNS are binder syntax, not calls: `(Wrap m)` names a
/// constructor pattern, so descending into it would read a constructor application that is not there.
// local
fn xal_t12_match_form_p(e: Val) -> bool {
    if pairp(e) {
        if al_truthy(&(xal_proper_list_p(e))) {
            (
                (xal_proper_list_len(e) >= 2) &&
                (al_eq(head(e), sym("match")) || al_eq(head(e), sym("recv-match")))
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Pushes only the guard and body of every `match` clause, never its pattern.
// local
fn xal_t12_push_match(cls: Val, stk: Vec<Val>) -> Vec<Val> {
    if (!pairp(cls)) {
        stk
    } else {
        let sr = xal_split_match_clause(head(cls));
        xal_t12_push_match(tail(cls), if (al_at(sr, 0)).is_none() {
            stk
        } else {
            xal_rev_append(
                al_at(sr, 4),
                (if al_truthy(&(al_at(sr, 2))) { cons(al_at(sr, 3), stk) } else { stk })
            )
        })
    }
}

/// Collects every compound subexpression of a body, treating `case` key lists and `match` patterns
/// as opaque data so a key or pattern named like an operator can never be mistaken for a call.
// local
fn xal_t12_walk(stk: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if stk.is_none() {
        acc
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if al_truthy(&(xal_t12_case_form_p(e))) {
            xal_t12_walk(cons(head(tail(e)), xal_t12_push_case(tail(tail(e)), rem)), cons(e, acc))
        } else if al_truthy(&(xal_t12_match_form_p(e))) {
            xal_t12_walk(cons(head(tail(e)), xal_t12_push_match(tail(tail(e)), rem)), acc)
        } else if (pairp(e) && al_truthy(&(xal_proper_list_p(e))) && symbolp(head(e)) && (!head(e).is_none())) {
            xal_t12_walk(xal_rev_append(tail(e), rem), cons(e, acc))
        } else if pairp(e) {
            xal_t12_walk(cons(head(e), cons(tail(e), rem)), acc)
        } else {
            xal_t12_walk(rem, acc)
        }
    }
}

/// Every compound node of a function body, in an unspecified but stable order.
// local
fn xal_t12_body_nodes(body: Val) -> Vec<Val> {
    xal_t12_walk(vec![body], None)
}

/// Is every symbol occurring in an argument position of this expression a function parameter?
/// Only such an expression can be lifted into a contract, where no local binding is in scope.
// local
fn xal_t12_params_only_p(e: Val, pset: HashMap<Val, bool>) -> bool {
    if al_truthy(&(xal_t12_quote_form_p(e))) {
        true
    } else if (symbolp(e) && (!e.is_none()) && (!(al_eq(e, true)))) {
        pset.contains_key(e)
    } else if (!pairp(e)) {
        true
    } else if (!al_truthy(&(xal_proper_list_p(e)))) {
        None
    } else if symbolp(head(e)) {
        xal_t12_params_only_list(tail(e), pset)
    } else {
        None
    }
}

/// Applies the parameter-scope test across an argument list.
// local
fn xal_t12_params_only_list(xs: Val, pset: HashMap<Val, bool>) -> bool {
    if (!pairp(xs)) {
        true
    } else if al_truthy(&(xal_t12_params_only_p(head(xs), pset))) {
        xal_t12_params_only_list(tail(xs), pset)
    } else {
        None
    }
}

/// Turns one constructor entry into the obligation its argument must satisfy, or reports that the
/// argument is not expressible as a contract term in parameter scope.
// local
fn xal_t12_ctor_obls(ents: Val, args: Val, pset: HashMap<Val, bool>, what: String, acc: Vec<Val>) -> (bool, Val) {
    if (!pairp(ents)) {
        cons(true, reverse(acc))
    } else {
        let e = head(ents);
        let idx = head(e);
        let binder = head(tail(e));
        let preds = tail(tail(e));
        if (idx >= xal_proper_list_len(args)) {
            cons(true, reverse(acc))
        } else {
            let a = nth(idx, args);
            if (!(al_truthy(&(xal_t12_params_only_p(a, pset))))) {
                xal_t12_err(concat("Lean verify error: cannot discharge the field invariant of ", what, " because argument ", format_sexp(a), " is not expressible over the function parameters"))
            } else {
                xal_t12_ctor_obls(tail(ents), args, pset, what, xal_rev_append(reverse(xal_t12_subst_list(preds, binder, a, None)), acc))
            }
        }
    }
}

/// Collects the field-invariant obligations of every constructor and `-with-` call in a body, so a
/// value that would violate its declared invariant is refuted by the kernel instead of accepted.
// local
fn xal_t12_collect_ctor_ens(nodes: Vec<Val>, crefs: HashMap<Val, Val>, pset: HashMap<Val, bool>, acc: Vec<Val>) -> (bool, Val) {
    if nodes.is_none() {
        cons(true, reverse(acc))
    } else {
        let e = head(nodes);
        if (!(pairp(e) &&
            al_truthy(&(xal_proper_list_p(e))) &&
            symbolp(head(e)) &&
            crefs.contains_key(head(e)))) {
            xal_t12_collect_ctor_ens(tail(nodes), crefs, pset, acc)
        } else {
            let r = xal_t12_ctor_obls(crefs.get(head(e)), tail(e), pset, head(e).to_string(), None);
            if head(r).is_none() {
                r
            } else {
                xal_t12_collect_ctor_ens(tail(nodes), crefs, pset, xal_rev_append(reverse(tail(r)), acc))
            }
        }
    }
}

/// A raw positional vector write could install a field value violating a declared invariant, so it
/// is rejected on any value whose static type is a declared `struct` or `data` type.
// local
fn xal_t12_check_vec_set(nodes: Vec<Val>, tyof: HashMap<Val, Val>, decls: HashMap<Val, bool>) -> Option<String> {
    if nodes.is_none() {
        None
    } else {
        let e = head(nodes);
        if (!(pairp(e) &&
            al_truthy(&(xal_proper_list_p(e))) &&
            (xal_proper_list_len(e) >= 2) &&
            symbolp(head(e)) &&
            (al_eq(head(e), sym("vec-set")) ||
                al_eq(head(e), sym("vec-set!")) ||
                al_eq(head(e), sym("pvec-set")) ||
                al_eq(head(e), sym("put"))) &&
            symbolp(head(tail(e))) &&
            tyof.contains_key(head(tail(e))) &&
            decls.contains_key(tyof.get(head(tail(e)))))) {
            xal_t12_check_vec_set(tail(nodes), tyof, decls)
        } else {
            concat("Lean verify error: ", head(e).to_string(), " on a value of declared type ", tyof.get(head(tail(e))).to_string(), " is rejected: a raw positional write could violate a field invariant")
        }
    }
}

/// Validates one `case` arm key against a symbol-kinded scrutinee, returning the key's name or an
/// error.  A quoted key is the two-element datum `(quote s)`, which `h.equal` never matches
/// against a symbol, so it is rejected rather than silently translated.
// local
fn xal_t12_case_key(k: Val, members: Val, closed: bool) -> (bool, Val) {
    if al_truthy(&(xal_t12_quote_form_p(k))) {
        xal_t12_err(concat("Lean verify error: quoted-symbol case key ", format_sexp(k), " can never match a symbol scrutinee; write the bare key (", format_sexp(head(tail(k))), ")"))
    } else if (!al_truthy(&(xal_t12_sym_ok_p(k)))) {
        if al_truthy(&(closed)) {
            xal_t12_err(concat("Lean verify error: unreachable case key ", format_sexp(k), " against a closed singleton symbol union"))
        } else {
            cons(true, None)
        }
    } else if (al_truthy(&(closed)) && (xal_t12_member_p(k.to_string(), members)).is_none()) {
        xal_t12_err(concat("Lean verify error: unreachable case key ", k.to_string(), " is not a member of the closed singleton symbol union"))
    } else {
        cons(true, k.to_string())
    }
}

/// Walks one arm's key list, rejecting duplicates within the arm and across arms.
// local
fn xal_t12_case_keys(ks: Val, members: Val, closed: bool, seen: HashMap<String, bool>) -> (bool, Val) {
    if (!pairp(ks)) {
        cons(true, seen)
    } else {
        let r = xal_t12_case_key(head(ks), members, closed);
        if head(r).is_none() {
            r
        } else if tail(r).is_none() {
            xal_t12_case_keys(tail(ks), members, closed, seen)
        } else if seen.contains_key(tail(r)) {
            xal_t12_err(concat("Lean verify error: duplicate case key ", tail(r), " in a case over a symbol scrutinee"))
        } else {
            xal_t12_case_keys(tail(ks), members, closed, map_put(seen, tail(r), true))
        }
    }
}

/// Validates every arm of one `case`, returning the set of covered members and whether a `t`/`else`
/// catch-all arm is present.  A catch-all always satisfies coverage and is never redundant.
// local
fn xal_t12_case_arms(cls: Val, members: Val, closed: bool, seen: HashMap<String, bool>, catch_all: bool) -> (bool, Val) {
    if (!pairp(cls)) {
        cons(true, cons(seen, catch_all))
    } else {
        let cl = head(cls);
        if (!(pairp(cl) && pairp(tail(cl)))) {
            xal_t12_case_arms(tail(cls), members, closed, seen, catch_all)
        } else {
            let keys = head(cl);
            if (al_eq(keys, true) || al_eq(keys, sym("else"))) {
                xal_t12_case_arms(tail(cls), members, closed, seen, true)
            } else {
                let r = xal_t12_case_keys((if (pairp(keys) && al_truthy(&(xal_proper_list_p(keys)))) { keys } else { vec![keys] }), members, closed, seen);
                if head(r).is_none() {
                    r
                } else {
                    xal_t12_case_arms(tail(cls), members, closed, tail(r), catch_all)
                }
            }
        }
    }
}

/// Names the first union member no arm covers, so the diagnostic points at the missing arm.
// local
fn xal_t12_first_uncovered(members: Val, seen: HashMap<String, bool>) -> Option<String> {
    if (!pairp(members)) {
        None
    } else if seen.contains_key(head(members)) {
        xal_t12_first_uncovered(tail(members), seen)
    } else {
        head(members)
    }
}

/// Checks one `case` whose scrutinee is a symbol-kinded local: a closed union must be covered by its arms
/// or by a catch-all, and a plain `sym` scrutinee always needs a catch-all. A narrowed closed union (`inf` = t)
/// stays open under a catch-all while enforcing exact coverage without one.
// local
fn xal_t12_check_one_case(e: Val, members: Val, closed: bool, inf: bool) -> Option<String> {
    let hasdef = xal_t12_case_has_default_p(tail(tail(e)));
    let strict_keys = (if al_truthy(&(closed)) { (!(al_truthy(&(hasdef)) && al_truthy(&(inf)))) } else { None });
    let r = xal_t12_case_arms(tail(tail(e)), members, strict_keys, HashMap::new(), None);
    if head(r).is_none() {
        tail(r)
    } else if al_truthy(&(tail(tail(r)))) {
        None
    } else if (!al_truthy(&(closed))) {
        concat("Lean verify error: case on the plain sym scrutinee ", format_sexp(head(tail(e))), " needs a t/else arm; a bare sym is not a closed union")
    } else {
        let miss = xal_t12_first_uncovered(members, head(tail(r)));
        if miss.is_none() {
            None
        } else {
            concat("Lean verify error: case over a closed singleton symbol union does not cover member ", miss, " and has no t/else arm")
        }
    }
}

/// True when any clause of a `case` form is a `t`/`else` catch-all.
// local
fn xal_t12_case_has_default_p(cls: Val) -> bool {
    if (!pairp(cls)) {
        None
    } else if (pairp(head(cls)) && (al_eq(head(head(cls)), true) || al_eq(head(head(cls)), sym("else")))) {
        true
    } else {
        xal_t12_case_has_default_p(tail(cls))
    }
}

/// Narrows `symof` (mapping local -> `(vec closed-p members inf-p)`) under a branch condition and polarity.
// local
fn xal_t12_narrow_symof(cond_e: Val, pol: bool, symof: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!(pairp(cond_e) && al_truthy(&(xal_proper_list_p(cond_e))) && symbolp(head(cond_e)))) {
        symof
    } else {
        let hd = head(cond_e);
        let args = tail(cond_e);
        let n = xal_proper_list_len(tail(cond_e));
        if (al_eq(hd, sym("not")) && (n == 1)) {
            xal_t12_narrow_symof(head(args), (!al_truthy(&(pol))), symof)
        } else if (al_eq(hd, sym("and")) && al_truthy(&(pol))) {
            xal_t12_narrow_symof_list(args, true, symof)
        } else if (al_eq(hd, sym("or")) && (!al_truthy(&(pol)))) {
            xal_t12_narrow_symof_list(args, None, symof)
        } else if ((al_eq(hd, sym("eq")) || al_eq(hd, sym("equal"))) && (n == 2)) {
            let a = nth(0, args);
            let b = nth(1, args);
            let an = xal_t12_symlit_name(a);
            let bn = xal_t12_symlit_name(b);
            let v = (if (symbolp(a) && (!bn.is_none())) { a } else { (if (symbolp(b) && (!an.is_none())) { b } else { None }) });
            let nm = (if an.is_none() { bn } else { an });
            if (v.is_none() || nm.is_none() || (!symof.contains_key(v))) {
                symof
            } else {
                let ent = symof.get(v);
                if (al_at(ent, 0)).is_none() {
                    if al_truthy(&(pol)) {
                        map_put(symof, v, vec![true, vec![nm], true])
                    } else {
                        symof
                    }
                } else {
                    let ms = al_at(ent, 1);
                    if al_truthy(&(pol)) {
                        if al_truthy(&(xal_t12_member_p(nm, ms))) {
                            map_put(symof, v, vec![true, vec![nm], true])
                        } else {
                            symof
                        }
                    } else {
                        let rest = xal_t12_drop_member(nm, ms, None);
                        if rest.is_none() {
                            symof
                        } else {
                            map_put(symof, v, vec![true, rest, true])
                        }
                    }
                }
            }
        } else {
            symof
        }
    }
}

/// Folds `xal-t12-narrow-symof` across a list of conjuncts or negated disjuncts.
// local
fn xal_t12_narrow_symof_list(cs: Val, pol: bool, symof: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!pairp(cs)) {
        symof
    } else {
        xal_t12_narrow_symof_list(tail(cs), pol, xal_t12_narrow_symof(head(cs), pol, symof))
    }
}

/// Walks an expression list validating every `case` with flow-sensitive `symof` narrowing.
// local
fn xal_t12_check_cases_list(es: Val, symof: HashMap<Val, Val>) -> Option<String> {
    if (!pairp(es)) {
        None
    } else {
        let m = xal_t12_check_cases_expr(head(es), symof);
        if m.is_none() {
            xal_t12_check_cases_list(tail(es), symof)
        } else {
            m
        }
    }
}

/// Walks `cond` clauses sequentially, propagating negated test narrowings to subsequent clauses.
// local
fn xal_t12_check_cases_cond(cls: Val, symof: HashMap<Val, Val>) -> Option<String> {
    if (!pairp(cls)) {
        None
    } else {
        let cl = head(cls);
        if (!pairp(cl)) {
            xal_t12_check_cases_cond(tail(cls), symof)
        } else {
            let test = head(cl);
            let m1 = xal_t12_check_cases_expr(test, symof);
            if (!m1.is_none()) {
                m1
            } else {
                let m2 = xal_t12_check_cases_list(tail(cl), xal_t12_narrow_symof(test, true, symof));
                if (!m2.is_none()) {
                    m2
                } else {
                    xal_t12_check_cases_cond(tail(cls), xal_t12_narrow_symof(test, None, symof))
                }
            }
        }
    }
}

/// Walks `case` clause bodies without descending into datum key lists.
// local
fn xal_t12_check_cases_cls(cls: Val, symof: HashMap<Val, Val>) -> Option<String> {
    if (!pairp(cls)) {
        None
    } else {
        let cl = head(cls);
        if (pairp(cl) && pairp(tail(cl))) {
            let m = xal_t12_check_cases_list(tail(cl), symof);
            if m.is_none() {
                xal_t12_check_cases_cls(tail(cls), symof)
            } else {
                m
            }
        } else {
            xal_t12_check_cases_cls(tail(cls), symof)
        }
    }
}

/// Walks `match` clause guards and bodies, skipping patterns.
// local
fn xal_t12_check_cases_match(cls: Val, symof: HashMap<Val, Val>) -> Option<String> {
    if (!pairp(cls)) {
        None
    } else {
        let sr = xal_split_match_clause(head(cls));
        if (al_at(sr, 0)).is_none() {
            xal_t12_check_cases_match(tail(cls), symof)
        } else {
            let m1 = (if al_truthy(&(al_at(sr, 2))) { xal_t12_check_cases_expr(al_at(sr, 3), symof) } else { None });
            if (!m1.is_none()) {
                m1
            } else {
                let m2 = xal_t12_check_cases_list(al_at(sr, 4), symof);
                if m2.is_none() {
                    xal_t12_check_cases_match(tail(cls), symof)
                } else {
                    m2
                }
            }
        }
    }
}

/// Flow-sensitive `case` audit over one expression, narrowing `symof` across `if`, `cond`, `and` and `or`.
// local
fn xal_t12_check_cases_expr(e: Val, symof: HashMap<Val, Val>) -> Option<String> {
    if (!(pairp(e) && al_truthy(&(xal_proper_list_p(e))))) {
        None
    } else {
        let hd = head(e);
        let args = tail(e);
        if (!symbolp(hd)) {
            xal_t12_check_cases_list(e, symof)
        } else if al_eq(hd, sym("quote")) {
            None
        } else if (al_eq(hd, sym("if")) && (xal_proper_list_len(args) >= 2)) {
            let c = nth(0, args);
            let m1 = xal_t12_check_cases_expr(c, symof);
            if (!m1.is_none()) {
                m1
            } else {
                let m2 = xal_t12_check_cases_expr(nth(1, args), xal_t12_narrow_symof(c, true, symof));
                if (!m2.is_none()) {
                    m2
                } else if (xal_proper_list_len(args) >= 3) {
                    xal_t12_check_cases_expr(nth(2, args), xal_t12_narrow_symof(c, None, symof))
                } else {
                    None
                }
            }
        } else if al_eq(hd, sym("cond")) {
            xal_t12_check_cases_cond(args, symof)
        } else if al_truthy(&(xal_t12_case_form_p(e))) {
            let m1 = xal_t12_check_cases_expr(head(tail(e)), symof);
            if (!m1.is_none()) {
                m1
            } else {
                let m2 = if (symbolp(head(tail(e))) && symof.contains_key(head(tail(e)))) {
                    {
                        let ent = symof.get(head(tail(e)));
                        xal_t12_check_one_case(e, al_at(ent, 1), al_at(ent, 0), al_at(ent, 2))
                    }
                } else {
                    None
                };
                if (!m2.is_none()) {
                    m2
                } else {
                    xal_t12_check_cases_cls(tail(tail(e)), symof)
                }
            }
        } else if al_truthy(&(xal_t12_match_form_p(e))) {
            let m1 = xal_t12_check_cases_expr(head(tail(e)), symof);
            if m1.is_none() {
                xal_t12_check_cases_match(tail(tail(e)), symof)
            } else {
                m1
            }
        } else {
            xal_t12_check_cases_list(args, symof)
        }
    }
}

/// Statically known length descriptor of one argument: `(lit . k)` when the caller's declared type
/// carries a literal length, `(var . M)` for a rigid caller length variable, nil when unknown.
// local
fn xal_t12_arg_len_desc(a: Val, tyof: HashMap<Val, Val>, tparams: Val) -> Val {
    if (!(symbolp(a) && tyof.contains_key(a))) {
        None
    } else {
        let ty = tyof.get(a);
        let parts = xal_t12_vec_type_parts(ty);
        if parts.is_none() {
            None
        } else if (!xal_vec_len_lit_p(tail(parts)).is_none()) {
            cons(sym("lit"), tail(parts))
        } else if (!((xal_t12_type_lenvar(ty, tparams)).is_none())) {
            cons(sym("var"), tail(parts))
        } else {
            None
        }
    }
}

/// Prints a length descriptor for the rejection message.
// local
fn xal_t12_desc_str(d: Val) -> String {
    if al_eq(head(d), sym("lit")) {
        tail(d).to_string()
    } else {
        concat("rigid ", tail(d).to_string())
    }
}

/// Compares the caller-side descriptors bound to ONE callee length variable, rejecting a call that
/// would instantiate it two different ways.
// local
fn xal_t12_check_one_lv(descs: Val, args: Val, lv: Val, callee: Val, tyof: HashMap<Val, Val>, tparams: Val, known: Val, modelled: bool, unknown: bool) -> Option<String> {
    if (!pairp(descs)) {
        if (al_truthy(&(unknown)) && modelled.is_none()) {
            concat("Type error: call to ", callee.to_string(), " cannot pin length variable ", lv.to_string(), " on an unmodelled float lane; no proof obligation would check it")
        } else {
            None
        }
    } else {
        let d = head(descs);
        let a = (if pairp(args) { head(args) } else { None });
        let hit = (pairp(d) && al_eq(head(d), lv));
        let cur = (if al_truthy(&(hit)) { xal_t12_arg_len_desc(a, tyof, tparams) } else { None });
        let rest = (if pairp(args) { tail(args) } else { None });
        let mod2 = if al_truthy(&(modelled)) {
            modelled
        } else {
            (if al_truthy(&(hit)) { tail(d) } else { None })
        };
        let unk2 = if al_truthy(&(unknown)) {
            unknown
        } else {
            (if al_truthy(&(hit)) { cur.is_none() } else { None })
        };
        if cur.is_none() {
            xal_t12_check_one_lv(tail(descs), rest, lv, callee, tyof, tparams, known, mod2, unk2)
        } else if known.is_none() {
            xal_t12_check_one_lv(tail(descs), rest, lv, callee, tyof, tparams, cur, mod2, unk2)
        } else if (known == cur) {
            xal_t12_check_one_lv(tail(descs), rest, lv, callee, tyof, tparams, known, mod2, unk2)
        } else {
            concat("Type error: call to ", callee.to_string(), " instantiates length variable ", lv.to_string(), " as both ", xal_t12_desc_str(known), " and ", xal_t12_desc_str(cur))
        }
    }
}

/// Checks every length variable a callee binds, at one call site.
// local
fn xal_t12_check_call_lvs(lvs: Val, descs: Val, args: Val, callee: Val, tyof: HashMap<Val, Val>, tparams: Val) -> Option<String> {
    if (!pairp(lvs)) {
        None
    } else {
        let msg = xal_t12_check_one_lv(descs, args, head(lvs), callee, tyof, tparams, None, None, None);
        if msg.is_none() {
            xal_t12_check_call_lvs(tail(lvs), descs, args, callee, tyof, tparams)
        } else {
            msg
        }
    }
}

/// Validates length agreement at every call to a length-indexed callee inside one body.
// local
fn xal_t12_check_calls(nodes: Vec<Val>, lvsigs: HashMap<Val, Val>, tyof: HashMap<Val, Val>, tparams: Val) -> Option<String> {
    if nodes.is_none() {
        None
    } else {
        let e = head(nodes);
        if (!(pairp(e) &&
            al_truthy(&(xal_proper_list_p(e))) &&
            symbolp(head(e)) &&
            lvsigs.contains_key(head(e)))) {
            xal_t12_check_calls(tail(nodes), lvsigs, tyof, tparams)
        } else {
            let sig = lvsigs.get(head(e));
            let msg = xal_t12_check_call_lvs(head(sig), tail(sig), tail(e), head(e), tyof, tparams);
            if msg.is_none() {
                xal_t12_check_calls(tail(nodes), lvsigs, tyof, tparams)
            } else {
                msg
            }
        }
    }
}

/// Builds `name -> declared type` for the fixed parameters, used by the length-descriptor and
/// raw-positional-write checks.
// local
fn xal_t12_type_env(names: Val, types: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ((!pairp(names)) || (!pairp(types))) {
        acc
    } else {
        xal_t12_type_env(tail(names), tail(types), (if head(types).is_none() { acc } else { map_put(acc, head(names), head(types)) }))
    }
}

/// Resolves one parameter's symbol-kind entry: `(vec t members nil)` for a closed singleton symbol
/// union, `(vec nil nil nil)` for a plain `sym`, nil when the parameter is not symbol-kinded.
// local
fn xal_t12_sym_entry(ty: Val, amap: HashMap<Val, Val>, tmap: Val) -> Val {
    let al = xal_t12_lookup_alias(ty, amap, tmap);
    let eff = (if ((!al.is_none()) && al_eq(head(al), sym("symset"))) { tail(al) } else { ty });
    let k = xal_t12_symset_kind(eff);
    if (!k.is_none()) {
        vec![true, xal_t12_symset_members(k), None]
    } else if (symbolp(ty) &&
        (!ty.is_none()) &&
        al_truthy(&({
            let s = xal_unbang_type_str(ty);
            ((s == "sym") || (s == "symbol"))
        }))) {
        vec![None, None, None]
    } else {
        None
    }
}

/// Builds the symbol-scrutinee environment the `case` audit consults.
// local
fn xal_t12_sym_env(names: Val, types: Val, amap: HashMap<Val, Val>, tmap: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ((!pairp(names)) || (!pairp(types))) {
        acc
    } else {
        let e = xal_t12_sym_entry(head(types), amap, tmap);
        xal_t12_sym_env(tail(names), tail(types), amap, tmap, (if e.is_none() { acc } else { map_put(acc, head(names), e) }))
    }
}

/// Maps a parameter name to its declared type SYMBOL, for the declared-struct/ADT write guard.
// local
fn xal_t12_decl_env(names: Val, types: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ((!pairp(names)) || (!pairp(types))) {
        acc
    } else {
        xal_t12_decl_env(tail(names), tail(types), if (symbolp(head(types)) && (!head(types).is_none())) {
            map_put(acc, head(names), head(types))
        } else {
            acc
        })
    }
}

/// Wraps a list of contract expressions as `(requires ...)` or `(ensures ...)` forms.
// local
fn xal_t12_contract_forms(kw: Symbol, xs: Val, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(xs)) {
        reverse(acc)
    } else {
        xal_t12_contract_forms(kw, tail(xs), cons(vec![kw, head(xs)], acc))
    }
}

/// Runs the three body audits of one function: flow-sensitive `case` well-formedness over symbol scrutinees,
/// the raw positional write guard, and static call-site length agreement.
// local
fn xal_t12_body_audits(bforms: Val, nodes: Vec<Val>, symof: HashMap<Val, Val>, tyof: HashMap<Val, Val>, decls: HashMap<Val, bool>, lvsigs: HashMap<Val, Val>, tparams: Val, denv: HashMap<Val, Val>) -> Option<String> {
    let m1 = xal_t12_check_cases_list(bforms, symof);
    if (!m1.is_none()) {
        m1
    } else {
        let m2 = xal_t12_check_vec_set(nodes, denv, decls);
        if (!m2.is_none()) {
            m2
        } else {
            xal_t12_check_calls(nodes, lvsigs, tyof, tparams)
        }
    }
}

/// Rewrites one `def`/`def-`/`defun`/`defun-local`: erases Wave-T12 annotations to their base
/// types and prepends the implicit `requires` (pure functions only) and `ensures` they denote.
// local
fn xal_t12_rw_defun(f: Val, amap: HashMap<Val, Val>, tmap: Val, srefs: HashMap<Val, Val>, crefs: HashMap<Val, Val>, decls: HashMap<Val, bool>, lvsigs: HashMap<Val, Val>) -> (bool, Val) {
    let hres = xal_parse_defun_header_checked(head(tail(f)));
    let praw = nth(2, f);
    if (head(hres).is_none() || (!al_truthy(&(xal_proper_list_p(praw))))) {
        cons(true, f)
    } else {
        let hr = tail(hres);
        let tparams = al_at(hr, 1);
        let sig = xal_mod_split_defun_sig(tail(tail(tail(f))));
        let hasret = al_at(sig, 0);
        let rawret = al_at(sig, 1);
        let hascap = al_at(sig, 2);
        let rawcap = al_at(sig, 3);
        let bforms = al_at(sig, 4);
        let pinfo = xal_parse_param_list_with(praw, true);
        if head(pinfo).is_none() {
            cons(true, f)
        } else {
            let info = tail(pinfo);
            let names = al_at(info, 0);
            let types = al_at(info, 1);
            let has_cmp = xal_t21c_sig_has_compound_p(types, (if al_truthy(&(hasret)) { rawret } else { None }));
            let shape_msg = if al_truthy(&(has_cmp)) {
                None
            } else {
                xal_t12_check_len_shapes(types, (if al_truthy(&(hasret)) { rawret } else { None }), tparams)
            };
            if (!shape_msg.is_none()) {
                xal_t12_err(shape_msg)
            } else {
                xal_t12_rw_defun_in(f, hr, praw, tparams, hasret, rawret, hascap, rawcap, bforms, names, types, amap, tmap, srefs, crefs, decls, lvsigs)
            }
        }
    }
}

/// Second half of the function rewrite: fact generation, body audits and reassembly.
// local
fn xal_t12_rw_defun_in(f: Val, hr: Val, praw: Val, tparams: Val, hasret: bool, rawret: Val, hascap: bool, rawcap: Val, bforms: Val, names: Val, types: Val, amap: HashMap<Val, Val>, tmap: Val, srefs: HashMap<Val, Val>, crefs: HashMap<Val, Val>, decls: HashMap<Val, bool>, lvsigs: HashMap<Val, Val>) -> (bool, Val) {
    let lvr = if al_truthy(&(xal_t21c_sig_has_compound_p(types, (if al_truthy(&(hasret)) { rawret } else { None })))) {
        xal_t21c_vlen_sig_facts(
            names,
            types,
            (if al_truthy(&(hasret)) { rawret } else { None }),
            tparams,
            (al_at(hr, 0)).to_string()
        )
    } else {
        xal_t12_lenvar_loop(tparams, names, types, (if al_truthy(&(hasret)) { rawret } else { None }), tparams, None, None)
    };
    let pr = xal_t12_rw_params(praw, amap, tmap, srefs, None, None);
    let rr = xal_t12_rw_ret((if al_truthy(&(hasret)) { rawret } else { None }), amap, tmap, srefs);
    if head(lvr).is_none() {
        lvr
    } else if head(pr).is_none() {
        pr
    } else if (al_at(rr, 0)).is_none() {
        xal_t12_err(al_at(rr, 1))
    } else {
        let scope = xal_t12_scope_info(bforms);
        let counts = head(scope);
        let als = tail(scope);
        let pset = xal_t12_drop_shadowed(map_keys(counts), xal_t12_syms_loop(vec![names], HashMap::new()), counts);
        let nodes = xal_t12_body_nodes(bforms);
        let tyof = xal_t12_scope_env(xal_t12_type_env(names, types, HashMap::new()), counts, als, 4);
        let denv = xal_t12_scope_env(xal_t12_decl_env(names, types, HashMap::new()), counts, als, 4);
        let symof = xal_t12_scope_env(xal_t12_sym_env(names, types, amap, tmap, HashMap::new()), counts, als, 4);
        let audit = xal_t12_body_audits(bforms, nodes, symof, tyof, decls, lvsigs, tparams, denv);
        let ctor = if audit.is_none() {
            xal_t12_collect_ctor_ens(nodes, crefs, pset, None)
        } else {
            cons(true, None)
        };
        if (!audit.is_none()) {
            xal_t12_err(audit)
        } else if head(ctor).is_none() {
            ctor
        } else {
            let pure_p = xal_t12_pure_p(hascap, rawcap);
            let reqs = (if al_truthy(&(pure_p)) { xal_append_fast(tail(tail(pr)), head(tail(lvr))) } else { None });
            let ens = xal_append_fast(
                (if (al_at(rr, 2)).is_none() { None } else { vec![al_at(rr, 2)] }),
                xal_append_fast(tail(tail(lvr)), tail(ctor))
            );
            let cforms = xal_append_fast(
                xal_t12_contract_forms(sym("requires"), reqs, None),
                xal_t12_contract_forms(sym("ensures"), ens, None)
            );
            let tail_2 = xal_append_fast(cforms, bforms);
            let withcap = (if al_truthy(&(hascap)) { cons(rawcap, tail_2) } else { tail_2 });
            let nrest = (if al_truthy(&(hasret)) { cons(sym("->"), cons(al_at(rr, 1), withcap)) } else { withcap });
            cons(true, cons(head(f), cons(head(tail(f)), cons(head(tail(pr)), nrest))))
        }
    }
}

/// `xal-collect-type-names-loop` pre-scans only `struct` and `data`, so the pass adds the 0-arity
/// `(type ...)` alias names itself: a refinement may chain on another refined alias, and a binder
/// may not shadow a declared type name.
// local
fn xal_t12_add_alias_names(forms: Val, tmap: Val) -> Val {
    if (!pairp(forms)) {
        tmap
    } else {
        let f = head(forms);
        if ((xal_t12_head_name(f) == "type") &&
            (xal_proper_list_len(f) >= 3) &&
            symbolp(head(tail(f))) &&
            (!head(tail(f)).is_none()) &&
            (!(al_eq(head(tail(f)), true)))) {
            xal_t12_add_alias_names(tail(forms), map_put(tmap, head(tail(f)), 0))
        } else {
            xal_t12_add_alias_names(tail(forms), tmap)
        }
    }
}

/// Collects the names of every declared `struct` and `data` type, whose values may only be built
/// through their generated constructors.
// local
fn xal_t12_collect_decls(forms: Val, acc: HashMap<Val, bool>) -> HashMap<Val, bool> {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        let hn = xal_t12_head_name(f);
        if (((hn == "struct") || (hn == "defstruct") || (hn == "data")) && (xal_proper_list_len(f) >= 2)) {
            let hdr = xal_parse_type_header(head(tail(f)));
            xal_t12_collect_decls(tail(forms), (if hdr.is_none() { acc } else { map_put(acc, al_at(hdr, 0), true) }))
        } else {
            xal_t12_collect_decls(tail(forms), acc)
        }
    }
}

/// Per-parameter length-variable descriptor list of one signature (nil where a parameter carries
/// no length variable), paired with the distinct length variables the signature binds.
// local
fn xal_t12_sig_descs(types: Val, tparams: Val, acc: Vec<Val>, lvs: Vec<Val>) -> (Val, Val) {
    if (!pairp(types)) {
        cons(reverse(lvs), reverse(acc))
    } else {
        let lv = xal_t12_type_lenvar(head(types), tparams);
        xal_t12_sig_descs(tail(types), tparams, cons(
            if lv.is_none() {
                None
            } else {
                cons(lv, (!((xal_t12_len_term(head(types), sym("x"))).is_none())))
            },
            acc
        ), (if (lv.is_none() || (!((member(lv, lvs)).is_none()))) { lvs } else { cons(lv, lvs) }))
    }
}

/// Builds the table of length-indexed callee signatures the call-site agreement check consults.
// local
fn xal_t12_collect_lvsigs(forms: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        if (!al_truthy(&(xal_t12_defun_form_p(f)))) {
            xal_t12_collect_lvsigs(tail(forms), acc)
        } else {
            let hres = xal_parse_defun_header_checked(head(tail(f)));
            let pinfo = if al_truthy(&(xal_proper_list_p(nth(2, f)))) {
                xal_parse_param_list_with(nth(2, f), true)
            } else {
                cons(None, None)
            };
            if (head(hres).is_none() || head(pinfo).is_none() || (al_at(tail(hres), 1)).is_none()) {
                xal_t12_collect_lvsigs(tail(forms), acc)
            } else {
                let hr = tail(hres);
                let sd = xal_t12_sig_descs(al_at(tail(pinfo), 1), al_at(hr, 1), None, None);
                xal_t12_collect_lvsigs(tail(forms), (if head(sd).is_none() { acc } else { map_put(acc, al_at(hr, 0), sd) }))
            }
        }
    }
}

/// First rewriting pass: `struct` and `data` declarations, which must be known before any function
/// can reference their field invariants.
// local
fn xal_t12_pass_decls(forms: Val, amap: HashMap<Val, Val>, tmap: Val, acc: Vec<Val>, srefs: HashMap<Val, Val>, crefs: HashMap<Val, Val>) -> (bool, Val) {
    if (!pairp(forms)) {
        cons(true, vec![reverse(acc), srefs, crefs])
    } else {
        let f = head(forms);
        let hn = xal_t12_head_name(f);
        if (((hn == "struct") || (hn == "defstruct")) && (xal_proper_list_len(f) >= 2)) {
            let r = xal_t12_rw_struct(f, amap, tmap, srefs, crefs);
            if head(r).is_none() {
                r
            } else {
                xal_t12_pass_decls(tail(forms), amap, tmap, cons(al_at(tail(r), 0), acc), al_at(tail(r), 1), al_at(tail(r), 2))
            }
        } else if ((hn == "data") && (xal_proper_list_len(f) >= 2)) {
            let r = xal_t12_rw_data(f, amap, tmap, crefs);
            if head(r).is_none() {
                r
            } else {
                xal_t12_pass_decls(tail(forms), amap, tmap, cons(head(tail(r)), acc), srefs, tail(tail(r)))
            }
        } else {
            xal_t12_pass_decls(tail(forms), amap, tmap, cons(f, acc), srefs, crefs)
        }
    }
}

/// Second rewriting pass: every function declaration, plus removal of the consumed Wave-T12
/// `(type ...)` alias forms, which have no meaning left once their targets are inlined.
// local
fn xal_t12_pass_defuns(forms: Val, amap: HashMap<Val, Val>, tmap: Val, srefs: HashMap<Val, Val>, crefs: HashMap<Val, Val>, decls: HashMap<Val, bool>, lvsigs: HashMap<Val, Val>, acc: Vec<Val>) -> (bool, Val) {
    if (!pairp(forms)) {
        cons(true, reverse(acc))
    } else {
        let f = head(forms);
        if ((xal_t12_head_name(f) == "type") &&
            (xal_proper_list_len(f) == 3) &&
            symbolp(head(tail(f))) &&
            amap.contains_key(head(tail(f))) &&
            al_eq(head(amap.get(head(tail(f)))), sym("refine"))) {
            let r = xal_t12_rw_field_type(head(tail(f)), amap, tmap);
            if (al_at(r, 0)).is_none() {
                xal_t12_err(al_at(r, 1))
            } else {
                xal_t12_pass_defuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons(vec![sym("type"), head(tail(f)), xal_t14_ref_type(al_at(r, 1), al_at(r, 2), al_at(r, 3))], acc))
            }
        } else if ((xal_t12_head_name(f) == "type") &&
            (xal_proper_list_len(f) == 3) &&
            symbolp(head(tail(f))) &&
            amap.contains_key(head(tail(f))) &&
            al_eq(head(amap.get(head(tail(f)))), sym("ctr"))) {
            let cr = xal_t18_rw_container(tail(amap.get(head(tail(f)))), sym("__xal_a"), amap, tmap);
            if al_eq(al_at(cr, 0), sym("ok")) {
                xal_t12_pass_defuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons(vec![sym("type"), head(tail(f)), al_at(cr, 1)], acc))
            } else {
                xal_t12_err(al_at(cr, 1))
            }
        } else if al_truthy(&(xal_t12_defun_form_p(f))) {
            let r = xal_t12_rw_defun(f, amap, tmap, srefs, crefs, decls, lvsigs);
            if head(r).is_none() {
                r
            } else {
                xal_t12_pass_defuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons(tail(r), acc))
            }
        } else {
            xal_t12_pass_defuns(tail(forms), amap, tmap, srefs, crefs, decls, lvsigs, cons(f, acc))
        }
    }
}

/// Rejects a singleton symbol literal left in a container, map, option or any other nested type
/// position, where nothing can discharge its membership fact.
// local
fn xal_t12_check_nested(forms: Val) -> Option<String> {
    if (!pairp(forms)) {
        None
    } else {
        let f = head(forms);
        if ((xal_t12_head_name(f) == "type") &&
            (xal_proper_list_len(f) == 3) &&
            al_truthy(&(xal_t12_nested_symlit_p(nth(2, f), true)))) {
            concat("Type error: singleton symbol type is only valid in parameter, return, field and ", "alias positions, not nested in ", format_sexp(nth(2, f)))
        } else {
            xal_t12_check_nested(tail(forms))
        }
    }
}

/// Entry point: desugars Wave-T12 features #4, #5 and #6 into the existing implicit-contract
/// pipeline, leaving every other form untouched.  Runs before type-alias expansion, so the rest of
/// the extractor only ever sees syntax it already models.
pub fn xal_t12_desugar_forms(forms: Val) -> (bool, Val) {
    let tmap = xal_t12_add_alias_names(forms, xal_collect_type_names_loop(forms, HashMap::new()));
    xal_let_ok(
        (amap0(xal_t12_collect_aliases(forms, tmap, HashMap::new())))(),
        {
            let amap = xal_t12_forward_aliases(forms, amap0, 8);
            let nested = xal_t12_check_nested(forms);
            let cyc = xal_t12_validate_aliases(map_keys(amap), amap, tmap);
            let hyg = if nested.is_none() {
                xal_t12_check_binders(forms, tmap, xal_t12_collect_blocked(forms, HashMap::new()))
            } else {
                None
            };
            let pre = (if (!nested.is_none()) { nested } else { (if (!cyc.is_none()) { cyc } else { hyg }) });
            if (!pre.is_none()) {
                xal_t12_err(pre)
            } else {
                xal_let_ok(
                    (d1(xal_t12_pass_decls(forms, xal_t21a_with_ntrefs(forms, amap, tmap), tmap, None, HashMap::new(), HashMap::new())))(),
                    {
                        let forms1 = al_at(d1, 0);
                        let srefs = al_at(d1, 1);
                        let crefs = al_at(d1, 2);
                        xal_t12_pass_defuns(forms1, amap, tmap, srefs, crefs, xal_t12_collect_decls(forms1, HashMap::new()), xal_t12_collect_lvsigs(forms1, HashMap::new()), None)
                    }
                )
            }
        }
    )
}

/// Binder names introduced by one `let`-style binding list, paired with the bare symbol each is
/// bound to when there is one, which is what makes an alias resolvable.
// local
fn xal_t12_let_binders(binds: Val, counts: HashMap<Val, i64>, als: HashMap<Val, Val>) -> (Val, Val) {
    if (!pairp(binds)) {
        cons(counts, als)
    } else {
        let b = head(binds);
        let lp = (if (pairp(b) && (xal_proper_list_len(b) == 2)) { xal_let_lhs_parts(head(b)) } else { None });
        if lp.is_none() {
            xal_t12_let_binders(tail(binds), (if pairp(b) { xal_t12_bump(counts, xal_let_lhs_sym(head(b))) } else { counts }), als)
        } else {
            let v = al_at(lp, 0);
            let rhs = head(tail(b));
            xal_t12_let_binders(tail(binds), xal_t12_bump(counts, v), if (symbolp(rhs) && (!rhs.is_none()) && (!(al_eq(rhs, true)))) {
                map_put(als, v, rhs)
            } else {
                als
            })
        }
    }
}

/// Counts one more lexical binding of a name; a name bound more than once never yields an alias.
// local
fn xal_t12_bump(counts: HashMap<Val, i64>, v: Val) -> HashMap<Val, i64> {
    if (!(symbolp(v) && (!v.is_none()) && (!(al_eq(v, true))))) {
        counts
    } else {
        map_put(counts, v, al_wrap((1 + al_map_get_or(counts, v, 0))))
    }
}

/// Counts every symbol appearing in a binder region (a `bind` variable list, a lambda parameter
/// list or a `match` pattern), deliberately over-collecting so shadowing is never missed.
// local
fn xal_t12_bump_all(e: Val, counts: HashMap<Val, i64>) -> HashMap<Val, i64> {
    xal_t12_bump_keys(map_keys(xal_t12_syms_loop(vec![e], HashMap::new())), counts)
}

/// Folds a collected symbol set into the shadowing counts.
// local
fn xal_t12_bump_keys(ks: Val, counts: HashMap<Val, i64>) -> HashMap<Val, i64> {
    if (!pairp(ks)) {
        counts
    } else {
        xal_t12_bump_keys(tail(ks), xal_t12_bump(counts, head(ks)))
    }
}

/// Walks a body recording every lexically bound name and every single-binding `let` alias of a
/// bare symbol.  The constructor, `case` and call-site audits all read this, so a parameter whose
/// name is shadowed anywhere loses its meaning and an alias of a parameter gains it.
// local
fn xal_t12_scope_loop(stk: Vec<Val>, counts: HashMap<Val, i64>, als: HashMap<Val, Val>) -> (Val, Val) {
    if stk.is_none() {
        cons(counts, als)
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (!pairp(e)) {
            xal_t12_scope_loop(rem, counts, als)
        } else if (!al_truthy(&(xal_proper_list_p(e)))) {
            xal_t12_scope_loop(cons(head(e), cons(tail(e), rem)), counts, als)
        } else if (symbolp(head(e)) &&
            (xal_proper_list_len(e) >= 2) &&
            (al_eq(head(e), sym("let")) || al_eq(head(e), sym("let*")) || al_eq(head(e), sym("par-let"))) &&
            al_truthy(&(xal_proper_list_p(head(tail(e)))))) {
            let r = xal_t12_let_binders(head(tail(e)), counts, als);
            xal_t12_scope_loop(xal_rev_append(tail(e), rem), head(r), tail(r))
        } else if (symbolp(head(e)) &&
            (xal_proper_list_len(e) >= 2) &&
            (al_eq(head(e), sym("bind")) || al_eq(head(e), sym("mv-let")) || al_eq(head(e), sym("lambda")))) {
            xal_t12_scope_loop(xal_rev_append(tail(tail(e)), rem), xal_t12_bump_all(head(tail(e)), counts), als)
        } else if al_truthy(&(xal_t12_match_form_p(e))) {
            xal_t12_scope_loop(xal_rev_append(tail(tail(e)), cons(head(tail(e)), rem)), xal_t12_bump_all(xal_t12_match_pats(tail(tail(e)), None), counts), als)
        } else {
            xal_t12_scope_loop(if pairp(head(e)) {
                cons(head(e), xal_rev_append(tail(e), rem))
            } else {
                xal_rev_append(tail(e), rem)
            }, counts, als)
        }
    }
}

/// Collects every `match` clause pattern of one form, for the shadowing count.
// local
fn xal_t12_match_pats(cls: Val, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(cls)) {
        reverse(acc)
    } else {
        let sr = xal_split_match_clause(head(cls));
        xal_t12_match_pats(tail(cls), (if al_truthy(&(al_at(sr, 0))) { cons(al_at(sr, 1), acc) } else { acc }))
    }
}

/// Scope summary of one function body.
// local
fn xal_t12_scope_info(body: Val) -> (Val, Val) {
    xal_t12_scope_loop(vec![body], HashMap::new(), HashMap::new())
}

/// Drops every shadowed name from an environment: inside the body that name no longer denotes the
/// parameter, so no fact about the parameter may be attached to it.
// local
fn xal_t12_drop_shadowed(ks: Val, env: HashMap<Val, Val>, counts: HashMap<Val, i64>) -> HashMap<Val, Val> {
    if (!pairp(ks)) {
        env
    } else {
        xal_t12_drop_shadowed(tail(ks), (if counts.contains_key(head(ks)) { map_del(env, head(ks)) } else { env }), counts)
    }
}

/// Extends an environment with the `let` aliases that resolve to an entry already in it, so a
/// `(let ((x m)) ...)` alias of a parameter is audited exactly as the parameter is.
// local
fn xal_t12_add_aliases(ks: Val, env: HashMap<Val, Val>, als: HashMap<Val, Val>, counts: HashMap<Val, i64>) -> HashMap<Val, Val> {
    if (!pairp(ks)) {
        env
    } else {
        let k = head(ks);
        let src = als.get(k);
        xal_t12_add_aliases(tail(ks), if ((al_map_get_or(counts, k, 0) == 1) && env.contains_key(src)) {
            map_put(env, k, env.get(src))
        } else {
            env
        }, als, counts)
    }
}

/// Applies shadowing and aliasing to one environment, repeated so a chain of aliases resolves.
// local
fn xal_t12_scope_env(env: HashMap<Val, Val>, counts: HashMap<Val, i64>, als: HashMap<Val, Val>, n: i64) -> HashMap<Val, Val> {
    let e0 = xal_t12_drop_shadowed(map_keys(counts), env, counts);
    xal_t12_scope_env_loop(e0, als, counts, n)
}

/// Iterates alias resolution to a fixed depth so `(let ((x m) (y x)) ...)` resolves `y` too.
// local
fn xal_t12_scope_env_loop(env: HashMap<Val, Val>, als: HashMap<Val, Val>, counts: HashMap<Val, i64>, n: i64) -> HashMap<Val, Val> {
    if (n <= 0) {
        env
    } else {
        xal_t12_scope_env_loop(xal_t12_add_aliases(map_keys(als), env, als, counts), als, counts, al_wrap((n - 1)))
    }
}

/// Names a refinement binder may not shadow: declared nominal `struct`/`data` names plus every
/// `data` variant name. Type aliases are per-declaration and do not block binders in sibling aliases.
// local
fn xal_t12_collect_blocked(forms: Val, acc: HashMap<Val, bool>) -> HashMap<Val, bool> {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        let hn = xal_t12_head_name(f);
        if (!((xal_proper_list_len(f) >= 2) && ((hn == "struct") || (hn == "defstruct") || (hn == "data")))) {
            xal_t12_collect_blocked(tail(forms), acc)
        } else {
            let hdr = xal_parse_type_header(head(tail(f)));
            let a1 = (if hdr.is_none() { acc } else { map_put(acc, al_at(hdr, 0), true) });
            xal_t12_collect_blocked(tail(forms), (if (hn == "data") { xal_t12_add_variant_names(tail(tail(f)), a1) } else { a1 }))
        }
    }
}

/// Adds every `data` variant name to the blocked-binder set.
// local
fn xal_t12_add_variant_names(vs: Val, acc: HashMap<Val, bool>) -> HashMap<Val, bool> {
    if (!pairp(vs)) {
        acc
    } else {
        let v = head(vs);
        xal_t12_add_variant_names(tail(vs), (if (symbolp(v) && (!v.is_none()) && (!(al_eq(v, true)))) { map_put(acc, v, true) } else { (if (pairp(v) && symbolp(head(v)) && (!head(v).is_none())) { map_put(acc, head(v), true) } else { acc }) }))
    }
}

/// Walks one declaration for refinement shapes, checking binder hygiene and the predicate cap.
/// `self` is the enclosing alias name, the one name a binder is allowed to shadow.
// local
fn xal_t12_binder_scan(stk: Vec<Val>, tmap: Val, blocked: HashMap<Val, bool>, self_: Val) -> Option<String> {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (!pairp(e)) {
            xal_t12_binder_scan(rem, tmap, blocked, self_)
        } else if (!al_truthy(&(xal_proper_list_p(e)))) {
            xal_t12_binder_scan(cons(head(e), cons(tail(e), rem)), tmap, blocked, self_)
        } else if al_truthy(&(xal_t12_refine_form_p(e, tmap))) {
            let msg = xal_t12_binder_scan_one(e, tmap, blocked, self_);
            if msg.is_none() {
                xal_t12_binder_scan(rem, tmap, blocked, self_)
            } else {
                msg
            }
        } else {
            xal_t12_binder_scan(xal_rev_append(e, rem), tmap, blocked, self_)
        }
    }
}

/// Hygiene and cap verdict for one refinement shape.
// local
fn xal_t12_binder_scan_one(e: Val, tmap: Val, blocked: HashMap<Val, bool>, self_: Val) -> Option<String> {
    let hyg = xal_t12_binder_hygiene_error(head(tail(e)), blocked, self_);
    let cap = xal_t12_pred_cap_error(e);
    if hyg.is_none() {
        cap
    } else {
        hyg
    }
}

/// Checks every alias target and every struct or ADT field of the program for binder hygiene and
/// the shared predicate cap, before any rewriting happens.
// local
fn xal_t12_check_binders(forms: Val, tmap: Val, blocked: HashMap<Val, bool>) -> Option<String> {
    if (!pairp(forms)) {
        None
    } else {
        let f = head(forms);
        let hn = xal_t12_head_name(f);
        let self_ = if ((hn == "type") && (xal_proper_list_len(f) >= 3) && symbolp(head(tail(f)))) {
            head(tail(f))
        } else {
            None
        };
        let msg = if ((!self_.is_none()) || (hn == "struct") || (hn == "defstruct") || (hn == "data")) {
            xal_t12_binder_scan(vec![tail(tail(f))], tmap, blocked, self_)
        } else {
            None
        };
        if msg.is_none() {
            xal_t12_check_binders(tail(forms), tmap, blocked)
        } else {
            msg
        }
    }
}

/// Constructor, struct maker and `-with-` updater names whose arguments carry a Wave-T12 field obligation, keyed for
/// the Wave-T14-1 fail-closed scan of code the Lean model never extracts. Malformed declarations yield an empty set;
/// the main pass reports them.
pub fn xal_t12_ctor_ref_names(forms: Val) -> HashMap<Val, bool> {
    let tmap = xal_t12_add_alias_names(forms, xal_collect_type_names_loop(forms, HashMap::new()));
    let ar = xal_t12_collect_aliases(forms, tmap, HashMap::new());
    if head(ar).is_none() {
        HashMap::new()
    } else {
        let d1 = xal_t12_pass_decls(forms, xal_t21a_with_ntrefs(forms, xal_t12_forward_aliases(forms, tail(ar), 8), tmap), tmap, None, HashMap::new(), HashMap::new());
        if head(d1).is_none() {
            HashMap::new()
        } else {
            xal_t12_keys_set(map_keys(al_at(tail(d1), 2)), HashMap::new())
        }
    }
}

/// Folds a key list into a name set.
// local
fn xal_t12_keys_set(ks: Vec<Val>, acc: HashMap<Val, bool>) -> HashMap<Val, bool> {
    if ks.is_none() {
        acc
    } else {
        xal_t12_keys_set(tail(ks), map_put(acc, head(ks), true))
    }
}

