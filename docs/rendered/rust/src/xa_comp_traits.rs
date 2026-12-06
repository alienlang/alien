// [Alien pure view (rust) | 171 fns, 0 structs | 0 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored

/// Caps the monomorphization chain so mutually instantiating constrained generics fail closed instead of
/// specializing forever.
pub fn xa_tr_depth_cap() -> Val {
    16
}

/// Tests whether a character code is ASCII lowercase or a digit, the bytes a z-encoded component keeps verbatim
/// (`z` itself excepted, which `xa-tr-zenc-loop` doubles).
pub fn xa_tr_mangle_ok_p(c: Val) -> Val {
    (((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57)))
}

/// Lowercase hex digit of one nibble, the alphabet of the `z<hh>` byte escape.
pub fn xa_tr_hex_digit(v: Val) -> Val {
    (&"0123456789abcdef"[v..(v + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Z-encodes a lowercased component byte by byte: `z` doubles to `zz`, `[a-y0-9]` is kept and any other byte
/// becomes `z` plus its two hex digits. Decoding is left to right and unambiguous (a `z` is followed by `z` or by
/// a hex digit), and the result never contains `_`, the separator of every generated name.
pub fn xa_tr_zenc_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        xa_tr_zenc_loop(s, (i + 1), n, concat(acc, (if (c == 122) { "zz" } else { (if al_truthy(&(xa_tr_mangle_ok_p(c))) { (&s[i..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { concat("z", concat(xa_tr_hex_digit(al_div(c, 16)), xa_tr_hex_digit((c - (16 * al_div(c, 16)))))) }) })))
    }
}

/// Lowercases a trait, type or method name and z-encodes it into one component of a generated name.
pub fn xa_tr_zenc(s: Val) -> Val {
    let low = string_downcase(s);
    xa_tr_zenc_loop(low, 0, low.len(), "")
}

/// Value of one lowercase hex digit of a `z<hh>` escape, or -1 for any other byte.
pub fn xa_tr_hex_val(c: Val) -> Val {
    if ((c >= 48) && (c <= 57)) {
        (c - 48)
    } else if ((c >= 97) && (c <= 102)) {
        (c - 87)
    } else {
        -1
    }
}

/// Decodes one z-encoded component left to right, the inverse of `xa-tr-zenc-loop` (`zz` is `z`, `z<hh>` the byte
/// with those hex digits, any other byte itself); nil when the component is not a well-formed encoding.
pub fn xa_tr_zdec_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else if (!(al_at(s, i) == 122)) {
        xa_tr_zdec_loop(s, (i + 1), n, concat(acc, (&s[i..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
    } else if (((i + 1) < n) && (al_at(s, (i + 1)) == 122)) {
        xa_tr_zdec_loop(s, (i + 2), n, concat(acc, "z"))
    } else if ((i + 2) >= n) {
        None
    } else {
        let hi = xa_tr_hex_val(al_at(s, (i + 1)));
        let lo = xa_tr_hex_val(al_at(s, (i + 2)));
        if ((hi < 0) || (lo < 0)) {
            None
        } else {
            xa_tr_zdec_loop(s, (i + 3), n, concat(acc, bytes_byte(((hi * 16) + lo))))
        }
    }
}

/// Returns the trait-name start offset in an impl helper (`__xat_impl_` -> 11) or parameterized-impl template
/// (`__xat_bimpl_` -> 12), or 0 for any other symbol name.
pub fn xa_tr_helper_trait_off(nm: Val) -> Val {
    if ((nm.len() > 11) &&
        (al_at(nm, 0) == 95) &&
        (al_at(nm, 4) == 116) &&
        ((&nm[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xat_impl_")) {
        11
    } else if ((nm.len() > 12) &&
        (al_at(nm, 0) == 95) &&
        (al_at(nm, 4) == 116) &&
        ((&nm[0..12] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xat_bimpl_")) {
        12
    } else {
        0
    }
}

/// Trait an impl helper `__xat_impl_<trait>_<type>_<method>` or parameterized-impl template
/// `__xat_bimpl_<trait>_<ctor>_<method>` implements a method of, decoded from the first component (`mz2ford` -> `m/ord`),
/// or nil for any other name. Module privacy checks a helper reference as this trait (`xa-mod-priv-fail`).
pub fn xa_tr_helper_trait(nm: Val) -> Val {
    let off = xa_tr_helper_trait_off(nm);
    if (off == 0) {
        None
    } else {
        let e = string_find(nm, "_", off);
        if (e <= off) {
            None
        } else {
            xa_tr_zdec_loop((&nm[off..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, (e - off), "")
        }
    }
}

/// Base name of a possibly module-qualified lowercase name: everything after the last `/`, the name itself when
/// it carries no module prefix.
pub fn xa_tr_base_name(nm: Val) -> Val {
    let sl = xa_mod_last_slash(nm, 0, -1);
    if (sl < 0) {
        nm
    } else {
        (&nm[(sl + 1)..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Module a qualified lowercase name belongs to, or nil for an unqualified one.
pub fn xa_tr_name_mod(nm: Val) -> Val {
    let sl = xa_mod_last_slash(nm, 0, -1);
    if (sl <= 0) {
        None
    } else {
        (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Tests whether a declared trait or trait-method name is a plain name, or the `mod/name` form module flattening
/// gives a declaration written inside `(module ...)`: one `/`, a valid module name before it and a non-empty base
/// name after it. User source can spell neither (`xa-mod-rw-mem-name` rejects a `/` in a declared name), so this
/// keeps a forged qualified name out of the trait table.
pub fn xa_tr_qual_name_ok_p(nm: Val) -> Val {
    let sl = xa_mod_last_slash(nm, 0, -1);
    if (nm.len() == 0) {
        None
    } else if (sl < 0) {
        true
    } else if ((sl == 0) || (sl == (nm.len() - 1))) {
        None
    } else if (string_find((&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "/", 0) >= 0) {
        None
    } else {
        xa_mod_valid_name_p((&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract from an
/// already-mangled type component, which is one z-encoded name for a named target and the `_`-joined components
/// of the constructor and its arguments for a structured one (`list_i64`).
pub fn xa_tr_impl_name_c(tr: Val, comp: Val, m: Val) -> Val {
    concat("__xat_impl_", concat(xa_tr_zenc(tr), concat("_", concat(comp, concat("_", xa_tr_zenc(xa_tr_base_name(m)))))))
}

/// Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract. The method
/// component is the trait's own base name: a trait declared inside `(module m ...)` names its methods `m/cmp`
/// and an impl written inside another module defines them under its own prefix, while both describe the one
/// method `cmp` of the one trait `m/Ord`, whose qualified name already keeps the helper apart from every other
/// trait's.
pub fn xa_tr_impl_name(tr: Val, ty: Val, m: Val) -> Val {
    xa_tr_impl_name_c(tr, xa_tr_zenc(ty), m)
}

/// Name of the template definition one method of a parameterized impl lowers to. The template is an ordinary
/// constrained generic over the impl's own type parameters, from which Pass B monomorphizes the
/// `__xat_impl_<trait>_<target>_<method>` helper of each concrete target type it is asked for.
pub fn xa_tr_bimpl_name(tr: Val, hcomp: Val, m: Val) -> Val {
    concat("__xat_bimpl_", concat(xa_tr_zenc(tr), concat("_", concat(hcomp, concat("_", xa_tr_zenc(xa_tr_base_name(m)))))))
}

/// Tests whether a lowered name is a parameterized impl's method template. Pass B registers one as a
/// constrained generic even when the impl constrains none of its type parameters, so an unconstrained blanket
/// impl is monomorphized through the same worklist as a constrained one.
pub fn xa_tr_bimpl_name_p(nm: Val) -> Val {
    (
        (!nm.is_none()) &&
        (
            (nm.len() > 12) &&
            ((&nm[0..12] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xat_bimpl_")
        )
    )
}

/// Appends one `_<component>` per concrete type argument of a monomorphized instance.
pub fn xa_tr_spec_sfx(comps: Val, acc: Val) -> Val {
    if comps.is_none() {
        acc
    } else {
        xa_tr_spec_sfx(tail(comps), concat(acc, concat("_", head(comps))))
    }
}

/// Builds the specialization name `<fn>__xat_<type>...` of the shared naming contract from the mangled
/// components of its concrete type arguments.
pub fn xa_tr_spec_name(fn_: Val, comps: Val) -> Val {
    concat(string_downcase(fn_), concat("__xat", xa_tr_spec_sfx(comps, "")))
}

/// Builds the name `<fn>__xat__chk` of a template's abstract check copy. Its empty first type component sets it
/// apart from every specialization, whose components are never empty.
pub fn xa_tr_chk_name(fn_: Val) -> Val {
    concat(string_downcase(fn_), "__xat__chk")
}

/// Primitive types a trait may be implemented for, alongside named struct and ADT types. `int` and `num` are the
/// long-form spellings of the numeric builtins: an impl may target either, and a trait method signature or a
/// specialization may name either. Each keys as itself, so `int` and `i64` never share one impl.
pub fn xa_tr_prim_type_p(s: Val) -> Val {
    xa_str_in(s, "i64", "f64", "str", "sym", "bool", "int", "num")
}

/// Tests whether a type expression is a `(struct X)` reference, the spelling the alias expander gives a bare struct
/// or ADT name inside an alias body.
pub fn xa_tr_struct_ref_p(ty: Val) -> Val {
    (
        pairp(ty) &&
        (
            symbolp(head(ty)) &&
            (
                (!head(ty).is_none()) &&
                (
                    (string_downcase(head(ty).to_string()) == "struct") &&
                    (
                        pairp(tail(ty)) &&
                        (tail(tail(ty)).is_none() && (symbolp(head(tail(ty))) && (!head(tail(ty)).is_none())))
                    )
                )
            )
        )
    )
}

/// Returns the lowercase name of a named type expression (a `(struct X)` reference names `x`), or nil for compound
/// and non-type shapes.
pub fn xa_tr_tyname(ty: Val) -> Val {
    if ty.is_none() {
        None
    } else if symbolp(ty) {
        string_downcase(ty.to_string())
    } else if al_truthy(&(xa_tr_struct_ref_p(ty))) {
        string_downcase(head(tail(ty)).to_string())
    } else {
        None
    }
}

/// Renders a type expression for an error message or for structural type comparison.
pub fn xa_tr_ty_show(ty: Val) -> Val {
    if ty.is_none() {
        "?"
    } else if symbolp(ty) {
        ty.to_string()
    } else if stringp(ty) {
        ty
    } else {
        format_sexp(ty)
    }
}

/// Case-insensitive structural key of a type expression, the comparison used by every signature check. A
/// `(struct X)` reference left by alias expansion keys as `x`, the type it names.
pub fn xa_tr_ty_key(ty: Val) -> Val {
    string_downcase(xa_tr_ty_show(xa_tr_unstruct(ty, None)))
}

/// Replaces every `(struct X)` reference inside a type expression with `X` itself, unless `X` is one of the type
/// variables `tvs` in scope (there the reference is what keeps the struct apart from the variable).
pub fn xa_tr_unstruct(ty: Val, tvs: Val) -> Val {
    if pairp(ty).is_none() {
        ty
    } else if al_truthy(&(xa_tr_struct_ref_p(ty))) {
        if al_truthy(&(xa_str_in_list_p(string_downcase(head(tail(ty)).to_string()), tvs))) {
            ty
        } else {
            head(tail(ty))
        }
    } else {
        xa_tr_unstruct_list(ty, tvs, None)
    }
}

/// Spine walk of `xa-tr-unstruct`, preserving a dotted tail.
pub fn xa_tr_unstruct_list(xs: Val, tvs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        xa_tr_rev_onto(acc, xs)
    } else {
        xa_tr_unstruct_list(tail(xs), tvs, cons(xa_tr_unstruct(head(xs), tvs), acc))
    }
}

/// Canonical identity of an impl target type: the lowercase name of a named type, or the structural key of a
/// constructor application such as `(list i64)`. It keys the `i:` impl table and the `im:` method table, so a
/// concrete impl and the call site that dispatches to it always agree on one spelling for one type.
pub fn xa_tr_ty_ident(ty: Val) -> Val {
    let nm = xa_tr_tyname(ty);
    if (!nm.is_none()) {
        nm
    } else if pairp(ty) {
        xa_tr_ty_key(ty)
    } else {
        None
    }
}

/// Mangled name component of a type expression: a named type gives its own z-encoding, and a constructor
/// application joins the z-encoded head and arguments with `_`, so `(list i64)` reads `list_i64` and
/// `(pair i64 str)` reads `pair_i64_str`. A `_` separator is the one byte a component may contain that a
/// z-encoded name may not, so two types of different nesting could in principle share a component;
/// `xa-tr-chk-impl-name-uniq` and `xa-tr-enqueue` compare the canonical owner key and reject that fail-closed,
/// which keeps one generated helper from silently answering two targets. nil for a non-type shape.
pub fn xa_tr_ty_comp(ty: Val) -> Val {
    let nm = xa_tr_tyname(ty);
    if (!nm.is_none()) {
        xa_tr_zenc(nm)
    } else if (pairp(ty) &&
        al_truthy(&(xa_proper_list_p(ty))) &&
        symbolp(head(ty)) &&
        (!head(ty).is_none()) &&
        pairp(tail(ty))) {
        xa_tr_ty_comp_args(tail(ty), xa_tr_zenc(head(ty).to_string()))
    } else {
        None
    }
}

/// Appends one `_<component>` per type argument of a constructor application, nil when any argument has none.
pub fn xa_tr_ty_comp_args(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if (pairp(xs).is_none() || acc.is_none()) {
        None
    } else {
        xa_tr_ty_comp_args(tail(xs), xa_tr_ty_comp_join(acc, xa_tr_ty_comp(head(xs))))
    }
}

/// Joins one more mangled component onto a constructor's, propagating the nil of an unmangleable argument.
pub fn xa_tr_ty_comp_join(acc: Val, c: Val) -> Val {
    if c.is_none() {
        None
    } else {
        concat(acc, concat("_", c))
    }
}

/// Arity of a built-in impl target constructor, or -1 when the head names no built-in container. These are the
/// container types a parameterized or structured impl may target besides the program's own generic types.
pub fn xa_tr_ctor_arity(h: Val) -> Val {
    if al_truthy(&(xa_str_in(h, "list", "vec", "pvec", "?"))) {
        1
    } else if (h == "pair") {
        2
    } else {
        -1
    }
}

/// Diagnostic for a structured impl target whose constructor is applied to the wrong number of arguments.
pub fn xa_tr_ctor_arity_err(h: Val, n: Val, tdisp: Val, tydisp: Val) -> Val {
    panic!("{}", concat("Impl error: target ", concat(tydisp, concat(" of trait ", concat(tdisp, concat(" applies ", concat(h, concat(" to ", concat(n.to_string(), " type arguments")))))))));
}

/// Validates the constructor of a structured impl target: one of the built-in containers at its own arity, or a
/// declared generic struct or ADT at its declared arity. A type seeded from a sibling interface publishes no
/// arity, so any non-empty one is accepted there and the typechecker reports a wrong one.
pub fn xa_tr_chk_ctor(h: Val, n: Val, tdisp: Val, tydisp: Val, ctx: Val) -> Val {
    let a = xa_tr_ctor_arity(h);
    let hit = xa_avl_get(concat("tyn:", h), ctx);
    if (a >= 0) {
        if (a == n) {
            true
        } else {
            xa_tr_ctor_arity_err(h, n, tdisp, tydisp)
        }
    } else if (xa_sb_has_p(concat("ty:", h), ctx)).is_none() {
        panic!("{}", concat("Impl error: unknown target constructor ", concat(h, concat(" in ", concat(tydisp, concat(" for trait ", tdisp))))));
    } else if (hit.is_none() || (tail(hit) == n)) {
        true
    } else {
        xa_tr_ctor_arity_err(h, n, tdisp, tydisp)
    }
}

/// Records the program's type aliases in the trait table when it has any: its own `(type ...)` declarations and the
/// `__xa_type_meta` records of the sibling interface `xa-tr-seed-ctx` stashed, with the struct and ADT names they
/// may not shadow. Pass A runs before the alias pass, so it expands trait signatures, impl signatures and field
/// types with the same tables the alias pass then applies to the rest of the program.
pub fn xa_tr_alias_env(forms: Val, ctx: Val) -> Val {
    let hit = xa_avl_get(" ?ifm", ctx);
    let ifm = (if hit.is_none() { None } else { tail(hit) });
    if (xa_ta_has_alias_p(forms, ifm)).is_none() {
        ctx
    } else {
        let sdmap = xa_ta_collect_sd_loop(ifm, xa_ta_collect_sd_loop(forms, None));
        let tamap = head(xa_ta_collect_aliases(forms, sdmap, xa_ta_seed_metas(ifm, sdmap, None), None));
        let ctx1 = xa_avl_put(" ?ta", cons(sdmap, tamap), ctx);
        xa_tr_exp_seeded(xa_avl_keys_stk(vec![ctx1], None), ctx1)
    }
}

/// Re-reads every trait seeded from a sibling interface through the alias tables, so a sibling's signature written
/// against an alias it exports compares like this unit's own (expansion is idempotent on expanded types).
pub fn xa_tr_exp_seeded(ks: Val, ctx: Val) -> Val {
    if ks.is_none() {
        ctx
    } else {
        let k = head(ks);
        let hit = if (stringp(k) &&
                (k.len() > 2) &&
                ((&k[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "t:")) {
            xa_avl_get(k, ctx)
        } else {
            None
        };
        xa_tr_exp_seeded(tail(ks), if hit.is_none() {
            ctx
        } else {
            {
                let rec = tail(hit);
                xa_avl_put(
                    k,
                    vec![nth(0, rec), nth(1, rec), xa_tr_exp_recs(nth(2, rec), nth(1, rec), ctx, None)],
                    ctx
                )
            }
        })
    }
}

/// Expands the type aliases of one type expression the trait passes compare, the type variables `tvs` in scope
/// shadowing aliases of the same name, and unwraps the `(struct X)` references expansion writes. The identity
/// when the program declares no alias.
pub fn xa_tr_exp_ty(ty: Val, tvs: Val, ctx: Val) -> Val {
    let ta = xa_avl_get(" ?ta", ctx);
    if (ta.is_none() || ty.is_none()) {
        ty
    } else {
        xa_tr_unstruct(xa_ta_rw_type(ty, xa_ta_tpset_submap(tvs, None), head(tail(ta)), tail(tail(ta)), xa_ta_type_lim(0)), tvs)
    }
}

/// Expands the declared type of every `(name . type)` parameter pair.
pub fn xa_tr_exp_params(ps: Val, tvs: Val, ctx: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        xa_tr_exp_params(tail(ps), tvs, ctx, cons(cons(head(head(ps)), xa_tr_exp_ty(tail(head(ps)), tvs, ctx)), acc))
    }
}

/// Re-reads a trait's method signatures after alias expansion (the trait parameter shadowing any alias of the same
/// name), so call sites, impl checks and interface metadata all see the types the alias pass gives the program: a
/// `(k Num)` parameter under `(type Num i64)` then accepts an `i64` argument as an ordinary function does. A
/// defaulted method keeps its body in the eighth slot untouched: only its signature is expanded.
pub fn xa_tr_exp_recs(recs: Val, tp: Val, ctx: Val, acc: Val) -> Val {
    if (xa_avl_get(" ?ta", ctx)).is_none() {
        recs
    } else if recs.is_none() {
        reverse(acc)
    } else {
        let r = head(recs);
        xa_tr_exp_recs(tail(recs), tp, ctx, cons(
            vec![
                nth(0, r),
                nth(1, r),
                xa_tr_exp_params(nth(2, r), vec![tp], ctx, None),
                xa_tr_exp_ty(nth(3, r), vec![tp], ctx),
                nth(4, r),
                nth(5, r),
                xa_nth_safe(6, r),
                xa_nth_safe(7, r)
            ],
            acc
        ))
    }
}

/// Lowercase names of the type parameters of a struct or ADT header `(Name a ...)`, nil for a plain name.
pub fn xa_tr_hdr_tvs(hdr: Val, acc: Val) -> Val {
    if pairp(hdr).is_none() {
        reverse(acc)
    } else if (symbolp(head(hdr)) && (!head(hdr).is_none())) {
        xa_tr_hdr_tvs(tail(hdr), cons(string_downcase(head(hdr).to_string()), acc))
    } else {
        xa_tr_hdr_tvs(tail(hdr), acc)
    }
}

/// Tests whether any `!`-prefixed uniqueness or effect token appears inside a type expression.
pub fn xa_tr_has_bang_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if x.is_none() {
            xa_tr_has_bang_loop(rem)
        } else if symbolp(x) {
            if al_truthy(&(xa_sym_bang_p(x))) {
                true
            } else {
                xa_tr_has_bang_loop(rem)
            }
        } else if pairp(x) {
            xa_tr_has_bang_loop(cons(head(x), cons(tail(x), rem)))
        } else {
            xa_tr_has_bang_loop(rem)
        }
    }
}

/// Entry point of the `!unique` / `!effect` ban inside trait method parameter and return types.
pub fn xa_tr_has_bang_p(x: Val) -> Val {
    xa_tr_has_bang_loop(vec![x])
}

/// Substitutes one type-parameter name with a concrete type inside a declared type expression.
pub fn xa_tr_subst_tp(ty: Val, tp: Val, tysym: Val) -> Val {
    if ty.is_none() {
        ty
    } else if symbolp(ty) {
        if (string_downcase(ty.to_string()) == tp) {
            tysym
        } else {
            ty
        }
    } else if pairp(ty) {
        cons(xa_tr_subst_tp1(head(ty), tp, tysym), xa_tr_subst_tp1(tail(ty), tp, tysym))
    } else {
        ty
    }
}

/// Indirection keeping `xa-tr-subst-tp` free of non-tail direct self-recursion.
pub fn xa_tr_subst_tp1(ty: Val, tp: Val, tysym: Val) -> Val {
    xa_tr_subst_tp(ty, tp, tysym)
}

/// Substitutes a whole type-parameter environment inside a declared type expression.
pub fn xa_tr_subst_env(ty: Val, tyenv: Val) -> Val {
    if ty.is_none() {
        ty
    } else if symbolp(ty) {
        let hit = xa_avl_get(string_downcase(ty.to_string()), tyenv);
        if hit.is_none() {
            ty
        } else {
            tail(hit)
        }
    } else if pairp(ty) {
        cons(xa_tr_subst_one(head(ty), tyenv), xa_tr_subst_one(tail(ty), tyenv))
    } else {
        ty
    }
}

/// Indirection keeping `xa-tr-subst-env` free of non-tail direct self-recursion.
pub fn xa_tr_subst_one(ty: Val, tyenv: Val) -> Val {
    xa_tr_subst_env(ty, tyenv)
}

/// Flattens a `(!io !fs)` capability list into lowercase names for order-insensitive comparison.
pub fn xa_tr_norm_effs_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xa_tr_norm_effs_loop(tail(xs), cons(string_downcase(head(xs).to_string()), acc))
    } else {
        reverse(acc)
    }
}

/// Normalizes the optional effect clause of a trait or impl method into a comparable name list.
pub fn xa_tr_norm_effs(has: Val, raw: Val) -> Val {
    if has.is_none() {
        None
    } else if symbolp(raw) {
        vec![string_downcase(raw.to_string())]
    } else {
        xa_tr_norm_effs_loop(raw, None)
    }
}

/// Tests membership of one effect name inside a normalized clause.
pub fn xa_tr_eff_member_p(e: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (e == head(xs)) {
        true
    } else {
        xa_tr_eff_member_p(e, tail(xs))
    }
}

/// Tests that every effect of the first clause appears in the second.
pub fn xa_tr_eff_subset_p(as_: Val, bs: Val) -> Val {
    if as_.is_none() {
        true
    } else if al_truthy(&(xa_tr_eff_member_p(head(as_), bs))) {
        xa_tr_eff_subset_p(tail(as_), bs)
    } else {
        None
    }
}

/// Compares two effect clauses as sets so declaration order never changes acceptance.
pub fn xa_tr_eff_same_p(as_: Val, bs: Val) -> Val {
    (if al_truthy(&(xa_tr_eff_subset_p(as_, bs))) { xa_tr_eff_subset_p(bs, as_) } else { None })
}

/// Validates one typed trait method parameter, returning `(name . type)`. A parameter may not be named `result`,
/// the name a contract gives the return value: carried onto an impl, an `ensures` clause would read the argument.
pub fn xa_tr_parse_param(p: Val, mdisp: Val, tdisp: Val) -> Val {
    if (pairp(p) &&
        al_truthy(&(xa_proper_list_p(p))) &&
        symbolp(head(p)) &&
        pairp(tail(p)) &&
        tail(tail(p)).is_none()) {
        if (string_downcase(head(p).to_string()) == "result") {
            panic!("{}", concat("Trait error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, " may not name a parameter result (result names the return value in contracts)")))));
        } else {
            cons(string_downcase(head(p).to_string()), nth(1, p))
        }
    } else {
        panic!("{}", concat("Trait error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, " requires typed parameters ((x a) ...)")))));
    }
}

/// Tests whether a parameter list binds the name `result`.
pub fn xa_tr_params_bind_result_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "result")) {
        true
    } else if (pairp(head(ps)) &&
        symbolp(head(head(ps))) &&
        (string_downcase(head(head(ps)).to_string()) == "result")) {
        true
    } else {
        xa_tr_params_bind_result_p(tail(ps))
    }
}

/// Collects and validates the typed parameter list of one trait method.
pub fn xa_tr_parse_params(ps: Val, mdisp: Val, tdisp: Val, seen: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps).is_none() {
        panic!("{}", concat("Trait error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, " has a malformed parameter list")))));
    } else {
        let pr = xa_tr_parse_param(head(ps), mdisp, tdisp);
        let _dup = if al_truthy(&(xa_sb_has_p(head(pr), seen))) {
            panic!("{}", concat("Trait error: duplicate parameter ", concat(head(pr), concat(" in method ", concat(mdisp, concat(" of trait ", tdisp))))))
        } else {
            true
        };
        xa_tr_parse_params(tail(ps), mdisp, tdisp, xa_avl_put(head(pr), true, seen), cons(pr, acc))
    }
}

/// Index of the first parameter declared with the trait's own type parameter: the dispatch position.
pub fn xa_tr_disp_idx(ps: Val, tp: Val, i: Val) -> Val {
    if ps.is_none() {
        -1
    } else if (xa_tr_tyname(tail(head(ps))) == tp) {
        i
    } else {
        xa_tr_disp_idx(tail(ps), tp, (i + 1))
    }
}

/// Tests whether a lowercase name belongs to the language itself: a runtime builtin, a special form or definition
/// keyword, a builtin type, a public embedded-stdlib helper, or a contract or declaration keyword. Calls resolve
/// by head name, so a trait method so named would redirect every ordinary call of the builtin (in this unit and in
/// every sibling seeded with the trait) to an impl of the trait author's choosing.
pub fn xa_tr_builtin_name_p(nm: Val) -> Val {
    if (!xa_builtin_info(nm).is_none()) {
        true
    } else {
        al_or(
            xa_mac_thread_bad_head_p(nm),
            || al_or(
                xa_chk_shape_special_p(nm),
                || al_or(
                    xa_builtin_type_name_p(nm),
                    || al_or(
                        xa_pub_std_name_p(nm),
                        || xa_str_in(
                            nm,
                            "t",
                            "nil",
                            "result",
                            "requires",
                            "ensures",
                            "decreases",
                            "trait",
                            "impl",
                            "type",
                            "extern-c",
                            "export-c",
                            "law",
                            "bidi-law",
                            "verify-theorem",
                            "->"
                        )
                    )
                )
            )
        )
    }
}

/// Tests whether a datum is a capability clause: a `!cap` symbol or a list headed by one.
pub fn xa_tr_cap_spec_p(x: Val) -> Val {
    al_or(xa_sym_bang_p(x), || (if pairp(x) { xa_sym_bang_p(head(x)) } else { None }))
}

/// Validates the contract clauses that may follow a trait method's return type and effect clause: each must be a
/// `(requires e)`, `(ensures e)` or `(decreases e ...)` form; anything else is a malformed effect clause.
pub fn xa_tr_chk_contracts(cs: Val, mdisp: Val, tdisp: Val) -> Val {
    if cs.is_none() {
        true
    } else if (pairp(cs) &&
        pairp(head(cs)) &&
        al_truthy(&(xa_proper_list_p(head(cs)))) &&
        symbolp(head(head(cs))) &&
        pairp(tail(head(cs))) &&
        al_truthy(&(xa_str_in(string_downcase(head(head(cs)).to_string()), "requires", "ensures", "decreases")))) {
        xa_tr_chk_contracts(tail(cs), mdisp, tdisp)
    } else {
        panic!("{}", concat("Trait error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, " has a malformed effect clause")))));
    }
}

/// Validates one trait method form `(m ((x a) ...) -> R [!eff] [(requires ...) (ensures ...) ...])` into
/// `(mlow mdisp params ret effs dispatch-index contracts)`. The method name may not contain `/`, take a reserved
/// `__xat_` name, or name a builtin, so a trait can never capture a module helper or a builtin call.
pub fn xa_tr_parse_method(m: Val, tdisp: Val, tp: Val) -> Val {
    let _sh = if (pairp(m) &&
            al_truthy(&(xa_proper_list_p(m))) &&
            symbolp(head(m)) &&
            (!head(m).is_none()) &&
            pairp(tail(m))) {
        true
    } else {
        panic!("{}", concat("Trait error: malformed method in trait ", tdisp))
    };
    let mdisp = head(m).to_string();
    let mlow = string_downcase(mdisp);
    let _nm = (if ((mdisp.len() == 0) ||
        xa_tr_qual_name_ok_p(mlow).is_none() ||
        al_truthy(&(xa_sym_bang_p(head(m))))) { panic!("{}", concat("Trait error: invalid method name ", concat(mdisp, concat(" in trait ", tdisp)))) } else { (if al_truthy(&(xa_tr_reserved_name_p(mlow))) { panic!("{}", concat("Trait error: forbidden internal compiler name ", concat(mlow, ": the __xat_ prefix is reserved for trait lowering"))) } else { (if al_truthy(&(xa_tr_builtin_name_p(xa_tr_base_name(mlow)))) { panic!("{}", concat("Trait error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, " may not take the name of a builtin, special form or keyword"))))) } else { true }) }) });
    let ps = nth(1, m);
    let rest = tail(tail(m));
    let _ret = if (pairp(rest) && symbolp(head(rest)) && (head(rest).to_string() == "->") && pairp(tail(rest))) {
        true
    } else {
        panic!("{}", concat("Trait error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, " must declare a return type")))))
    };
    let ret = nth(1, rest);
    let tail_2 = tail(tail(rest));
    let has = (if pairp(tail_2) { xa_tr_cap_spec_p(head(tail_2)) } else { None });
    let ctrs = (if al_truthy(&(has)) { tail(tail_2) } else { tail_2 });
    let _eok = xa_tr_chk_contracts(ctrs, mdisp, tdisp);
    let effs = xa_tr_norm_effs(has, (if al_truthy(&(has)) { head(tail_2) } else { None }));
    let _bang = if (al_truthy(&(xa_tr_has_bang_p(ps))) || al_truthy(&(xa_tr_has_bang_p(ret)))) {
        panic!("{}", concat("Trait error: uniqueness annotation ! is not supported in the signature of method ", concat(mdisp, concat(" of trait ", tdisp))))
    } else {
        true
    };
    let params = xa_tr_parse_params(ps, mdisp, tdisp, None, None);
    let idx = xa_tr_disp_idx(params, tp, 0);
    let _idx = if (idx < 0) {
        panic!("{}", concat("Trait error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" must take a parameter of type ", tp))))))
    } else {
        true
    };
    vec![mlow, mdisp, params, ret, effs, idx, ctrs]
}

/// Tests whether a trait body entry is a default method definition rather than a body-less method header. The
/// head is matched by base name: module flattening qualifies the method name (`m/le`) and leaves the `def`
/// keyword bare, but a lowered form carrying an older qualified head (`m/def`) still reads as a default.
pub fn xa_tr_dmethod_p(m: Val) -> Val {
    if pairp(m) {
        if al_truthy(&(xa_proper_list_p(m))) {
            if symbolp(head(m)) {
                if (!head(m).is_none()) {
                    if al_truthy(&(xa_str_in(xa_tr_base_name(string_downcase(head(m).to_string())), "def", "defun"))) {
                        (pairp(tail(m)) && (symbolp(nth(1, m)) && ((!(nth(1, m)).is_none()) && pairp(tail(tail(m))))))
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

/// Splits the leading `requires` / `ensures` / `decreases` clauses off a default method body, returning
/// `(contract-clauses . remaining-body)`.
pub fn xa_tr_split_ctrs(body: Val, acc: Val) -> Val {
    if (pairp(body) &&
        pairp(head(body)) &&
        symbolp(head(head(body))) &&
        (!head(head(body)).is_none()) &&
        al_truthy(&(xa_str_in(string_downcase(head(head(body)).to_string()), "requires", "ensures", "decreases")))) {
        xa_tr_split_ctrs(tail(body), cons(head(body), acc))
    } else {
        cons(reverse(acc), body)
    }
}

/// Validates one default method `(def m ((x a) ...) -> R [!eff] [contracts] body ...)` written inside a trait.
/// Its signature is rebuilt into the body-less header shape and validated by `xa-tr-parse-method`, so a default
/// is held to the same rules as a required method (declared return type, typed parameters, no `!unique`, a
/// parameter at the trait's own type parameter). The record's eighth slot keeps the body, which an impl that
/// omits the method inherits at its own target type.
pub fn xa_tr_parse_dmethod(m: Val, tdisp: Val, tp: Val) -> Val {
    let mdisp = (nth(1, m)).to_string();
    let sig = xa_split_defun_sig(tail(tail(tail(m))));
    let _r = if al_truthy(&(nth(0, sig))) {
        true
    } else {
        panic!("{}", concat("Trait error: default method ", concat(mdisp, concat(" of trait ", concat(tdisp, " must declare a return type")))))
    };
    let sp = xa_tr_split_ctrs(nth(4, sig), None);
    let body = tail(sp);
    let _b = if pairp(body) {
        true
    } else {
        panic!("{}", concat("Trait error: default method ", concat(mdisp, concat(" of trait ", concat(tdisp, " has no body")))))
    };
    let hdr = xa_append_fast(
        vec![nth(1, m), nth(2, m), sym("->"), nth(1, sig)],
        xa_append_fast((if al_truthy(&(nth(2, sig))) { vec![nth(3, sig)] } else { None }), head(sp))
    );
    xa_append_fast(xa_tr_parse_method(hdr, tdisp, tp), vec![body])
}

/// Validates every method of one trait, rejecting duplicates and collisions with other traits in scope. A
/// `(def m ...)` entry declares a default method, a bare `(m ((x a) ...) -> R)` entry a required one.
/// True for the two definition heads a `(trait ...)` body may use to introduce a default method. A trait method
/// is always a member of the trait, so the private `def-` and `defun-local` heads are not among them. Module
/// flattening, the interface scanner, the CLI scanners, the self-test audit and Stage-0 all answer this same
/// question, so none of them ever reads an entry as a default method that Pass A then rejects.
pub fn xa_tr_trait_def_head_p(hn: Val) -> Val {
    xa_str_in(xa_tr_base_name(hn), "def", "defun")
}

/// Rejects a `def-` or `defun-local` entry in a trait body by name, instead of letting it fall through to the
/// bare-signature parser and be reported as a method called `def-`.
pub fn xa_tr_chk_trait_entry(m: Val, tdisp: Val) -> Val {
    if (pairp(m) &&
        symbolp(head(m)) &&
        (!head(m).is_none()) &&
        al_truthy(&(xa_str_in(xa_tr_base_name(string_downcase(head(m).to_string())), "def-", "defun-local")))) {
        panic!("{}", concat("Trait error: trait ", concat(tdisp, concat(" may not declare a private ", concat(head(m).to_string(), " method; every method of a trait is a member of it, so a default method is written (def ...)")))));
    } else {
        true
    }
}

/// Parses and validates all required and default method entries of a trait declaration, rejecting duplicates.
pub fn xa_tr_parse_methods(ms: Val, tdisp: Val, tp: Val, ctx: Val, seen: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else if pairp(ms).is_none() {
        panic!("{}", concat("Trait error: malformed trait ", tdisp));
    } else {
        let _pv = xa_tr_chk_trait_entry(head(ms), tdisp);
        let rec = if al_truthy(&(xa_tr_dmethod_p(head(ms)))) {
            xa_tr_parse_dmethod(head(ms), tdisp, tp)
        } else {
            xa_tr_parse_method(head(ms), tdisp, tp)
        };
        let mlow = nth(0, rec);
        let _dup = if al_truthy(&(xa_sb_has_p(mlow, seen))) {
            panic!("{}", concat("Trait error: duplicate method ", concat(nth(1, rec), concat(" in trait ", tdisp))))
        } else {
            true
        };
        let hit = xa_avl_get(concat("m:", mlow), ctx);
        let _col = if hit.is_none() {
            true
        } else {
            panic!("{}", concat("Trait error: method ", concat(nth(1, rec), concat(" of trait ", concat(tdisp, concat(" collides with trait ", tail(hit)))))))
        };
        xa_tr_parse_methods(tail(ms), tdisp, tp, ctx, xa_avl_put(mlow, true, seen), cons(rec, acc))
    }
}

/// Registers each method of a trait in the global method-to-trait index.
pub fn xa_tr_add_methods(recs: Val, tlow: Val, ctx: Val) -> Val {
    if recs.is_none() {
        ctx
    } else {
        xa_tr_add_methods(tail(recs), tlow, xa_avl_put(concat("m:", nth(0, head(recs))), tlow, ctx))
    }
}

/// Fails closed when a trait method is not owned by the trait's own module: module flattening qualifies every
/// method of a trait declared inside `(module m ...)` with that module, so a record naming another module (or a
/// qualified method on an unqualified trait) could only come from a forged lowered form. A default method is
/// the one exception: module flattening puts the module prefix on the `def` keyword that heads its entry
/// rather than on the method name, so its name arrives unqualified and stays a plain global call name.
pub fn xa_tr_chk_method_mods(recs: Val, tmod: Val, tdisp: Val) -> Val {
    if recs.is_none() {
        true
    } else if (xa_tr_name_mod(nth(0, head(recs))) == tmod) {
        xa_tr_chk_method_mods(tail(recs), tmod, tdisp)
    } else if ((!(xa_nth_safe(7, head(recs))).is_none()) && (xa_tr_name_mod(nth(0, head(recs)))).is_none()) {
        xa_tr_chk_method_mods(tail(recs), tmod, tdisp)
    } else {
        panic!("{}", concat("Trait error: method ", concat(nth(1, head(recs)), concat(" of trait ", concat(tdisp, " is not owned by the module declaring the trait")))));
    }
}

/// Bound on the supertrait closure walk, so a forged or future cyclic trait table stops instead of looping.
pub fn xa_tr_super_cap() -> Val {
    256
}

/// Tests whether a trait body entry is the `:super` keyword introducing the supertrait clause.
pub fn xa_tr_super_kw_p(x: Val) -> Val {
    (symbolp(x) && ((!x.is_none()) && (string_downcase(x.to_string()) == ":super")))
}

/// Splits an optional `:super <spec>` clause off a trait body, returning `(spec-entries . remaining-methods)`.
/// A single supertrait may be written `(Eq a)` and several `((Eq a) (Show a))`; the two are told apart by
/// whether the first element of the spec is the trait name or a nested clause.
pub fn xa_tr_split_super(xs: Val, disp: Val) -> Val {
    if (if pairp(xs) { xa_tr_super_kw_p(head(xs)) } else { None }).is_none() {
        cons(None, xs)
    } else {
        let _p = if pairp(tail(xs)) {
            true
        } else {
            panic!("{}", concat("Trait error: trait ", concat(disp, " declares :super with no supertrait")))
        };
        let spec = nth(1, xs);
        let _s = if (pairp(spec) && al_truthy(&(xa_proper_list_p(spec)))) {
            true
        } else {
            panic!("{}", concat("Trait error: trait ", concat(disp, " has a malformed :super clause")))
        };
        let entries = (if symbolp(head(spec)) { vec![spec] } else { spec });
        cons(entries, tail(tail(xs)))
    }
}

/// Validates one `(Super a)` entry of a `:super` clause into the supertrait's lowercase name: the name must be
/// a trait already declared (a module-qualified `m/Eq` included) and must be applied to the declaring trait's
/// own type parameter, so a supertrait can never constrain an unrelated type.
pub fn xa_tr_super_name(e: Val, disp: Val, tp: Val, low: Val, ctx: Val) -> Val {
    let _sh = if (pairp(e) &&
            al_truthy(&(xa_proper_list_p(e))) &&
            symbolp(head(e)) &&
            (!head(e).is_none()) &&
            pairp(tail(e)) &&
            tail(tail(e)).is_none() &&
            symbolp(nth(1, e)) &&
            (!(nth(1, e)).is_none())) {
        true
    } else {
        panic!("{}", concat("Trait error: trait ", concat(disp, " has a malformed :super clause")))
    };
    let sdisp = head(e).to_string();
    let slow = string_downcase(sdisp);
    let _tv = if (string_downcase((nth(1, e)).to_string()) == tp) {
        true
    } else {
        panic!("{}", concat("Trait error: supertrait ", concat(sdisp, concat(" of trait ", concat(disp, concat(" must be applied to the type parameter ", tp))))))
    };
    let _self = if (slow == low) {
        panic!("{}", concat("Trait error: trait ", concat(disp, " is its own supertrait")))
    } else {
        true
    };
    let _k = if al_truthy(&(xa_sb_has_p(concat("t:", slow), ctx))) {
        true
    } else {
        panic!("{}", concat("Trait error: unknown supertrait ", concat(sdisp, concat(" of trait ", disp))))
    };
    let _cy = if al_truthy(&(xa_tr_eff_member_p(low, xa_tr_all_supers(slow, ctx)))) {
        panic!("{}", concat("Trait error: supertrait cycle between ", concat(disp, concat(" and ", sdisp))))
    } else {
        true
    };
    slow
}

/// Validates every entry of a `:super` clause, dropping a repeated supertrait.
pub fn xa_tr_super_names(es: Val, disp: Val, tp: Val, low: Val, ctx: Val, acc: Val) -> Val {
    if pairp(es).is_none() {
        reverse(acc)
    } else {
        let s = xa_tr_super_name(head(es), disp, tp, low, ctx);
        xa_tr_super_names(tail(es), disp, tp, low, ctx, (if al_truthy(&(xa_tr_eff_member_p(s, acc))) { acc } else { cons(s, acc) }))
    }
}

/// Direct supertraits recorded for one trait, nil for a trait with none and for one seeded from a sibling
/// interface (the XIF1 metadata carries no supertrait slot, so a seeded trait is read as having none).
pub fn xa_tr_supers_of(tlow: Val, ctx: Val) -> Val {
    let h = xa_avl_get(concat("t:", tlow), ctx);
    if h.is_none() {
        None
    } else {
        xa_nth_safe(3, tail(h))
    }
}

/// Breadth-first supertrait closure of a work list, each trait visited once and the walk bounded.
pub fn xa_tr_super_close(work: Val, ctx: Val, seen: Val, acc: Val, n: Val) -> Val {
    if (pairp(work).is_none() || (n > xa_tr_super_cap())) {
        reverse(acc)
    } else if al_truthy(&(xa_sb_has_p(head(work), seen))) {
        xa_tr_super_close(tail(work), ctx, seen, acc, (n + 1))
    } else {
        xa_tr_super_close(xa_append_fast(tail(work), xa_tr_supers_of(head(work), ctx)), ctx, xa_avl_put(head(work), true, seen), cons(head(work), acc), (n + 1))
    }
}

/// Every supertrait of one trait, transitively and without the trait itself: the constraints a `(a Ord)` bound
/// implies and the impls an `(impl (Ord T) ...)` must find for `T`.
pub fn xa_tr_all_supers(tlow: Val, ctx: Val) -> Val {
    xa_tr_super_close(xa_tr_supers_of(tlow, ctx), ctx, xa_avl_put(tlow, true, None), None, 0)
}

/// Display name of a declared trait, falling back to its lowercase name for one seeded without a record.
pub fn xa_tr_trait_disp(tlow: Val, ctx: Val) -> Val {
    let h = xa_avl_get(concat("t:", tlow), ctx);
    if h.is_none() {
        tlow
    } else {
        nth(0, tail(h))
    }
}

/// Validates one `(trait (Name a) [:super ...] (method ...) ...)` declaration into the shared trait table.
pub fn xa_tr_add_trait(f: Val, ctx: Val) -> Val {
    let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
    let _sh = if (al_truthy(&(xa_proper_list_p(f))) &&
            pairp(hdr) &&
            al_truthy(&(xa_proper_list_p(hdr))) &&
            symbolp(head(hdr))) {
        true
    } else {
        panic!("{}", "Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)")
    };
    let disp = head(hdr).to_string();
    let low = string_downcase(disp);
    let tps = tail(hdr);
    let _np = if (pairp(tps) && tail(tps).is_none() && symbolp(head(tps))) {
        true
    } else {
        panic!("{}", concat("Trait error: trait ", concat(disp, " expects exactly 1 type parameter")))
    };
    let _eff = if al_truthy(&(xa_sym_bang_p(head(tps)))) {
        panic!("{}", concat("Trait error: effect parameters are not supported in the header of trait ", disp))
    } else {
        true
    };
    let tpraw = head(tps).to_string();
    let tp = string_downcase(tpraw);
    let _tpok = if (al_truthy(&(xa_prim_type_name_p(tp))) || (string_find(tpraw, "/", 0) >= 0)) {
        panic!("{}", concat("Trait error: invalid type parameter ", concat(tpraw, concat(" in trait ", disp))))
    } else {
        true
    };
    let _nmok = if (al_truthy(&(xa_builtin_type_name_p(xa_tr_base_name(low)))) ||
            xa_tr_qual_name_ok_p(low).is_none()) {
        panic!("{}", concat("Trait error: invalid trait name ", disp))
    } else {
        true
    };
    let _dup = if al_truthy(&(xa_sb_has_p(concat("t:", low), ctx))) {
        panic!("{}", concat("Trait error: duplicate trait ", disp))
    } else {
        true
    };
    let sp = xa_tr_split_super(tail(tail(f)), disp);
    let supers = xa_tr_super_names(head(sp), disp, tp, low, ctx, None);
    let ms = tail(sp);
    let _m0 = if pairp(ms) {
        true
    } else {
        panic!("{}", concat("Trait error: trait ", concat(disp, " declares no methods")))
    };
    let recs = xa_tr_exp_recs(xa_tr_parse_methods(ms, disp, tp, ctx, None, None), tp, ctx, None);
    let _mm = xa_tr_chk_method_mods(recs, xa_tr_name_mod(low), disp);
    let ctx1 = xa_avl_put(concat("t:", low), vec![disp, tp, recs, supers], ctx);
    xa_tr_add_methods(recs, low, ctx1)
}

/// Records a struct or variant field accessor so monomorphization can infer the type it reads back (after alias
/// expansion, the owner's type parameters `tvs` shadowing aliases of the same name).
pub fn xa_tr_add_fields(owner: Val, fields: Val, tvs: Val, ctx: Val) -> Val {
    if pairp(fields).is_none() {
        ctx
    } else {
        let fl = head(fields);
        let fname = (if symbolp(fl) { string_downcase(fl.to_string()) } else { (if (pairp(fl) && symbolp(head(fl))) { string_downcase(head(fl).to_string()) } else { None }) });
        let fty = (if (pairp(fl) && pairp(tail(fl))) { xa_tr_exp_ty(nth(1, fl), tvs, ctx) } else { None });
        let ctx1 = if fname.is_none() {
            ctx
        } else {
            xa_avl_put(concat("acc:", concat(owner, concat("-", fname))), fty, ctx)
        };
        xa_tr_add_fields(owner, tail(fields), tvs, ctx1)
    }
}

/// Records every ADT variant constructor and its accessors under the owning data type.
pub fn xa_tr_add_variants(tlow: Val, vars: Val, tvs: Val, ctx: Val) -> Val {
    if pairp(vars).is_none() {
        ctx
    } else {
        let v = head(vars);
        let vlow = (if symbolp(v) { string_downcase(v.to_string()) } else { (if (pairp(v) && symbolp(head(v))) { string_downcase(head(v).to_string()) } else { None }) });
        let ctx1 = (if vlow.is_none() { ctx } else { xa_avl_put(concat("var:", vlow), tlow, ctx) });
        let ctx2 = if (al_truthy(&(vlow)) && pairp(v)) {
            xa_tr_add_fields(vlow, tail(v), tvs, ctx1)
        } else {
            ctx1
        };
        xa_tr_add_variants(tlow, tail(vars), tvs, ctx2)
    }
}

/// Display name of a user type header, or nil when the header is malformed.
pub fn xa_tr_hdr_disp(hdr: Val) -> Val {
    if hdr.is_none() {
        None
    } else if symbolp(hdr) {
        hdr.to_string()
    } else if (pairp(hdr) && symbolp(head(hdr))) {
        head(hdr).to_string()
    } else {
        None
    }
}

/// Collects every user type name, constructor and accessor a trait impl or type inference may name.
pub fn xa_tr_collect_types(forms: Val, ctx: Val) -> Val {
    if forms.is_none() {
        ctx
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            let disp = xa_tr_hdr_disp(nth(1, f));
            if (al_truthy(&(disp)) && ((hn == "struct") || (hn == "defstruct"))) {
                let low = string_downcase(disp);
                let tvs = xa_tr_hdr_tvs((if pairp(nth(1, f)) { tail(nth(1, f)) } else { None }), None);
                let c1 = xa_avl_put(concat("ty:", low), disp, ctx);
                let c2 = xa_avl_put(concat("tyn:", low), xa_list_len(tvs), xa_avl_put(concat("mk:make-", low), low, c1));
                xa_tr_collect_types(tail(forms), xa_tr_add_fields(low, tail(tail(f)), tvs, c2))
            } else if (al_truthy(&(disp)) && (hn == "data")) {
                let low = string_downcase(disp);
                let tvs = xa_tr_hdr_tvs((if pairp(nth(1, f)) { tail(nth(1, f)) } else { None }), None);
                let c1 = xa_avl_put(concat("tyn:", low), xa_list_len(tvs), xa_avl_put(concat("ty:", low), disp, ctx));
                xa_tr_collect_types(tail(forms), xa_tr_add_variants(low, tail(tail(f)), tvs, c1))
            } else if ((hn == "__xa_struct_meta") && stringp(nth(1, f))) {
                let low = string_downcase(nth(1, f));
                xa_tr_collect_types(tail(forms), xa_avl_put(concat("mk:make-", low), low, xa_avl_put(concat("ty:", low), low, ctx)))
            } else if ((hn == "__xa_data_meta") && stringp(nth(1, f))) {
                let low = string_downcase(nth(1, f));
                xa_tr_collect_types(tail(forms), xa_avl_put(concat("ty:", low), low, ctx))
            } else {
                xa_tr_collect_types(tail(forms), ctx)
            }
        } else {
            xa_tr_collect_types(tail(forms), ctx)
        }
    }
}

/// Collects and validates every `(trait ...)` declaration of the program.
pub fn xa_tr_collect_traits(forms: Val, ctx: Val) -> Val {
    if forms.is_none() {
        ctx
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "trait")) {
            xa_tr_collect_traits(tail(forms), xa_tr_add_trait(f, ctx))
        } else {
            xa_tr_collect_traits(tail(forms), ctx)
        }
    }
}

/// Display name of an impl target type, falling back to the lowercase name for primitives.
pub fn xa_tr_type_disp(tylow: Val, ctx: Val) -> Val {
    let hit = (if tylow.is_none() { None } else { xa_avl_get(concat("ty:", tylow), ctx) });
    if hit.is_none() {
        if tylow.is_none() {
            "?"
        } else {
            tylow
        }
    } else {
        tail(hit)
    }
}

/// Looks up one declared method of a trait by its lowercase name.
pub fn xa_tr_find_method(recs: Val, mlow: Val) -> Val {
    if recs.is_none() {
        None
    } else if (nth(0, head(recs)) == mlow) {
        head(recs)
    } else if (xa_tr_base_name(nth(0, head(recs))) == xa_tr_base_name(mlow)) {
        head(recs)
    } else {
        xa_tr_find_method(tail(recs), mlow)
    }
}

/// Validates that an impl method's declared parameters match the trait signature at the target type, both sides
/// compared after type alias expansion.
pub fn xa_tr_chk_params(ips: Val, tps: Val, tp: Val, tysym: Val, mdisp: Val, tdisp: Val, tydisp: Val, i: Val, ctx: Val) -> Val {
    if (ips.is_none() && tps.is_none()) {
        true
    } else if (ips.is_none() || tps.is_none()) {
        panic!("{}", concat("Impl error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" for ", concat(tydisp, " has the wrong parameter count")))))));
    } else {
        let ip = head(ips);
        let want = xa_tr_subst_tp(tail(head(tps)), tp, tysym);
        let _sh = if (pairp(ip) && al_truthy(&(xa_proper_list_p(ip))) && symbolp(head(ip)) && pairp(tail(ip))) {
            true
        } else {
            panic!("{}", concat("Impl error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" for ", concat(tydisp, " requires typed parameters")))))))
        };
        let _ty = if (xa_tr_ty_key(xa_tr_exp_ty(nth(1, ip), None, ctx)) == xa_tr_ty_key(want)) {
            true
        } else {
            panic!("{}", concat("Impl error: parameter ", concat(head(ip).to_string(), concat(" of method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" for ", concat(tydisp, concat(" must have type ", xa_tr_ty_show(want)))))))))))
        };
        xa_tr_chk_params(tail(ips), tail(tps), tp, tysym, mdisp, tdisp, tydisp, (i + 1), ctx)
    }
}

/// Generated name of one lowered impl method: the shared `__xat_impl_` contract for a concrete target, or the
/// `__xat_bimpl_` template name when `hps` names the type parameters of a parameterized impl.
pub fn xa_tr_method_sym(tlow: Val, tycomp: Val, mlow: Val, hps: Val) -> Val {
    string_to_symbol(if hps.is_none() {
        xa_tr_impl_name_c(tlow, tycomp, mlow)
    } else {
        xa_tr_bimpl_name(tlow, tycomp, mlow)
    })
}

/// Header of one lowered impl method: the bare helper name, or a constrained generic header over the type
/// parameters of a parameterized impl.
pub fn xa_tr_method_hdr(nm: Val, hps: Val) -> Val {
    if hps.is_none() {
        nm
    } else {
        cons(nm, hps)
    }
}

/// Lowers one impl method `def` to its mangled definition after checking it against the trait signature.
pub fn xa_tr_lower_method(d: Val, trec: Val, tlow: Val, tdisp: Val, tycomp: Val, tydisp: Val, tysym: Val, hps: Val, seen: Val, ctx: Val) -> Val {
    let _sh = if (pairp(d) &&
            symbolp(head(d)) &&
            al_truthy(&(xa_proper_list_p(d))) &&
            al_truthy(&(xa_str_in(string_downcase(head(d).to_string()), "def", "defun"))) &&
            pairp(tail(d)) &&
            symbolp(nth(1, d)) &&
            pairp(tail(tail(d)))) {
        true
    } else {
        panic!("{}", concat("Impl error: expected (def method ((x T) ...) -> R body) in impl of trait ", concat(tdisp, concat(" for ", tydisp))))
    };
    let mdisp = (nth(1, d)).to_string();
    let mlow0 = string_downcase(mdisp);
    let tp = nth(1, trec);
    let mrec = xa_tr_find_method(nth(2, trec), mlow0);
    let mlow = (if mrec.is_none() { mlow0 } else { nth(0, mrec) });
    let _known = if mrec.is_none() {
        panic!("{}", concat("Impl error: trait ", concat(tdisp, concat(" has no method ", mdisp))))
    } else {
        true
    };
    let _dup = if al_truthy(&(xa_sb_has_p(mlow, seen))) {
        panic!("{}", concat("Impl error: duplicate method ", concat(mdisp, concat(" in impl of trait ", concat(tdisp, concat(" for ", tydisp))))))
    } else {
        true
    };
    let ips = nth(2, d);
    let sig = xa_split_defun_sig(tail(tail(tail(d))));
    let hasret = nth(0, sig);
    let rawret = nth(1, sig);
    let hascap = nth(2, sig);
    let rawcap = nth(3, sig);
    let body = nth(4, sig);
    let _r = if al_truthy(&(hasret)) {
        true
    } else {
        panic!("{}", concat("Impl error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" for ", concat(tydisp, " must declare a return type")))))))
    };
    let _b = if pairp(body) {
        true
    } else {
        panic!("{}", concat("Impl error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" for ", concat(tydisp, " has no body")))))))
    };
    let _res = if al_truthy(&(xa_tr_params_bind_result_p(ips))) {
        panic!("{}", concat("Impl error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" for ", concat(tydisp, " may not name a parameter result (result names the return value in contracts)")))))))
    } else {
        true
    };
    let _p = xa_tr_chk_params(ips, nth(2, mrec), tp, tysym, mdisp, tdisp, tydisp, 0, ctx);
    let want = xa_tr_subst_tp(nth(3, mrec), tp, tysym);
    let _rt = if (xa_tr_ty_key(xa_tr_exp_ty(rawret, None, ctx)) == xa_tr_ty_key(want)) {
        true
    } else {
        panic!("{}", concat("Impl error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" for ", concat(tydisp, concat(" must return ", xa_tr_ty_show(want)))))))))
    };
    let _ef = if al_truthy(&(xa_tr_eff_same_p(xa_tr_norm_effs(hascap, rawcap), nth(4, mrec)))) {
        true
    } else {
        panic!("{}", concat("Impl error: method ", concat(mdisp, concat(" of trait ", concat(tdisp, concat(" for ", concat(tydisp, " declares effects that differ from the trait")))))))
    };
    let nm = xa_tr_method_sym(tlow, tycomp, mlow, hps);
    let tctr = xa_tr_carry_ctrs(xa_nth_safe(6, mrec), xa_tr_ctr_binds(nth(2, mrec), ips, None), None);
    let body2 = xa_append_fast(tctr, body);
    let tail_2 = (if al_truthy(&(hascap)) { cons(rawcap, body2) } else { body2 });
    cons(
        mlow,
        cons(sym("def"), cons(xa_tr_method_hdr(nm, hps), cons(ips, cons(sym("->"), cons(rawret, tail_2)))))
    )
}

/// Positional `let` bindings carrying a trait method's parameters onto one impl's: `(x n)` binds the trait's name
/// `x` to the impl parameter `n` in the same slot. Slots whose names agree, and `result`, need no binding.
pub fn xa_tr_ctr_binds(tps: Val, ips: Val, acc: Val) -> Val {
    if (pairp(tps).is_none() || pairp(ips).is_none()) {
        reverse(acc)
    } else {
        let tn = head(head(tps));
        let ip = head(ips);
        let in_ = (if (pairp(ip) && symbolp(head(ip)) && (!head(ip).is_none())) { head(ip) } else { None });
        xa_tr_ctr_binds(tail(tps), tail(ips), if (in_.is_none() || tn.is_none() || (tn == string_downcase(in_.to_string())) || (tn == "result")) {
            acc
        } else {
            cons(vec![string_to_symbol(tn), in_], acc)
        })
    }
}

/// Pushes the reversed prefix back onto a list tail, rebuilding a list in source order.
pub fn xa_tr_rev_onto(acc: Val, tail_2: Val) -> Val {
    if acc.is_none() {
        tail_2
    } else {
        xa_tr_rev_onto(tail(acc), cons(head(acc), tail_2))
    }
}

/// Wraps every predicate of one contract clause in the `let` of `binds`.
pub fn xa_tr_wrap_preds(ps: Val, binds: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        xa_tr_wrap_preds(tail(ps), binds, cons(vec![sym("let"), binds, head(ps)], acc))
    }
}

/// The `requires`/`ensures` clauses of a trait method carried onto one impl, in declaration order, every predicate
/// in scope of the trait's parameter names bound to the impl's: capture-free by construction (a local binder of the
/// contract shadows nothing it should not), the meaning alien-lean's capture-avoiding substitution gives the same
/// contract. They precede the impl's own contracts in its lowered body, so `--check-contracts` checks every impl
/// against the trait; a `decreases` clause only describes the trait and is skipped.
pub fn xa_tr_carry_ctrs(cs: Val, binds: Val, acc: Val) -> Val {
    if pairp(cs).is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_str_in(string_downcase(head(head(cs)).to_string()), "requires", "ensures"))) {
        xa_tr_carry_ctrs(tail(cs), binds, cons(
            if binds.is_none() {
                head(cs)
            } else {
                cons(head(head(cs)), xa_tr_wrap_preds(tail(head(cs)), binds, None))
            },
            acc
        ))
    } else {
        xa_tr_carry_ctrs(tail(cs), binds, acc)
    }
}

/// Lowers each method of one impl, returning `(lowered-defs . implemented-method-set)`.
pub fn xa_tr_lower_methods(ds: Val, trec: Val, tlow: Val, tdisp: Val, tycomp: Val, tydisp: Val, tysym: Val, hps: Val, seen: Val, acc: Val, ctx: Val) -> Val {
    if ds.is_none() {
        cons(reverse(acc), seen)
    } else {
        let r = xa_tr_lower_method(head(ds), trec, tlow, tdisp, tycomp, tydisp, tysym, hps, seen, ctx);
        xa_tr_lower_methods(tail(ds), trec, tlow, tdisp, tycomp, tydisp, tysym, hps, xa_avl_put(head(r), true, seen), cons(tail(r), acc), ctx)
    }
}

/// Typed parameters of an inherited default method at one impl's target type: the trait's own parameter names
/// keep their spelling, so the default body binds exactly the names it was written against.
pub fn xa_tr_default_params(ps: Val, tp: Val, tysym: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        xa_tr_default_params(tail(ps), tp, tysym, cons(vec![string_to_symbol(head(head(ps))), xa_tr_subst_tp(tail(head(ps)), tp, tysym)], acc))
    }
}

/// Substitutes the trait's type parameter `tp` with one impl's target type inside every type annotation of an
/// inherited default method body. Module flattening already qualified the body's member references when the
/// trait was declared inside `(module m ...)` (`xa-mod-rw-trait-method` rewrites a default entry exactly as an
/// impl method), so nothing here touches a call head, a binder name or quoted data: re-qualifying them here
/// renamed the `cmp` of `(let ((cmp ...)) ...)` into a module member and unbound the body's own local.
pub fn xa_tr_dm_subst(xs: Val, tp: Val, tysym: Val) -> Val {
    if pairp(xs).is_none() {
        xs
    } else {
        xa_tr_dm_list(xs, tp, tysym, None)
    }
}

/// Rewrites each element of a form's spine, preserving a dotted tail.
pub fn xa_tr_dm_list(xs: Val, tp: Val, tysym: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        xa_tr_rev_onto(acc, xs)
    } else {
        xa_tr_dm_list(tail(xs), tp, tysym, cons(xa_tr_dm_expr(head(xs), tp, tysym), acc))
    }
}

/// Rewrites one expression, descending into the binding forms that carry type annotations and stopping at
/// quoted data.
pub fn xa_tr_dm_expr(x: Val, tp: Val, tysym: Val) -> Val {
    if pairp(x).is_none() {
        x
    } else {
        let hn = (if symbolp(head(x)) { string_downcase(head(x).to_string()) } else { None });
        if hn.is_none() {
            xa_tr_dm_list(x, tp, tysym, None)
        } else if al_truthy(&(xa_str_in(hn, "quote", "quasiquote", "__xa_vec_lit"))) {
            x
        } else if (al_truthy(&(xa_str_in(hn, "let", "let*", "par-let"))) && pairp(tail(x)) && pairp(nth(1, x))) {
            cons(
                head(x),
                cons(xa_tr_dm_bnds(nth(1, x), tp, tysym, None), xa_tr_dm_list(tail(tail(x)), tp, tysym, None))
            )
        } else if ((hn == "lambda") && pairp(tail(x))) {
            xa_tr_dm_lambda(x, tp, tysym)
        } else if (al_truthy(&(xa_str_in(hn, "bind", "mv-let"))) && pairp(tail(x)) && pairp(tail(tail(x)))) {
            cons(
                head(x),
                cons(xa_tr_dm_binders(nth(1, x), tp, tysym, None), xa_tr_dm_list(tail(tail(x)), tp, tysym, None))
            )
        } else {
            xa_tr_dm_list(x, tp, tysym, None)
        }
    }
}

/// Rewrites one `let`/`let*`/`par-let` binding list: a typed `((x T) init)` binder substitutes `T` and every
/// initializer is rewritten, while the binder's own name is left exactly as written.
pub fn xa_tr_dm_bnds(bs: Val, tp: Val, tysym: Val, acc: Val) -> Val {
    if pairp(bs).is_none() {
        reverse(acc)
    } else {
        xa_tr_dm_bnds(tail(bs), tp, tysym, cons(xa_tr_dm_bnd(head(bs), tp, tysym), acc))
    }
}

/// Rewrites one binding entry's binder and initializer.
pub fn xa_tr_dm_bnd(b: Val, tp: Val, tysym: Val) -> Val {
    if pairp(b).is_none() {
        b
    } else {
        cons(xa_tr_dm_binder(head(b), tp, tysym), xa_tr_dm_list(tail(b), tp, tysym, None))
    }
}

/// Rewrites one binder: `(x T)` and `(x T pred)` substitute `T` (and rewrite the refinement predicate); a bare
/// `x` is a value name and is never substituted, so a local spelled like the type parameter keeps its name.
pub fn xa_tr_dm_binder(v: Val, tp: Val, tysym: Val) -> Val {
    if (pairp(v) && pairp(tail(v))) {
        cons(
            head(v),
            cons(xa_tr_subst_tp(nth(1, v), tp, tysym), xa_tr_dm_list(tail(tail(v)), tp, tysym, None))
        )
    } else {
        v
    }
}

/// Rewrites a typed binder list (`lambda` parameters, `bind` and `mv-let` binders).
pub fn xa_tr_dm_binders(ps: Val, tp: Val, tysym: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps).is_none() {
        xa_tr_rev_onto(acc, ps)
    } else {
        xa_tr_dm_binders(tail(ps), tp, tysym, cons(xa_tr_dm_binder(head(ps), tp, tysym), acc))
    }
}

/// Rewrites a nested `lambda`: its typed parameters, then its optional `-> R` return annotation and body.
pub fn xa_tr_dm_lambda(x: Val, tp: Val, tysym: Val) -> Val {
    cons(
        head(x),
        cons(xa_tr_dm_binders(nth(1, x), tp, tysym, None), xa_tr_dm_lam_rest(tail(tail(x)), tp, tysym))
    )
}

/// Rewrites a lambda's optional `-> R` return annotation and then everything after it.
pub fn xa_tr_dm_lam_rest(rest: Val, tp: Val, tysym: Val) -> Val {
    if (pairp(rest) && symbolp(head(rest)) && (head(rest).to_string() == "->") && pairp(tail(rest))) {
        cons(
            head(rest),
            cons(xa_tr_subst_tp(nth(1, rest), tp, tysym), xa_tr_dm_list(tail(tail(rest)), tp, tysym, None))
        )
    } else {
        xa_tr_dm_list(rest, tp, tysym, None)
    }
}

/// Capability clause of an inherited default method, or nil when the trait declares it pure: the clause a `def`
/// takes, which names no capability at all for a pure method.
pub fn xa_tr_default_caps(effs: Val) -> Val {
    if effs.is_none() {
        None
    } else if tail(effs).is_none() {
        string_to_symbol(head(effs))
    } else {
        xa_tr_syms(effs, None)
    }
}

/// Builds the lowered definition one impl inherits for a defaulted trait method it omits: the trait's own
/// parameter names, signature, contracts and body at the impl's target type, under the impl helper name of the
/// shared naming contract. Every parameter is concrete there, so Pass B resolves the sibling and supertrait
/// method calls of the body to the target's own impls and the inherited method dispatches no more than a
/// written one. The trait's `requires`/`ensures`/`decreases` clauses travel with the body, exactly as
/// `xa-tr-lower-method` carries them onto a written impl method, and the trait's type parameter is substituted
/// through every type annotation the body declares.
pub fn xa_tr_default_def(mrec: Val, tlow: Val, tp: Val, tycomp: Val, tysym: Val, hps: Val, ctx: Val) -> Val {
    let nm = xa_tr_method_sym(tlow, tycomp, nth(0, mrec), hps);
    let ps = xa_tr_default_params(nth(2, mrec), tp, tysym, None);
    let ret = xa_tr_subst_tp(nth(3, mrec), tp, tysym);
    let cap = xa_tr_default_caps(nth(4, mrec));
    let ctrs = xa_tr_dm_subst(xa_tr_carry_ctrs(xa_nth_safe(6, mrec), None, None), tp, tysym);
    let body = xa_tr_dm_subst(nth(7, mrec), tp, tysym);
    let body2 = xa_append_fast(ctrs, body);
    let tail_2 = (if cap.is_none() { body2 } else { cons(cap, body2) });
    cons(sym("def"), cons(xa_tr_method_hdr(nm, hps), cons(ps, cons(sym("->"), cons(ret, tail_2)))))
}

/// Fails closed when an impl leaves a required trait method unimplemented, and generates the inherited
/// definition of every defaulted method it omits.
pub fn xa_tr_inherit_methods(recs: Val, seen: Val, tlow: Val, tp: Val, tdisp: Val, tycomp: Val, tydisp: Val, tysym: Val, hps: Val, ctx: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_sb_has_p(nth(0, head(recs)), seen))) {
        xa_tr_inherit_methods(tail(recs), seen, tlow, tp, tdisp, tycomp, tydisp, tysym, hps, ctx, acc)
    } else if (xa_nth_safe(7, head(recs))).is_none() {
        panic!("{}", concat("Impl error: impl of trait ", concat(tdisp, concat(" for ", concat(tydisp, concat(" is missing method ", nth(1, head(recs))))))));
    } else {
        xa_tr_inherit_methods(tail(recs), seen, tlow, tp, tdisp, tycomp, tydisp, tysym, hps, ctx, cons(xa_tr_default_def(head(recs), tlow, tp, tycomp, tysym, hps, ctx), acc))
    }
}

/// Fail-closed backstop for the naming contract: rejects two distinct `(trait, type, method)` triples that would
/// generate one `__xat_impl_` name. The z-encoding of `xa-tr-zenc` is injective, so `(impl (Ord A-B) ...)` and
/// `(impl (Ord A_B) ...)` lower to `__xat_impl_ord_az2db_cmp` and `__xat_impl_ord_az5fb_cmp` and this never fires;
/// it keeps a later generated `def` from silently answering both dispatch sites should the encoding ever regress.
pub fn xa_tr_chk_impl_name_uniq(mangled: Val, owner: Val, ctx: Val) -> Val {
    let prev = xa_avl_get(concat("mn:", mangled), ctx);
    if (prev.is_none() || (tail(prev) == owner)) {
        xa_avl_put(concat("mn:", mangled), owner, ctx)
    } else {
        panic!("{}", concat("Impl error: trait impl methods ", concat(tail(prev), concat(" and ", concat(owner, concat(" both generate ", concat(mangled, "; rename one so the generated names stay distinct")))))));
    }
}

/// Binds each of a trait's methods for one impl target to its generated helper name, checking first that no
/// other impl method already claims that name.
pub fn xa_tr_reg_impl_methods(recs: Val, tlow: Val, tyident: Val, tycomp: Val, ctx: Val) -> Val {
    if recs.is_none() {
        ctx
    } else {
        let m = nth(0, head(recs));
        let owner = concat(tlow, concat("|", concat(tyident, concat("|", m))));
        let mangled = xa_tr_impl_name_c(tlow, tycomp, m);
        let ctx1 = xa_tr_chk_impl_name_uniq(mangled, owner, ctx);
        xa_tr_reg_impl_methods(tail(recs), tlow, tyident, tycomp, xa_avl_put(concat("im:", owner), mangled, ctx1))
    }
}

/// Records one impl of the program for the supertrait check that runs once the whole top level is lowered.
pub fn xa_tr_note_impl(tlow: Val, tdisp: Val, tysym: Val, tydisp: Val, pat: Val, ctx: Val) -> Val {
    xa_avl_put(" ?impls", cons(vec![tlow, tdisp, tysym, tydisp, pat], xa_tr_impl_notes(ctx)), ctx)
}

/// The impl records noted so far, in reverse declaration order.
pub fn xa_tr_impl_notes(ctx: Val) -> Val {
    let h = xa_avl_get(" ?impls", ctx);
    if h.is_none() {
        None
    } else {
        tail(h)
    }
}

/// Validates one `(impl (Trait Type) (def method ...) ...)` and returns `(lowered-defs . ctx)`. The target is a
/// named type: a structured one such as `(list i64)` is implemented through a parameterized impl of its
/// constructor (`xa-tr-lower-pimpl`), which keeps one impl per trait and constructor and so keeps coherence
/// decidable without an overlap search.
pub fn xa_tr_lower_impl(f: Val, ctx: Val) -> Val {
    let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
    let _sh = if (al_truthy(&(xa_proper_list_p(f))) &&
            pairp(hdr) &&
            al_truthy(&(xa_proper_list_p(hdr))) &&
            symbolp(head(hdr)) &&
            pairp(tail(hdr)) &&
            tail(tail(hdr)).is_none()) {
        true
    } else {
        panic!("{}", "Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
    };
    let tdisp = head(hdr).to_string();
    let tlow = string_downcase(tdisp);
    let trhit = xa_avl_get(concat("t:", tlow), ctx);
    let _tk = (if trhit.is_none() { panic!("{}", concat("Impl error: unknown trait ", tdisp)) } else { true });
    let trec = tail(trhit);
    let tysym = nth(1, hdr);
    let tydisp = xa_tr_ty_show(tysym);
    let tylow = xa_tr_tyname(tysym);
    let tyhit = (if tylow.is_none() { None } else { xa_avl_get(concat("ty:", tylow), ctx) });
    let _tyk = if ((al_truthy(&(tylow)) && al_truthy(&(xa_tr_prim_type_p(tylow)))) || (!tyhit.is_none())) {
        true
    } else {
        panic!("{}", concat("Impl error: invalid target type ", concat(tydisp, concat(" for trait ", concat(tdisp, "; a structured target is implemented by (impl ((a Trait) ...) (Trait (C a ...)) ...)")))))
    };
    let tycomp = xa_tr_zenc(tylow);
    let ikey = concat("i:", concat(tlow, concat("|", tylow)));
    let _dup = if al_truthy(&(xa_sb_has_p(ikey, ctx))) {
        panic!("{}", concat("Impl error: duplicate impl of trait ", concat(tdisp, concat(" for ", tydisp))))
    } else {
        true
    };
    let ds = tail(tail(f));
    let _d0 = if pairp(ds) {
        true
    } else {
        panic!("{}", concat("Impl error: impl of trait ", concat(tdisp, concat(" for ", concat(tydisp, " has no methods")))))
    };
    let lr = xa_tr_lower_methods(ds, trec, tlow, tdisp, tycomp, tydisp, tysym, None, None, None, ctx);
    let inh = xa_tr_inherit_methods(nth(2, trec), tail(lr), tlow, nth(1, trec), tdisp, tycomp, tydisp, tysym, None, ctx, None);
    let ctx1 = xa_avl_put(ikey, tydisp, ctx);
    cons(
        xa_append_fast(head(lr), inh),
        xa_tr_reg_impl_methods(nth(2, trec), tlow, tylow, tycomp, xa_tr_note_impl(tlow, tdisp, tysym, tydisp, None, xa_tr_note_inherited(inh, xa_tr_name_mod(tlow), ctx1)))
    )
}

/// Tests whether an `(impl ...)` form is parameterized: its second element is the trait application and its
/// first the type-parameter list, where a concrete impl already holds a method definition.
pub fn xa_tr_pimpl_form_p(f: Val) -> Val {
    (
        pairp(tail(f)) &&
        (
            pairp(tail(tail(f))) &&
            (
                pairp(nth(1, f)) &&
                (
                    pairp(nth(2, f)) &&
                    (
                        symbolp(head(nth(2, f))) &&
                        (
                            (!(head(nth(2, f))).is_none()) &&
                            (xa_str_in(string_downcase((head(nth(2, f))).to_string()), "def", "defun")).is_none()
                        )
                    )
                )
            )
        )
    )
}

/// Parses the type-parameter list of a parameterized impl into `((name Trait ...) ...)` in declaration order,
/// accepting a bare `a` for an unconstrained parameter and `(a Ord ...)` for a constrained one.
pub fn xa_tr_pimpl_tps(xs: Val, disp: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        panic!("{}", concat("Impl error: malformed type parameter list of impl of trait ", disp));
    } else {
        let p = head(xs);
        let s = (if (symbolp(p) && (!p.is_none())) { p } else { (if (pairp(p) && al_truthy(&(xa_proper_list_p(p))) && symbolp(head(p)) && (!head(p).is_none())) { head(p) } else { panic!("{}", concat("Impl error: malformed type parameter list of impl of trait ", disp)) }) });
        let nm = string_downcase(s.to_string());
        let _v = if (al_truthy(&(xa_prim_type_name_p(nm))) ||
                al_truthy(&(xa_sym_bang_p(s))) ||
                (string_find(s.to_string(), "/", 0) >= 0) ||
                al_truthy(&(xa_sb_has_p(nm, seen)))) {
            panic!("{}", concat("Impl error: invalid type parameter ", concat(s.to_string(), concat(" of impl of trait ", disp))))
        } else {
            true
        };
        let ts = if pairp(p) {
            xa_tr_cnames(tail(p), concat("impl of trait ", disp), s.to_string(), None)
        } else {
            None
        };
        xa_tr_pimpl_tps(tail(xs), disp, xa_avl_put(nm, true, seen), cons(cons(nm, ts), acc))
    }
}

/// Header type parameters of the templates one parameterized impl lowers to, mirroring its own declaration.
pub fn xa_tr_pimpl_hps(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        let p = head(tps);
        xa_tr_pimpl_hps(tail(tps), cons(
            if tail(p).is_none() {
                string_to_symbol(head(p))
            } else {
                cons(string_to_symbol(head(p)), xa_tr_syms(tail(p), None))
            },
            acc
        ))
    }
}

/// Lowercase names of the target arguments of a parameterized impl `(C a b)`, or nil when any argument is not a
/// distinct type parameter the impl declares: a blanket impl abstracts over its whole target, never over part.
pub fn xa_tr_targ_names(xs: Val, tps: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs).is_none() {
        None
    } else if (symbolp(head(xs)) && (!head(xs).is_none())).is_none() {
        None
    } else {
        let nm = string_downcase(head(xs).to_string());
        if ((xa_tr_cp_member_p(nm, tps)).is_none() || al_truthy(&(xa_sb_has_p(nm, seen)))) {
            None
        } else {
            xa_tr_targ_names(tail(xs), tps, xa_avl_put(nm, true, seen), cons(nm, acc))
        }
    }
}

/// Validates every constraint of a parameterized impl's type parameters against the declared traits.
pub fn xa_tr_chk_pimpl_tps(tps: Val, disp: Val, ctx: Val) -> Val {
    if tps.is_none() {
        true
    } else {
        let _c = xa_tr_chk_traits(tail(head(tps)), head(head(tps)), concat("impl of trait ", disp), ctx);
        xa_tr_chk_pimpl_tps(tail(tps), disp, ctx)
    }
}

/// Validates one `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` and returns
/// `(method-templates . ctx)`. Coherence is enforced here: one parameterized impl per trait and constructor,
/// and never alongside a concrete impl of the same trait for a target of that constructor.
pub fn xa_tr_lower_pimpl(f: Val, ctx: Val) -> Val {
    let tpsraw = nth(1, f);
    let hdr = nth(2, f);
    let _sh = if (al_truthy(&(xa_proper_list_p(f))) &&
            al_truthy(&(xa_proper_list_p(hdr))) &&
            symbolp(head(hdr)) &&
            pairp(tail(hdr)) &&
            tail(tail(hdr)).is_none()) {
        true
    } else {
        panic!("{}", "Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)")
    };
    let tdisp = head(hdr).to_string();
    let tlow = string_downcase(tdisp);
    let trhit = xa_avl_get(concat("t:", tlow), ctx);
    let _tk = (if trhit.is_none() { panic!("{}", concat("Impl error: unknown trait ", tdisp)) } else { true });
    let trec = tail(trhit);
    let tps = xa_tr_pimpl_tps(tpsraw, tdisp, None, None);
    let _ct = xa_tr_chk_pimpl_tps(tps, tdisp, ctx);
    let tysym = nth(1, hdr);
    let tydisp = xa_tr_ty_show(tysym);
    let _tc = if (pairp(tysym) &&
            al_truthy(&(xa_proper_list_p(tysym))) &&
            symbolp(head(tysym)) &&
            (!head(tysym).is_none()) &&
            pairp(tail(tysym))) {
        true
    } else {
        panic!("{}", concat("Impl error: invalid target type ", concat(tydisp, concat(" for trait ", tdisp))))
    };
    let chead = string_downcase(head(tysym).to_string());
    let targs = xa_tr_targ_names(tail(tysym), tps, None, None);
    let _ta = if (al_truthy(&(targs)) && (xa_list_len(targs) == xa_list_len(tps))) {
        true
    } else {
        panic!("{}", concat("Impl error: target ", concat(tydisp, concat(" of trait ", concat(tdisp, " must apply its constructor to each declared type parameter exactly once")))))
    };
    let _ca = xa_tr_chk_ctor(chead, xa_list_len(targs), tdisp, tydisp, ctx);
    let pkey = concat("p:", concat(tlow, concat("|", chead)));
    let _dup = if al_truthy(&(xa_sb_has_p(pkey, ctx))) {
        panic!("{}", concat("Impl error: overlapping impls of trait ", concat(tdisp, concat(" for ", concat(tydisp, " and for an earlier target of the same constructor")))))
    } else {
        true
    };
    let hps = xa_tr_pimpl_hps(tps, None);
    let hcomp = xa_tr_zenc(chead);
    let ds = tail(tail(tail(f)));
    let _d0 = if pairp(ds) {
        true
    } else {
        panic!("{}", concat("Impl error: impl of trait ", concat(tdisp, concat(" for ", concat(tydisp, " has no methods")))))
    };
    let lr = xa_tr_lower_methods(ds, trec, tlow, tdisp, hcomp, tydisp, tysym, hps, None, None, ctx);
    let inh = xa_tr_inherit_methods(nth(2, trec), tail(lr), tlow, nth(1, trec), tdisp, hcomp, tydisp, tysym, hps, ctx, None);
    let ctx1 = xa_avl_put(pkey, vec![tps, targs, tysym, tydisp], ctx);
    cons(
        xa_append_fast(head(lr), inh),
        xa_tr_note_impl(tlow, tdisp, tysym, tydisp, tps, xa_tr_note_inherited(inh, xa_tr_name_mod(tlow), ctx1))
    )
}

/// Tests whether any header parameter carries a `(a Trait ...)` constraint list.
pub fn xa_tr_cparam_list_p(ps: Val) -> Val {
    if ps.is_none() {
        None
    } else if pairp(ps).is_none() {
        None
    } else if pairp(head(ps)) {
        true
    } else {
        xa_tr_cparam_list_p(tail(ps))
    }
}

/// Tests whether a `def` header declares at least one trait-constrained type parameter.
pub fn xa_tr_cparam_hdr_p(hdr: Val) -> Val {
    if (pairp(hdr) && al_truthy(&(xa_proper_list_p(hdr)))) {
        xa_tr_cparam_list_p(tail(hdr))
    } else {
        None
    }
}

/// Lowercase name a `def`/`def-`/`defun`/`defun-local` header declares, or nil for a malformed header; both the
/// plain `(def f ...)` and the generic `(def (f a) ...)` spellings are accepted without validating them yet.
pub fn xa_tr_def_name(f: Val) -> Val {
    let nm = xa_def_hdr_name(nth(1, f));
    if (nm.is_none() || symbolp(nm).is_none()) {
        None
    } else {
        string_downcase(nm.to_string())
    }
}

/// Tests whether a name intrudes on the `__xat_` namespace the trait lowering owns (impl helpers
/// `__xat_impl_<trait>_<type>_<method>`, specializations `<fn>__xat_<type>...` and template checks).
pub fn xa_tr_reserved_name_p(nm: Val) -> Val {
    if nm.is_none() {
        None
    } else {
        (string_find(nm, "__xat_", 0) >= 0)
    }
}

/// Lowercase names of the fields of a struct or of one ADT variant (`f` or `(f T)` entries): every generated
/// accessor and updater name is derived from one of them.
pub fn xa_tr_field_names(fields: Val, acc: Val) -> Val {
    if pairp(fields).is_none() {
        acc
    } else {
        let fl = head(fields);
        let nm = (if (symbolp(fl) && (!fl.is_none())) { string_downcase(fl.to_string()) } else { (if (pairp(fl) && symbolp(head(fl)) && (!head(fl).is_none())) { string_downcase(head(fl).to_string()) } else { None }) });
        xa_tr_field_names(tail(fields), (if nm.is_none() { acc } else { cons(nm, acc) }))
    }
}

/// Lowercase names the variants of one `data` declaration bind: each constructor and its field names.
pub fn xa_tr_variant_names(vars: Val, acc: Val) -> Val {
    if pairp(vars).is_none() {
        acc
    } else {
        let v = head(vars);
        xa_tr_variant_names(tail(vars), (if (symbolp(v) && (!v.is_none())) { cons(string_downcase(v.to_string()), acc) } else { (if (pairp(v) && symbolp(head(v)) && (!head(v).is_none())) { xa_tr_field_names(tail(v), cons(string_downcase(head(v).to_string()), acc)) } else { acc }) }))
    }
}

/// Lowercase names of the methods a trait declaration introduces as global call names, a default method's own
/// name included (its entry is headed by the `def` keyword, not by the method name).
pub fn xa_tr_method_names(ms: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        acc
    } else {
        xa_tr_method_names(tail(ms), xa_tr_cons_method_name(head(ms), acc))
    }
}

/// Name one trait body entry binds as a global call name, or the accumulator unchanged for an entry that binds
/// none (the `:super` keyword and the supertrait clauses that follow it).
pub fn xa_tr_cons_method_name(m: Val, acc: Val) -> Val {
    if al_truthy(&(xa_tr_dmethod_p(m))) {
        cons(string_downcase((nth(1, m)).to_string()), acc)
    } else if (pairp(m) && symbolp(head(m)) && (!head(m).is_none())) {
        cons(string_downcase(head(m).to_string()), acc)
    } else {
        acc
    }
}

/// Lowercase names one top-level form binds: a definition, macro, FFI import or `defvar` name, a struct or ADT
/// with its fields, variants and variant fields, a type alias, or a trait with its methods. A form left wrapped
/// by module flattening is read through its `__xa_mod_top` wrapper. Every name a generated helper (`make-`, `-p`,
/// accessor, updater, constructor) can be derived from is included.
pub fn xa_tr_binder_names(f: Val) -> Val {
    if (pairp(f) && (symbolp(head(f)) && pairp(tail(f)))).is_none() {
        None
    } else {
        let hn = string_downcase(head(f).to_string());
        let disp = xa_tr_hdr_disp(nth(1, f));
        if (hn == "__xa_mod_top") {
            if pairp(tail(tail(f))) {
                xa_tr_binder_names(nth(2, f))
            } else {
                None
            }
        } else if al_truthy(&(xa_str_in(hn, "def", "def-", "defun", "defun-local"))) {
            let nm = xa_tr_def_name(f);
            if nm.is_none() {
                None
            } else {
                vec![nm]
            }
        } else if al_truthy(&(xa_str_in(hn, "defmacro", "extern-c", "defvar"))) {
            if (symbolp(nth(1, f)) && (!(nth(1, f)).is_none())) {
                vec![string_downcase((nth(1, f)).to_string())]
            } else {
                None
            }
        } else if disp.is_none() {
            None
        } else if al_truthy(&(xa_str_in(hn, "struct", "defstruct"))) {
            xa_tr_field_names(tail(tail(f)), vec![string_downcase(disp)])
        } else if (hn == "data") {
            xa_tr_variant_names(tail(tail(f)), vec![string_downcase(disp)])
        } else if (hn == "type") {
            vec![string_downcase(disp)]
        } else if (hn == "trait") {
            xa_tr_method_names(tail(tail(f)), vec![string_downcase(disp)])
        } else {
            None
        }
    }
}

/// First name of a list that intrudes on the reserved `__xat_` namespace, or nil.
pub fn xa_tr_first_reserved(nms: Val) -> Val {
    if nms.is_none() {
        None
    } else if al_truthy(&(xa_tr_reserved_name_p(head(nms)))) {
        head(nms)
    } else {
        xa_tr_first_reserved(tail(nms))
    }
}

/// Fails closed before the trait passes lower anything when user source binds a `__xat_` name at the top level:
/// a definition, an ADT constructor or field, a struct, macro, FFI import or alias so named would otherwise
/// silently take the place of a generated impl helper or specialization. Only binders are rejected, so a program
/// may still call a generated name by the shared naming contract.
pub fn xa_tr_chk_reserved(forms: Val) -> Val {
    if forms.is_none() {
        true
    } else {
        let bad = xa_tr_first_reserved(xa_tr_binder_names(head(forms)));
        if bad.is_none() {
            xa_tr_chk_reserved(tail(forms))
        } else {
            panic!("{}", concat("Trait error: forbidden internal compiler name ", concat(bad, ": the __xat_ prefix is reserved for trait lowering")));
        }
    }
}

/// Detects forms the compiler itself prepared: the embedded stdlib region `(__xa_std_begin)` is only added by
/// `xa-prep-std-forms` after a full expansion, and user source can never spell an `__xa_` form. The sandbox and
/// JIT front ends re-scan their own expansion through `xa-scan-top-loop`, so this marks a second run in which
/// every `__xat_` definition is a helper the first run generated.
pub fn xa_tr_prepared_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) && (head(head(forms)) == sym("__xa_std_begin"))) {
        true
    } else {
        xa_tr_prepared_p(tail(forms))
    }
}

/// Scans the top level for trait syntax, constrained generic headers, or a binder taking a reserved name.
pub fn xa_tr_needs_loop(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "trait") || (hn == "impl")) {
                true
            } else if (al_truthy(&(xa_str_in(hn, "def", "def-", "defun", "defun-local"))) &&
                al_truthy(&(xa_tr_cparam_hdr_p(nth(1, f))))) {
                true
            } else if (!xa_tr_first_reserved(xa_tr_binder_names(f)).is_none()) {
                true
            } else {
                xa_tr_needs_loop(tail(forms))
            }
        } else {
            xa_tr_needs_loop(tail(forms))
        }
    }
}

/// Whole-program gate: both trait passes are skipped unless the program uses the feature at all. A binder taking
/// a reserved `__xat_` name counts, so Pass A reaches it and rejects it even in a trait-free program. Forms the
/// compiler already expanded (`xa-tr-prepared-p`) never need the passes again: re-running Pass A there would
/// reject the impl helpers and specializations the first run generated, so the passes are idempotent.
pub fn xa_tr_needs_p(forms: Val) -> Val {
    if al_truthy(&(xa_tr_prepared_p(forms))) {
        None
    } else {
        xa_tr_needs_loop(forms)
    }
}

/// Separate-compilation gate: a unit with no trait syntax of its own still needs both passes when a sibling's
/// XIF1 preamble carries trait or impl metadata, which is the only way its trait-method calls resolve.
pub fn xa_tr_ifm_needs_p(ifm: Val) -> Val {
    if ifm.is_none() {
        None
    } else {
        let f = head(ifm);
        if (pairp(f) &&
            symbolp(head(f)) &&
            al_truthy(&(xa_str_in(string_downcase(head(f).to_string()), "__xa_trait_meta", "__xa_impl_meta")))) {
            true
        } else {
            xa_tr_ifm_needs_p(tail(ifm))
        }
    }
}

/// Module a surface `(impl ...)` block was written in: the prefix module flattening gave its method definitions,
/// or nil for an impl written at the top level. The lowered helpers of a module's impl keep that module's
/// privacy, so its methods may call the module's own private helpers exactly as its functions do.
pub fn xa_tr_impl_owner(f: Val) -> Val {
    xa_tr_impl_owner_loop(tail(f))
}

/// First module prefix a method definition inside an impl block carries, skipping the header forms that
/// precede it (a parameterized impl writes its type parameters and target before the first `def`).
pub fn xa_tr_impl_owner_loop(xs: Val) -> Val {
    if pairp(xs).is_none() {
        None
    } else if (pairp(head(xs)) &&
        symbolp(head(head(xs))) &&
        (!head(head(xs)).is_none()) &&
        al_truthy(&(xa_str_in(string_downcase(head(head(xs)).to_string()), "def", "defun"))) &&
        pairp(tail(head(xs))) &&
        symbolp(nth(1, head(xs))) &&
        (!(nth(1, head(xs))).is_none())) {
        xa_tr_name_mod(string_downcase((nth(1, head(xs))).to_string()))
    } else {
        xa_tr_impl_owner_loop(tail(xs))
    }
}

/// Records the module that wrote one impl against each helper its methods lowered to, under the `io:` keys
/// `xa-tr-own-privs` reads back. The helpers carry the shared global naming contract, so their own names cannot
/// say which module's private helpers their bodies may call.
pub fn xa_tr_note_owners(ds: Val, owner: Val, ctx: Val) -> Val {
    if ds.is_none() {
        ctx
    } else {
        let nm = xa_tr_def_name(head(ds));
        xa_tr_note_owners(tail(ds), owner, if (nm.is_none() || al_truthy(&(xa_sb_has_p(concat("io:", nm), ctx)))) {
            ctx
        } else {
            xa_avl_put(concat("io:", nm), owner, ctx)
        })
    }
}

/// Records the trait's own module as the owner of every default method body an impl inherits. That body is the
/// trait declaration's code, copied verbatim from inside `(module m ...)`, so it keeps the privacy of the
/// module that wrote it and may call that module's `def-` helpers even when the impl itself is written outside
/// `m`. A written impl method records the module that wrote the impl instead, which `xa-tr-lower-loop` does
/// afterwards and which never overwrites an owner recorded here.
pub fn xa_tr_note_inherited(ds: Val, tmod: Val, ctx: Val) -> Val {
    if tmod.is_none() {
        ctx
    } else {
        xa_tr_note_owners(ds, tmod, ctx)
    }
}

/// Rewrites the program, dropping trait declarations and replacing each impl with its lowered methods.
pub fn xa_tr_lower_loop(forms: Val, ctx: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(reverse(acc), ctx)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "trait") {
                xa_tr_lower_loop(tail(forms), ctx, acc)
            } else if (hn == "impl") {
                let r = if al_truthy(&(xa_tr_pimpl_form_p(f))) {
                    xa_tr_lower_pimpl(f, ctx)
                } else {
                    xa_tr_lower_impl(f, ctx)
                };
                let own = xa_tr_impl_owner(f);
                let ctx1 = (if own.is_none() { tail(r) } else { xa_tr_note_owners(head(r), own, tail(r)) });
                xa_tr_lower_loop(tail(forms), ctx1, xa_append_fast(reverse(head(r)), acc))
            } else {
                xa_tr_lower_loop(tail(forms), ctx, cons(f, acc))
            }
        } else {
            xa_tr_lower_loop(tail(forms), ctx, cons(f, acc))
        }
    }
}

/// Tests whether a type implements a trait through a registered impl of its exact shape, or through the
/// parameterized impl of its constructor: the structural coherence question a supertrait obligation asks.
pub fn xa_tr_has_any_impl_p(tlow: Val, ty: Val, ctx: Val) -> Val {
    let ident = xa_tr_ty_ident(ty);
    let head_2 = xa_tr_ty_head(ty);
    al_or(
        if al_truthy(&(ident)) {
            xa_sb_has_p(concat("i:", concat(tlow, concat("|", ident))), ctx)
        } else {
            None
        },
        || if pairp(ty) {
            if al_truthy(&(head_2)) {
                xa_sb_has_p(concat("p:", concat(tlow, concat("|", head_2))), ctx)
            } else {
                None
            }
        } else {
            None
        }
    )
}

/// Fails closed when one impl's target type implements the trait but not every supertrait the trait requires.
pub fn xa_tr_chk_super_list(ss: Val, rec: Val, ctx: Val) -> Val {
    if ss.is_none() {
        true
    } else if al_truthy(&(xa_tr_super_ok_p(head(ss), rec, ctx))) {
        xa_tr_chk_super_list(tail(ss), rec, ctx)
    } else {
        panic!("{}", concat("Impl error: type ", concat(nth(3, rec), concat(" must implement supertrait ", concat(xa_tr_trait_disp(head(ss), ctx), concat(" required by ", nth(1, rec)))))));
    }
}

/// Tests one supertrait obligation of one impl. A concrete impl asks only whether its target implements the
/// supertrait; a parameterized impl is held to the same obligation structurally, over its whole constructor.
pub fn xa_tr_super_ok_p(slow: Val, rec: Val, ctx: Val) -> Val {
    let ty = nth(2, rec);
    let cps = xa_nth_safe(4, rec);
    if cps.is_none() {
        xa_tr_has_any_impl_p(slow, ty, ctx)
    } else {
        xa_tr_psuper_ok_p(slow, ty, cps, ctx)
    }
}

/// Tests the supertrait obligation of a parameterized impl `(impl ((a Bounds) ...) (Trait (C a ...)) ...)`.
/// A concrete impl of the exact target satisfies it; otherwise the supertrait needs a parameterized impl of
/// the same constructor whose own element constraints this impl's bounds already entail. That is what rejects
/// `(impl (a) (Ord (list a)) ...)` beside `(impl ((a Eq)) (Eq (list a)) ...)`: the unconstrained `a` cannot
/// promise the `Eq a` the supertrait's impl demands, so no `Eq (list a)` exists for every `a`.
pub fn xa_tr_psuper_ok_p(slow: Val, ty: Val, cps: Val, ctx: Val) -> Val {
    let ident = xa_tr_ty_ident(ty);
    let head_2 = (if (pairp(ty) && al_truthy(&(xa_proper_list_p(ty)))) { xa_tr_ty_head(ty) } else { None });
    let hit = if head_2.is_none() {
        None
    } else {
        xa_avl_get(concat("p:", concat(slow, concat("|", head_2))), ctx)
    };
    if (al_truthy(&(ident)) &&
        al_truthy(&(xa_sb_has_p(concat("i:", concat(slow, concat("|", ident))), ctx)))) {
        true
    } else if hit.is_none() {
        None
    } else {
        xa_tr_entail_args(nth(0, tail(hit)), tail(ty), cps, ctx)
    }
}

/// Tests that every element constraint the supertrait's parameterized impl places on its type argument in one
/// position is already carried by the bound this impl declares on the parameter in that position.
pub fn xa_tr_entail_args(stps: Val, targs: Val, cps: Val, ctx: Val) -> Val {
    if stps.is_none() {
        true
    } else if pairp(targs).is_none() {
        None
    } else if al_truthy(&(xa_tr_entail_one(tail(head(stps)), head(targs), cps, ctx))) {
        xa_tr_entail_args(tail(stps), tail(targs), cps, ctx)
    } else {
        None
    }
}

/// Tests that the bounds this impl declares on one of its type parameters cover every trait `need` lists, the
/// supertrait closure of those bounds included.
pub fn xa_tr_entail_one(need: Val, a: Val, cps: Val, ctx: Val) -> Val {
    let nm = (if (symbolp(a) && (!a.is_none())) { string_downcase(a.to_string()) } else { None });
    let hit = (if nm.is_none() { None } else { xa_tr_cp_assoc(nm, cps) });
    let have = (if hit.is_none() { None } else { xa_tr_low_list(xa_tr_close_bounds(tail(hit), ctx), None) });
    xa_tr_traits_cover_p(xa_tr_low_list(need, None), have)
}

/// The `(name . bounds)` entry one type parameter has in a constraint list, or nil when it is not there.
pub fn xa_tr_cp_assoc(nm: Val, cps: Val) -> Val {
    if cps.is_none() {
        None
    } else if (nm == head(head(cps))) {
        head(cps)
    } else {
        xa_tr_cp_assoc(nm, tail(cps))
    }
}

/// Tests that every lowercase trait name of `need` occurs in `have`.
pub fn xa_tr_traits_cover_p(need: Val, have: Val) -> Val {
    if need.is_none() {
        true
    } else if al_truthy(&(xa_tr_eff_member_p(head(need), have))) {
        xa_tr_traits_cover_p(tail(need), have)
    } else {
        None
    }
}

/// Checks the supertrait obligation of every impl the unit lowered, concrete and parameterized alike. It runs
/// once the whole top level is lowered, so an `(impl (Eq T) ...)` may be written after the `(impl (Ord T) ...)`
/// whose supertrait it satisfies, and a parameterized target is satisfied by a parameterized supertrait impl of
/// the same constructor.
pub fn xa_tr_chk_supers(notes: Val, ctx: Val) -> Val {
    if notes.is_none() {
        true
    } else {
        let _c = xa_tr_chk_super_list(xa_tr_all_supers(nth(0, head(notes)), ctx), head(notes), ctx);
        xa_tr_chk_supers(tail(notes), ctx)
    }
}

/// Pass A entry point: `(forms . ctx)` with traits validated, impls lowered and declarations removed.
pub fn xa_tr_pass_a(forms: Val, seedctx: Val) -> Val {
    let _rsv = xa_tr_chk_reserved(forms);
    let ctx0 = xa_tr_alias_env(forms, seedctx);
    let r = xa_tr_lower_loop(forms, xa_tr_collect_traits(forms, xa_tr_collect_types(forms, ctx0)), None);
    let _sup = xa_tr_chk_supers(xa_tr_impl_notes(tail(r)), tail(r));
    r
}

/// Renders one trait method as its metadata tuple `(<method> ((<param> <type>) ...) <ret> (<effect> ...))`, with a
/// fifth `((requires ...) (ensures ...) ...)` slot when the method declares contracts, so an impl in a sibling
/// unit carries the trait's contracts exactly as an impl in the declaring unit does.
pub fn xa_tr_meta_methods(recs: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        let r = head(recs);
        let ctrs = xa_nth_safe(6, r);
        let base = vec![nth(1, r), xa_tr_meta_params(nth(2, r), None), nth(3, r), nth(4, r)];
        xa_tr_meta_methods(tail(recs), cons((if ctrs.is_none() { base } else { xa_append_fast(base, vec![ctrs]) }), acc))
    }
}

/// Renders a trait method's parameters as `(<name> <type>)` lists, the one shape the XIF1 line protocol, the
/// linker's validator and `xa-tr-seed-params` all agree on (the trait table's own `(name . type)` pairs never
/// cross a unit boundary).
pub fn xa_tr_meta_params(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        xa_tr_meta_params(tail(ps), cons(vec![head(head(ps)), tail(head(ps))], acc))
    }
}

/// Rebuilds the `(name . type)` parameter pairs of a seeded trait method from its metadata tuple.
pub fn xa_tr_seed_params(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        xa_tr_seed_params(tail(ps), cons(cons(nth(0, head(ps)), nth(1, head(ps))), acc))
    }
}

/// Metadata record of one trait the unit declares itself, read back from the validated trait table. A trait
/// with supertraits carries them in a sixth slot, so a sibling unit's `(impl (Ord T) ...)` is held to the same
/// supertrait obligation as one written beside the declaration; a trait with none keeps the five-slot record.
pub fn xa_tr_trait_meta(tlow: Val, ctx: Val) -> Val {
    let hit = xa_avl_get(concat("t:", tlow), ctx);
    if hit.is_none() {
        None
    } else {
        let v = tail(hit);
        let sup = xa_nth_safe(3, v);
        let base = vec![sym("__xa_trait_meta"), tlow, nth(0, v), nth(1, v), xa_tr_meta_methods(nth(2, v), None)];
        if sup.is_none() {
            base
        } else {
            xa_append_fast(base, vec![sup])
        }
    }
}

/// Metadata record of one impl the unit provides, naming each method it defines under the shared mangling contract,
/// read from the impl block itself rather than the trait table. A parameterized impl passes its type-parameter list as `bp`: its record names the target CONSTRUCTOR, lists the `__xat_bimpl_` templates and carries a fifth constraint slot, so the linker rejects two units implementing one trait for one whole constructor.
pub fn xa_tr_impl_meta(f: Val, tlow: Val, tylow: Val, bp: Val) -> Val {
    let ms = if tylow.is_none() {
        None
    } else {
        xa_tr_impl_meta_methods((if al_truthy(&(bp)) { tail(tail(tail(f))) } else { tail(tail(f)) }), tlow, tylow, bp, None)
    };
    if ms.is_none() {
        None
    } else if al_truthy(&(bp)) {
        vec![sym("__xa_impl_meta"), tlow, tylow, ms, xa_tr_bimpl_cons(bp, None)]
    } else {
        vec![sym("__xa_impl_meta"), tlow, tylow, ms]
    }
}

/// Collects the `(<method> <mangled>)` pairs of the methods one impl block defines.
pub fn xa_tr_impl_meta_methods(ds: Val, tlow: Val, tylow: Val, bp: Val, acc: Val) -> Val {
    if pairp(ds).is_none() {
        reverse(acc)
    } else {
        let d = head(ds);
        let nm = if (pairp(d) &&
                symbolp(head(d)) &&
                pairp(tail(d)) &&
                symbolp(nth(1, d)) &&
                al_truthy(&(xa_str_in(string_downcase(head(d).to_string()), "def", "defun")))) {
            xa_tr_base_name(string_downcase((nth(1, d)).to_string()))
        } else {
            None
        };
        xa_tr_impl_meta_methods(tail(ds), tlow, tylow, bp, if nm.is_none() {
            acc
        } else {
            cons(
                vec![
                    nm,
                    if al_truthy(&(bp)) {
                        xa_tr_bimpl_name(tlow, xa_tr_zenc(tylow), nm)
                    } else {
                        xa_tr_impl_name(tlow, tylow, nm)
                    }
                ],
                acc
            )
        })
    }
}

/// Walks the unit's own top level, emitting one metadata record per `trait` and per `impl` it declares. A trait
/// or impl seeded from a sibling's interface is deliberately not re-emitted: exactly one unit owns each, which
/// is what lets the linker reject a duplicate across units.
pub fn xa_tr_metas_loop(forms: Val, ctx: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            let hdr = nth(1, f);
            let hok = (pairp(hdr) && symbolp(head(hdr)));
            if ((hn == "trait") && al_truthy(&(hok))) {
                xa_tr_metas_loop(tail(forms), ctx, xa_tr_cons_meta(xa_tr_trait_meta(string_downcase(head(hdr).to_string()), ctx), acc))
            } else if (hn == "impl") {
                xa_tr_metas_loop(tail(forms), ctx, xa_tr_cons_meta(xa_tr_impl_any_meta(f, hdr), acc))
            } else {
                xa_tr_metas_loop(tail(forms), ctx, acc)
            }
        } else {
            xa_tr_metas_loop(tail(forms), ctx, acc)
        }
    }
}

/// Accumulates one metadata record, dropping the nil a malformed declaration yields (the unit's own compile
/// reports it; interface derivation never turns a diagnostic into a crash).
pub fn xa_tr_cons_meta(m: Val, acc: Val) -> Val {
    if m.is_none() {
        acc
    } else {
        cons(m, acc)
    }
}

/// Exposes a unit's own trait and impl metadata for cross-unit seeding, nil for the common unit that declares
/// neither. `xa-xao-iface` emits each record as an XIF1 `M` line.
pub fn xa_tr_metas(forms: Val) -> Val {
    if xa_tr_decl_p(forms).is_none() {
        None
    } else {
        xa_tr_metas_loop(forms, xa_tr_collect_traits(forms, xa_tr_alias_env(forms, None)), None)
    }
}

/// Cheap gate: does the unit declare any `trait` or `impl` of its own?
pub fn xa_tr_decl_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) &&
        symbolp(head(head(forms))) &&
        pairp(tail(head(forms))) &&
        al_truthy(&(xa_str_in(string_downcase(head(head(forms)).to_string()), "trait", "impl")))) {
        true
    } else {
        xa_tr_decl_p(tail(forms))
    }
}

/// Rebuilds the trait table of a sibling unit from its `__xa_trait_meta` records, the supertraits of its
/// optional sixth slot included, so a supertrait obligation a sibling unit declared is enforced on an impl
/// written here exactly as on one written beside the declaration.
pub fn xa_tr_seed_trait(f: Val, ctx: Val) -> Val {
    let tlow = nth(1, f);
    let recs = xa_tr_seed_methods(nth(4, f), nth(3, f), None);
    let sup = xa_tr_seed_supers(xa_nth_safe(5, f), None);
    let ctx1 = xa_avl_put(concat("t:", tlow), vec![nth(2, f), nth(3, f), recs, sup], ctx);
    xa_tr_add_methods(recs, tlow, ctx1)
}

/// Lowercases the supertrait names of a seeded trait record; the trait table holds every trait name lowercased.
pub fn xa_tr_seed_supers(ss: Val, acc: Val) -> Val {
    if pairp(ss).is_none() {
        reverse(acc)
    } else if stringp(head(ss)) {
        xa_tr_seed_supers(tail(ss), cons(string_downcase(head(ss)), acc))
    } else {
        xa_tr_seed_supers(tail(ss), acc)
    }
}

/// Rebuilds the method records of a seeded trait, recomputing each dispatch index and keeping the contracts its
/// optional fifth slot carries.
pub fn xa_tr_seed_methods(ms: Val, tp: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        let m = head(ms);
        let ps = xa_tr_seed_params(nth(1, m), None);
        xa_tr_seed_methods(tail(ms), tp, cons(
            vec![
                string_downcase(nth(0, m)),
                nth(0, m),
                ps,
                nth(2, m),
                nth(3, m),
                xa_tr_disp_idx(ps, tp, 0),
                xa_nth_safe(4, m)
            ],
            acc
        ))
    }
}

/// Registers one seeded `__xa_impl_meta` record so its methods dispatch like a local impl. Seeded impls always name a
/// plain type, so the mangled component is that name's own z-encoding; a 5-slot blanket-impl coherence record names a constructor, not a type, and seeds nothing (the linker alone enforces it).
pub fn xa_tr_seed_impl(f: Val, ctx: Val) -> Val {
    let trhit = xa_avl_get(concat("t:", nth(1, f)), ctx);
    if (trhit.is_none() || (xa_list_len(f) == 5)) {
        ctx
    } else {
        xa_tr_reg_impl_methods(nth(2, tail(trhit)), nth(1, f), nth(2, f), xa_tr_zenc(nth(2, f)), xa_avl_put(concat("i:", concat(nth(1, f), concat("|", nth(2, f)))), nth(2, f), ctx))
    }
}

/// Tests whether a metadata slot holds a non-empty string, the shape every name slot of a trait or impl record
/// must take before it may seed this unit's trait table.
pub fn xa_tr_meta_str_p(x: Val) -> Val {
    (stringp(x) && (x.len() > 0))
}

/// Validates the `(("<param>" <type>) ...)` parameter list of one seeded trait method.
pub fn xa_tr_valid_params_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if pairp(ps).is_none() {
        None
    } else if (pairp(head(ps)) &&
        al_truthy(&(xa_proper_list_p(head(ps)))) &&
        (xa_list_len(head(ps)) == 2) &&
        al_truthy(&(xa_tr_meta_str_p(head(head(ps)))))) {
        xa_tr_valid_params_p(tail(ps))
    } else {
        None
    }
}

/// Validates the effect clause of one seeded trait method: a list of lowercase effect names.
pub fn xa_tr_valid_effs_p(es: Val) -> Val {
    if es.is_none() {
        true
    } else if pairp(es).is_none() {
        None
    } else if al_truthy(&(xa_tr_meta_str_p(head(es)))) {
        xa_tr_valid_effs_p(tail(es))
    } else {
        None
    }
}

/// Validates the optional contract slot of a seeded trait method: a non-empty proper list of `requires` / `ensures`
/// / `decreases` clauses, each a proper list with at least one predicate.
pub fn xa_tr_valid_ctrs_p(cs: Val) -> Val {
    if cs.is_none() {
        true
    } else if pairp(cs).is_none() {
        None
    } else if (pairp(head(cs)) &&
        al_truthy(&(xa_proper_list_p(head(cs)))) &&
        symbolp(head(head(cs))) &&
        pairp(tail(head(cs))) &&
        al_truthy(&(xa_str_in(string_downcase(head(head(cs)).to_string()), "requires", "ensures", "decreases")))) {
        xa_tr_valid_ctrs_p(tail(cs))
    } else {
        None
    }
}

/// Validates the optional supertrait slot of a seeded `__xa_trait_meta` record: a proper list of non-empty
/// trait names. It mirrors `xal-xif-trait-supers-p` in `tools/xa_xao_linker.aln` exactly, so both ends of the
/// XIF1 interface accept the same records.
pub fn xa_tr_valid_supers_p(ss: Val) -> Val {
    if ss.is_none() {
        true
    } else if pairp(ss).is_none() {
        None
    } else if al_truthy(&(xa_tr_meta_str_p(head(ss)))) {
        xa_tr_valid_supers_p(tail(ss))
    } else {
        None
    }
}

/// Validates the method list of a seeded `__xa_trait_meta` record (four slots, or five with contracts).
pub fn xa_tr_valid_methods_p(ms: Val) -> Val {
    if ms.is_none() {
        true
    } else if pairp(ms).is_none() {
        None
    } else if (pairp(head(ms)) &&
        al_truthy(&(xa_proper_list_p(head(ms)))) &&
        ((xa_list_len(head(ms)) == 4) ||
            ((xa_list_len(head(ms)) == 5) &&
                pairp(nth(4, head(ms))) &&
                al_truthy(&(xa_tr_valid_ctrs_p(nth(4, head(ms))))))) &&
        al_truthy(&(xa_tr_meta_str_p(nth(0, head(ms))))) &&
        al_truthy(&(xa_tr_valid_params_p(nth(1, head(ms))))) &&
        (!(nth(2, head(ms))).is_none()) &&
        al_truthy(&(xa_tr_valid_effs_p(nth(3, head(ms)))))) {
        xa_tr_valid_methods_p(tail(ms))
    } else {
        None
    }
}

/// Validates the `(("<method>" "<mangled>") ...)` list of a seeded `__xa_impl_meta` record.
pub fn xa_tr_valid_impl_methods_p(ms: Val) -> Val {
    if ms.is_none() {
        true
    } else if pairp(ms).is_none() {
        None
    } else if (pairp(head(ms)) &&
        al_truthy(&(xa_proper_list_p(head(ms)))) &&
        (xa_list_len(head(ms)) == 2) &&
        al_truthy(&(xa_tr_meta_str_p(nth(0, head(ms))))) &&
        al_truthy(&(xa_tr_meta_str_p(nth(1, head(ms)))))) {
        xa_tr_valid_impl_methods_p(tail(ms))
    } else {
        None
    }
}

/// Tests whether a sibling unit's interface record is a well-formed trait or impl record; `xa-xao-chk-ifitems`
/// fails closed on anything else, so `xa-tr-seed-ctx` only ever walks shapes it can trust. The checks mirror
/// `xal-xif-valid-meta-p` in `tools/xa_xao_linker.aln` exactly, so both ends accept the same records.
pub fn xa_tr_valid_meta_p(m: Val) -> Val {
    let h = string_downcase(head(m).to_string());
    if (h == "__xa_trait_meta") {
        if al_truthy(&(xa_proper_list_p(m))) {
            if (xa_list_len(m) >= 5) {
                if (xa_list_len(m) <= 6) {
                    if al_truthy(&(xa_tr_meta_str_p(nth(1, m)))) {
                        if al_truthy(&(xa_tr_meta_str_p(nth(2, m)))) {
                            if al_truthy(&(xa_tr_meta_str_p(nth(3, m)))) {
                                if pairp(nth(4, m)) {
                                    if al_truthy(&(xa_proper_list_p(nth(4, m)))) {
                                        if al_truthy(&(xa_tr_valid_methods_p(nth(4, m)))) {
                                            if (xa_list_len(m) == 5) {
                                                true
                                            } else {
                                                (if al_truthy(&(xa_proper_list_p(nth(5, m)))) { xa_tr_valid_supers_p(nth(5, m)) } else { None })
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
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else if (h == "__xa_impl_meta") {
        if al_truthy(&(xa_proper_list_p(m))) {
            if (xa_list_len(m) >= 4) {
                if (xa_list_len(m) <= 5) {
                    if al_truthy(&(xa_tr_meta_str_p(nth(1, m)))) {
                        if al_truthy(&(xa_tr_meta_str_p(nth(2, m)))) {
                            if pairp(nth(3, m)) {
                                if al_truthy(&(xa_proper_list_p(nth(3, m)))) {
                                    if al_truthy(&(xa_tr_valid_impl_methods_p(nth(3, m)))) {
                                        (if (xa_list_len(m) == 4) { true } else { xa_tr_valid_impl_cons_p(nth(4, m)) })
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Seeds the trait table from a sibling unit's interface metadata before Pass A validates this unit, stashing the
/// interface forms themselves so `xa-tr-alias-env` can read the type aliases they export.
pub fn xa_tr_seed_ctx(forms: Val, ctx: Val) -> Val {
    xa_tr_seed_loop(forms, xa_avl_put(" ?ifm", forms, ctx))
}

/// Records the variant constructors of a sibling ADT (`(("<variant>" tag (field ...) ...) ...)` of its
/// `__xa_data_meta`) so a constructor call there infers the data type, as for a local `data` declaration.
pub fn xa_tr_seed_variants(vs: Val, tlow: Val, ctx: Val) -> Val {
    if pairp(vs).is_none() {
        ctx
    } else if (pairp(head(vs)) && stringp(head(head(vs)))) {
        xa_tr_seed_variants(tail(vs), tlow, xa_avl_put(concat("var:", string_downcase(head(head(vs)))), tlow, ctx))
    } else {
        xa_tr_seed_variants(tail(vs), tlow, ctx)
    }
}

/// Seeds the trait table with every trait and impl the sibling interface exports, and with the struct and ADT types
/// its `__xa_struct_meta` / `__xa_data_meta` records declare, so this unit may implement a trait for a sibling's type.
pub fn xa_tr_seed_loop(forms: Val, ctx: Val) -> Val {
    if forms.is_none() {
        ctx
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (hn == "__xa_trait_meta") {
                xa_tr_seed_loop(tail(forms), xa_tr_seed_trait(f, ctx))
            } else if (hn == "__xa_impl_meta") {
                xa_tr_seed_loop(tail(forms), xa_tr_seed_impl(f, ctx))
            } else if ((hn == "__xa_struct_meta") && stringp(nth(1, f))) {
                let low = string_downcase(nth(1, f));
                xa_tr_seed_loop(tail(forms), xa_avl_put(concat("mk:make-", low), low, xa_avl_put(concat("ty:", low), low, ctx)))
            } else if ((hn == "__xa_data_meta") && stringp(nth(1, f))) {
                let low = string_downcase(nth(1, f));
                xa_tr_seed_loop(tail(forms), xa_tr_seed_variants((if pairp(tail(tail(tail(f)))) { nth(3, f) } else { None }), low, xa_avl_put(concat("ty:", low), low, ctx)))
            } else {
                xa_tr_seed_loop(tail(forms), ctx)
            }
        } else {
            xa_tr_seed_loop(tail(forms), ctx)
        }
    }
}

