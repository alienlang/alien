// [Alien pure view (rust) | 83 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Recognizes the reader's spelling of a singleton symbol literal type: `'ok` arrives as `(quote ok)`.
pub fn xae_t12_quote_type_p(texpr: Val) -> bool {
    (
        pairp(texpr) &&
        (
            symbolp(head(texpr)) &&
            (
                (!head(texpr).is_none()) &&
                (
                    (string_downcase(head(texpr).to_string()) == "quote") &&
                    (pairp(tail(texpr)) && tail(tail(texpr)).is_none())
                )
            )
        )
    )
}

/// Lowercase payload name of a singleton type, or nil when the quoted payload cannot inhabit one
/// (a list, string, number, or the reserved nil/t/_ spellings).
pub fn xae_t12_singleton_name(texpr: Val) -> Val {
    let p = head(tail(texpr));
    if (symbolp(p) && (!p.is_none())) {
        let low = string_downcase(p.to_string());
        if ((low == "nil") || (low == "t") || (low == "_")) {
            None
        } else {
            low
        }
    } else {
        None
    }
}

/// Validates a singleton symbol literal type, returning its lowercase name and rejecting every other payload.
pub fn xae_t12_chk_singleton(texpr: Val) -> Val {
    let low = xae_t12_singleton_name(texpr);
    if low.is_none() {
        xae_raise(concat("Type error: invalid singleton symbol literal type ", xae_format_sexp(texpr), " (only a plain symbol inhabits a singleton)"))
    } else {
        low
    }
}

/// Runtime descriptor of a validated singleton symbol literal type.
pub fn xae_t12_singleton_pt(texpr: Val) -> String {
    concat("sym:", xae_t12_chk_singleton(texpr))
}

/// Guard for a `sym:<name>` descriptor: only that one symbol inhabits it (symbols are case-insensitive).
pub fn xae_t12_singleton_ok_p(pt: String, v: Val) -> bool {
    (
        symbolp(v) &&
        (
            (!v.is_none()) &&
            (string_downcase(v.to_string()) == (&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        )
    )
}

/// Recognizes a length-variable vector descriptor `xlen:<head>:<var>`, built for `(f64-vec N)` with a symbolic N.
pub fn xae_t12_lenvar_pt_p(pt: Val) -> bool {
    (if stringp(pt) { xae_str_pfx_p(pt, "xlen:") } else { None })
}

/// Container head name of a length-variable descriptor (`vec`, `f64-vec`, `u8-vec`, ...).
pub fn xae_t12_lenvar_head(pt: String) -> String {
    (&pt[5..string_find(pt, ":", 5)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Length-variable name carried by a length-variable descriptor.
pub fn xae_t12_lenvar_var(pt: String) -> String {
    (&pt[al_wrap((string_find(pt, ":", 5) + 1))..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Readable spelling of a length-indexed vector type for guard diagnostics.
pub fn xae_t12_lenvar_name(pt: String) -> String {
    concat("(", xae_t12_lenvar_head(pt), " ", xae_t12_lenvar_var(pt), ")")
}

/// Descriptor prefix a resolved concrete length uses, per length-indexed family.
pub fn xae_t12_len_pfx(hd: String) -> String {
    if (hd == "vec") {
        "vecn:"
    } else {
        xae_typed_vec_pfx(hd)
    }
}

/// Builds the erased length-variable descriptor for one length-indexed container head.
pub fn xae_t12_lenvar_pt(hd: String, x: Val) -> String {
    concat("xlen:", hd, ":", string_downcase(x.to_string()))
}

/// True for a length index spelled as a header type variable rather than an integer literal: a plain symbol that
/// is not a builtin type name, so `(vec i64 str)` keeps reporting its own arity error.
pub fn xae_t12_len_sym_p(x: Val) -> bool {
    (
        symbolp(x) &&
        (
            (!x.is_none()) &&
            (
                (!(al_eq(x, true))) &&
                ((!al_truthy(&(xae_sym_bang_p(x)))) && (!al_truthy(&(xae_known_type_sym_p(x)))))
            )
        )
    )
}

/// Rejects a symbolic length index that no enclosing generic header declares, so a typo never erases silently.
pub fn xae_t12_chk_lenvar_scope(x: Val, tpset: Val, texpr: Val) -> Val {
    if (al_truthy(&(xae_t12_len_sym_p(x))) && (!tpset.contains_key(string_downcase(x.to_string())))) {
        xae_raise(concat("Type error: undeclared length variable ", string_downcase(x.to_string()), " in ", xae_format_sexp(texpr)))
    } else {
        true
    }
}

/// Element count of any length-indexed container value, or -1 when the value carries no length.
pub fn xae_t12_val_len(v: Val) -> i64 {
    if f64_vecp(v) {
        v.len()
    } else if i64_vecp(v) {
        v.len()
    } else if f32_vecp(v) {
        v.len()
    } else if i32_vecp(v) {
        v.len()
    } else if u8_vecp(v) {
        v.len()
    } else if al_truthy(&(xae_plain_vec_p(v))) {
        v.len()
    } else {
        -1
    }
}

/// True when any parameter descriptor carries a length variable; the only case the entry equality check runs.
pub fn xae_t12_any_lenvar_p(pts: Val) -> bool {
    if pairp(pts) {
        al_or(xae_t12_lenvar_pt_p(head(pts)), || xae_t12_any_lenvar_p(tail(pts)))
    } else {
        None
    }
}

/// Length bound to a length variable by the first parameter annotated with it, or -1 when none supplies one.
pub fn xae_t12_lookup_lenvar(var: String, pts: Val, vals: Val) -> i64 {
    if (pts.is_none() || vals.is_none()) {
        -1
    } else if (al_truthy(&(xae_t12_lenvar_pt_p(head(pts)))) && (xae_t12_lenvar_var(head(pts)) == var)) {
        xae_t12_val_len(head(vals))
    } else {
        xae_t12_lookup_lenvar(var, tail(pts), tail(vals))
    }
}

/// Walks the parameter descriptors once, trapping as soon as two parameters sharing a length variable disagree.
pub fn xae_t12_lenvar_loop(pts: Val, vals: Val, seen: Val, cname: String) -> Val {
    if (pts.is_none() || vals.is_none()) {
        true
    } else if (!al_truthy(&(xae_t12_lenvar_pt_p(head(pts))))) {
        xae_t12_lenvar_loop(tail(pts), tail(vals), seen, cname)
    } else {
        let var = xae_t12_lenvar_var(head(pts));
        let l = xae_t12_val_len(head(vals));
        let prev = seen.get(var);
        if (l < 0) {
            xae_t12_lenvar_loop(tail(pts), tail(vals), seen, cname)
        } else if prev.is_none() {
            xae_t12_lenvar_loop(tail(pts), tail(vals), map_put(seen, var, l), cname)
        } else if (prev == l) {
            xae_t12_lenvar_loop(tail(pts), tail(vals), seen, cname)
        } else {
            xae_raise(concat("Type error: length variable ", var, " in ", cname, ": expected ", prev.to_string(), ", got ", l.to_string()))
        }
    }
}

/// Entry guard enforcing that every parameter annotated with one length variable has the same length.
pub fn xae_t12_check_lenvars(pts: Val, vals: Val, cname: String) -> Val {
    if al_truthy(&(xae_t12_any_lenvar_p(pts))) {
        xae_t12_lenvar_loop(pts, vals, HashMap::new(), cname)
    } else {
        true
    }
}

/// Resolves a `-> (f64-vec N)` return descriptor against the call's actual argument lengths so the exit guard
/// checks exactly the length the entry guard bound; every other return descriptor passes through untouched.
pub fn xae_t12_rt_lenvar(rt: Val, pts: Val, vals: Val) -> Val {
    if (!al_truthy(&(xae_t12_lenvar_pt_p(rt)))) {
        rt
    } else {
        let hd = xae_t12_lenvar_head(rt);
        let l = xae_t12_lookup_lenvar(xae_t12_lenvar_var(rt), pts, vals);
        if (l < 0) {
            hd
        } else {
            concat(xae_t12_len_pfx(hd), l.to_string())
        }
    }
}

/// Heads that already spell a parameterized constructor or a quoted singleton, so they never base a refinement.
pub fn xae_t12_refine_bad_head_p(s: String) -> bool {
    al_or(xae_builtin_type_ctor_p(s), || al_or(xae_typed_vec_head_p(s), || (s == "quote")))
}

/// True when every element of a proper list is a pair, the shape each refinement predicate must have.
pub fn xae_t12_all_pairs_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if (!pairp(head(xs))) {
        None
    } else {
        xae_t12_all_pairs_p(tail(xs))
    }
}

/// True for a usable refinement binder: a non-nil symbol that is not the reserved nil/t/_ spelling.
pub fn xae_t12_binder_p(b: Val) -> bool {
    if symbolp(b) {
        if (!b.is_none()) {
            {
                let s = string_downcase(b.to_string());
                ((!(s == "t")) && ((!(s == "_")) && (!(s == "nil"))))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Shape-only refinement test for the `!`-annotation pre-pass, which has no declaration scope to consult.
pub fn xae_t12_refine_shape_p(texpr: Val) -> bool {
    if pairp(texpr) {
        if (xae_proper_list_len_loop(texpr, 0) >= 3) {
            if symbolp(head(texpr)) {
                if (!head(texpr).is_none()) {
                    if (!al_truthy(&(xae_sym_bang_p(head(texpr))))) {
                        if (!al_truthy(&(xae_t12_refine_bad_head_p(string_downcase(head(texpr).to_string()))))) {
                            if al_truthy(&(xae_t12_binder_p(head(tail(texpr))))) {
                                xae_t12_all_pairs_p(tail(tail(texpr)))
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
        } else {
            None
        }
    } else {
        None
    }
}

/// True when a refinement head names a non-parameterized type: an atomic builtin, a 0-arity user type, or
/// another refinement alias.  This is what tells `(i64 p (>= p 0))` apart from `(Map2 k (list v))`.
pub fn xae_t12_refine_base_p(hd: Val, smap: Val, tpset: Val) -> bool {
    let s = string_downcase(hd.to_string());
    if (!tpset.contains_key(s)) {
        al_or(
            xae_atomic_type_sym_p(hd),
            || {
                let ar = xae_lookup_tdecl_arity(s, smap);
                ((!ar.is_none()) && (ar == 0))
            }
        )
    } else {
        None
    }
}

/// Recognizes a Wave-T12 refinement type expression `(Base b p1 ...)` in a declaration scope.
pub fn xae_t12_refine_p(texpr: Val, smap: Val, tpset: Val) -> bool {
    if al_truthy(&(xae_t12_refine_shape_p(texpr))) {
        xae_t12_refine_base_p(head(texpr), smap, tpset)
    } else {
        None
    }
}

/// Substitutes a refinement binder throughout a predicate expression, leaving quoted data untouched.
pub fn xae_t12_subst_sym(e: Val, from: String, to: Val) -> Val {
    if (symbolp(e) && (!e.is_none()) && (string_downcase(e.to_string()) == from)) {
        to
    } else if (pairp(e) &&
        symbolp(head(e)) &&
        (!head(e).is_none()) &&
        (string_downcase(head(e).to_string()) == "quote")) {
        e
    } else if pairp(e) {
        cons(xae_t12_subst_sym(head(e), from, to), xae_t12_subst_sym(tail(e), from, to))
    } else {
        e
    }
}

/// Renames the binder of every predicate in a refinement's predicate list.
pub fn xae_t12_subst_preds(ps: Val, from: String, to: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        reverse(acc)
    } else {
        xae_t12_subst_preds(tail(ps), from, to, cons(xae_t12_subst_sym(head(ps), from, to), acc))
    }
}

/// Merges an expanded base into one refinement: a refined base contributes its own predicates first, renamed to
/// this binder, so a chained alias reads as the conjunction of the whole chain with the outermost clause last.
pub fn xae_t12_refine_merge(eb: Val, b: Val, preds: Val, smap: Val, tpset: Val) -> Val {
    if al_truthy(&(xae_t12_refine_p(eb, smap, tpset))) {
        cons(
            head(eb),
            cons(
                b,
                append(
                    xae_t12_subst_preds(tail(tail(eb)), string_downcase(head(tail(eb)).to_string()), b, None),
                    preds
                )
            )
        )
    } else {
        cons(eb, cons(b, preds))
    }
}

/// Validates a refinement in a type position: its base must be a legal non-parameterized type, and at least one
/// predicate must be present (the shape test already requires each to be a pair).
pub fn xae_t12_validate_refine(texpr: Val, smap: Val, tpset: Val, effset: Val) -> Val {
    xae_validate_type_expr(head(texpr), smap, tpset, effset, None, None);
    if pairp(tail(tail(texpr))) {
        true
    } else {
        xae_raise(concat("Type error: refinement ", xae_format_sexp(texpr), " needs at least one predicate"))
    }
}

/// Module-pass check that a refinement head names a non-parameterized type, given the module rewriter's own
/// arity maps.  It is what keeps `(Pair2 k (list v))` on a two-parameter type from reading as a refinement.
pub fn xae_t12_mod_refine_base_arity_p(hd: Val, typs: Val, aliases: Val, modmap: Val, tpset: Val) -> bool {
    let s = string_downcase(hd.to_string());
    if (!tpset.contains_key(s)) {
        al_or(
            xae_atomic_type_sym_p(hd),
            || {
                let ar = xae_mod_lookup_type_arity(s, typs, aliases, modmap);
                ((!ar.is_none()) && (ar == 0))
            }
        )
    } else {
        None
    }
}

/// Same check against a module rewrite env, for the type and macro-template rewriters.  The caller gates this
/// behind the cheap shape test, so the arity maps are only built for refinement-shaped nodes.
pub fn xae_t12_mod_refine_base_p(hd: Val, tpset: Val, env: Val) -> bool {
    xae_t12_mod_refine_base_arity_p(hd, xae_mod_all_types_map(env), al_at(env, 5), al_at(env, 6), tpset)
}

/// Cheap pre-test before any alias expansion: only a refinement expression itself, or a symbol naming a
/// non-generic alias, can expand into a refinement.  Every other annotation is left alone so a malformed one
/// keeps reporting its own diagnostic, in its own order.
pub fn xae_t12_maybe_refined_p(texpr: Val, smap: Val, tpset: Val) -> bool {
    al_or(
        xae_t12_refine_p(texpr, smap, tpset),
        || if symbolp(texpr) {
            if (!texpr.is_none()) {
                if (!al_truthy(&(xae_sym_bang_p(texpr)))) {
                    if (!tpset.contains_key(string_downcase(texpr.to_string()))) {
                        {
                            let arec = xae_lookup_alias(string_downcase(texpr.to_string()), smap);
                            ((!arec.is_none()) && (al_at(arec, 0)).is_none())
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
    )
}

/// Expands a surface type and, when it refines a base type, reports (binder-name . predicates); nil otherwise.
pub fn xae_t12_refine_of(texpr: Val, smap: Val, tpset: Val) -> Val {
    if (!(al_truthy(&(xae_t12_maybe_refined_p(texpr, smap, tpset))))) {
        None
    } else {
        let et = xae_expand_type(texpr, smap, tpset, HashMap::new(), HashMap::new());
        if al_truthy(&(xae_t12_refine_p(et, smap, tpset))) {
            cons(string_downcase(head(tail(et)).to_string()), tail(tail(et)))
        } else {
            None
        }
    }
}

/// Refinement predicates of a type annotation rewritten onto a concrete name: a parameter, a field, or `result`.
pub fn xae_t12_preds_for(texpr: Val, smap: Val, tpset: Val, to: Val) -> Val {
    let r = xae_t12_refine_of(texpr, smap, tpset);
    if r.is_none() {
        None
    } else {
        xae_t12_subst_preds(tail(r), head(r), to, None)
    }
}

/// Conjoins a refinement's predicates into one expression (implicit conjunction), or nil when there are none.
pub fn xae_t12_conj(ps: Val) -> Val {
    if ps.is_none() {
        None
    } else if tail(ps).is_none() {
        head(ps)
    } else {
        cons(sym("and"), ps)
    }
}

/// Splits a refinement return annotation (`-> Port`, `-> (i64 r (>= r 0))`) into its base type and the
/// conjunction of its predicates over `result`; nil when the annotation carries no refinement at all.
pub fn xae_t12_ret_refine(rawret: Val, smap: Val, tpset: Val) -> Val {
    let ps = xae_t12_preds_for(rawret, smap, tpset, sym("result"));
    if ps.is_none() {
        None
    } else {
        cons(
            (if al_truthy(&(xae_t12_refine_p(rawret, smap, tpset))) { head(rawret) } else { rawret }),
            xae_t12_conj(ps)
        )
    }
}

/// Constructor `requires` clauses for a declaration's fields: each refined field's predicates rewritten onto that
/// field's own constructor parameter, in field order.
pub fn xae_t12_field_reqs(raw_fields: Val, fields: Val, smap: Val, tpset: Val) -> Val {
    if ((!pairp(raw_fields)) || (!pairp(fields))) {
        None
    } else {
        append(
            if (pairp(head(raw_fields)) && pairp(tail(head(raw_fields)))) {
                xae_t12_preds_for(head(tail(head(raw_fields))), smap, tpset, head(fields))
            } else {
                None
            },
            xae_t12_field_reqs(tail(raw_fields), tail(fields), smap, tpset)
        )
    }
}

/// Per-field `requires` clauses for the generated functional updaters, rewritten onto the updater's `nv` parameter.
pub fn xae_t12_field_upd_reqs(raw_fields: Val, smap: Val, tpset: Val) -> Val {
    if (!pairp(raw_fields)) {
        None
    } else {
        cons(
            if (pairp(head(raw_fields)) && pairp(tail(head(raw_fields)))) {
                xae_t12_preds_for(head(tail(head(raw_fields))), smap, tpset, sym("nv"))
            } else {
                None
            },
            xae_t12_field_upd_reqs(tail(raw_fields), smap, tpset)
        )
    }
}

/// True when a lowercase name is one of a closed union's singleton members.
pub fn xae_t12_mem_p(s: String, mems: Val) -> bool {
    if pairp(mems) {
        (if (head(mems) == s) { true } else { xae_t12_mem_p(s, tail(mems)) })
    } else {
        None
    }
}

/// Members of a closed union that no `case` arm key covers, in declaration order.
pub fn xae_t12_missing(mems: Val, keys: Val, acc: Val) -> Val {
    if (!pairp(mems)) {
        reverse(acc)
    } else if al_truthy(&(xae_t12_mem_p(head(mems), keys))) {
        xae_t12_missing(tail(mems), keys, acc)
    } else {
        xae_t12_missing(tail(mems), keys, cons(head(mems), acc))
    }
}

/// Renders a singleton member list as the `'get | 'post` spelling used in every T12 case diagnostic.
pub fn xae_t12_mems_name(mems: Val, acc: String) -> String {
    if (!pairp(mems)) {
        acc
    } else {
        xae_t12_mems_name(tail(mems), (if (acc == "") { concat("'", head(mems)) } else { concat(acc, " | '", head(mems)) }))
    }
}

/// Collects the singleton member names of a closed union, or nil when any member is not a singleton (a mixed
/// union such as `(or 'ok str)` is deliberately not exhaustiveness-checked).
pub fn xae_t12_singleton_members(ms: Val, acc: Val) -> Val {
    if (!pairp(ms)) {
        reverse(acc)
    } else if (!al_truthy(&(xae_t12_quote_type_p(head(ms))))) {
        None
    } else {
        let nm = xae_t12_singleton_name(head(ms));
        if nm.is_none() {
            None
        } else {
            xae_t12_singleton_members(tail(ms), cons(nm, acc))
        }
    }
}

/// Static type of one annotation for the T12 audits: a closed singleton union, a declared struct/ADT, or nil.
pub fn xae_t12_static_ty(texpr: Val, smap: Val, tpset: Val, noms: Val) -> Val {
    let et = xae_expand_type(texpr, smap, tpset, HashMap::new(), HashMap::new());
    if al_truthy(&(xae_t12_quote_type_p(et))) {
        let nm = xae_t12_singleton_name(et);
        if nm.is_none() {
            None
        } else {
            cons(sym("syms"), vec![nm])
        }
    } else if (pairp(et) &&
        symbolp(head(et)) &&
        (!head(et).is_none()) &&
        (string_downcase(head(et).to_string()) == "or")) {
        let ms = xae_t12_singleton_members(tail(et), None);
        if ms.is_none() {
            let nm = xae_t12_union_nom(tail(et), noms);
            if nm.is_none() {
                None
            } else {
                cons(sym("nom"), nm)
            }
        } else {
            cons(sym("syms"), ms)
        }
    } else if (symbolp(et) && (!et.is_none()) && noms.contains_key(string_downcase(et.to_string()))) {
        cons(sym("nom"), string_downcase(et.to_string()))
    } else {
        None
    }
}

/// First declared struct or ADT member of a closed union, so narrowing a union away is not a back door into a
/// struct value: the store seal fires on `(or Pt1 Pt2)` exactly as it does on `Pt1`.
pub fn xae_t12_union_nom(ms: Val, noms: Val) -> Val {
    if (!pairp(ms)) {
        None
    } else if (symbolp(head(ms)) &&
        (!head(ms).is_none()) &&
        noms.contains_key(string_downcase(head(ms).to_string()))) {
        string_downcase(head(ms).to_string())
    } else {
        xae_t12_union_nom(tail(ms), noms)
    }
}

pub fn xae_t12_case_keys(cls: Val, acc: Val, dflt: Val) -> Val {
    if (!pairp(cls)) {
        (reverse(acc), dflt)
    } else {
        let cl = head(cls);
        if (!pairp(cl)) {
            xae_t12_case_keys(tail(cls), acc, dflt)
        } else {
            let chd = head(cl);
            if (symbolp(chd) &&
                (!chd.is_none()) &&
                al_truthy(&({
                    let s = string_downcase(chd.to_string());
                    ((s == "else") || (s == "t"))
                }))) {
                xae_t12_case_keys(tail(cls), acc, true)
            } else if pairp(chd) {
                xae_t12_case_keys(tail(cls), xae_rev_append(chd, acc), dflt)
            } else if chd.is_none() {
                xae_t12_case_keys(tail(cls), acc, dflt)
            } else {
                xae_t12_case_keys(tail(cls), cons(chd, acc), dflt)
            }
        }
    }
}

/// Rejects the `(quote s)` key spelling: `case` datums are unevaluated, so it compares against a two-element
/// list and can never match the symbol the scrutinee holds.
pub fn xae_t12_reject_quoted_key(k: Val) -> Val {
    let nm = xae_t12_singleton_name(k);
    xae_raise(concat("Type error: case key ", xae_format_sexp(k), " never matches a symbol (case keys are unevaluated datums); write the bare key (", (if nm.is_none() { "sym" } else { nm }), ")"))
}

/// Checks each `case` key of a closed singleton-union scrutinee: non-members are unreachable and repeats are
/// duplicates, whether they repeat across arms or inside one arm's key list. `open` (a catch-all over a lone
/// singleton, matching the compiler's open dispatch) skips the reachability test but still rejects quoted
/// and repeated keys.
pub fn xae_t12_chk_case_keys(keys: Val, mems: Val, seen: Val, open: Val) -> Val {
    if (!pairp(keys)) {
        true
    } else {
        let k = head(keys);
        if al_truthy(&(xae_t12_quote_type_p(k))) {
            xae_t12_reject_quoted_key(k)
        } else if (al_truthy(&(open)) && (!(symbolp(k) && (!k.is_none())))) {
            xae_t12_chk_case_keys(tail(keys), mems, seen, open)
        } else if (!(symbolp(k) && (!k.is_none()))) {
            xae_raise(concat("Type error: unreachable case arm key ", xae_format_sexp(k), ": not a member of ", xae_t12_mems_name(mems, "")))
        } else if seen.contains_key(string_downcase(k.to_string())) {
            xae_raise(concat("Type error: duplicate case arm key '", string_downcase(k.to_string())))
        } else if ((!al_truthy(&(open))) &&
            (!(al_truthy(&(xae_t12_mem_p(string_downcase(k.to_string()), mems)))))) {
            xae_raise(concat("Type error: unreachable case arm key '", string_downcase(k.to_string()), ": not a member of ", xae_t12_mems_name(mems, "")))
        } else {
            xae_t12_chk_case_keys(tail(keys), mems, map_put(seen, string_downcase(k.to_string()), true), open)
        }
    }
}

/// Lowercase names of the collected `case` keys, for the coverage comparison against the union's members.
pub fn xae_t12_key_names(keys: Val, acc: Val) -> Val {
    if (!pairp(keys)) {
        reverse(acc)
    } else {
        xae_t12_key_names(tail(keys), cons(string_downcase(head(keys).to_string()), acc))
    }
}

/// Full static audit of one `case` over a closed singleton union: key legality, then coverage when no default arm
/// absorbs the remaining members. Like the compiler, a catch-all over a lone singleton is an open dispatch
/// (that singleton may be a literal or an `(eq x 'a)` narrowing), so only a 2+ member union keeps reachability.
pub fn xae_t12_chk_case_arms(mems: Val, cls: Val) -> Val {
    let (keys, dflt) = xae_t12_case_keys(cls, None, None);
    xae_t12_chk_case_keys(keys, mems, HashMap::new(), (if al_truthy(&(dflt)) { (!pairp(tail(mems))) } else { None }));
    if al_truthy(&(dflt)) {
        true
    } else {
        let miss = xae_t12_missing(mems, xae_t12_key_names(keys, None), None);
        if miss.is_none() {
            true
        } else {
            xae_raise(concat("Type error: non-exhaustive case over ", xae_t12_mems_name(mems, ""), ": missing ", xae_t12_mems_name(miss, "")))
        }
    }
}

/// Looks up the audited static type a name carries in the current scope, or nil for anything untracked.
pub fn xae_t12_env_ty(x: Val, env: Val) -> Val {
    if (symbolp(x) && (!x.is_none())) {
        env.get(string_downcase(x.to_string()))
    } else {
        None
    }
}

/// Walks a list of expressions for the T12 static audits.
pub fn xae_t12_walk_list(xs: Val, env: Val, noms: Val, smap: Val) -> Val {
    if pairp(xs) {
        xae_t12_walk(head(xs), env, noms, smap);
        xae_t12_walk_list(tail(xs), env, noms, smap)
    } else {
        true
    }
}

/// Records one typed binder's audited static type, forgetting any outer name it shadows.
pub fn xae_t12_bind_one(p: Val, env: Val, noms: Val, smap: Val, tpset: Val) -> Val {
    if (symbolp(p) && (!p.is_none())) {
        map_put(env, string_downcase(p.to_string()), None)
    } else if (pairp(p) && symbolp(head(p)) && (!head(p).is_none()) && pairp(tail(p))) {
        map_put(env, string_downcase(head(p).to_string()), xae_t12_static_ty(head(tail(p)), smap, tpset, noms))
    } else {
        env
    }
}

/// Extends a scope with every binder of a parameter or binder list, typed entries included.
pub fn xae_t12_bind_params(ps: Val, env: Val, noms: Val, smap: Val, tpset: Val) -> Val {
    if (!pairp(ps)) {
        env
    } else {
        xae_t12_bind_params(tail(ps), xae_t12_bind_one(head(ps), env, noms, smap, tpset), noms, smap, tpset)
    }
}

/// Audits a `def`/`def-`/`defun`/`defun-local` body under a scope built from its typed parameters.
pub fn xae_t12_walk_def(args: Val, env: Val, noms: Val, smap: Val) -> Val {
    if ((!pairp(args)) || (!pairp(tail(args)))) {
        true
    } else {
        let hinfo = xae_parse_fn_hdr(head(args));
        let tpset = al_at(hinfo, 2);
        xae_t12_walk_list(tail(tail(args)), xae_t12_bind_params(head(tail(args)), env, noms, smap, tpset), noms, smap)
    }
}

/// Audits a `lambda` body under a scope extended with its own binders.
pub fn xae_t12_walk_lambda(args: Val, env: Val, noms: Val, smap: Val) -> Val {
    if (!pairp(args)) {
        true
    } else {
        xae_t12_walk_list(tail(args), xae_t12_bind_params(head(args), env, noms, smap, HashMap::new()), noms, smap)
    }
}

/// Audits `let` / `let*` / `par-let`: initializers in the outer scope, the body under the extended one.
pub fn xae_t12_walk_let(args: Val, env: Val, noms: Val, smap: Val) -> Val {
    if (!pairp(args)) {
        true
    } else {
        xae_t12_walk_bnd_inits(head(args), env, noms, smap);
        xae_t12_walk_list(tail(args), xae_t12_bind_bnds(head(args), env, noms, smap), noms, smap)
    }
}

/// Walks the initializer expressions of a binding list.
pub fn xae_t12_walk_bnd_inits(bnds: Val, env: Val, noms: Val, smap: Val) -> Val {
    if (!pairp(bnds)) {
        true
    } else {
        if pairp(head(bnds)) {
            xae_t12_walk_list(tail(head(bnds)), env, noms, smap);
        } else {
            true;
        }
        xae_t12_walk_bnd_inits(tail(bnds), env, noms, smap)
    }
}

/// Extends a scope with every binding-list left-hand side, typed `(x T)` forms included.
pub fn xae_t12_bind_bnds(bnds: Val, env: Val, noms: Val, smap: Val) -> Val {
    if (!pairp(bnds)) {
        env
    } else {
        xae_t12_bind_bnds(tail(bnds), if pairp(head(bnds)) {
            xae_t12_bind_one(head(head(bnds)), env, noms, smap, HashMap::new())
        } else {
            env
        }, noms, smap)
    }
}

/// Audits `bind` / `mv-let`: the producer in the outer scope, the body under the extended one.
pub fn xae_t12_walk_bind(args: Val, env: Val, noms: Val, smap: Val) -> Val {
    if ((!pairp(args)) || (!pairp(tail(args)))) {
        true
    } else {
        xae_t12_walk(head(tail(args)), env, noms, smap);
        xae_t12_walk_list(tail(tail(args)), xae_t12_bind_params(head(args), env, noms, smap, HashMap::new()), noms, smap)
    }
}

/// Walks only the bodies of clause lists whose binders this audit does not model, with a cleared scope so a
/// pattern variable can never be mistaken for an outer binding.
pub fn xae_t12_walk_cl_bodies(cls: Val, env: Val, noms: Val, smap: Val, clear: bool) -> Val {
    if (!pairp(cls)) {
        true
    } else {
        if pairp(head(cls)) {
            xae_t12_walk_list(tail(head(cls)), (if al_truthy(&(clear)) { HashMap::new() } else { env }), noms, smap);
        } else {
            true;
        }
        xae_t12_walk_cl_bodies(tail(cls), env, noms, smap, clear)
    }
}

/// Audits one `case`: its scrutinee, the arm keys when the scrutinee has a closed singleton-union type, and
/// every arm body.
pub fn xae_t12_walk_case(args: Val, env: Val, noms: Val, smap: Val) -> Val {
    if (!pairp(args)) {
        true
    } else {
        let ty = xae_t12_env_ty(head(args), env);
        xae_t12_walk(head(args), env, noms, smap);
        if (pairp(ty) && al_eq(head(ty), sym("syms"))) {
            xae_t12_chk_case_arms(tail(ty), tail(args));
        } else {
            true;
        }
        xae_t12_walk_cl_bodies(tail(args), env, noms, smap, None)
    }
}

/// Statically rejects `(vec-set s i v)` / `(put s i v)` on a value whose static type is a declared struct or
/// ADT (a closed union with such a member included): structs are vectors at run time, so the write would reach
/// a field slot past its declared type and its invariant.  The seal is unconditional, matching the compiler,
/// `alien-verify` and `alien-lean`.
pub fn xae_t12_walk_store(op: Val, args: Val, env: Val, noms: Val, smap: Val) -> Val {
    let ty = (if pairp(args) { xae_t12_env_ty(head(args), env) } else { None });
    if (pairp(ty) && al_eq(head(ty), sym("nom"))) {
        xae_raise(concat("Type error: ", concat(op, concat(" on a value of struct or ADT type ", concat(tail(ty), " is not allowed (it would bypass that type's declared field invariants)")))));
    } else {
        true;
    }
    xae_t12_walk_list(args, env, noms, smap)
}

/// Walks one expression for the Wave-T12 static audits, threading the scope of names whose static type is a
/// closed singleton union or a declared struct/ADT.
pub fn xae_t12_walk(e: Val, env: Val, noms: Val, smap: Val) -> Val {
    if (!pairp(e)) {
        true
    } else if (!(symbolp(head(e)) && (!head(e).is_none()))) {
        xae_t12_walk_list(e, env, noms, smap)
    } else {
        let hn = string_downcase(head(e).to_string());
        let args = tail(e);
        if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "quasiquote")) {
            true
        } else if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
            xae_t12_walk_def(args, env, noms, smap)
        } else if (hn == "lambda") {
            xae_t12_walk_lambda(args, env, noms, smap)
        } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
            xae_t12_walk_let(args, env, noms, smap)
        } else if ((hn == "bind") || (hn == "mv-let")) {
            xae_t12_walk_bind(args, env, noms, smap)
        } else if (hn == "case") {
            xae_t12_walk_case(args, env, noms, smap)
        } else if (hn == "vec-set") {
            xae_t12_walk_store("vec-set", args, env, noms, smap)
        } else if (hn == "put") {
            xae_t12_walk_store("put", args, env, noms, smap)
        } else if (hn == "match") {
            if pairp(args) {
                xae_t12_walk(head(args), env, noms, smap);
            } else {
                true;
            }
            xae_t12_walk_cl_bodies(tail(args), env, noms, smap, true)
        } else if (hn == "recv-match") {
            xae_t12_walk_cl_bodies(args, env, noms, smap, true)
        } else if ((hn == "struct") ||
            (hn == "defstruct") ||
            (hn == "data") ||
            (hn == "type") ||
            (hn == "trait") ||
            (hn == "export") ||
            (hn == "import") ||
            (hn == "defmacro")) {
            true
        } else {
            xae_t12_walk_list(args, env, noms, smap)
        }
    }
}

/// True when one field spec declares a refinement invariant, descending through grouped field lists and `data`
/// variant specs.
pub fn xae_t12_field_refined_p(sp: Val, smap: Val) -> Val {
    if (!pairp(sp)) {
        None
    } else if (symbolp(head(sp)) && (!head(sp).is_none()) && pairp(tail(sp)) && tail(tail(sp)).is_none()) {
        (!(xae_t12_refine_of(head(tail(sp)), smap, HashMap::new())).is_none())
    } else {
        xae_t12_any_refined_field_p(sp, smap)
    }
}

/// True when any element of a field or variant list declares a refinement invariant.
pub fn xae_t12_any_refined_field_p(xs: Val, smap: Val) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xae_t12_field_refined_p(head(xs), smap))) {
        true
    } else {
        xae_t12_any_refined_field_p(tail(xs), smap)
    }
}

/// Collects the lowercase names of every declared struct and ADT: the Wave-T12 struct-write seal is
/// unconditional, so a `vec-set` into any value whose static type is a declared `struct` or `data` type is
/// rejected here exactly as the compiler, `alien-verify` and `alien-lean` reject it, whether or not the
/// declaration carries a refinement field invariant.
pub fn xae_t12_collect_noms(forms: Val, acc: Val, smap: Val) -> Val {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        if (!(pairp(f) && symbolp(head(f)) && (!head(f).is_none()))) {
            xae_t12_collect_noms(tail(forms), acc, smap)
        } else {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "progn") || (hn == "module")) && al_truthy(&(xae_proper_list_p(f)))) {
                xae_t12_collect_noms(tail(forms), xae_t12_collect_noms(tail(f), acc, smap), smap)
            } else if ((hn == "__xa_mod_top") && (xae_proper_list_len_loop(f, 0) >= 3)) {
                xae_t12_collect_noms(tail(forms), xae_t12_collect_noms(vec![nth(2, f)], acc, smap), smap)
            } else if (((hn == "struct") || (hn == "defstruct") || (hn == "data")) && pairp(tail(f))) {
                xae_t12_collect_noms(tail(forms), xae_t12_add_nom(head(tail(f)), acc), smap)
            } else {
                xae_t12_collect_noms(tail(forms), acc, smap)
            }
        }
    }
}

/// Records one declaration header's lowercase type name, accepting both plain and generic `(Name T ...)` headers.
pub fn xae_t12_add_nom(hdr: Val, acc: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none())) {
        map_put(acc, string_downcase(hdr.to_string()), true)
    } else if (pairp(hdr) && symbolp(head(hdr)) && (!head(hdr).is_none())) {
        map_put(acc, string_downcase(head(hdr).to_string()), true)
    } else {
        acc
    }
}

/// Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
/// the check never turns a pathological but legal predicate into an evaluation error.  Mirrors
/// `xa-ref-fv-lim` in `src/xa_comp_refine.aln`.
pub fn xae_t12_fv_lim() -> Val {
    2048
}

/// Binding special forms the free-variable scan models exactly.
pub fn xae_t12_fv_binder_head_p(s: String) -> bool {
    ((s == "let") || ((s == "let*") || (s == "lambda")))
}

/// Binding forms the scan does not model; meeting one makes the whole predicate pass unchecked rather than
/// risk rejecting a name those forms bind.
pub fn xae_t12_fv_opaque_head_p(s: String) -> bool {
    (
        (s == "bind") ||
        (
            (s == "mv-let") ||
            (
                (s == "match") ||
                (
                    (s == "recv-match") ||
                    (
                        (s == "par-let") ||
                        ((s == "with-arena") || ((s == "case") || ((s == "quote") || (s == "for"))))
                    )
                )
            )
        )
    )
}

/// Names that are values in their own right rather than references: `t`, `nil`, `_`, a keyword, an effect token.
pub fn xae_t12_fv_literal_sym_p(x: Val) -> bool {
    if x.is_none() {
        true
    } else {
        if al_eq(x, true) {
            true
        } else {
            {
                let s = string_downcase(x.to_string());
                (
                    (s == "t") ||
                    (
                        (s == "nil") ||
                        ((s == "_") || ((s.len() > 0) && ((al_at(s, 0) == 58) || (al_at(s, 0) == 33))))
                    )
                )
            }
        }
    }
}

/// Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`).
pub fn xae_t12_fv_bnd_name(b: Val) -> Val {
    if symbolp(b) {
        b
    } else if (!pairp(b)) {
        None
    } else if symbolp(head(b)) {
        head(b)
    } else if (pairp(head(b)) && symbolp(head(head(b)))) {
        head(head(b))
    } else {
        None
    }
}

/// Adds every name a binding or parameter list introduces to the scope map.
pub fn xae_t12_fv_add_names(bs: Val, sc: Val) -> Val {
    if (!pairp(bs)) {
        sc
    } else {
        let nm = xae_t12_fv_bnd_name(head(bs));
        xae_t12_fv_add_names(tail(bs), if (symbolp(nm) && (!nm.is_none())) {
            map_put(sc, string_downcase(nm.to_string()), true)
        } else {
            sc
        })
    }
}

/// Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`.
pub fn xae_t12_fv_push_inits(bs: Val, sc: Val, stk: Val) -> Val {
    if (!pairp(bs)) {
        stk
    } else {
        let b = head(bs);
        xae_t12_fv_push_inits(tail(bs), sc, (if (pairp(b) && pairp(tail(b))) { cons(cons(nth(1, b), sc), stk) } else { stk }))
    }
}

/// Pushes every form of a body list onto the scan worklist under scope `sc`.
pub fn xae_t12_fv_push_body(es: Val, sc: Val, stk: Val) -> Val {
    if (!pairp(es)) {
        stk
    } else {
        xae_t12_fv_push_body(tail(es), sc, cons(cons(head(es), sc), stk))
    }
}

/// Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
/// tokens are types rather than expressions.
pub fn xae_t12_fv_lam_body(e: Val) -> Val {
    let rest = tail(tail(e));
    if (pairp(rest) &&
        symbolp(head(rest)) &&
        (!head(rest).is_none()) &&
        (string_downcase(head(rest).to_string()) == "->")) {
        tail(tail(rest))
    } else {
        rest
    }
}

/// Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
/// inside the predicate and a call head (a function name) may appear.  A refined alias is expanded at every
/// use site, so a free name would silently capture whatever the use site happens to bind under that name
/// (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
pub fn xae_t12_fv_scan(stk: Val, bsym: Val, ctx: String, n: i64) -> Val {
    if (!pairp(stk)) {
        true
    } else if (n > xae_t12_fv_lim()) {
        true
    } else {
        let it = head(stk);
        let e = head(it);
        let sc = tail(it);
        let rem = tail(stk);
        if al_truthy(&(xae_t12_fv_literal_sym_p(e))) {
            xae_t12_fv_scan(rem, bsym, ctx, al_wrap((n + 1)))
        } else if symbolp(e) {
            if ((string_downcase(e.to_string()) == string_downcase(bsym.to_string())) ||
                sc.contains_key(string_downcase(e.to_string()))) {
                xae_t12_fv_scan(rem, bsym, ctx, al_wrap((n + 1)))
            } else {
                xae_raise(concat("Type error: refinement predicate in ", concat(ctx, concat(" references free variable ", concat(e.to_string(), concat("; only the binder ", concat(bsym.to_string(), " and function names may appear")))))))
            }
        } else if (!pairp(e)) {
            xae_t12_fv_scan(rem, bsym, ctx, al_wrap((n + 1)))
        } else if (!al_truthy(&(xae_proper_list_p(e)))) {
            xae_t12_fv_scan(rem, bsym, ctx, al_wrap((n + 1)))
        } else if (!symbolp(head(e))) {
            xae_t12_fv_scan(xae_t12_fv_push_body(e, sc, rem), bsym, ctx, al_wrap((n + 1)))
        } else if al_truthy(&(xae_t12_fv_opaque_head_p(string_downcase(head(e).to_string())))) {
            true
        } else if al_truthy(&(xae_t12_fv_binder_head_p(string_downcase(head(e).to_string())))) {
            let hs = string_downcase(head(e).to_string());
            let bs = nth(1, e);
            let nsc = xae_t12_fv_add_names(bs, sc);
            if (hs == "lambda") {
                xae_t12_fv_scan(xae_t12_fv_push_body(xae_t12_fv_lam_body(e), nsc, rem), bsym, ctx, al_wrap((n + 1)))
            } else {
                xae_t12_fv_scan(xae_t12_fv_push_inits(bs, (if (hs == "let") { sc } else { nsc }), xae_t12_fv_push_body(tail(tail(e)), nsc, rem)), bsym, ctx, al_wrap((n + 1)))
            }
        } else {
            xae_t12_fv_scan(xae_t12_fv_push_body(tail(e), sc, rem), bsym, ctx, al_wrap((n + 1)))
        }
    }
}

/// Runs the free-variable check over every predicate of one refined alias.
pub fn xae_t12_fv_chk_preds(ps: Val, bsym: Val, ctx: String) -> Val {
    if (!pairp(ps)) {
        true
    } else {
        let _r = xae_t12_fv_scan(vec![cons(head(ps), HashMap::new())], bsym, ctx, 0);
        xae_t12_fv_chk_preds(tail(ps), bsym, ctx)
    }
}

/// Checks one `(type Name Target)` form: a refined target may only constrain its own binder, so a predicate
/// naming anything else is rejected before the alias can capture it at a use site, and a predicate that names
/// a refined alias (its own or another's) is refused rather than re-entering the alias being expanded.
pub fn xae_t12_chk_alias_fv(f: Val, smap: Val, rtab: Val) -> Val {
    if (!(pairp(f) &&
        (xae_proper_list_len_loop(f, 0) == 3) &&
        al_truthy(&(xae_t12_refine_shape_p(nth(2, f)))))) {
        true
    } else {
        let tgt = nth(2, f);
        let hdr = nth(1, f);
        let nm = (if (symbolp(hdr) && (!hdr.is_none())) { string_downcase(hdr.to_string()) } else { (if (pairp(hdr) && symbolp(head(hdr)) && (!head(hdr).is_none())) { string_downcase(head(hdr).to_string()) } else { "" }) });
        let tpset = if (pairp(hdr) && al_truthy(&(xae_proper_list_p(hdr)))) {
            xae_tparam_set(tail(hdr), HashMap::new())
        } else {
            HashMap::new()
        };
        if (!(al_truthy(&(xae_t12_refine_base_p(head(tgt), smap, tpset))))) {
            true
        } else {
            let hit = xae_t12_names_alias(tail(tail(tgt)), rtab, string_downcase(head(tail(tgt)).to_string()));
            if hit.is_none() {
                xae_t12_fv_chk_preds(tail(tail(tgt)), head(tail(tgt)), concat("type ", nm))
            } else {
                xae_raise(concat("Type error: refinement predicate of ", concat(nm, concat(" may not name the refined type alias ", hit))))
            }
        }
    }
}

/// First refined-alias name mentioned anywhere inside a predicate, in a value or a type position alike; such a
/// predicate would re-enter the alias being expanded, so it fails closed instead of growing without bound.
/// The refinement's own binder is exempt: it is a local binding that may legally share an alias's spelling.
pub fn xae_t12_names_alias(e: Val, rtab: Val, bnd: String) -> Val {
    if (symbolp(e) &&
        (!e.is_none()) &&
        (!(string_downcase(e.to_string()) == bnd)) &&
        rtab.contains_key(string_downcase(e.to_string()))) {
        string_downcase(e.to_string())
    } else if (!pairp(e)) {
        None
    } else {
        let hd = xae_t12_names_alias(head(e), rtab, bnd);
        if hd.is_none() {
            xae_t12_names_alias(tail(e), rtab, bnd)
        } else {
            hd
        }
    }
}

/// Collects the lowercase name of every refined `(type Name (Base b pred ...))` alias in a program, so the
/// self-reference check knows which names re-enter a refinement.
pub fn xae_t12_collect_ref_aliases(forms: Val, smap: Val, acc: Val) -> Val {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        if (!(pairp(f) && symbolp(head(f)) && (!head(f).is_none()))) {
            xae_t12_collect_ref_aliases(tail(forms), smap, acc)
        } else {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "progn") || (hn == "module")) && al_truthy(&(xae_proper_list_p(f)))) {
                xae_t12_collect_ref_aliases(tail(forms), smap, xae_t12_collect_ref_aliases(tail(f), smap, acc))
            } else if ((hn == "__xa_mod_top") && (xae_proper_list_len_loop(f, 0) >= 3)) {
                xae_t12_collect_ref_aliases(tail(forms), smap, xae_t12_collect_ref_aliases(vec![nth(2, f)], smap, acc))
            } else if ((hn == "type") &&
                (xae_proper_list_len_loop(f, 0) == 3) &&
                al_truthy(&(xae_t12_refine_shape_p(nth(2, f))))) {
                xae_t12_collect_ref_aliases(tail(forms), smap, xae_t12_add_nom(nth(1, f), acc))
            } else {
                xae_t12_collect_ref_aliases(tail(forms), smap, acc)
            }
        }
    }
}

/// Walks a whole expanded program applying the alias capture check to every `(type ...)` declaration, inside
/// `progn`, `module` and rewritten `__xa_mod_top` wrappers alike.
pub fn xae_t12_chk_aliases(forms: Val, smap: Val, rtab: Val) -> Val {
    if (!pairp(forms)) {
        true
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (!head(f).is_none())) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "progn") || (hn == "module")) && al_truthy(&(xae_proper_list_p(f)))) {
                xae_t12_chk_aliases(tail(f), smap, rtab);
            } else if ((hn == "__xa_mod_top") && (xae_proper_list_len_loop(f, 0) >= 3)) {
                xae_t12_chk_aliases(vec![nth(2, f)], smap, rtab);
            } else if (hn == "type") {
                xae_t12_chk_alias_fv(f, smap, rtab);
            } else {
                true;
            }
        } else {
            true;
        }
        xae_t12_chk_aliases(tail(forms), smap, rtab)
    }
}

/// Runs the Wave-T12 static audits over a whole expanded program, after type declarations are prescanned and
/// every annotation has already been validated.
pub fn xae_t12_static_program(forms: Val, smap: Val) -> Val {
    xae_t12_chk_aliases(forms, smap, xae_t12_collect_ref_aliases(forms, smap, HashMap::new()));
    xae_t12_walk_list(forms, HashMap::new(), xae_t12_collect_noms(forms, HashMap::new(), smap), smap)
}

