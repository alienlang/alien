// [Alien pure view (rust) | 87 fns, 0 structs | 0 effectful]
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

/// Marker spec heads the checker types itself.
pub fn xa_mty_spec_p(q: Val) -> Val {
    if pairp(q) {
        if symbolp(head(q)) {
            if (!head(q).is_none()) {
                xa_str_in(
                    head(q).to_string(),
                    "__xa_many",
                    "__xa_mty",
                    "__xa_msrc",
                    "__xa_mexh",
                    "__xa_nn",
                    "__xa_mdflt",
                    "__xa_mfld",
                    "__xa_mchk"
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

/// Spec of a Wave-T18 marker `(__xa_uniq nil e nil (quote spec))` given its argument list, else nil.
pub fn xa_mty_marker_spec(args: Val) -> Val {
    if (pairp(args) &&
        head(args).is_none() &&
        pairp(tail(args)) &&
        pairp(tail(tail(args))) &&
        (nth(2, args)).is_none() &&
        pairp(tail(tail(tail(args)))) &&
        tail(tail(tail(tail(args)))).is_none()) {
        let q = nth(3, args);
        if (pairp(q) &&
            (head(q) == sym("quote")) &&
            pairp(tail(q)) &&
            al_truthy(&(xa_mty_spec_p(nth(1, q))))) {
            nth(1, q)
        } else {
            None
        }
    } else {
        None
    }
}

/// True for a marker whose wrapped code the legacy mono pass types as written (a typed match chain or a field
/// default); the other markers wrap compiler reads the legacy pass leaves unknown.
pub fn xa_mty_legacy_inner_p(args: Val) -> Val {
    let spec = xa_mty_marker_spec(args);
    (if pairp(spec) { xa_str_in(head(spec).to_string(), "__xa_mexh", "__xa_mdflt") } else { None })
}

/// Explicit-stack flattening of a type into its members: `or` and `?` are spread, `?` adds `"nil"`; `any` is nil.
pub fn xa_mty_members_loop(stk: Val, subst: Val, acc: Val) -> Val {
    if stk.is_none() {
        reverse(acc)
    } else {
        let d = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if (pairp(d) && (head(d) == "?")) {
            xa_mty_members_loop(cons(nth(1, d), cons("nil", rem)), subst, acc)
        } else if (pairp(d) && (head(d) == "or") && pairp(nth(1, d))) {
            xa_mty_members_loop(xa_append_fast(nth(1, d), rem), subst, acc)
        } else if al_truthy(&(xa_gtyp_or_member_p(d, acc))) {
            xa_mty_members_loop(rem, subst, acc)
        } else {
            xa_mty_members_loop(rem, subst, cons(d, acc))
        }
    }
}

/// Members of type `t0`.
pub fn xa_mty_members(t0: Val, subst: Val) -> Val {
    xa_mty_members_loop(vec![t0], subst, None)
}

/// Nominal (struct or ADT) name a member denotes, else nil.
pub fn xa_mty_nom(m: Val) -> Val {
    if (stringp(m) && al_truthy(&(xa_typ_is_struct_p(m)))) {
        (&m[7..m.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else if (pairp(m) &&
        (head(m) == "g") &&
        stringp(nth(1, m)) &&
        (xa_gtrec_name_p(nth(1, m))).is_none() &&
        (xa_str_in(nth(1, m), "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future")).is_none()) {
        nth(1, m)
    } else {
        None
    }
}

/// Variant classes `"D:<variant>"` of an ADT's raw variant list.
pub fn xa_mty_var_classes(rawvars: Val, acc: Val) -> Val {
    if rawvars.is_none() {
        reverse(acc)
    } else {
        let v = head(rawvars);
        xa_mty_var_classes(tail(rawvars), cons(concat("D:", string_downcase((if pairp(v) { head(v) } else { v }).to_string())), acc))
    }
}

/// Classes of a nominal: one per variant for an ADT, `"S"` for a struct.
pub fn xa_mty_nom_classes(nm: Val, st0: Val) -> Val {
    let tm = xa_sb_get_val(concat(" ?typmeta:", nm), st0);
    if (pairp(tm) && al_truthy(&(nth(3, tm)))) {
        xa_mty_var_classes(nth(2, tm), None)
    } else {
        vec!["S"]
    }
}

/// Classes a base-type string occupies.
pub fn xa_mty_base_classes(m: Val, st0: Val) -> Val {
    if al_truthy(&(xa_nt_code_p(m))) {
        xa_mty_nt_classes(xa_nt_code_name(m), st0)
    } else if al_truthy(&(xa_str_in(m, "i64", "fixnum"))) {
        vec!["FIX"]
    } else if al_truthy(&(xa_str_in(m, "int", "integer"))) {
        vec!["FIX", "BIG"]
    } else if al_truthy(&(xa_str_in(m, "num", "number"))) {
        vec!["FIX", "BIG", "F64"]
    } else if (m == "f64") {
        vec!["F64"]
    } else if (m == "str") {
        vec!["STR"]
    } else if (m == "sym") {
        vec!["SYM", "T"]
    } else if al_truthy(&(xa_sym_lit_p(m))) {
        vec![concat("SYM:", xa_sym_lit_name(m))]
    } else if (m == "bool") {
        vec!["T", "NIL"]
    } else if (m == "nil") {
        vec!["NIL"]
    } else if (m == "list") {
        vec!["NIL", "PAIR"]
    } else if (m == "pair") {
        vec!["PAIR"]
    } else if al_truthy(&(xa_str_in(m, "vec", "tuple"))) {
        vec!["VEC"]
    } else if (m == "pvec") {
        vec!["PVEC"]
    } else if (m == "map") {
        vec!["MAP"]
    } else if al_truthy(&(xa_typ_is_struct_p(m))) {
        xa_mty_nom_classes((&m[7..m.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), st0)
    } else {
        vec![concat("K:", m)]
    }
}

/// Classes of a newtype member: those of its erased base (a newtype has no runtime identity of its own).
pub fn xa_mty_nt_classes(n: Val, st0: Val) -> Val {
    let c = xa_nte_name_code(n, st0);
    if (c == 0) {
        vec!["ANY"]
    } else if (c == 1) {
        xa_mty_base_classes("i64", st0)
    } else if stringp(c) {
        xa_mty_base_classes(c, st0)
    } else {
        vec!["ANY"]
    }
}

/// Whether newtype pattern member `n` may accept class `cls`: exactly when its erased base's test does.
pub fn xa_mty_nt_may_p(n: Val, m: Val, cls: Val, cx: Val) -> Val {
    let c = xa_nte_name_code(n, nth(1, cx));
    if (c == 0) {
        true
    } else if (c == 1) {
        xa_mty_str_may_p("i64", m, cls, cx)
    } else if stringp(c) {
        xa_mty_str_may_p(c, m, cls, cx)
    } else {
        true
    }
}

/// Runtime classes of one member; unknown and parametric members are `"ANY"`.
pub fn xa_mty_classes(m: Val, st0: Val) -> Val {
    if m.is_none() {
        vec!["ANY"]
    } else if stringp(m) {
        xa_mty_base_classes(m, st0)
    } else if (pairp(m) && (head(m) == "g")) {
        let nm = nth(1, m);
        if (!(xa_nt_rep(nm, st0)).is_none()) {
            xa_mty_nt_classes(nm, st0)
        } else if al_truthy(&(xa_gtrec_name_p(nm))) {
            vec!["R"]
        } else if (nm == "list") {
            vec!["NIL", "PAIR"]
        } else if (nm == "pair") {
            vec!["PAIR"]
        } else if al_truthy(&(xa_str_in(nm, "vec", "tuple"))) {
            vec!["VEC"]
        } else if (nm == "pvec") {
            vec!["PVEC"]
        } else if (nm == "map") {
            vec!["MAP"]
        } else if al_truthy(&(xa_str_in(nm, "pid", "future"))) {
            vec![concat("K:", nm)]
        } else {
            xa_mty_nom_classes(nm, st0)
        }
    } else if (pairp(m) && (head(m) == "h")) {
        if (nth(1, m) == "vec") {
            vec!["VEC"]
        } else {
            vec!["NIL", "PAIR"]
        }
    } else if (pairp(m) && (head(m) == "fn")) {
        vec!["K:fn"]
    } else {
        vec!["ANY"]
    }
}

/// Atoms `(index . class)` of members `ms`.
pub fn xa_mty_atoms(ms: Val, i: Val, st0: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        xa_mty_atoms(tail(ms), (i + 1), st0, xa_mty_atoms_of(xa_mty_classes(head(ms), st0), i, acc))
    }
}

/// Prepends one member's atoms.
pub fn xa_mty_atoms_of(cs: Val, i: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else {
        xa_mty_atoms_of(tail(cs), i, cons(cons(i, head(cs)), acc))
    }
}

/// True when an atom list holds an `"ANY"` atom.
pub fn xa_mty_has_any_p(atoms: Val) -> Val {
    if atoms.is_none() {
        None
    } else if (tail(head(atoms)) == "ANY") {
        true
    } else {
        xa_mty_has_any_p(tail(atoms))
    }
}

/// True when string `s` starts with `pfx`.
pub fn xa_mty_pfx_p(s: Val, pfx: Val) -> Val {
    if stringp(s) {
        (if (s.len() >= pfx.len()) { string_eq_at(s, 0, pfx) } else { None })
    } else {
        None
    }
}

/// Evaluates a raw pattern type into `(term . refined-p)`; the expander wraps types naming a refined alias in
/// `(__xa_refined T)` because refinement aliases are erased to their base before this point.
pub fn xa_mty_ty_term(rawt: Val, cx: Val) -> Val {
    if (xa_mpat_hn(rawt) == "__xa_refined") {
        cons(xa_gtyp_raw_eval(nth(1, rawt), nth(2, cx), nth(1, cx), None), true)
    } else {
        cons(xa_gtyp_raw_eval(rawt, nth(2, cx), nth(1, cx), None), None)
    }
}

/// True when member `m` is statically a subtype of `tm`. `any` is never a subtype of a narrower type, and neither is a
/// member with an `any` hole (`(vec any)`, `(fn (any) i64)`) unless it equals `tm`: gradual unification would accept
/// it, but the runtime test checks no element, so the pattern would launder `any` into the narrower type.
pub fn xa_mty_sub_p(m: Val, tm: Val, cx: Val) -> Val {
    if tm.is_none() {
        true
    } else if m.is_none() {
        None
    } else if (m == tm) {
        true
    } else if al_truthy(&(xa_mty_holes_p(vec![m], nth(0, cx), 0))) {
        None
    } else {
        (!(head(xa_gtyp_unify_one(m, tm, nth(3, cx)))).is_none())
    }
}

/// True when a type term holds an `any` (nil) or unresolved variable slot below its top level, or is a bare container
/// (`vec`, `list`, `map`, `fn`, ...) whose elements are unknown.
pub fn xa_mty_holes_p(stk: Val, subst: Val, n: Val) -> Val {
    if (stk.is_none() || (n > 4096)) {
        None
    } else {
        let d = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if (pairp(d) &&
            al_truthy(&(xa_str_in(head(d), "g", "h"))) &&
            pairp(tail(d)) &&
            pairp(tail(tail(d)))) {
            if al_truthy(&(xa_mpat_member_equal_p(None, nth(2, d)))) {
                true
            } else {
                xa_mty_holes_p(xa_append_fast(nth(2, d), rem), subst, (n + 1))
            }
        } else if (pairp(d) && (head(d) == "fn")) {
            if (al_truthy(&(xa_mpat_member_equal_p(None, nth(1, d)))) || (nth(2, d)).is_none()) {
                true
            } else {
                xa_mty_holes_p(cons(nth(2, d), xa_append_fast(nth(1, d), rem)), subst, (n + 1))
            }
        } else if (pairp(d) && al_truthy(&(xa_str_in(head(d), "?", "or")))) {
            xa_mty_holes_p(xa_append_fast(xa_mty_members(d, subst), rem), subst, (n + 1))
        } else if (pairp(d) && (head(d) == "uv")) {
            true
        } else if (stringp(d) &&
            al_truthy(&(xa_str_in(d, "vec", "list", "map", "pvec", "pair", "tuple", "fn", "pid", "future")))) {
            true
        } else {
            xa_mty_holes_p(rem, subst, (n + 1))
        }
    }
}

/// True when a type carries an effect claim of either polarity (what a runtime test cannot check).
pub fn xa_mty_claim_p(t0: Val, subst: Val) -> Val {
    al_or(
        xa_gtyp_eff_claim_pol_p(vec![cons(t0, true)], subst, 0),
        || xa_gtyp_eff_claim_pol_p(vec![cons(t0, None)], subst, 0)
    )
}

/// Explicit-stack exactness: passing the emitted test implies membership. Scalars, strict `bool`, singletons,
/// `any`, bare containers and monomorphic nominals are exact; records are exact when closed or anonymously open
/// with exact fields; parameterized types and row-variable records are not.
pub fn xa_mty_exact_loop(stk: Val, cx: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let d = xa_gtyp_deref(head(stk), nth(0, cx));
        let rem = tail(stk);
        if d.is_none() {
            xa_mty_exact_loop(rem, cx)
        } else if (pairp(d) && ((head(d) == "?") || (head(d) == "or"))) {
            xa_mty_exact_loop(xa_append_fast(xa_mty_members(d, nth(0, cx)), rem), cx)
        } else if al_truthy(&(xa_nt_code_p(d))) {
            None
        } else if (pairp(d) && (head(d) == "g") && (!(xa_nt_rep(nth(1, d), nth(1, cx))).is_none())) {
            None
        } else if stringp(d) {
            if al_truthy(&(xa_typ_is_struct_p(d))) {
                let tm = xa_sb_get_val(
                    concat(" ?typmeta:", (&d[7..d.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                    nth(1, cx)
                );
                if (tm.is_none() || (nth(0, tm) == 0)) {
                    xa_mty_exact_loop(rem, cx)
                } else {
                    None
                }
            } else {
                xa_mty_exact_loop(rem, cx)
            }
        } else if (pairp(d) && (head(d) == "g") && al_truthy(&(xa_gtrec_name_p(nth(1, d))))) {
            let fv = xa_gtrec_flat(d, nth(0, cx));
            if xa_gtrec_f_row(fv).is_none() {
                xa_mty_exact_loop(xa_mty_field_types(xa_gtrec_f_fields(fv), rem), cx)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Pushes the types of record fields onto a worklist.
pub fn xa_mty_field_types(fs: Val, rem: Val) -> Val {
    if fs.is_none() {
        rem
    } else {
        xa_mty_field_types(tail(fs), cons(nth(2, head(fs)), rem))
    }
}

/// Exactness of a pattern type term (claims make any type inexact).
pub fn xa_mty_exact_p(tm: Val, refined: Val, cx: Val) -> Val {
    if refined.is_none() {
        if (xa_mty_claim_p(tm, nth(0, cx))).is_none() {
            xa_mty_exact_loop(vec![tm], cx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Classes the plain-vector predicate `vecp` passes.
pub fn xa_mty_vecp_cls_p(cls: Val) -> Val {
    if (cls == "VEC") {
        true
    } else {
        if (cls == "S") {
            true
        } else {
            (if (cls == "PVEC") { true } else { xa_mty_pfx_p(cls, "D:") })
        }
    }
}

/// True when a vector member's slot 0 may hold a nominal header (a struct's tag symbol or an ADT's integer tag), so a
/// forged nominal value may hide in it.
pub fn xa_mty_vec_sym_p(m: Val, subst: Val) -> Val {
    if stringp(m) {
        true
    } else if (pairp(m) && (head(m) == "g") && pairp(nth(2, m))) {
        let e = xa_gtyp_deref(head(nth(2, m)), subst);
        if e.is_none() {
            true
        } else {
            al_or(
                xa_str_in(e, "sym", "i64", "fixnum", "int", "integer", "num", "number"),
                || al_or(
                    xa_sym_lit_p(e),
                    || (if pairp(e) { xa_str_in(head(e), "or", "?", "tp", "uv") } else { None })
                )
            )
        }
    } else {
        true
    }
}

/// Nominal predicate inclusion: the nominal's own atoms, plus symbol-admitting plain vectors (forgeries).
pub fn xa_mty_nom_may_p(nm: Val, m: Val, cls: Val, cx: Val) -> Val {
    al_or(
        (if (cls == "VEC") { xa_mty_vec_sym_p(m, nth(0, cx)) } else { None }),
        || if (xa_mty_nom(m) == nm) {
            (if (cls == "S") { true } else { xa_mty_pfx_p(cls, "D:") })
        } else {
            None
        }
    )
}

/// Predicate inclusion for a base-type string member `tm` of a pattern type.
pub fn xa_mty_str_may_p(tm: Val, m: Val, cls: Val, cx: Val) -> Val {
    if al_truthy(&(xa_nt_code_p(tm))) {
        xa_mty_nt_may_p(xa_nt_code_name(tm), m, cls, cx)
    } else if al_truthy(&(xa_str_in(tm, "i64", "fixnum"))) {
        (cls == "FIX")
    } else if al_truthy(&(xa_str_in(tm, "int", "integer"))) {
        xa_str_in(cls, "FIX", "BIG")
    } else if al_truthy(&(xa_str_in(tm, "num", "number"))) {
        xa_str_in(cls, "FIX", "BIG", "F64")
    } else if (tm == "f64") {
        (cls == "F64")
    } else if (tm == "str") {
        (cls == "STR")
    } else if (tm == "sym") {
        if (cls == "SYM") {
            true
        } else {
            (if (cls == "T") { true } else { xa_mty_pfx_p(cls, "SYM:") })
        }
    } else if al_truthy(&(xa_sym_lit_p(tm))) {
        ((cls == "SYM") || (cls == concat("SYM:", xa_sym_lit_name(tm))))
    } else if (tm == "bool") {
        xa_str_in(cls, "T", "NIL")
    } else if (tm == "nil") {
        (cls == "NIL")
    } else if (tm == "list") {
        xa_str_in(cls, "NIL", "PAIR")
    } else if (tm == "pair") {
        (cls == "PAIR")
    } else if al_truthy(&(xa_str_in(tm, "vec", "tuple"))) {
        xa_mty_vecp_cls_p(cls)
    } else if (tm == "pvec") {
        (cls == "PVEC")
    } else if (tm == "map") {
        xa_str_in(cls, "MAP", "R")
    } else if al_truthy(&(xa_typ_is_struct_p(tm))) {
        xa_mty_nom_may_p((&tm[7..tm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), m, cls, cx)
    } else {
        (cls == concat("K:", tm))
    }
}

/// True when a record type member `tm` and a record member `m` are provably disjoint: a closed side lacks a key the
/// other requires, or a shared key carries two different singleton symbol types.
pub fn xa_mty_recs_disjoint_p(tm: Val, m: Val, cx: Val) -> Val {
    let a = xa_gtrec_flat(tm, nth(0, cx));
    let b = xa_gtrec_flat(m, nth(0, cx));
    al_or(
        xa_mty_lacks_req_p(xa_gtrec_f_fields(a), b),
        || al_or(
            xa_mty_lacks_req_p(xa_gtrec_f_fields(b), a),
            || xa_mty_sing_clash_p(xa_gtrec_f_fields(a), xa_gtrec_f_fields(b), nth(0, cx))
        )
    )
}

/// True when closed record view `fv` lacks a key that field list `fs` requires.
pub fn xa_mty_lacks_req_p(fs: Val, fv: Val) -> Val {
    if al_truthy(&(xa_gtrec_f_open(fv))) {
        None
    } else if fs.is_none() {
        None
    } else if (al_truthy(&(nth(1, head(fs)))) &&
        (xa_gtrec_field(xa_gtrec_f_fields(fv), head(head(fs)))).is_none()) {
        true
    } else {
        xa_mty_lacks_req_p(tail(fs), fv)
    }
}

/// True when some key of `as` and `bs` has two different singleton symbol types.
pub fn xa_mty_sing_clash_p(as_: Val, bs: Val, subst: Val) -> Val {
    if as_.is_none() {
        None
    } else {
        let f = head(as_);
        let g = xa_gtrec_field(bs, head(f));
        let x = xa_gtyp_deref(nth(2, f), subst);
        let y = (if g.is_none() { None } else { xa_gtyp_deref(nth(2, g), subst) });
        if (al_truthy(&(xa_sym_lit_p(x))) && al_truthy(&(xa_sym_lit_p(y))) && (!(x == y))) {
            true
        } else {
            xa_mty_sing_clash_p(tail(as_), bs, subst)
        }
    }
}

/// Predicate inclusion for one member `tm` of a pattern type against atom `(m . cls)`.
pub fn xa_mty_tm_may_p(tm: Val, m: Val, cls: Val, cx: Val) -> Val {
    if al_truthy(&(xa_trdyn_mty_opaque_p(tm, m))) {
        xa_mty_err(cx, concat("dyn values are opaque; call a trait method of ", xa_trdyn_mty_trait(m)))
    } else if tm.is_none() {
        true
    } else if (cls == "ANY") {
        true
    } else if stringp(tm) {
        xa_mty_str_may_p(tm, m, cls, cx)
    } else if (pairp(tm) && (head(tm) == "g")) {
        let nm = nth(1, tm);
        if al_truthy(&(xa_gtrec_name_p(nm))) {
            ((cls == "MAP") || ((cls == "R") && (xa_mty_recs_disjoint_p(tm, m, cx)).is_none()))
        } else if (nm == "list") {
            xa_str_in(cls, "NIL", "PAIR")
        } else if (nm == "pair") {
            (cls == "PAIR")
        } else if al_truthy(&(xa_str_in(nm, "vec", "tuple"))) {
            xa_mty_vecp_cls_p(cls)
        } else if (nm == "pvec") {
            (cls == "PVEC")
        } else if (nm == "map") {
            xa_str_in(cls, "MAP", "R")
        } else if al_truthy(&(xa_str_in(nm, "pid", "future"))) {
            (cls == concat("K:", nm))
        } else if (!(xa_nt_rep(nm, nth(1, cx))).is_none()) {
            xa_mty_nt_may_p(nm, m, cls, cx)
        } else {
            xa_mty_nom_may_p(nm, m, cls, cx)
        }
    } else if (pairp(tm) && (head(tm) == "fn")) {
        (cls == "K:fn")
    } else {
        true
    }
}

/// True when every value of atom `(m . cls)` passes member `tm`'s test and is a value of `tm` (`ex`: the whole
/// pattern type is exact).
pub fn xa_mty_tm_covers_p(tm: Val, m: Val, cls: Val, ex: Val, cx: Val) -> Val {
    if tm.is_none() {
        true
    } else if (cls == "ANY") {
        None
    } else if (xa_mty_tm_may_p(tm, m, cls, cx)).is_none() {
        None
    } else if (cls == "R") {
        xa_mty_sub_p(m, tm, cx)
    } else if ((cls == "VEC") && (!xa_mty_nom(tm).is_none())) {
        None
    } else if ((cls == "MAP") && pairp(tm) && (head(tm) == "g") && al_truthy(&(xa_gtrec_name_p(nth(1, tm))))) {
        None
    } else {
        (if al_truthy(&(ex)) { ex } else { xa_mty_sub_p(m, tm, cx) })
    }
}

/// True when some member of `tms` satisfies `xa-mty-tm-may-p`.
pub fn xa_mty_tms_may_p(tms: Val, m: Val, cls: Val, cx: Val) -> Val {
    if tms.is_none() {
        None
    } else if al_truthy(&(xa_mty_tm_may_p(head(tms), m, cls, cx))) {
        true
    } else {
        xa_mty_tms_may_p(tail(tms), m, cls, cx)
    }
}

/// True when some member of `tms` covers the atom.
pub fn xa_mty_tms_covers_p(tms: Val, m: Val, cls: Val, ex: Val, cx: Val) -> Val {
    if tms.is_none() {
        None
    } else if al_truthy(&(xa_mty_tm_covers_p(head(tms), m, cls, ex, cx))) {
        true
    } else {
        xa_mty_tms_covers_p(tail(tms), m, cls, ex, cx)
    }
}

/// `(members . exact-p)` of a raw pattern type.
pub fn xa_mty_ty_info(rawt: Val, cx: Val) -> Val {
    let tr = xa_mty_ty_term(rawt, cx);
    cons(xa_mty_members(head(tr), nth(0, cx)), xa_mty_exact_p(head(tr), tail(tr), cx))
}

/// True when a record pattern summary (fields `fs`, closed flag) can never match record member `m`.
pub fn xa_mty_pat_rec_disjoint_p(closed: Val, fs: Val, m: Val, cx: Val) -> Val {
    let fv = xa_gtrec_flat(m, nth(0, cx));
    al_or(
        (if al_truthy(&(closed)) { xa_mty_omits_req_p(xa_gtrec_f_fields(fv), fs) } else { None }),
        || xa_mty_pat_key_clash_p(fs, fv, cx)
    )
}

/// True when a closed pattern's field summaries `fs` omit a required key of record fields `rfs`.
pub fn xa_mty_omits_req_p(rfs: Val, fs: Val) -> Val {
    if rfs.is_none() {
        None
    } else if (al_truthy(&(nth(1, head(rfs)))) && (assoc(head(head(rfs)), fs)).is_none()) {
        true
    } else {
        xa_mty_omits_req_p(tail(rfs), fs)
    }
}

/// True when a required pattern key is missing from a closed record, or a singleton literal sub-pattern meets a
/// different singleton field type.
pub fn xa_mty_pat_key_clash_p(fs: Val, fv: Val, cx: Val) -> Val {
    if fs.is_none() {
        None
    } else {
        let pf = head(fs);
        let rf = xa_gtrec_field(xa_gtrec_f_fields(fv), head(pf));
        let sub = nth(2, pf);
        let ft = (if rf.is_none() { None } else { xa_gtyp_deref(nth(2, rf), nth(0, cx)) });
        if (rf.is_none() && xa_gtrec_f_open(fv).is_none() && (nth(1, pf) == "req")) {
            true
        } else if ((head(sub) == "sym") &&
            al_truthy(&(xa_sym_lit_p(ft))) &&
            (!(ft == concat("sym:", nth(1, sub))))) {
            true
        } else {
            xa_mty_pat_key_clash_p(tail(fs), fv, cx)
        }
    }
}

/// Raises a checker diagnostic in the current function.
pub fn xa_mty_err(cx: Val, msg: Val) -> Val {
    panic!("{}", concat("Type error in ", concat(nth(4, cx), concat(": ", msg))));
}

/// Display of a raw pattern type (a refined alias shows its own name).
pub fn xa_mty_raw_disp(rawt: Val) -> Val {
    if ((xa_mpat_hn(rawt) == "__xa_refined") && pairp(tail(tail(rawt))) && stringp(nth(2, rawt))) {
        nth(2, rawt)
    } else {
        format_sexp(rawt)
    }
}

/// Display of a checker type term.
pub fn xa_mty_fmt(t0: Val, cx: Val) -> Val {
    if t0.is_none() {
        "any"
    } else {
        xa_gtyp_fmt_eval(t0, nth(0, cx), None)
    }
}

/// Predicate inclusion for a literal pattern of kind `k`.
pub fn xa_mty_lit_may_p(k: Val, cls: Val) -> Val {
    if (k == "str") {
        (cls == "STR")
    } else if (k == "fix") {
        (cls == "FIX")
    } else if (k == "big") {
        (cls == "BIG")
    } else if (k == "f64") {
        (cls == "F64")
    } else if (k == "vec") {
        xa_mty_vecp_cls_p(cls)
    } else {
        true
    }
}

/// True when some summary of `ss` may match the atom.
pub fn xa_mty_sums_may_p(ss: Val, m: Val, cls: Val, cx: Val) -> Val {
    if ss.is_none() {
        None
    } else if al_truthy(&(xa_mty_sum_may_p(head(ss), m, cls, cx))) {
        true
    } else {
        xa_mty_sums_may_p(tail(ss), m, cls, cx)
    }
}

/// True when a value of atom `(m . cls)` may match an arm with summary `s`.
pub fn xa_mty_sum_may_p(s: Val, m: Val, cls: Val, cx: Val) -> Val {
    let k = head(s);
    if (k == "or") {
        xa_mty_sums_may_p(nth(1, s), m, cls, cx)
    } else if (k == "w") {
        true
    } else if (cls == "ANY") {
        true
    } else if (k == "nil") {
        (cls == "NIL")
    } else if (k == "t") {
        (cls == "T")
    } else if (k == "sym") {
        ((cls == "SYM") || (cls == concat("SYM:", nth(1, s))))
    } else if (k == "lit") {
        xa_mty_lit_may_p(nth(1, s), cls)
    } else if (k == "pair") {
        (cls == "PAIR")
    } else if (k == "vec") {
        xa_mty_vecp_cls_p(cls)
    } else if (k == "ty") {
        xa_mty_tms_may_p(head(xa_mty_ty_info(nth(1, s), cx)), m, cls, cx)
    } else if (k == "rec") {
        (
            (cls == "MAP") ||
            ((cls == "R") && (xa_mty_pat_rec_disjoint_p(nth(1, s), nth(2, s), m, cx)).is_none())
        )
    } else if (k == "var") {
        al_or(
            (if (cls == "VEC") { xa_mty_vec_sym_p(m, nth(0, cx)) } else { None }),
            || ((cls == concat("D:", nth(2, s))) && (xa_mty_nom(m) == nth(1, s)))
        )
    } else if (k == "struct") {
        al_or(
            (if (cls == "VEC") { xa_mty_vec_sym_p(m, nth(0, cx)) } else { None }),
            || ((cls == "S") && (xa_mty_nom(m) == nth(1, s)))
        )
    } else {
        true
    }
}

/// True when some summary of `ss` covers the atom.
pub fn xa_mty_sums_covers_p(ss: Val, m: Val, cls: Val, cx: Val) -> Val {
    if ss.is_none() {
        None
    } else if al_truthy(&(xa_mty_sum_covers_p(head(ss), m, cls, cx))) {
        true
    } else {
        xa_mty_sums_covers_p(tail(ss), m, cls, cx)
    }
}

/// True when every value of atom `(m . cls)` matches an (unguarded) arm with summary `s`.
pub fn xa_mty_sum_covers_p(s: Val, m: Val, cls: Val, cx: Val) -> Val {
    let k = head(s);
    if (k == "or") {
        xa_mty_sums_covers_p(nth(1, s), m, cls, cx)
    } else if (k == "w") {
        true
    } else if (k == "nil") {
        (cls == "NIL")
    } else if (k == "t") {
        (cls == "T")
    } else if (k == "sym") {
        (cls == concat("SYM:", nth(1, s)))
    } else if (k == "pair") {
        (if al_truthy(&(nth(1, s))) { (cls == "PAIR") } else { None })
    } else if (k == "ty") {
        if al_truthy(&(nth(2, s))) {
            {
                let ti = xa_mty_ty_info(nth(1, s), cx);
                xa_mty_tms_covers_p(head(ti), m, cls, tail(ti), cx)
            }
        } else {
            None
        }
    } else if (k == "rec") {
        xa_mty_rec_covers_p(nth(1, s), nth(2, s), m, cls, cx)
    } else if (k == "var") {
        if al_truthy(&(nth(3, s))) {
            ((cls == concat("D:", nth(2, s))) && (xa_mty_nom(m) == nth(1, s)))
        } else {
            None
        }
    } else if (k == "struct") {
        (if al_truthy(&(nth(2, s))) { ((cls == "S") && (xa_mty_nom(m) == nth(1, s))) } else { None })
    } else {
        None
    }
}

/// True when a record field sub-pattern summary accepts every value of field type `ft`.
pub fn xa_mty_sub_ok_p(sub: Val, ft: Val, cx: Val) -> Val {
    let d = xa_gtyp_deref(ft, nth(0, cx));
    if (head(sub) == "w") {
        true
    } else if (head(sub) == "sym") {
        (d == concat("sym:", nth(1, sub)))
    } else if (head(sub) == "nil") {
        (d == "nil")
    } else if (head(sub) == "rec") {
        if al_truthy(&(xa_gtrec_term_p(d))) {
            xa_mty_rec_covers_p(nth(1, sub), nth(2, sub), d, "R", cx)
        } else {
            None
        }
    } else if (head(sub) == "ty") {
        (if al_truthy(&(nth(2, sub))) { xa_mty_ty_covers_all_p(nth(1, sub), d, cx) } else { None })
    } else {
        None
    }
}

/// True when type pattern `rawt` covers every atom of type `d` (a nested type pattern on a record field).
pub fn xa_mty_ty_covers_all_p(rawt: Val, d: Val, cx: Val) -> Val {
    let ti = xa_mty_ty_info(rawt, cx);
    let ms = xa_mty_members(d, nth(0, cx));
    xa_mty_covers_atoms_p(xa_mty_atoms(ms, 0, nth(1, cx), None), ms, head(ti), tail(ti), cx)
}

/// True when every atom is covered by some member of `tms`.
pub fn xa_mty_covers_atoms_p(atoms: Val, ms: Val, tms: Val, ex: Val, cx: Val) -> Val {
    if atoms.is_none() {
        true
    } else if al_truthy(&(xa_mty_tms_covers_p(tms, nth(head(head(atoms)), ms), tail(head(atoms)), ex, cx))) {
        xa_mty_covers_atoms_p(tail(atoms), ms, tms, ex, cx)
    } else {
        None
    }
}

/// True when every pattern field summary matches every value of record view `fv`.
pub fn xa_mty_rec_fields_ok_p(fs: Val, fv: Val, cx: Val) -> Val {
    if fs.is_none() {
        true
    } else {
        let pf = head(fs);
        let mode = nth(1, pf);
        let rf = xa_gtrec_field(xa_gtrec_f_fields(fv), head(pf));
        let ok = (if rf.is_none() { (
            (mode == "dflt") ||
            (
                (mode == "opt") &&
                ((head(nth(2, pf)) == "w") || ((head(nth(2, pf)) == "nil") && xa_gtrec_f_open(fv).is_none()))
            )
        ) } else { (if al_truthy(&(nth(1, rf))) { xa_mty_sub_ok_p(nth(2, pf), nth(2, rf), cx) } else { (if (mode == "req") { None } else { (if (mode == "dflt") { true } else { ((head(nth(2, pf)) == "w") && true) }) }) }) });
        (if al_truthy(&(ok)) { xa_mty_rec_fields_ok_p(tail(fs), fv, cx) } else { None })
    }
}

/// True when every key of record fields `rfs` is listed in pattern fields `fs`.
pub fn xa_mty_all_listed_p(rfs: Val, fs: Val) -> Val {
    if rfs.is_none() {
        true
    } else if (assoc(head(head(rfs)), fs)).is_none() {
        None
    } else {
        xa_mty_all_listed_p(tail(rfs), fs)
    }
}

/// Record pattern coverage: a closed pattern listing every key of a closed record, or an open pattern listing only
/// keys the record declares, with irrefutable (or the field's singleton) sub-patterns; `(record &open)` covers maps.
pub fn xa_mty_rec_covers_p(closed: Val, fs: Val, m: Val, cls: Val, cx: Val) -> Val {
    if (cls == "MAP") {
        ((!al_truthy(&(closed))) && fs.is_none())
    } else if (cls == "R") {
        let fv = xa_gtrec_flat(m, nth(0, cx));
        if al_truthy(&(if (!al_truthy(&(closed))) {
                true
            } else {
                if xa_gtrec_f_open(fv).is_none() {
                    xa_mty_all_listed_p(xa_gtrec_f_fields(fv), fs)
                } else {
                    None
                }
            })) {
            xa_mty_rec_fields_ok_p(fs, fv, cx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Atoms of `atoms` not covered by any summary of `sums`.
pub fn xa_mty_uncovered(atoms: Val, sums: Val, ms: Val, cx: Val, acc: Val) -> Val {
    if atoms.is_none() {
        reverse(acc)
    } else {
        let a = head(atoms);
        xa_mty_uncovered(tail(atoms), sums, ms, cx, if al_truthy(&(xa_mty_sums_covers_p(sums, nth(head(a), ms), tail(a), cx))) {
            acc
        } else {
            cons(a, acc)
        })
    }
}

/// True when summary `s` may match some atom of `atoms`.
pub fn xa_mty_any_may_p(s: Val, atoms: Val, ms: Val, cx: Val) -> Val {
    if atoms.is_none() {
        None
    } else if al_truthy(&(xa_mty_sum_may_p(s, nth(head(head(atoms)), ms), tail(head(atoms)), cx))) {
        true
    } else {
        xa_mty_any_may_p(s, tail(atoms), ms, cx)
    }
}

/// Display of an atom for the exhaustiveness diagnostic.
pub fn xa_mty_atom_disp(a: Val, ms: Val, cx: Val) -> Val {
    let cls = tail(a);
    let m = nth(head(a), ms);
    if (cls == "FIX") {
        "i64"
    } else if (cls == "BIG") {
        "int outside i64"
    } else if (cls == "F64") {
        "f64"
    } else if (cls == "STR") {
        "str"
    } else if (cls == "SYM") {
        "sym"
    } else if (cls == "T") {
        "t"
    } else if (cls == "NIL") {
        "nil"
    } else if (cls == "PAIR") {
        "non-empty list"
    } else if al_truthy(&(xa_mty_pfx_p(cls, "SYM:"))) {
        concat("'", (&cls[4..cls.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if al_truthy(&(xa_mty_pfx_p(cls, "D:"))) {
        concat("variant ", concat((&cls[2..cls.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), concat(" of ", xa_mty_fmt(m, cx))))
    } else {
        xa_mty_fmt(m, cx)
    }
}

/// Admissibility (rule 2) of a top-level type pattern against the residual atoms.
pub fn xa_mty_chk_admissible(s: Val, res: Val, ms: Val, st: Val, cx: Val) -> Val {
    let tr = xa_mty_ty_term(nth(1, s), cx);
    let tms = xa_mty_members(head(tr), nth(0, cx));
    let ex = xa_mty_exact_p(head(tr), tail(tr), cx);
    xa_mty_adm_loop(res, tms, head(tr), ex, nth(1, s), ms, st, cx)
}

/// Walks the residual atoms for `xa-mty-chk-admissible`.
pub fn xa_mty_adm_loop(res: Val, tms: Val, term: Val, ex: Val, rawt: Val, ms: Val, st: Val, cx: Val) -> Val {
    if res.is_none() {
        true
    } else {
        let a = head(res);
        let m = nth(head(a), ms);
        let cls = tail(a);
        if (al_truthy(&(xa_mty_tms_may_p(tms, m, cls, cx))) &&
            ex.is_none() &&
            ((cls == "ANY") || (xa_mty_sub_p(m, term, cx)).is_none())) {
            xa_mty_err(cx, concat("type pattern ", concat(xa_mty_raw_disp(rawt), concat(" cannot be decided against ", concat(xa_mty_fmt(st, cx), concat(": ", concat(xa_mty_fmt(m, cx), concat(" passes the same runtime test (match ", concat(xa_mty_fmt(m, cx), " first or test the elements)")))))))))
        } else {
            xa_mty_adm_loop(tail(res), tms, term, ex, rawt, ms, st, cx)
        }
    }
}

/// Record members of `ms`.
pub fn xa_mty_rec_members(ms: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else if (pairp(head(ms)) && (head(head(ms)) == "g") && al_truthy(&(xa_gtrec_name_p(nth(1, head(ms)))))) {
        xa_mty_rec_members(tail(ms), cons(head(ms), acc))
    } else {
        xa_mty_rec_members(tail(ms), acc)
    }
}

/// Record pattern rules (rule 5) against a scrutinee with exactly one record member `r`: unknown keys and
/// `:opt` on a required key.
pub fn xa_mty_chk_rec_single(fs: Val, r: Val, cx: Val) -> Val {
    if fs.is_none() {
        true
    } else {
        let pf = head(fs);
        let fv = xa_gtrec_flat(r, nth(0, cx));
        let rf = xa_gtrec_field(xa_gtrec_f_fields(fv), head(pf));
        if (rf.is_none() && xa_gtrec_f_open(fv).is_none()) {
            xa_mty_err(cx, concat("record pattern key ", concat(head(pf), concat(" is not a key of ", xa_mty_fmt(r, cx)))))
        } else if ((!rf.is_none()) && al_truthy(&(nth(1, rf))) && (!(nth(1, pf) == "req"))) {
            xa_mty_err(cx, concat("key ", concat(head(pf), concat(" is required in ", concat(xa_mty_fmt(r, cx), "; drop :opt")))))
        } else {
            xa_mty_chk_rec_single(tail(fs), r, cx)
        }
    }
}

/// Rule 5 for a top-level record arm `i`.
pub fn xa_mty_chk_rec_arm(s: Val, pat: Val, i: Val, atoms: Val, ms: Val, st: Val, cx: Val) -> Val {
    let rms = xa_mty_rec_members(ms, None);
    if (pairp(rms) &&
        tail(rms).is_none() &&
        xa_mty_has_any_p(atoms).is_none() &&
        (xa_list_len(ms) == 1)) {
        xa_mty_chk_rec_single(nth(2, s), head(rms), cx)
    } else if (pairp(rms) && tail(rms).is_none()) {
        xa_mty_chk_rec_opt_only(nth(2, s), head(rms), cx)
    } else {
        true
    }
}

/// `:opt` on a key the single record member requires.
pub fn xa_mty_chk_rec_opt_only(fs: Val, r: Val, cx: Val) -> Val {
    if fs.is_none() {
        true
    } else {
        let pf = head(fs);
        let rf = xa_gtrec_field(xa_gtrec_f_fields(xa_gtrec_flat(r, nth(0, cx))), head(pf));
        if ((!rf.is_none()) && al_truthy(&(nth(1, rf))) && (!(nth(1, pf) == "req"))) {
            xa_mty_err(cx, concat("key ", concat(head(pf), concat(" is required in ", concat(xa_mty_fmt(r, cx), "; drop :opt")))))
        } else {
            xa_mty_chk_rec_opt_only(tail(fs), r, cx)
        }
    }
}

/// Reachability (rule 8) and the never-matching arm diagnostic (rule 5).
pub fn xa_mty_chk_reach(s: Val, pat: Val, i: Val, res: Val, atoms: Val, ms: Val, st: Val, cx: Val) -> Val {
    if al_truthy(&(xa_mty_any_may_p(s, res, ms, cx))) {
        true
    } else if (xa_mty_any_may_p(s, atoms, ms, cx)).is_none() {
        xa_mty_err(cx, concat("match arm ", concat(i.to_string(), concat(" (", concat(format_sexp(pat), concat(") can never match ", xa_mty_fmt(st, cx)))))))
    } else {
        xa_mty_err(cx, concat("unreachable match arm ", concat(i.to_string(), concat(" (", concat(format_sexp(pat), "): every value it matches is matched by an earlier arm")))))
    }
}

/// Missing variants recorded by the expander's matrix for data type `d`, or `'all` when `d` has no entry.
pub fn xa_mty_info_missing(d: Val, info: Val) -> Val {
    if info.is_none() {
        sym("all")
    } else if (head(head(info)) == d) {
        nth(2, head(info))
    } else {
        xa_mty_info_missing(d, tail(info))
    }
}

/// Exhaustiveness (rule 7): every residual atom must be covered by the variant matrix, unless an `any` atom exists.
pub fn xa_mty_chk_exhaust(res: Val, atoms: Val, ms: Val, st: Val, info: Val, cx: Val) -> Val {
    if al_truthy(&(xa_mty_has_any_p(atoms))) {
        true
    } else if res.is_none() {
        true
    } else {
        let a = head(res);
        let cls = tail(a);
        let miss = if al_truthy(&(xa_mty_pfx_p(cls, "D:"))) {
            xa_mty_info_missing(xa_mty_nom(nth(head(a), ms)), info)
        } else {
            sym("all")
        };
        if ((!(al_eq(miss, sym("all")))) &&
            (xa_mpat_member_equal_p(
                (&cls[2..cls.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                miss
            )).is_none()) {
            xa_mty_chk_exhaust(tail(res), atoms, ms, st, info, cx)
        } else {
            xa_mty_err(cx, concat("non-exhaustive match on ", concat(xa_mty_fmt(st, cx), concat(": missing ", xa_mty_atom_disp(a, ms, cx)))))
        }
    }
}

/// Walks the arms of a typed match: admissibility, record rules, reachability, then exhaustiveness.
pub fn xa_mty_arm_loop(arms: Val, i: Val, res: Val, atoms: Val, ms: Val, st: Val, info: Val, cx: Val) -> Val {
    if arms.is_none() {
        xa_mty_chk_exhaust(res, atoms, ms, st, info, cx)
    } else {
        let a = head(arms);
        let pat = nth(0, a);
        let s = nth(1, a);
        let _adm = (if (head(s) == "ty") { xa_mty_chk_admissible(s, res, ms, st, cx) } else { true });
        let _rec = (if (head(s) == "rec") { xa_mty_chk_rec_arm(s, pat, i, atoms, ms, st, cx) } else { true });
        let _reach = if al_truthy(&(nth(3, a))) {
            true
        } else {
            xa_mty_chk_reach(s, pat, i, res, atoms, ms, st, cx)
        };
        let nres = (if al_truthy(&(nth(2, a))) { res } else { xa_mty_uncovered(res, vec![s], ms, cx, None) });
        xa_mty_arm_loop(tail(arms), (i + 1), nres, atoms, ms, st, info, cx)
    }
}

/// Analysis of a typed match over scrutinee type `st`.
pub fn xa_mty_analyze(st: Val, arms: Val, info: Val, cx: Val) -> Val {
    let ms = xa_mty_members(st, nth(0, cx));
    let atoms = xa_mty_atoms(ms, 0, nth(1, cx), None);
    xa_mty_arm_loop(arms, 1, atoms, atoms, ms, st, info, cx)
}

/// Analysis context from the checker state and the current `dyn`.
pub fn xa_mty_cx(state: Val, dyn_: Val) -> Val {
    vec![head(dyn_), state[3], state[7], dyn_, state[0]]
}

/// Distinct member indices of `atoms` whose atom passes `pred` over `(m cls)` (`kind` selects the predicate).
pub fn xa_mty_res_idx(atoms: Val, ms: Val, tms: Val, cx: Val, acc: Val) -> Val {
    if atoms.is_none() {
        reverse(acc)
    } else {
        let a = head(atoms);
        xa_mty_res_idx(tail(atoms), ms, tms, cx, if ((xa_mpat_member_equal_p(head(a), acc)).is_none() &&
                al_truthy(&(xa_mty_tms_may_p(tms, nth(head(a), ms), tail(a), cx)))) {
            cons(head(a), acc)
        } else {
            acc
        })
    }
}

/// Join of candidate types; a `nil` candidate makes the join of the others optional (`str` + `nil` = `(? str)`)
/// rather than leaving it to the gradual join.
pub fn xa_mty_join_all(ts: Val, dflt: Val, dyn_: Val) -> Val {
    if al_truthy(&(xa_mpat_member_equal_p("nil", ts))) {
        let r = xa_mty_join_raw(xa_mty_drop_nil(ts, None), "nil", dyn_);
        cons((if (head(r) == "nil") { "nil" } else { xa_gtyp_mk_opt(head(r)) }), tail(r))
    } else {
        xa_mty_join_raw(ts, dflt, dyn_)
    }
}

/// Candidates other than `nil`.
pub fn xa_mty_drop_nil(ts: Val, acc: Val) -> Val {
    if ts.is_none() {
        reverse(acc)
    } else if (head(ts) == "nil") {
        xa_mty_drop_nil(tail(ts), acc)
    } else {
        xa_mty_drop_nil(tail(ts), cons(head(ts), acc))
    }
}

/// Joins a list of types into one `(type . dyn)`; an empty list yields `dflt`.
pub fn xa_mty_join_raw(ts: Val, dflt: Val, dyn_: Val) -> Val {
    if ts.is_none() {
        cons(dflt, dyn_)
    } else if tail(ts).is_none() {
        cons(head(ts), dyn_)
    } else {
        let r = xa_gtyp_join2(head(ts), nth(1, ts), dyn_);
        xa_mty_join_raw(cons(head(r), tail(tail(ts))), dflt, tail(r))
    }
}

/// Clips each candidate member to the pattern type: a member already a subtype keeps its type, else the type.
pub fn xa_mty_clip(idxs: Val, ms: Val, term: Val, cx: Val, acc: Val) -> Val {
    if idxs.is_none() {
        reverse(acc)
    } else {
        let m = nth(head(idxs), ms);
        xa_mty_clip(tail(idxs), ms, term, cx, cons(
            if (al_truthy(&(xa_mty_sub_p(m, term, cx))) || al_truthy(&(xa_mty_same_adt_p(m, term, cx)))) {
                m
            } else {
                term
            },
            acc
        ))
    }
}

/// True when member `m` applies the parameterized nominal that a bare `"struct:<n>"` pattern type names (the variant
/// arm of a `(D T)` member): the bare name unifies with no instance, so the member keeps its own type arguments.
pub fn xa_mty_same_adt_p(m: Val, term: Val, cx: Val) -> Val {
    let d = xa_gtyp_deref(m, nth(0, cx));
    (
        stringp(term) &&
        (
            pairp(d) &&
            (
                (head(d) == "g") &&
                (pairp(tail(d)) && (stringp(nth(1, d)) && (term == concat("struct:", nth(1, d)))))
            )
        )
    )
}

/// Residual atoms of type `st` after the prior unguarded arm summaries `pri`, with its members: `(atoms . ms)`.
pub fn xa_mty_residual(st: Val, pri: Val, cx: Val) -> Val {
    let ms = xa_mty_members(st, nth(0, cx));
    let atoms = xa_mty_atoms(ms, 0, nth(1, cx), None);
    cons((if pri.is_none() { atoms } else { xa_mty_uncovered(atoms, pri, ms, cx, None) }), ms)
}

/// Admissibility (rule 2) of a type-pattern marker over the static type `st` of the value it reads (the residual
/// after `priors` at the top of an arm, the projection's type when nested); variant narrowing markers carry a fourth
/// element and are exempt, since their arm's header test decides them.
pub fn xa_mty_chk_adm_at(st: Val, spec: Val, cx: Val) -> Val {
    let rs = xa_mty_residual(st, nth(2, spec), cx);
    xa_mty_chk_admissible(vec!["ty", nth(1, spec), true], head(rs), tail(rs), st, cx)
}

/// Rule 4 binder type under `(: x T)`: the join of the residual members whose atoms may pass `T`, each clipped to
/// `T`; returns `(type . dyn)`.
pub fn xa_mty_binder_type(st: Val, rawt: Val, pri: Val, cx: Val) -> Val {
    let tr = xa_mty_ty_term(rawt, cx);
    let term = xa_mty_open_adt(head(tr), cx);
    let rs = xa_mty_residual(st, pri, cx);
    let tms = xa_mty_members(term, nth(0, cx));
    let idxs = xa_mty_res_idx(head(rs), tail(rs), tms, cx, None);
    xa_mty_join_all(xa_mty_clip(idxs, tail(rs), term, cx, None), term, nth(3, cx))
}

/// A bare `"struct:<n>"` naming a parameterized ADT with no effect parameter becomes `(n ? ...)`, so an `any` member
/// clipped to a variant arm's type still reaches that ADT's accessors; any other type is returned unchanged.
pub fn xa_mty_open_adt(term: Val, cx: Val) -> Val {
    let n = if (stringp(term) &&
            (term.len() > 7) &&
            ((&term[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) {
        (&term[7..term.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        ""
    };
    let tm = (if (n == "") { None } else { xa_sb_get_val(concat(" ?typmeta:", n), nth(1, cx)) });
    if (pairp(tm) && (nth(0, tm) > 0) && al_truthy(&(xa_mty_no_eff_params_p(nth(1, tm))))) {
        vec!["g", n, xa_mty_nils(nth(0, tm), None)]
    } else {
        term
    }
}

/// True when no declared parameter name carries the effect `!` prefix.
pub fn xa_mty_no_eff_params_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if (stringp(head(ps)) && (head(ps).len() > 0) && (al_at(head(ps), 0) == 33)) {
        None
    } else {
        xa_mty_no_eff_params_p(tail(ps))
    }
}

/// A list of `n` gradual (`nil`) type arguments.
pub fn xa_mty_nils(n: Val, acc: Val) -> Val {
    if (n > 0) {
        xa_mty_nils((n - 1), cons(None, acc))
    } else {
        acc
    }
}

/// Field type of key `k` (mode `req`, `opt`, `dflt`) contributed by one member, or `'none` when it contributes
/// nothing (a closed record lacking the key under `req`/`dflt`, a non-map member); under `opt` such a record
/// contributes `nil`, the value an absent key binds.
pub fn xa_mty_member_field(m: Val, k: Val, mode: Val, cx: Val) -> Val {
    if m.is_none() {
        None
    } else if (pairp(m) && (head(m) == "g") && al_truthy(&(xa_gtrec_name_p(nth(1, m))))) {
        let fv = xa_gtrec_flat(m, nth(0, cx));
        let rf = xa_gtrec_field(xa_gtrec_f_fields(fv), k);
        if rf.is_none() {
            if al_truthy(&(xa_gtrec_f_open(fv))) {
                None
            } else if (mode == "opt") {
                "nil"
            } else {
                sym("none")
            }
        } else if ((mode == "opt") && (nth(1, rf)).is_none()) {
            xa_gtyp_mk_opt(nth(2, rf))
        } else {
            nth(2, rf)
        }
    } else if (pairp(m) && (head(m) == "g") && (nth(1, m) == "map") && pairp(tail(nth(2, m)))) {
        let v = nth(1, nth(2, m));
        if (mode == "opt") {
            xa_gtyp_mk_opt(v)
        } else {
            v
        }
    } else if (m == "map") {
        None
    } else {
        sym("none")
    }
}

/// Field types of the residual members (distinct indices) of a record position.
pub fn xa_mty_field_cands(atoms: Val, ms: Val, k: Val, mode: Val, cx: Val, seen: Val, acc: Val) -> Val {
    if atoms.is_none() {
        reverse(acc)
    } else {
        let i = head(head(atoms));
        if al_truthy(&(xa_mpat_member_equal_p(i, seen))) {
            xa_mty_field_cands(tail(atoms), ms, k, mode, cx, seen, acc)
        } else {
            let ft = xa_mty_member_field(nth(i, ms), k, mode, cx);
            xa_mty_field_cands(tail(atoms), ms, k, mode, cx, cons(i, seen), (if al_eq(ft, sym("none")) { acc } else { cons(ft, acc) }))
        }
    }
}

/// Rule 4 field type over every record, map and `any` member the position may hold; returns `(type . dyn)`.
pub fn xa_mty_field_type(st: Val, k: Val, mode: Val, pri: Val, cx: Val) -> Val {
    let rs = xa_mty_residual(st, pri, cx);
    xa_mty_join_all(xa_mty_field_cands(head(rs), tail(rs), k.to_string(), string_downcase(mode.to_string()), cx, None, None), None, nth(3, cx))
}

/// Non-`nil` part of a type (for `__xa_nn`).
pub fn xa_mty_nonnil(t0: Val, subst: Val) -> Val {
    let d = xa_gtyp_deref(t0, subst);
    if (pairp(d) && (head(d) == "?")) {
        nth(1, d)
    } else {
        d
    }
}

/// Synchronously types expression `e` in `env`; returns `(type . dyn)`.
pub fn xa_mty_sync(e: Val, env: Val, state: Val, dyn_: Val) -> Val {
    xa_gtyp_eval(e, env, None, state, dyn_)
}

/// Joins the types of several static descriptors (one per `or` alternative); returns `(type . dyn)`.
pub fn xa_mty_msrc(sdxs: Val, env: Val, state: Val, dyn_: Val, acc: Val) -> Val {
    if sdxs.is_none() {
        xa_mty_join_all(reverse(acc), None, dyn_)
    } else {
        let r = xa_mty_sync(head(sdxs), env, state, dyn_);
        xa_mty_msrc(tail(sdxs), env, state, tail(r), cons(head(r), acc))
    }
}

/// Types a defaulted field's default against the field type (rule 5 default diagnostic); returns `(type . dyn)`.
pub fn xa_mty_eval_dflt(spec: Val, e: Val, env: Val, state: Val, dyn_: Val) -> Val {
    let mr = xa_mty_sync(nth(1, spec), env, state, dyn_);
    let fr = xa_mty_field_type(head(mr), nth(2, spec), sym("dflt"), nth(3, spec), xa_mty_cx(state, tail(mr)));
    let exp = head(fr);
    let dr = xa_mty_sync(e, env, state, tail(fr));
    if exp.is_none() {
        dr
    } else if al_truthy(&(head(xa_gtyp_unify_one(head(dr), exp, tail(dr))))) {
        cons(exp, tail(dr))
    } else {
        xa_mty_err(xa_mty_cx(state, tail(dr)), concat("record pattern default for ", concat((nth(2, spec)).to_string(), concat(" expected ", concat(xa_mty_fmt(exp, xa_mty_cx(state, tail(dr))), concat(", got ", xa_mty_fmt(head(dr), xa_mty_cx(state, tail(dr)))))))))
    }
}

/// Evaluates a Wave-T18 marker for the generic checker (dispatched from `xa-gtyp-eval-uniq` before any ADT field
/// marker): binder types come from the spec, never from the wrapped probe read.
pub fn xa_mty_eval(spec: Val, args: Val, env: Val, kstk: Val, state: Val, dyn_: Val) -> Val {
    let hd = head(spec).to_string();
    let e = nth(1, args);
    if (hd == "__xa_many") {
        xa_gtyp_cont(None, env, kstk, state, dyn_)
    } else if (hd == "__xa_nn") {
        let r = xa_mty_sync(e, env, state, dyn_);
        xa_gtyp_cont(xa_mty_nonnil(head(r), head(tail(r))), env, kstk, state, tail(r))
    } else if (hd == "__xa_mty") {
        let r = xa_mty_sync(e, env, state, dyn_);
        let cx = xa_mty_cx(state, tail(r));
        let _adm = (if pairp(tail(tail(tail(spec)))) { true } else { xa_mty_chk_adm_at(head(r), spec, cx) });
        let bt = xa_mty_binder_type(head(r), nth(1, spec), nth(2, spec), cx);
        xa_gtyp_cont(head(bt), env, kstk, state, tail(bt))
    } else if (hd == "__xa_msrc") {
        let r = xa_mty_msrc(tail(spec), env, state, dyn_, None);
        xa_gtyp_cont(head(r), env, kstk, state, tail(r))
    } else if (hd == "__xa_mfld") {
        let r = xa_mty_sync(nth(1, spec), env, state, dyn_);
        let ft = xa_mty_field_type(head(r), nth(2, spec), nth(3, spec), nth(4, spec), xa_mty_cx(state, tail(r)));
        xa_gtyp_cont(head(ft), env, kstk, state, tail(ft))
    } else if (hd == "__xa_mdflt") {
        let r = xa_mty_eval_dflt(spec, e, env, state, dyn_);
        xa_gtyp_cont(head(r), env, kstk, state, tail(r))
    } else if (hd == "__xa_mchk") {
        let r = xa_mty_sync(nth(1, spec), env, state, dyn_);
        xa_gtyp_cont("bool", env, kstk, state, tail(r))
    } else {
        let r = xa_mty_sync(nth(1, spec), env, state, dyn_);
        let _a = xa_mty_analyze(head(r), nth(2, spec), nth(3, spec), xa_mty_cx(state, tail(r)));
        xa_gtyp_eval(e, env, kstk, state, tail(r))
    }
}

