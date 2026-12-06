// [Alien pure view (rust) | 541 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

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

/// Trait an impl helper `__xat_impl_<trait>_<type>_<method>` implements a method of, decoded from the first component
/// (`mz2ford` -> `m/ord`), or nil for any other name: a z-encoded component never contains `_`, so the first `_` after
/// the prefix ends it. Module privacy checks a helper reference as this trait (`xa-mod-priv-fail`).
pub fn xa_tr_helper_trait(nm: Val) -> Val {
    if ((nm.len() > 11) &&
        (al_at(nm, 0) == 95) &&
        (al_at(nm, 4) == 116) &&
        ((&nm[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xat_impl_")) {
        let e = string_find(nm, "_", 11);
        if (e < 12) {
            None
        } else {
            xa_tr_zdec_loop((&nm[11..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, (e - 11), "")
        }
    } else {
        None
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

/// Returns the recorded gradual type of a local binding, or nil when it is unknown.
pub fn xa_tr_env_ty(nm: Val, env: Val) -> Val {
    let hit = xa_avl_get(nm, env);
    if hit.is_none() {
        None
    } else {
        tail(hit)
    }
}

/// Tests whether a name is bound by an enclosing parameter, `let` or `lambda` binder, which shadows
/// both trait methods and constrained generics in head position.
pub fn xa_tr_env_has_p(nm: Val, env: Val) -> Val {
    (!(xa_avl_get(nm, env)).is_none())
}

/// Rejects a local binder taking a reserved `__xat_` name: locals shadow globals in head position, so such a
/// binder would capture the impl helper or specialization calls Pass B writes inside its scope.
pub fn xa_tr_chk_local(nm: Val) -> Val {
    if al_truthy(&(xa_tr_reserved_name_p(nm))) {
        panic!("{}", concat("Trait error: forbidden internal compiler name ", concat(nm, ": the __xat_ prefix is reserved for trait lowering")));
    } else {
        nm
    }
}

/// Binds every parameter of a definition or lambda to its declared type for call-site inference.
pub fn xa_tr_params_env(ps: Val, env: Val) -> Val {
    if pairp(ps).is_none() {
        env
    } else {
        let p = head(ps);
        let nm = (if symbolp(p) { xa_tr_chk_local(string_downcase(p.to_string())) } else { (if (pairp(p) && symbolp(head(p))) { xa_tr_chk_local(string_downcase(head(p).to_string())) } else { None }) });
        let ty = (if (pairp(p) && pairp(tail(p))) { nth(1, p) } else { None });
        xa_tr_params_env(tail(ps), (if nm.is_none() { env } else { xa_avl_put(nm, ty, env) }))
    }
}

/// Binds every symbol of a `match` pattern as an unknown local so pattern binders shadow trait methods.
pub fn xa_tr_pat_env(stk: Val, env: Val) -> Val {
    if stk.is_none() {
        env
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if x.is_none() {
            xa_tr_pat_env(rem, env)
        } else if symbolp(x) {
            xa_tr_pat_env(rem, xa_avl_put(xa_tr_chk_local(string_downcase(x.to_string())), None, env))
        } else if pairp(x) {
            xa_tr_pat_env(cons(head(x), cons(tail(x), rem)), env)
        } else {
            xa_tr_pat_env(rem, env)
        }
    }
}

/// Type arguments a scrutinee type supplies to its own declared type parameters: `(Box i64)` at owner `box`
/// yields `(i64)`, a bare `Box` or an unrelated type yields nil, leaving every parameter unbound.
pub fn xa_tr_ty_args(ty: Val, owner: Val) -> Val {
    if (pairp(ty) &&
        al_truthy(&(xa_proper_list_p(ty))) &&
        symbolp(head(ty)) &&
        (string_downcase(head(ty).to_string()) == owner)) {
        tail(ty)
    } else {
        None
    }
}

/// Binds a user type's declared parameters to the scrutinee's type arguments, stopping at the shorter list.
pub fn xa_tr_bind_ty_args(tps: Val, tys: Val, acc: Val) -> Val {
    if (pairp(tps).is_none() || pairp(tys).is_none()) {
        acc
    } else {
        xa_tr_bind_ty_args(tail(tps), tail(tys), xa_avl_put(head(tps), head(tys), acc))
    }
}

/// Tests whether a call head reads a vector slot, the shape the ADT `match` expansion emits for a field.
pub fn xa_tr_vecref_head_p(hn: Val) -> Val {
    xa_str_in(hn, "vec-ref", "__xa_b_vec-ref")
}

/// Lowercase name of the variable a constant-index vector read targets, or nil for any other expression.
pub fn xa_tr_vecref_var(e: Val) -> Val {
    if (pairp(e) &&
        symbolp(head(e)) &&
        al_truthy(&(xa_proper_list_p(e))) &&
        al_truthy(&(xa_tr_vecref_head_p(string_downcase(head(e).to_string())))) &&
        pairp(tail(e)) &&
        symbolp(nth(1, e)) &&
        (!(nth(1, e)).is_none()) &&
        pairp(tail(tail(e))) &&
        numberp(nth(2, e)) &&
        (f64p(nth(2, e))).is_none()) {
        string_downcase((nth(1, e)).to_string())
    } else {
        None
    }
}

/// Scrutinee variable of the tag-extraction expression the ADT `match` expansion puts in `case` key position
/// (`(if (and (vecp v) ...) (vec-ref v 0) -1)`), or nil for an ordinary `case`.
pub fn xa_tr_case_tag_var(e: Val) -> Val {
    if (pairp(e) &&
        symbolp(head(e)) &&
        (string_downcase(head(e).to_string()) == "if") &&
        pairp(tail(e)) &&
        pairp(tail(tail(e)))) {
        let v = xa_tr_vecref_var(nth(2, e));
        if (al_truthy(&(v)) && (nth(2, nth(2, e)) == 0)) {
            v
        } else {
            None
        }
    } else {
        None
    }
}

/// Extends a `case` arm's environment with the single ADT tag it selects, under a key no source name can take.
pub fn xa_tr_case_arm_env(sv: Val, keys: Val, env: Val) -> Val {
    if (al_truthy(&(sv)) &&
        pairp(keys) &&
        al_truthy(&(xa_proper_list_p(keys))) &&
        numberp(head(keys)) &&
        f64p(head(keys)).is_none() &&
        tail(keys).is_none()) {
        xa_avl_put(concat(" ?tag:", sv), head(keys), env)
    } else {
        env
    }
}

/// Lowercase name of a metadata entry's variant, which arrives as a string or a symbol.
pub fn xa_tr_name_low(x: Val) -> Val {
    if x.is_none() {
        None
    } else if stringp(x) {
        string_downcase(x)
    } else if symbolp(x) {
        string_downcase(x.to_string())
    } else {
        None
    }
}

/// Declared field types of one variant of an expanded `__xa_data_meta`, by variant name.
pub fn xa_tr_rawvar_tys(vname: Val, rvs: Val) -> Val {
    if pairp(rvs).is_none() {
        None
    } else if (pairp(head(rvs)) && (xa_tr_name_low(head(head(rvs))) == vname)) {
        tail(head(rvs))
    } else {
        xa_tr_rawvar_tys(vname, tail(rvs))
    }
}

/// Normalizes a metadata type-parameter list into lowercase names.
pub fn xa_tr_meta_tps(xs: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        reverse(acc)
    } else {
        xa_tr_meta_tps(tail(xs), cons(xa_tr_name_low(head(xs)), acc))
    }
}

/// Records `(owner tparams field-types)` under each variant's runtime tag.
pub fn xa_tr_add_vtags(vm: Val, rvs: Val, owner: Val, tps: Val, ctx: Val) -> Val {
    if pairp(vm).is_none() {
        ctx
    } else {
        let ve = head(vm);
        let vname = (if pairp(ve) { xa_tr_name_low(nth(0, ve)) } else { None });
        let tag = if (pairp(ve) && pairp(tail(ve)) && numberp(nth(1, ve)) && (f64p(nth(1, ve))).is_none()) {
            nth(1, ve)
        } else {
            None
        };
        xa_tr_add_vtags(tail(vm), rvs, owner, tps, if (vname.is_none() || tag.is_none()) {
            ctx
        } else {
            xa_avl_put(concat("vtag:", tag.to_string()), vec![owner, tps, xa_tr_rawvar_tys(vname, rvs)], ctx)
        })
    }
}

/// Indexes one expanded `__xa_data_meta` by variant tag, the only handle Pass B has on a lowered ADT pattern,
/// and by owning type so a field read the arm's tag does not cover can still resolve when every variant
/// declares the same type there (always so for the single-variant ADTs a nested pattern leaves untagged).
pub fn xa_tr_collect_dmeta(f: Val, ctx: Val) -> Val {
    let owner = xa_tr_name_low(nth(1, f));
    let tps = xa_tr_meta_tps((if pairp(tail(tail(tail(tail(tail(f)))))) { nth(5, f) } else { None }), None);
    let rvs = (if pairp(tail(tail(tail(tail(tail(tail(f))))))) { nth(6, f) } else { None });
    if owner.is_none() {
        ctx
    } else {
        xa_tr_add_vtags(nth(3, f), rvs, owner, tps, xa_avl_put(concat("dv:", owner), vec![tps, xa_tr_rawvar_list(rvs, None)], ctx))
    }
}

/// Field-type lists of every variant of an expanded `__xa_data_meta`, in declaration order.
pub fn xa_tr_rawvar_list(rvs: Val, acc: Val) -> Val {
    if pairp(rvs).is_none() {
        reverse(acc)
    } else {
        xa_tr_rawvar_list(tail(rvs), cons((if pairp(head(rvs)) { tail(head(rvs)) } else { None }), acc))
    }
}

/// Collects every expanded ADT's variant tags before Pass B rewrites the program.
pub fn xa_tr_collect_dmetas(forms: Val, ctx: Val) -> Val {
    if forms.is_none() {
        ctx
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            pairp(tail(f)) &&
            stringp(nth(1, f)) &&
            (string_downcase(head(f).to_string()) == "__xa_data_meta") &&
            pairp(tail(tail(tail(f))))) {
            xa_tr_collect_dmetas(tail(forms), xa_tr_collect_dmeta(f, ctx))
        } else {
            xa_tr_collect_dmetas(tail(forms), ctx)
        }
    }
}

/// Lowercase head name of a type expression: `box` for both `Box` and `(Box i64)`.
pub fn xa_tr_ty_head(ty: Val) -> Val {
    if ty.is_none() {
        None
    } else if symbolp(ty) {
        string_downcase(ty.to_string())
    } else if (pairp(ty) && symbolp(head(ty)) && (!head(ty).is_none())) {
        string_downcase(head(ty).to_string())
    } else {
        None
    }
}

/// Field type every variant declares at index `i`, or nil when one lacks that field or they disagree.
pub fn xa_tr_common_field_ty(vs: Val, i: Val, cur: Val, first: Val) -> Val {
    if pairp(vs).is_none() {
        if al_truthy(&(first)) {
            None
        } else {
            cur
        }
    } else {
        let fty = xa_nth_safe(i, head(vs));
        if fty.is_none() {
            None
        } else if (first.is_none() && (xa_tr_ty_key(fty) == xa_tr_ty_key(cur)).is_none()) {
            None
        } else {
            xa_tr_common_field_ty(tail(vs), i, fty, None)
        }
    }
}

/// `(owner tparams field-type)` of the field at index `i` of the variant the arm's tag selected.
pub fn xa_tr_vtag_field(vt: Val, i: Val) -> Val {
    let fty = xa_nth_safe(i, nth(2, vt));
    if fty.is_none() {
        None
    } else {
        vec![nth(0, vt), nth(1, vt), fty]
    }
}

/// The same, resolved from the scrutinee's own ADT type when every variant agrees at index `i`.
pub fn xa_tr_dv_field(owner: Val, i: Val, ctx: Val) -> Val {
    let h = (if owner.is_none() { None } else { xa_avl_get(concat("dv:", owner), ctx) });
    if h.is_none() {
        None
    } else {
        let fty = xa_tr_common_field_ty(nth(1, tail(h)), i, None, true);
        if fty.is_none() {
            None
        } else {
            vec![owner, nth(0, tail(h)), fty]
        }
    }
}

/// Type of the ADT field a lowered `match` arm reads with `(vec-ref <scrutinee> <k>)`: the arm's tag names the
/// variant and the scrutinee's own type supplies its type arguments. nil whenever the shape, the variant or
/// the instantiation is unknown, which leaves the binding untyped exactly as before.
pub fn xa_tr_adt_field_ty(e: Val, env: Val, ctx: Val) -> Val {
    let v = xa_tr_vecref_var(e);
    let i = (if v.is_none() { -1 } else { (nth(2, e) - 1) });
    if (i < 0) {
        None
    } else {
        let vty = xa_tr_env_ty(v, env);
        let th = xa_avl_get(concat(" ?tag:", v), env);
        let vt = (if th.is_none() { None } else { xa_avl_get(concat("vtag:", tail(th).to_string()), ctx) });
        let fr = if vt.is_none() {
            xa_tr_dv_field(xa_tr_ty_head(vty), i, ctx)
        } else {
            xa_tr_vtag_field(tail(vt), i)
        };
        if fr.is_none() {
            None
        } else {
            let tps = nth(1, fr);
            xa_tr_inst_ty(nth(2, fr), xa_tr_bind_ty_args(tps, xa_tr_ty_args(vty, nth(0, fr)), None), xa_str_list_to_avl(tps, None))
        }
    }
}

/// Keeps the type parameters of `tpset` that `tyenv` leaves unbound.
pub fn xa_tr_unbound_loop(ks: Val, tyenv: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if (xa_avl_get(head(ks), tyenv)).is_none() {
        xa_tr_unbound_loop(tail(ks), tyenv, xa_avl_put(head(ks), true, acc))
    } else {
        xa_tr_unbound_loop(tail(ks), tyenv, acc)
    }
}

/// Instantiates a declared type over its own type parameters `tpset` bound by `tyenv`, or nil when it mentions a
/// parameter that stays unbound. Openness is decided before substitution, so an argument type that is one of
/// the caller's own type variables (a constrained generic's template check, where `a` may meet an ADT's `a`) is
/// never mistaken for an unbound parameter of the callee.
pub fn xa_tr_inst_ty(raw: Val, tyenv: Val, tpset: Val) -> Val {
    if al_truthy(&(xa_tr_ty_open_p(raw, xa_tr_unbound_loop(xa_avl_keys_stk(vec![tpset], None), tyenv, None)))) {
        None
    } else {
        xa_tr_subst_env(raw, tyenv)
    }
}

/// Joins the result types of two branches: identical types survive, anything else widens to unknown.
pub fn xa_tr_join_ty(a: Val, b: Val) -> Val {
    if a.is_none() {
        None
    } else if b.is_none() {
        None
    } else if (xa_tr_ty_key(a) == xa_tr_ty_key(b)) {
        a
    } else {
        None
    }
}

/// Type of a quoted datum, so dispatch resolves on quoted literal arguments too. `'t` is the boolean `t` and types
/// as `bool`, exactly as the typechecker (`xa-gtyp-quote-eval`) and the evaluator see it, never as `sym`.
pub fn xa_tr_quote_ty(args: Val) -> Val {
    if pairp(args).is_none() {
        None
    } else {
        let q = head(args);
        if q.is_none() {
            None
        } else if al_eq(q, true) {
            sym("bool")
        } else if stringp(q) {
            sym("str")
        } else if f64p(q) {
            sym("f64")
        } else if numberp(q) {
            if al_truthy(&(xa_fixnum_fits(q))) {
                sym("i64")
            } else {
                None
            }
        } else if symbolp(q) {
            sym("sym")
        } else {
            None
        }
    }
}

/// Element type of a `(list T)`, `(vec T)`, `(vec T N)` or `(pvec T)` container, used to see through `car` and
/// every constant-index element read. A fixed-size `(vec T N)` carries the same element type as `(vec T)`.
pub fn xa_tr_elem_ty(ty: Val) -> Val {
    if (pairp(ty) &&
        al_truthy(&(xa_proper_list_p(ty))) &&
        symbolp(head(ty)) &&
        al_truthy(&(xa_str_in(string_downcase(head(ty).to_string()), "list", "vec", "pvec"))) &&
        ((xa_list_len(ty) == 2) ||
            ((xa_list_len(ty) == 3) && (string_downcase(head(ty).to_string()) == "vec")))) {
        nth(1, ty)
    } else {
        None
    }
}

/// Component types of a positionally typed container: the two sides of a `(pair A B)` or the slots of a
/// `(tuple T0 T1 ...)`. nil for every other type expression, element containers included.
pub fn xa_tr_slot_tys(ty: Val) -> Val {
    if (pairp(ty) &&
        al_truthy(&(xa_proper_list_p(ty))) &&
        symbolp(head(ty)) &&
        (!head(ty).is_none()) &&
        al_truthy(&(xa_str_in(string_downcase(head(ty).to_string()), "pair", "tuple"))) &&
        pairp(tail(ty))) {
        tail(ty)
    } else {
        None
    }
}

/// The two component types of a `(pair A B)`, nil for anything else: the shape `car` and `cdr` take apart.
pub fn xa_tr_pair_tys(ty: Val) -> Val {
    if (pairp(ty) &&
        al_truthy(&(xa_proper_list_p(ty))) &&
        symbolp(head(ty)) &&
        (!head(ty).is_none()) &&
        (string_downcase(head(ty).to_string()) == "pair") &&
        (xa_list_len(ty) == 3)) {
        tail(ty)
    } else {
        None
    }
}

/// Literal index of a constant-index element read `(at v 0)`, or -1 when the second argument is not a
/// non-negative fixnum literal; only a literal index can name a slot of a `pair` or `tuple`.
pub fn xa_tr_lit_idx(args: Val) -> Val {
    let i = xa_nth_safe(1, args);
    if (numberp(i) && f64p(i).is_none() && (i >= 0)) {
        i
    } else {
        -1
    }
}

/// Call heads that read one element of a typed container: the slot readers `alien-verify` sees through, so a
/// receiver inferred here matches the one the verifier infers for the same call. `pvec-ref` is the persistent
/// vector's own reader, which `at` is statically rejected on.
pub fn xa_tr_elem_read_head_p(hn: Val) -> Val {
    xa_str_in(hn, "vec-ref", "at", "vec-get-or", "pvec-ref", "pvec-get", "pvec-get-or", "list-head-or")
}

/// Type one element read yields: the element type of a `(list T)` / `(vec T)` / `(vec T N)` / `(pvec T)`, or the
/// component a literal index selects inside a `(pair A B)` or `(tuple T0 ...)`. nil when the container type, or
/// the index into a positional one, is unknown, which leaves the call untyped exactly as before.
pub fn xa_tr_elem_read_ty(cty: Val, args: Val) -> Val {
    let e = xa_tr_elem_ty(cty);
    if (!e.is_none()) {
        e
    } else {
        let slots = xa_tr_slot_tys(cty);
        let i = xa_tr_lit_idx(args);
        if (slots.is_none() || (i < 0)) {
            None
        } else {
            xa_nth_safe(i, slots)
        }
    }
}

/// Type `car` reads: the element type of a container, or the left side of a `(pair A B)`.
pub fn xa_tr_car_ty(cty: Val) -> Val {
    let e = xa_tr_elem_ty(cty);
    if (!e.is_none()) {
        e
    } else {
        let p = xa_tr_pair_tys(cty);
        if p.is_none() {
            None
        } else {
            nth(0, p)
        }
    }
}

/// Type `cdr` reads: a `(list T)` spine keeps its own type and a `(pair A B)` yields `B`. A vector or tuple tail
/// has no type expression of its own, so it stays unknown.
pub fn xa_tr_cdr_ty(cty: Val) -> Val {
    if al_truthy(&(xa_tr_list_ty_p(cty))) {
        cty
    } else {
        let p = xa_tr_pair_tys(cty);
        if p.is_none() {
            None
        } else {
            nth(1, p)
        }
    }
}

/// Tests whether a type expression is a `(list T)` spine that `cdr` preserves.
pub fn xa_tr_list_ty_p(ty: Val) -> Val {
    (pairp(ty) && (symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == "list")))
}

/// Tests whether every type of a list equals `want`, used by the numeric builtin rules.
pub fn xa_tr_all_ty_p(tys: Val, want: Val) -> Val {
    if tys.is_none() {
        true
    } else if (al_truthy(&(head(tys))) && (xa_tr_ty_key(head(tys)) == want)) {
        xa_tr_all_ty_p(tail(tys), want)
    } else {
        None
    }
}

/// The one type every element of an argument list shares, or nil when any is unknown or two disagree.
pub fn xa_tr_uniform_ty(tys: Val, first: Val) -> Val {
    if tys.is_none() {
        first
    } else if head(tys).is_none() {
        None
    } else if first.is_none() {
        xa_tr_uniform_ty(tail(tys), head(tys))
    } else if (xa_tr_ty_key(head(tys)) == xa_tr_ty_key(first)) {
        xa_tr_uniform_ty(tail(tys), first)
    } else {
        None
    }
}

/// Conservative result types of the builtins monomorphization must see through to resolve dispatch.
pub fn xa_tr_builtin_ty(hn: Val, tys: Val) -> Val {
    if al_truthy(&(xa_str_in(hn, "len", "fx+", "fx-", "fx*", "fx/", "string-find", "int", "byte"))) {
        sym("i64")
    } else if al_truthy(&(xa_str_in(hn, "cat", "str", "sub", "string-downcase", "string-upcase", "format-sexp"))) {
        sym("str")
    } else if (hn == "sym") {
        sym("sym")
    } else if al_truthy(&(xa_str_in(
        hn,
        "null",
        "pairp",
        "vecp",
        "mapp",
        "numberp",
        "stringp",
        "symbolp",
        "f64p",
        "not",
        "equal",
        "eq",
        "<",
        ">",
        "<=",
        ">=",
        "=",
        "fx<",
        "fx>",
        "fx<=",
        "fx>=",
        "fx=",
        "f64<",
        "f64>",
        "f64="
    ))) {
        sym("bool")
    } else if al_truthy(&(xa_str_in(hn, "f64+", "f64-", "f64*", "f64/", "float"))) {
        sym("f64")
    } else if (hn == "list") {
        let u = xa_tr_uniform_ty(tys, None);
        if u.is_none() {
            None
        } else {
            vec![sym("list"), u]
        }
    } else if al_truthy(&(xa_str_in(hn, "+", "-", "*"))) {
        if al_truthy(&(xa_tr_all_ty_p(tys, "i64"))) {
            sym("i64")
        } else if al_truthy(&(xa_tr_all_ty_p(tys, "f64"))) {
            sym("f64")
        } else {
            None
        }
    } else {
        None
    }
}

/// Result type of an ordinary call: a declared return type, a constructor, an accessor, a container element read
/// or a builtin. A plain generic's open return type (an ADT accessor's `a`) is instantiated from the argument
/// types at this call site, so reading a field of a `(Box i64)` yields `i64` and a trait method can dispatch on
/// it. `args` carries the call's own arguments, the only place a literal slot index can be read from.
pub fn xa_tr_call_ty(hn0: Val, tys: Val, args: Val, ctx: Val) -> Val {
    let hn = xa_bi_name(hn0);
    let fh = xa_avl_get(concat("f:", hn0), ctx);
    let mk = xa_avl_get(concat("mk:", hn0), ctx);
    let vr = xa_avl_get(concat("var:", hn0), ctx);
    let ac = xa_avl_get(concat("acc:", hn0), ctx);
    if (!fh.is_none()) {
        let rec = tail(fh);
        if (nth(2, rec)).is_none() {
            nth(1, rec)
        } else {
            xa_tr_inst_ret(nth(3, rec), nth(0, rec), tys, nth(2, rec))
        }
    } else if (!mk.is_none()) {
        string_to_symbol(tail(mk))
    } else if (!vr.is_none()) {
        string_to_symbol(tail(vr))
    } else if (!ac.is_none()) {
        tail(ac)
    } else if ((hn == "car") && pairp(tys)) {
        xa_tr_car_ty(head(tys))
    } else if ((hn == "cdr") && pairp(tys)) {
        xa_tr_cdr_ty(head(tys))
    } else if (al_truthy(&(xa_tr_elem_read_head_p(hn))) && pairp(tys)) {
        xa_tr_elem_read_ty(head(tys), args)
    } else {
        xa_tr_builtin_ty(hn, tys)
    }
}

/// Instantiates a generic function's declared return type from one call site's argument types; nil when the
/// result still mentions an unbound type parameter, exactly as an unannotated return does.
pub fn xa_tr_inst_ret(rawret: Val, ps: Val, tys: Val, tpset: Val) -> Val {
    if rawret.is_none() {
        None
    } else {
        xa_tr_inst_ty(rawret, xa_tr_unify_params(ps, tys, tpset, None), tpset)
    }
}

/// Binds a type parameter to the first concrete argument type that reaches its declared position.
pub fn xa_tr_unify(pat: Val, ty: Val, tpset: Val, tyenv: Val) -> Val {
    if pat.is_none() {
        tyenv
    } else if ty.is_none() {
        tyenv
    } else if symbolp(pat) {
        let s = string_downcase(pat.to_string());
        if (al_truthy(&(xa_sb_has_p(s, tpset))) && (xa_avl_get(s, tyenv)).is_none()) {
            xa_avl_put(s, ty, tyenv)
        } else {
            tyenv
        }
    } else if (pairp(pat) && pairp(ty)) {
        xa_tr_unify_l(tail(pat), tail(ty), tpset, xa_tr_unify1(head(pat), head(ty), tpset, tyenv))
    } else {
        tyenv
    }
}

/// Indirection keeping `xa-tr-unify` free of non-tail direct self-recursion.
pub fn xa_tr_unify1(pat: Val, ty: Val, tpset: Val, tyenv: Val) -> Val {
    xa_tr_unify(pat, ty, tpset, tyenv)
}

/// Unifies the tails of two type expressions position by position.
pub fn xa_tr_unify_l(ps: Val, ts: Val, tpset: Val, tyenv: Val) -> Val {
    if (pairp(ps) && pairp(ts)) {
        xa_tr_unify_l(tail(ps), tail(ts), tpset, xa_tr_unify1(head(ps), head(ts), tpset, tyenv))
    } else {
        tyenv
    }
}

/// Unifies every declared parameter type of a constrained generic with its inferred argument type.
pub fn xa_tr_unify_params(ps: Val, tys: Val, tpset: Val, tyenv: Val) -> Val {
    if pairp(ps).is_none() {
        tyenv
    } else {
        let pty = (if (pairp(head(ps)) && pairp(tail(head(ps)))) { nth(1, head(ps)) } else { None });
        let aty = (if pairp(tys) { head(tys) } else { None });
        xa_tr_unify_params(tail(ps), (if pairp(tys) { tail(tys) } else { None }), tpset, xa_tr_unify(pty, aty, tpset, tyenv))
    }
}

/// Resolves each constrained type parameter to the concrete type the call site inferred.
pub fn xa_tr_cp_types(cps: Val, tyenv: Val, fname: Val, acc: Val) -> Val {
    if cps.is_none() {
        reverse(acc)
    } else {
        let nm = head(head(cps));
        let hit = xa_avl_get(nm, tyenv);
        if hit.is_none() {
            panic!("{}", concat("Type error: cannot infer type argument ", concat(nm, concat(" of constrained generic ", fname))));
        } else {
            xa_tr_cp_types(tail(cps), tyenv, fname, cons(tail(hit), acc))
        }
    }
}

/// Rejects a type argument that cannot key one generated specialization, and returns the canonical identity of
/// each: a named type's own name, or the structural key of a constructor application such as `(list i64)`.
pub fn xa_tr_cp_idents(tys: Val, cps: Val, fname: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        let nm = xa_tr_ty_ident(head(tys));
        if nm.is_none() {
            panic!("{}", concat("Type error: type ", concat(xa_tr_ty_show(head(tys)), concat(" cannot instantiate type parameter ", concat(head(head(cps)), concat(" of ", fname))))));
        } else {
            xa_tr_cp_idents(tail(tys), tail(cps), fname, cons(nm, acc))
        }
    }
}

/// The mangled name component of each type argument of one instantiation, in declaration order.
pub fn xa_tr_cp_comps(tys: Val, cps: Val, fname: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        let c = xa_tr_ty_comp(head(tys));
        if c.is_none() {
            panic!("{}", concat("Type error: type ", concat(xa_tr_ty_show(head(tys)), concat(" cannot instantiate type parameter ", concat(head(head(cps)), concat(" of ", fname))))));
        } else {
            xa_tr_cp_comps(tail(tys), tail(cps), fname, cons(c, acc))
        }
    }
}

/// Binds the type parameters of a parameterized impl to the type arguments of one concrete target.
pub fn xa_tr_zip_env(ns: Val, tys: Val, acc: Val) -> Val {
    if (ns.is_none() || pairp(tys).is_none()) {
        acc
    } else {
        xa_tr_zip_env(tail(ns), tail(tys), xa_avl_put(head(ns), head(tys), acc))
    }
}

/// The concrete type bound to each type parameter of a parameterized impl, in declaration order.
pub fn xa_tr_env_tys(tps: Val, tyenv: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        let h = xa_avl_get(head(head(tps)), tyenv);
        xa_tr_env_tys(tail(tps), tyenv, cons((if h.is_none() { None } else { tail(h) }), acc))
    }
}

/// Tests whether `ty` implements trait `tlow`: directly, through a registered impl of its own shape, or through
/// the parameterized impl of its constructor once every element constraint that impl declares holds in turn.
/// The recursion is bounded by the monomorphization depth cap, so a constraint chain that never bottoms out
/// fails closed here exactly as the instantiation it would have driven does.
pub fn xa_tr_has_impl_p(tlow: Val, ty: Val, ctx: Val, d: Val) -> Val {
    let ident = xa_tr_ty_ident(ty);
    if (d > xa_tr_depth_cap()) {
        None
    } else if (al_truthy(&(ident)) &&
        al_truthy(&(xa_sb_has_p(concat("i:", concat(tlow, concat("|", ident))), ctx)))) {
        true
    } else {
        xa_tr_has_pimpl_p(tlow, ty, ctx, d)
    }
}

/// Resolution of one trait obligation through the parameterized impl of the type's own constructor.
pub fn xa_tr_has_pimpl_p(tlow: Val, ty: Val, ctx: Val, d: Val) -> Val {
    let head_2 = (if (pairp(ty) && al_truthy(&(xa_proper_list_p(ty)))) { xa_tr_ty_head(ty) } else { None });
    let pr = if head_2.is_none() {
        None
    } else {
        xa_avl_get(concat("p:", concat(tlow, concat("|", head_2))), ctx)
    };
    if pr.is_none() {
        None
    } else {
        let rec = tail(pr);
        let args = tail(ty);
        if (xa_list_len(nth(1, rec)) == xa_list_len(args)).is_none() {
            None
        } else {
            xa_tr_has_cps_p(nth(0, rec), xa_tr_env_tys(nth(0, rec), xa_tr_zip_env(nth(1, rec), args, None), None), ctx, (d + 1))
        }
    }
}

/// Tests every element constraint of a parameterized impl against the types one target binds to it.
pub fn xa_tr_has_cps_p(tps: Val, tys: Val, ctx: Val, d: Val) -> Val {
    if tps.is_none() {
        true
    } else if al_truthy(&(xa_tr_has_traits_p(tail(head(tps)), head(tys), ctx, d))) {
        xa_tr_has_cps_p(tail(tps), tail(tys), ctx, d)
    } else {
        None
    }
}

/// Tests every trait of one bound against a concrete element type; an element whose type stayed unknown
/// satisfies nothing.
pub fn xa_tr_has_traits_p(traits: Val, ty: Val, ctx: Val, d: Val) -> Val {
    if traits.is_none() {
        true
    } else if ty.is_none() {
        None
    } else if al_truthy(&(xa_tr_has_impl_p(string_downcase(head(traits)), ty, ctx, d))) {
        xa_tr_has_traits_p(tail(traits), ty, ctx, d)
    } else {
        None
    }
}

/// Display name of a type in a diagnostic: a declared type's own spelling, or the type expression itself.
pub fn xa_tr_ty_disp_of(ty: Val, ctx: Val) -> Val {
    let nm = xa_tr_tyname(ty);
    if nm.is_none() {
        xa_tr_ty_show(ty)
    } else {
        xa_tr_type_disp(nm, ctx)
    }
}

/// Enforces every trait constraint of one type parameter against the registered impls, resolving a structured
/// type argument through the parameterized impl of its constructor.
pub fn xa_tr_chk_one_impl(traits: Val, ty: Val, ctx: Val) -> Val {
    if traits.is_none() {
        true
    } else if al_truthy(&(xa_tr_has_impl_p(string_downcase(head(traits)), ty, ctx, 0))) {
        xa_tr_chk_one_impl(tail(traits), ty, ctx)
    } else {
        panic!("{}", concat("Type error: type ", concat(xa_tr_ty_disp_of(ty, ctx), concat(" does not implement trait ", head(traits)))));
    }
}

/// Enforces the trait constraints of every type parameter of one instantiation.
pub fn xa_tr_chk_impls(cps: Val, tys: Val, ctx: Val) -> Val {
    if cps.is_none() {
        true
    } else {
        let _c = xa_tr_chk_one_impl(tail(head(cps)), head(tys), ctx);
        xa_tr_chk_impls(tail(cps), tail(tys), ctx)
    }
}

/// Binds the constrained type parameters of a specialization to their concrete type arguments.
pub fn xa_tr_bind_cps(cps: Val, tys: Val, tyenv: Val) -> Val {
    if cps.is_none() {
        tyenv
    } else {
        xa_tr_bind_cps(tail(cps), tail(tys), xa_avl_put(head(head(cps)), head(tys), tyenv))
    }
}

/// Tests whether one type parameter carries a trait constraint on this generic.
pub fn xa_tr_cp_member_p(nm: Val, cps: Val) -> Val {
    if cps.is_none() {
        None
    } else if (nm == head(head(cps))) {
        true
    } else {
        xa_tr_cp_member_p(nm, tail(cps))
    }
}

/// Keeps the unconstrained type parameters of a generic, which survive into the specialized header.
pub fn xa_tr_free_tps(alltp: Val, cps: Val, acc: Val) -> Val {
    if alltp.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_tr_cp_member_p(head(alltp), cps))) {
        xa_tr_free_tps(tail(alltp), cps, acc)
    } else {
        xa_tr_free_tps(tail(alltp), cps, cons(head(alltp), acc))
    }
}

/// Converts a list of type-parameter names back into header symbols.
pub fn xa_tr_syms(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_tr_syms(tail(xs), cons(string_to_symbol(head(xs)), acc))
    }
}

/// Converts effect-parameter names back into `!e` header symbols, so a specialization re-declares every effect
/// parameter its inherited capability spec still mentions.
pub fn xa_tr_eff_syms(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_tr_eff_syms(tail(xs), cons(string_to_symbol(concat("!", head(xs))), acc))
    }
}

/// Substitutes the concrete type arguments into the declared parameter list of a specialization.
pub fn xa_tr_subst_params(ps: Val, tyenv: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        xa_tr_subst_params(tail(ps), tyenv, cons(
            if (pairp(p) && pairp(tail(p))) {
                cons(head(p), cons(xa_tr_subst_env(nth(1, p), tyenv), tail(tail(p))))
            } else {
                p
            },
            acc
        ))
    }
}

/// Builds the canonical owner key `<fn>|<t1>|<t2>...` of a monomorphized instance so two distinct concrete
/// type-argument tuples whose z-encoded `<fn>__xat_...` symbols ever collide are detected as defense in depth.
pub fn xa_tr_spec_owner_loop(names: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_tr_spec_owner_loop(tail(names), concat(acc, concat("|", head(names))))
    }
}

/// Queues one monomorphized instance, rejecting z-encoded specialization name collisions and depth cap
/// overflow. `benv` carries the complete type substitution of a parameterized impl's instance, which binds
/// every type parameter of its template rather than only the constrained ones; `owner` names the module that
/// wrote such an impl, so the generated helper keeps that module's privacy.
pub fn xa_tr_enqueue(fnlow: Val, spec: Val, names: Val, tyargs: Val, benv: Val, owner: Val, st: Val) -> Val {
    let okey = xa_tr_spec_owner_loop(names, fnlow);
    let prev = xa_avl_get(concat("s:", spec), nth(0, st));
    if ((!prev.is_none()) && (tail(prev) == okey)) {
        st
    } else if (!prev.is_none()) {
        panic!("{}", concat("Impl error: trait specializations ", concat(tail(prev), concat(" and ", concat(okey, concat(" both generate ", concat(spec, "; rename one so the generated names stay distinct")))))));
    } else {
        let d = (nth(2, st) + 1);
        if (d > xa_tr_depth_cap()) {
            panic!("{}", concat("Type error: trait specialization depth exceeded while instantiating ", fnlow));
        } else {
            vec![
                xa_avl_put(
                    concat("s:", spec),
                    okey,
                    (if owner.is_none() { nth(0, st) } else { xa_avl_put(concat("so:", spec), owner, nth(0, st)) })
                ),
                cons(vec![fnlow, spec, tyargs, d, benv], nth(1, st)),
                nth(2, st)
            ]
        }
    }
}

/// Concrete type-parameter substitution of the specialization being rewritten, or nil outside one.
pub fn xa_tr_sub_of(tps: Val) -> Val {
    let h = xa_avl_get(" ?sub", tps);
    if h.is_none() {
        None
    } else {
        tail(h)
    }
}

/// Tests whether the rewriter is walking a template's abstract check copy.
pub fn xa_tr_abs_p(tps: Val) -> Val {
    xa_sb_has_p(" ?abs", tps)
}

/// Tests whether a template type variable carries a given trait among its declared bounds (abstract mode only).
pub fn xa_tr_tv_bound_p(nm: Val, tlow: Val, tps: Val) -> Val {
    let h = xa_avl_get(nm, tps);
    if (!h.is_none()) {
        (if pairp(tail(h)) { xa_tr_eff_member_p(tlow, tail(h)) } else { None })
    } else {
        None
    }
}

/// Rewrites the declared type of one `(name T)` / `(name . T)` binder under a specialization's substitution.
pub fn xa_tr_subst_binder(v: Val, sub: Val) -> Val {
    if (sub.is_none() || pairp(v).is_none()) {
        v
    } else if pairp(tail(v)) {
        cons(head(v), cons(xa_tr_subst_env(nth(1, v), sub), tail(tail(v))))
    } else if tail(v).is_none() {
        v
    } else {
        cons(head(v), xa_tr_subst_env(tail(v), sub))
    }
}

/// Rewrites the declared types of a proper binder list (lambda parameters, `bind` binders) under a substitution.
pub fn xa_tr_subst_plist(ps: Val, sub: Val) -> Val {
    if (al_truthy(&(sub)) && pairp(ps) && al_truthy(&(xa_proper_list_p(ps)))) {
        xa_tr_subst_params(ps, sub, None)
    } else {
        ps
    }
}

/// Rewrites a list of argument expressions, returning `(arguments types state)`.
pub fn xa_tr_rw_args(xs: Val, env: Val, tps: Val, ctx: Val, st: Val, acc: Val, tacc: Val) -> Val {
    if pairp(xs).is_none() {
        vec![reverse(acc), reverse(tacc), st]
    } else {
        let r = xa_tr_rw_expr(head(xs), env, tps, ctx, st);
        xa_tr_rw_args(tail(xs), env, tps, ctx, nth(2, r), cons(nth(0, r), acc), cons(nth(1, r), tacc))
    }
}

/// Rewrites a body form list, returning `(forms type-of-last state)`.
pub fn xa_tr_rw_body(xs: Val, env: Val, tps: Val, ctx: Val, st: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        vec![reverse(acc), None, st]
    } else {
        let r = xa_tr_rw_expr(head(xs), env, tps, ctx, st);
        if pairp(tail(xs)) {
            xa_tr_rw_body(tail(xs), env, tps, ctx, nth(2, r), cons(nth(0, r), acc))
        } else {
            vec![reverse(cons(nth(0, r), acc)), nth(1, r), nth(2, r)]
        }
    }
}

/// Rewrites `let` / `let*` / `par-let` bindings, extending the inference environment as it goes. Inside a
/// specialization each binder's declared type is instantiated, so `((tmp a) x)` binds `tmp` at the concrete type.
pub fn xa_tr_rw_bnds(bnds: Val, ienv: Val, benv: Val, seq: Val, tps: Val, ctx: Val, st: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        vec![reverse(acc), benv, st]
    } else {
        let b = head(bnds);
        let v = xa_tr_subst_binder((if pairp(b) { head(b) } else { b }), xa_tr_sub_of(tps));
        let init = (if (pairp(b) && pairp(tail(b))) { nth(1, b) } else { None });
        let nm = (if symbolp(v) { xa_tr_chk_local(string_downcase(v.to_string())) } else { (if (pairp(v) && symbolp(head(v))) { xa_tr_chk_local(string_downcase(head(v).to_string())) } else { None }) });
        let dty = (if pairp(v).is_none() { None } else { (if pairp(tail(v)) { nth(1, v) } else { (if tail(v).is_none() { None } else { tail(v) }) }) });
        let r = xa_tr_rw_expr(init, ienv, tps, ctx, st);
        let ity = (if (nth(1, r)).is_none() { xa_tr_adt_field_ty(init, ienv, ctx) } else { nth(1, r) });
        let ty = (if dty.is_none() { ity } else { dty });
        let benv2 = (if nm.is_none() { benv } else { xa_avl_put(nm, ty, benv) });
        let nb = (if pairp(b) { cons(v, cons(nth(0, r), tail(tail(b)))) } else { b });
        xa_tr_rw_bnds(tail(bnds), (if al_truthy(&(seq)) { benv2 } else { ienv }), benv2, seq, tps, ctx, nth(2, r), cons(nb, acc))
    }
}

/// Rewrites `cond` clauses, joining the result types of every arm.
pub fn xa_tr_rw_cls(cls: Val, env: Val, tps: Val, ctx: Val, st: Val, acc: Val, ty: Val, first: Val) -> Val {
    if pairp(cls).is_none() {
        vec![reverse(acc), ty, st]
    } else {
        let c = head(cls);
        let r = xa_tr_rw_body((if pairp(c) { c } else { None }), env, tps, ctx, st, None);
        xa_tr_rw_cls(tail(cls), env, tps, ctx, nth(2, r), cons((if pairp(c) { nth(0, r) } else { c }), acc), (if al_truthy(&(first)) { nth(1, r) } else { xa_tr_join_ty(ty, nth(1, r)) }), None)
    }
}

/// Rewrites `case` clause bodies while leaving the key datums of each clause intact; `sv` names the scrutinee
/// variable when this `case` is a lowered ADT `match`, so each arm knows the variant its tag selects.
pub fn xa_tr_rw_case_cls(cls: Val, sv: Val, env: Val, tps: Val, ctx: Val, st: Val, acc: Val) -> Val {
    if pairp(cls).is_none() {
        vec![reverse(acc), st]
    } else {
        let c = head(cls);
        let benv = (if pairp(c) { xa_tr_case_arm_env(sv, head(c), env) } else { env });
        let r = xa_tr_rw_body((if pairp(c) { tail(c) } else { None }), benv, tps, ctx, st, None);
        xa_tr_rw_case_cls(tail(cls), sv, env, tps, ctx, nth(2, r), cons((if pairp(c) { cons(head(c), nth(0, r)) } else { c }), acc))
    }
}

/// Rewrites `match` clause bodies with every pattern binder bound as an unknown local.
pub fn xa_tr_rw_match_cls(cls: Val, env: Val, tps: Val, ctx: Val, st: Val, acc: Val) -> Val {
    if pairp(cls).is_none() {
        vec![reverse(acc), st]
    } else {
        let c = head(cls);
        let benv = (if pairp(c) { xa_tr_pat_env(vec![head(c)], env) } else { env });
        let r = xa_tr_rw_body((if pairp(c) { tail(c) } else { None }), benv, tps, ctx, st, None);
        xa_tr_rw_match_cls(tail(cls), env, tps, ctx, nth(2, r), cons((if pairp(c) { cons(head(c), nth(0, r)) } else { c }), acc))
    }
}

/// Checks every argument of a resolved trait method call against the instantiated signature.
pub fn xa_tr_chk_args(ps: Val, tys: Val, tp: Val, dty: Val, mdisp: Val, i: Val) -> Val {
    if ps.is_none() {
        true
    } else {
        let want = xa_tr_subst_tp(tail(head(ps)), tp, dty);
        let got = (if pairp(tys) { head(tys) } else { None });
        if (got.is_none() || (xa_tr_ty_key(want) == "any") || (xa_tr_ty_key(got) == xa_tr_ty_key(want))) {
            xa_tr_chk_args(tail(ps), (if pairp(tys) { tail(tys) } else { None }), tp, dty, mdisp, (i + 1))
        } else {
            panic!("{}", concat("Type error: argument ", concat((i + 1).to_string(), concat(" of trait method ", concat(mdisp, concat(" expects ", concat(xa_tr_ty_show(want), concat(" but got ", xa_tr_ty_show(got)))))))));
        }
    }
}

/// Declared parameter types of a trait method instantiated at the receiver type.
pub fn xa_tr_stub_ptys(ps: Val, tp: Val, dty: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        xa_tr_stub_ptys(tail(ps), tp, dty, cons(xa_tr_subst_tp(tail(head(ps)), tp, dty), acc))
    }
}

/// Typed stub parameters `((p0 T0) (p1 T1) ...)` over a list of parameter types.
pub fn xa_tr_stub_params(ptys: Val, i: Val, acc: Val) -> Val {
    if pairp(ptys).is_none() {
        reverse(acc)
    } else {
        xa_tr_stub_params(tail(ptys), (i + 1), cons(vec![string_to_symbol(concat("p", i.to_string())), head(ptys)], acc))
    }
}

/// Binds each argument of a stubbed call to a fresh `__xat_a<i>` temporary, returning the `let` binding list.
pub fn xa_tr_stub_tmps(args: Val, i: Val, acc: Val) -> Val {
    if pairp(args).is_none() {
        reverse(acc)
    } else {
        xa_tr_stub_tmps(tail(args), (i + 1), cons(vec![string_to_symbol(concat("__xat_a", i.to_string())), head(args)], acc))
    }
}

/// Capability clause re-declaring a trait method's normalized effects (lowercase `!cap` names) on its stub type, or
/// `!pure` when it is pure (omitting the 3rd `fn` slot would leave the stub unannotated and require `!dyn` in any
/// module that also has escaping effectful closures).
pub fn xa_tr_stub_caps(effs: Val) -> Val {
    if effs.is_none() {
        sym("!pure")
    } else if tail(effs).is_none() {
        string_to_symbol(head(effs))
    } else {
        xa_tr_syms(effs, None)
    }
}

/// Stands in for a trait method call on a template type variable inside the template's abstract check copy:
///   (let ((__xat_a0 arg0) ...)
///     (let ((__xat_stub (__xa_uniq nil (lambda ((p0 T0) ...) -> R (error ...)) '(fn (T0 ...) R !eff))))
///       (funcall __xat_stub __xat_a0 ...)))
/// (the typed binder in the shape macro expansion gives every annotated `let`). The arguments are evaluated first,
/// outside every generated binder, and the declared function type carries the method's exact signature and
/// effects (`!pure` when pure) at that type variable, so the typechecker and capability checker see the call the
/// trait declares while no impl is chosen. The copy is never called, so the stub body never runs.
pub fn xa_tr_stub_call(mrec: Val, tp: Val, dty: Val, args: Val) -> Val {
    let ptys = xa_tr_stub_ptys(nth(2, mrec), tp, dty, None);
    let rty = xa_tr_subst_tp(nth(3, mrec), tp, dty);
    let fty = vec![sym("fn"), ptys, rty, xa_tr_stub_caps(nth(4, mrec))];
    let lam = vec![
        sym("lambda"),
        xa_tr_stub_params(ptys, 0, None),
        sym("->"),
        rty,
        vec![sym("error"), concat("unreachable trait method stub ", nth(1, mrec))]
    ];
    let tmps = xa_tr_stub_tmps(args, 0, None);
    vec![
        sym("let"),
        tmps,
        vec![
            sym("let"),
            vec![vec![sym("__xat_stub"), vec![sym("__xa_uniq"), None, lam, vec![sym("quote"), fty]]]],
            cons(sym("funcall"), cons(sym("__xat_stub"), xa_tr_binder_syms(tmps, None)))
        ]
    ]
}

/// The binder symbols of a `let` binding list, in order.
pub fn xa_tr_binder_syms(bnds: Val, acc: Val) -> Val {
    if pairp(bnds).is_none() {
        reverse(acc)
    } else {
        xa_tr_binder_syms(tail(bnds), cons(head(head(bnds)), acc))
    }
}

/// Looks up the generated helper of one trait method at a concrete receiver type, named or structured.
pub fn xa_tr_impl_hit(tlow: Val, dty: Val, hn: Val, ctx: Val) -> Val {
    let ident = xa_tr_ty_ident(dty);
    if ident.is_none() {
        None
    } else {
        xa_avl_get(concat("im:", concat(tlow, concat("|", concat(ident, concat("|", hn))))), ctx)
    }
}

/// Resolves a concrete trait-method call directly to its impl helper, with zero runtime dispatch. A receiver
/// typed by a type parameter is only legal inside a template's abstract check copy, and only when the trait is
/// among that variable's declared bounds; it becomes a typed stub there (`xa-tr-stub-call`). A structured
/// receiver with no impl of its own shape goes to the parameterized impl of its constructor.
pub fn xa_tr_rw_method(hn: Val, args: Val, tys: Val, tps: Val, ctx: Val, st: Val) -> Val {
    let tlow = tail(xa_avl_get(concat("m:", hn), ctx));
    let trec = tail(xa_avl_get(concat("t:", tlow), ctx));
    let tdisp = nth(0, trec);
    let tp = nth(1, trec);
    let mrec = xa_tr_find_method(nth(2, trec), hn);
    let ps = nth(2, mrec);
    let mdisp = nth(1, mrec);
    let _ar = if (xa_list_len(args) == xa_list_len(ps)) {
        true
    } else {
        panic!("{}", concat("Type error: trait method ", concat(mdisp, concat(" expects ", concat(xa_list_len(ps).to_string(), " arguments")))))
    };
    let dty = nth(nth(5, mrec), tys);
    let dname = xa_tr_tyname(dty);
    let _u = if dty.is_none() {
        panic!("{}", concat("Type error: cannot infer the receiver type of trait method ", mdisp))
    } else {
        true
    };
    let tvar = (if al_truthy(&(dname)) { xa_sb_has_p(dname, tps) } else { None });
    let _tv = if (al_truthy(&(tvar)) && (xa_tr_tv_bound_p(dname, tlow, tps)).is_none()) {
        panic!("{}", concat("Type error: type parameter ", concat(dname, concat(" lacks required trait constraint ", tdisp))))
    } else {
        true
    };
    let rty = xa_tr_subst_tp(nth(3, mrec), tp, dty);
    let _ck = xa_tr_chk_args(ps, tys, tp, dty, mdisp, 0);
    let impl_ = (if al_truthy(&(tvar)) { None } else { xa_tr_impl_hit(tlow, dty, hn, ctx) });
    if al_truthy(&(tvar)) {
        vec![xa_tr_stub_call(mrec, tp, dty, args), rty, st]
    } else if (!impl_.is_none()) {
        vec![cons(string_to_symbol(tail(impl_)), args), rty, st]
    } else {
        xa_tr_rw_bmethod(hn, args, tps, ctx, st, tlow, tdisp, tp, mrec, dty, rty)
    }
}

/// Resolves a trait-method call whose receiver is a structured type through the parameterized impl of its
/// constructor: the impl's type parameters are bound from the receiver, every element constraint is enforced,
/// and the method template is monomorphized once per receiver type under the impl helper name of the shared
/// naming contract (`(Ord (list i64))` reaches `__xat_impl_ord_list_i64_cmp`). A recursive call on the same
/// receiver type finds that instance already queued, so the specialized body keeps its own tail recursion.
/// Inside a template's abstract check copy the call becomes a typed stub instead, once the bounds of the
/// template's own type variables are shown to cover the impl's element constraints.
pub fn xa_tr_rw_bmethod(hn: Val, args: Val, tps: Val, ctx: Val, st: Val, tlow: Val, tdisp: Val, tp: Val, mrec: Val, dty: Val, rty: Val) -> Val {
    let head_2 = (if (pairp(dty) && al_truthy(&(xa_proper_list_p(dty)))) { xa_tr_ty_head(dty) } else { None });
    let pr = if head_2.is_none() {
        None
    } else {
        xa_avl_get(concat("p:", concat(tlow, concat("|", head_2))), ctx)
    };
    let _im = if pr.is_none() {
        panic!("{}", concat("Type error: type ", concat(xa_tr_ty_disp_of(dty, ctx), concat(" does not implement trait ", tdisp))))
    } else {
        true
    };
    let rec = tail(pr);
    let targs = nth(1, rec);
    let tas = tail(dty);
    let _ar = if (xa_list_len(targs) == xa_list_len(tas)) {
        true
    } else {
        panic!("{}", concat("Type error: type ", concat(xa_tr_ty_show(dty), concat(" does not implement trait ", tdisp))))
    };
    let tyenv = xa_tr_zip_env(targs, tas, None);
    let itps = nth(0, rec);
    let itys = xa_tr_env_tys(itps, tyenv, None);
    if al_truthy(&(xa_tr_abs_p(tps))) {
        let _en = xa_tr_chk_entail(itps, itys, tps, ctx, tdisp);
        vec![xa_tr_stub_call(mrec, tp, dty, args), rty, st]
    } else {
        let _el = xa_tr_chk_impls(itps, itys, ctx);
        let _sp = xa_tr_chk_conc_supers(xa_tr_all_supers(tlow, ctx), dty, tdisp, ctx);
        let comp = xa_tr_ty_comp(dty);
        let _c = if comp.is_none() {
            panic!("{}", concat("Type error: type ", concat(xa_tr_ty_show(dty), concat(" cannot instantiate trait ", tdisp))))
        } else {
            true
        };
        let tmpl = xa_tr_bimpl_name(tlow, xa_tr_zenc(head_2), hn);
        let own = xa_avl_get(concat("io:", tmpl), ctx);
        let spec = xa_tr_impl_name_c(tlow, comp, hn);
        let st1 = xa_tr_enqueue(tmpl, spec, vec![xa_tr_ty_ident(dty)], itys, tyenv, (if own.is_none() { None } else { tail(own) }), st);
        vec![cons(string_to_symbol(spec), args), rty, st1]
    }
}

/// Re-checks every supertrait obligation at the concrete type one parameterized impl is instantiated for. Pass
/// A proves the obligation structurally over the whole constructor; this proves it again for the exact element
/// types the call supplies, so `(cmp (list (make-NoEq 1)) ...)` is rejected when `NoEq` has no `Eq` impl even
/// though `(list a)` does have one for every `a` that is `Eq`.
pub fn xa_tr_chk_conc_supers(ss: Val, dty: Val, tdisp: Val, ctx: Val) -> Val {
    if ss.is_none() {
        true
    } else if al_truthy(&(xa_tr_has_impl_p(head(ss), dty, ctx, 0))) {
        xa_tr_chk_conc_supers(tail(ss), dty, tdisp, ctx)
    } else {
        panic!("{}", concat("Type error: type ", concat(xa_tr_ty_show(dty), concat(" must implement supertrait ", concat(xa_tr_trait_disp(head(ss), ctx), concat(" required by ", tdisp))))));
    }
}

/// Requires every trait of a callee constraint among the bounds of the template type variable bound to it.
pub fn xa_tr_chk_tv_traits(traits: Val, nm: Val, tps: Val) -> Val {
    if traits.is_none() {
        true
    } else if al_truthy(&(xa_tr_tv_bound_p(nm, string_downcase(head(traits)), tps))) {
        xa_tr_chk_tv_traits(tail(traits), nm, tps)
    } else {
        panic!("{}", concat("Type error: type parameter ", concat(nm, concat(" lacks required trait constraint ", head(traits)))));
    }
}

/// Entailment of one constraint by an open type argument inside a template's abstract check copy: the type's
/// constructor must carry a parameterized impl of the trait. The impl's own element constraints are enforced
/// when an instance is built, at the concrete types the caller supplies there.
pub fn xa_tr_chk_abs_traits(traits: Val, ty: Val, ctx: Val) -> Val {
    let h = (if (pairp(ty) && al_truthy(&(xa_proper_list_p(ty)))) { xa_tr_ty_head(ty) } else { None });
    if h.is_none() {
        panic!("{}", concat("Type error: type ", concat(xa_tr_ty_show(ty), " cannot instantiate a trait-constrained type parameter")));
    } else {
        xa_tr_chk_abs_loop(traits, ty, h, ctx)
    }
}

/// Checks one open type argument against each trait of a bound, by the parameterized impls of its constructor.
pub fn xa_tr_chk_abs_loop(traits: Val, ty: Val, h: Val, ctx: Val) -> Val {
    if traits.is_none() {
        true
    } else if al_truthy(&(xa_sb_has_p(concat("p:", concat(string_downcase(head(traits)), concat("|", h))), ctx))) {
        xa_tr_chk_abs_loop(tail(traits), ty, h, ctx)
    } else {
        panic!("{}", concat("Type error: type ", concat(xa_tr_ty_show(ty), concat(" does not implement trait ", head(traits)))));
    }
}

/// Checks the trait constraints of one constrained generic call made inside a template's abstract check copy: a
/// type argument that is one of the template's own type variables must carry every trait the callee requires
/// (bounded polymorphism), a concrete one must be a named type implementing each of them, and a structured one
/// must have a parameterized impl of each.
pub fn xa_tr_chk_entail(cps: Val, tys: Val, tps: Val, ctx: Val, fname: Val) -> Val {
    if cps.is_none() {
        true
    } else {
        let ty = head(tys);
        let nm = xa_tr_tyname(ty);
        let _c = (if (al_truthy(&(nm)) && al_truthy(&(xa_sb_has_p(nm, tps)))) { xa_tr_chk_tv_traits(tail(head(cps)), nm, tps) } else { (if (!nm.is_none()) { xa_tr_chk_one_impl(tail(head(cps)), ty, ctx) } else { (if pairp(ty) { xa_tr_chk_abs_traits(tail(head(cps)), ty, ctx) } else { panic!("{}", concat("Type error: type ", concat(xa_tr_ty_show(ty), concat(" cannot instantiate type parameter ", concat(head(head(cps)), concat(" of ", fname)))))) }) }) });
        xa_tr_chk_entail(tail(cps), tail(tys), tps, ctx, fname)
    }
}

/// Rewrites a call of a constrained generic to its monomorphized instance, queueing the instance. Inside a
/// template's abstract check copy the call goes to the callee's own check copy instead, once the bounds of the
/// template's type variables are shown to cover the callee's constraints; no instance is queued from there.
pub fn xa_tr_rw_generic(hn: Val, args: Val, tys: Val, tps: Val, ctx: Val, st: Val) -> Val {
    let g = tail(xa_avl_get(concat("g:", hn), ctx));
    let ps = nth(2, g);
    let cps = nth(8, g);
    let tpset = nth(9, g);
    let _ar = if (xa_list_len(args) == xa_list_len(ps)) {
        true
    } else {
        panic!("{}", concat("Type error: constrained generic ", concat(hn, concat(" expects ", concat(xa_list_len(ps).to_string(), " arguments")))))
    };
    let tyenv = xa_tr_unify_params(ps, tys, tpset, None);
    let tyargs = xa_tr_cp_types(cps, tyenv, hn, None);
    let rty = (if al_truthy(&(nth(3, g))) { xa_tr_inst_ty(nth(4, g), tyenv, tpset) } else { None });
    if al_truthy(&(xa_tr_abs_p(tps))) {
        let _en = xa_tr_chk_entail(cps, tyargs, tps, ctx, hn);
        vec![cons(string_to_symbol(xa_tr_chk_name(hn)), args), rty, st]
    } else {
        let idents = xa_tr_cp_idents(tyargs, cps, hn, None);
        let _im = xa_tr_chk_impls(cps, tyargs, ctx);
        let spec = xa_tr_spec_name(hn, xa_tr_cp_comps(tyargs, cps, hn, None));
        let st1 = xa_tr_enqueue(hn, spec, idents, tyargs, None, None, st);
        vec![cons(string_to_symbol(spec), args), rty, st1]
    }
}

/// Tests whether a substituted type still mentions an unbound type parameter, making it unusable.
pub fn xa_tr_ty_open_p(ty: Val, tpset: Val) -> Val {
    xa_tr_ty_open_loop(vec![ty], tpset)
}

/// Explicit-stack scan for leftover type parameters inside a substituted type expression.
pub fn xa_tr_ty_open_loop(stk: Val, tpset: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if x.is_none() {
            xa_tr_ty_open_loop(rem, tpset)
        } else if symbolp(x) {
            if al_truthy(&(xa_sb_has_p(string_downcase(x.to_string()), tpset))) {
                true
            } else {
                xa_tr_ty_open_loop(rem, tpset)
            }
        } else if pairp(x) {
            xa_tr_ty_open_loop(cons(head(x), cons(tail(x), rem)), tpset)
        } else {
            xa_tr_ty_open_loop(rem, tpset)
        }
    }
}

/// Rewrites one call form, resolving trait methods and constrained generics by their argument types.
pub fn xa_tr_rw_call(hn: Val, e: Val, env: Val, tps: Val, ctx: Val, st: Val) -> Val {
    let r = xa_tr_rw_args(tail(e), env, tps, ctx, st, None, None);
    if al_truthy(&(xa_tr_env_has_p(hn, env))) {
        vec![cons(head(e), nth(0, r)), None, nth(2, r)]
    } else if al_truthy(&(xa_sb_has_p(concat("f:", hn), ctx))) {
        vec![cons(head(e), nth(0, r)), xa_tr_call_ty(hn, nth(1, r), nth(0, r), ctx), nth(2, r)]
    } else if al_truthy(&(xa_sb_has_p(concat("m:", hn), ctx))) {
        xa_tr_rw_method(hn, nth(0, r), nth(1, r), tps, ctx, nth(2, r))
    } else if al_truthy(&(xa_sb_has_p(concat("g:", hn), ctx))) {
        xa_tr_rw_generic(hn, nth(0, r), nth(1, r), tps, ctx, nth(2, r))
    } else if (string_find(hn, "__xat__chk", 0) >= 0) {
        panic!("{}", concat("Trait error: forbidden internal compiler name ", concat(hn, ": a template check copy is never callable")));
    } else {
        vec![cons(head(e), nth(0, r)), xa_tr_call_ty(hn, nth(1, r), nth(0, r), ctx), nth(2, r)]
    }
}

/// Rewrites a `lambda`, binding its parameters before walking the body. Inside a specialization the parameter and
/// return annotations are instantiated at the concrete types.
pub fn xa_tr_rw_lambda(hd: Val, args: Val, env: Val, tps: Val, ctx: Val, st: Val) -> Val {
    let lh = xa_parse_lambda_hdr(args);
    let sub = xa_tr_sub_of(tps);
    let lps = xa_tr_subst_plist(nth(0, lh), sub);
    let lret = (if sub.is_none() { nth(3, lh) } else { xa_tr_subst_env(nth(3, lh), sub) });
    let benv = xa_tr_params_env(lps, env);
    let r = xa_tr_rw_body(nth(4, lh), benv, tps, ctx, st, None);
    let pfx = (if al_truthy(&(nth(2, lh))) { vec![hd, lps, sym("->"), lret] } else { vec![hd, lps] });
    vec![xa_append_fast(pfx, nth(0, r)), None, nth(2, r)]
}

/// Rewrites `bind` / `mv-let`: the producer under the enclosing scope, the body with every bare or typed `(x T)`
/// binder in scope at its declared type (instantiated inside a specialization); the form takes the body's type.
pub fn xa_tr_rw_bind(hd: Val, args: Val, e: Val, env: Val, tps: Val, ctx: Val, st: Val) -> Val {
    if (pairp(args) && pairp(tail(args))).is_none() {
        vec![e, None, st]
    } else {
        let bnds = xa_tr_subst_plist(head(args), xa_tr_sub_of(tps));
        let rp = xa_tr_rw_expr(nth(1, args), env, tps, ctx, st);
        let benv = if al_truthy(&(xa_proper_list_p(bnds))) {
            xa_tr_params_env(bnds, env)
        } else {
            xa_tr_pat_env(vec![bnds], env)
        };
        let r = xa_tr_rw_body(tail(tail(args)), benv, tps, ctx, nth(2, rp), None);
        vec![cons(hd, cons(bnds, cons(nth(0, rp), nth(0, r)))), nth(1, r), nth(2, r)]
    }
}

/// Rewrites `__xa_uniq`, instantiating its quoted type annotation inside a specialization.
pub fn xa_tr_rw_uniq(hd: Val, args: Val, env: Val, tps: Val, ctx: Val, st: Val) -> Val {
    let r = xa_tr_rw_args(args, env, tps, ctx, st, None, None);
    let q0 = xa_nth_safe(2, args);
    let qq = (pairp(q0) && (symbolp(head(q0)) && ((head(q0).to_string() == "quote") && pairp(tail(q0)))));
    let sub = xa_tr_sub_of(tps);
    let q = if (al_truthy(&(qq)) && al_truthy(&(sub))) {
        vec![sym("quote"), xa_tr_subst_env(nth(1, q0), sub)]
    } else {
        q0
    };
    let ra = nth(0, r);
    let na = if (al_truthy(&(qq)) && al_truthy(&(sub))) {
        cons(head(ra), cons(nth(1, ra), cons(q, tail(tail(tail(ra))))))
    } else {
        ra
    };
    vec![
        cons(hd, na),
        (if al_truthy(&(qq)) { nth(1, q) } else { xa_nth_safe(1, nth(1, r)) }),
        nth(2, r)
    ]
}

/// Rewrites one compound form, dispatching the binding forms before ordinary calls.
pub fn xa_tr_rw_form(hd: Val, hn: Val, args: Val, e: Val, env: Val, tps: Val, ctx: Val, st: Val) -> Val {
    if al_truthy(&(xa_str_in(hn, "quote", "__xa_vec_lit"))) {
        vec![e, (if (hn == "quote") { xa_tr_quote_ty(args) } else { sym("vec") }), st]
    } else if al_truthy(&(xa_str_in(hn, "let", "let*", "par-let"))) {
        let seq = (hn == "let*");
        let rb = xa_tr_rw_bnds(head(args), env, env, seq, tps, ctx, st, None);
        let r = xa_tr_rw_body(tail(args), nth(1, rb), tps, ctx, nth(2, rb), None);
        vec![cons(hd, cons(nth(0, rb), nth(0, r))), nth(1, r), nth(2, r)]
    } else if (hn == "lambda") {
        xa_tr_rw_lambda(hd, args, env, tps, ctx, st)
    } else if al_truthy(&(xa_str_in(hn, "mv-let", "bind"))) {
        xa_tr_rw_bind(hd, args, e, env, tps, ctx, st)
    } else if (hn == "if") {
        let r = xa_tr_rw_args(args, env, tps, ctx, st, None, None);
        vec![
            cons(hd, nth(0, r)),
            if (xa_list_len(args) == 3) {
                xa_tr_join_ty(nth(1, nth(1, r)), nth(2, nth(1, r)))
            } else {
                None
            },
            nth(2, r)
        ]
    } else if (hn == "cond") {
        let r = xa_tr_rw_cls(args, env, tps, ctx, st, None, None, true);
        vec![cons(hd, nth(0, r)), nth(1, r), nth(2, r)]
    } else if (hn == "case") {
        let rk = xa_tr_rw_expr(head(args), env, tps, ctx, st);
        let r = xa_tr_rw_case_cls(tail(args), xa_tr_case_tag_var(head(args)), env, tps, ctx, nth(2, rk), None);
        vec![cons(hd, cons(nth(0, rk), nth(0, r))), None, nth(1, r)]
    } else if (hn == "match") {
        let rk = xa_tr_rw_expr(head(args), env, tps, ctx, st);
        let r = xa_tr_rw_match_cls(tail(args), env, tps, ctx, nth(2, rk), None);
        vec![cons(hd, cons(nth(0, rk), nth(0, r))), None, nth(1, r)]
    } else if (hn == "recv-match") {
        let r = xa_tr_rw_match_cls(args, env, tps, ctx, st, None);
        vec![cons(hd, nth(0, r)), None, nth(1, r)]
    } else if al_truthy(&(xa_str_in(hn, "progn", "with-arena", "catch-return"))) {
        let r = xa_tr_rw_body(args, env, tps, ctx, st, None);
        vec![cons(hd, nth(0, r)), nth(1, r), nth(2, r)]
    } else if (hn == "__xa_uniq") {
        xa_tr_rw_uniq(hd, args, env, tps, ctx, st)
    } else {
        xa_tr_rw_call(hn, e, env, tps, ctx, st)
    }
}

/// Receiver type of an integer literal during trait dispatch, matching `xa-typ-int-lit-type` exactly: a 61-bit
/// fixnum is `i64`; a BigInt literal still inside the signed 64-bit window stays unknown, because the
/// `allowbig` codegen path legitimately takes one where an `i64` is declared; anything wider is the exact
/// `int`, so `(sq 1000000000000000000000000)` dispatches to `(impl (Dbl int) ...)` instead of failing to infer
/// a receiver at all.
pub fn xa_tr_lit_ty(e: Val) -> Val {
    if al_truthy(&(xa_fixnum_fits(e))) {
        sym("i64")
    } else if ((e >= -9223372036854775808) && (e <= 9223372036854775807)) {
        None
    } else {
        sym("int")
    }
}

/// Rewrites one expression, returning `(rewritten-form inferred-type state)`.
pub fn xa_tr_rw_expr(e: Val, env: Val, tps: Val, ctx: Val, st: Val) -> Val {
    if e.is_none() {
        vec![e, None, st]
    } else if stringp(e) {
        vec![e, sym("str"), st]
    } else if f64p(e) {
        vec![e, sym("f64"), st]
    } else if numberp(e) {
        vec![e, xa_tr_lit_ty(e), st]
    } else if symbolp(e) {
        let s = string_downcase(e.to_string());
        if (al_truthy(&(xa_sb_has_p(concat("m:", s), ctx))) && (xa_tr_env_has_p(s, env)).is_none()) {
            panic!("{}", concat("Unbound variable: ", s));
        } else {
            vec![e, (if (s == "t") { sym("bool") } else { xa_tr_env_ty(s, env) }), st]
        }
    } else if pairp(e).is_none() {
        vec![e, None, st]
    } else if symbolp(head(e)).is_none() {
        let r = xa_tr_rw_args(e, env, tps, ctx, st, None, None);
        vec![nth(0, r), None, nth(2, r)]
    } else {
        xa_tr_rw_form(head(e), string_downcase(head(e).to_string()), tail(e), e, env, tps, ctx, st)
    }
}

/// Validates a `(a Trait ...)` constraint list and returns its trait names.
pub fn xa_tr_cnames(xs: Val, fname: Val, nm: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (pairp(xs) && symbolp(head(xs)) && head(xs).is_none().is_none()) {
        xa_tr_cnames(tail(xs), fname, nm, cons(head(xs).to_string(), acc))
    } else {
        panic!("{}", concat("Type error: invalid trait constraint on type parameter ", concat(nm, concat(" of ", fname))));
    }
}

/// Collects the trait-constrained type parameters of one `def` header in declaration order.
pub fn xa_tr_hdr_cparams(ps: Val, fname: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else if pairp(head(ps)) {
        xa_tr_hdr_cparams(tail(ps), fname, cons(
            cons(
                string_downcase(head(head(ps)).to_string()),
                xa_tr_cnames(tail(head(ps)), fname, head(head(ps)).to_string(), None)
            ),
            acc
        ))
    } else {
        xa_tr_hdr_cparams(tail(ps), fname, acc)
    }
}

/// Fails closed when a constraint names a trait the program never declared.
pub fn xa_tr_chk_traits(traits: Val, nm: Val, fname: Val, ctx: Val) -> Val {
    if traits.is_none() {
        true
    } else if al_truthy(&(xa_sb_has_p(concat("t:", string_downcase(head(traits))), ctx))) {
        xa_tr_chk_traits(tail(traits), nm, fname, ctx)
    } else {
        panic!("{}", concat("Type error: unknown trait ", concat(head(traits), concat(" in constraint on type parameter ", concat(nm, concat(" of ", fname))))));
    }
}

/// Validates every constraint of one constrained generic header.
pub fn xa_tr_chk_cparams(cps: Val, fname: Val, ctx: Val) -> Val {
    if cps.is_none() {
        true
    } else {
        let _c = xa_tr_chk_traits(tail(head(cps)), head(head(cps)), fname, ctx);
        xa_tr_chk_cparams(tail(cps), fname, ctx)
    }
}

/// Bounds of one constrained type parameter with the transitive supertraits of each declared bound appended, so
/// a `(a Ord)` parameter of a generic whose trait declares `:super (Eq a)` also carries `Eq`: its body may call
/// a supertrait method on `a` directly and pass `a` on to a generic constrained by the supertrait alone.
pub fn xa_tr_close_bounds(traits: Val, ctx: Val) -> Val {
    xa_tr_close_bounds_loop(traits, ctx, reverse(traits))
}

/// Appends the supertrait closure of each declared bound onto the reversed bound list.
pub fn xa_tr_close_bounds_loop(todo: Val, ctx: Val, acc: Val) -> Val {
    if todo.is_none() {
        reverse(acc)
    } else {
        xa_tr_close_bounds_loop(tail(todo), ctx, xa_tr_push_supers(xa_tr_all_supers(string_downcase(head(todo)), ctx), ctx, acc))
    }
}

/// Pushes one supertrait closure onto a reversed bound list, skipping the traits it already names.
pub fn xa_tr_push_supers(ss: Val, ctx: Val, acc: Val) -> Val {
    if ss.is_none() {
        acc
    } else {
        xa_tr_push_supers(tail(ss), ctx, if al_truthy(&(xa_tr_eff_member_p(head(ss), xa_tr_low_list(acc, None)))) {
            acc
        } else {
            cons(xa_tr_trait_disp(head(ss), ctx), acc)
        })
    }
}

/// Closes the bounds of every constrained type parameter of one generic header under supertraits.
pub fn xa_tr_cps_with_supers(cps: Val, ctx: Val, acc: Val) -> Val {
    if cps.is_none() {
        reverse(acc)
    } else {
        xa_tr_cps_with_supers(tail(cps), ctx, cons(cons(head(head(cps)), xa_tr_close_bounds(tail(head(cps)), ctx)), acc))
    }
}

/// Records one definition as either a constrained generic template or a plain callable signature. Slot 11 keeps
/// the header's effect parameters, which `xa-parse-fn-hdr` reports apart from the type parameters of slot 10 and
/// which every specialization must re-declare for its own `!e` capability spec to parse. A method template of a
/// parameterized impl is always recorded as a template, even when the impl constrains none of its type
/// parameters, so one worklist monomorphizes constrained and unconstrained blanket impls alike.
pub fn xa_tr_add_sig(f: Val, ctx: Val) -> Val {
    let hdr = nth(1, f);
    let hi = xa_parse_fn_hdr(hdr, "Function error");
    let fname = nth(0, hi);
    let alltp = nth(2, hi);
    let eps = nth(3, hi);
    let tpset = xa_str_list_to_avl(alltp, None);
    let cps0 = (if pairp(hdr) { xa_tr_hdr_cparams(tail(hdr), fname, None) } else { None });
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let ret = (if al_truthy(&(nth(0, sig))) { nth(1, sig) } else { None });
    if (cps0.is_none() && xa_tr_bimpl_name_p(fname).is_none()) {
        xa_avl_put(
            concat("f:", fname),
            vec![nth(2, f), (if al_truthy(&(xa_tr_ty_open_p(ret, tpset))) { None } else { ret }), tpset, ret],
            ctx
        )
    } else {
        let _c = xa_tr_chk_cparams(cps0, fname, ctx);
        xa_avl_put(
            concat("g:", fname),
            vec![
                head(f),
                hdr,
                nth(2, f),
                nth(0, sig),
                nth(1, sig),
                nth(2, sig),
                nth(3, sig),
                nth(4, sig),
                xa_tr_cps_with_supers(cps0, ctx, None),
                tpset,
                alltp,
                eps
            ],
            ctx
        )
    }
}

/// Collects every definition signature of the expanded program before monomorphization runs, reading a definition
/// left wrapped by module flattening through its `__xa_mod_top` wrapper, and records macro and FFI import names
/// (`x:`) so no trait method can take one.
pub fn xa_tr_collect_sigs(forms: Val, ctx: Val) -> Val {
    if forms.is_none() {
        ctx
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(f0)) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        let hn = (if (pairp(f) && symbolp(head(f))) { string_downcase(head(f).to_string()) } else { "" });
        if (al_truthy(&(xa_str_in(hn, "defun", "defun-local", "def", "def-"))) &&
            pairp(tail(f)) &&
            pairp(tail(tail(f)))) {
            xa_tr_collect_sigs(tail(forms), xa_tr_add_sig(f, ctx))
        } else if (al_truthy(&(xa_str_in(hn, "defmacro", "extern-c"))) &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            (!(nth(1, f)).is_none())) {
            xa_tr_collect_sigs(tail(forms), xa_avl_put(concat("x:", string_downcase((nth(1, f)).to_string())), true, ctx))
        } else {
            xa_tr_collect_sigs(tail(forms), ctx)
        }
    }
}

/// Lowercase names of the top-level `defmacro` forms of a program.
pub fn xa_tr_macro_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else if (pairp(head(forms)) &&
        symbolp(head(head(forms))) &&
        pairp(tail(head(forms))) &&
        (string_downcase(head(head(forms)).to_string()) == "defmacro") &&
        symbolp(nth(1, head(forms))) &&
        (!(nth(1, head(forms))).is_none())) {
        xa_tr_macro_names(tail(forms), xa_avl_put(string_downcase((nth(1, head(forms))).to_string()), true, acc))
    } else {
        xa_tr_macro_names(tail(forms), acc)
    }
}

/// First `(method . trait)` of the top-level `trait` forms (and of the `__xa_trait_meta` records seeded from sibling
/// interfaces) whose method name is a user macro, or nil.
pub fn xa_tr_macro_hit(forms: Val, mset: Val) -> Val {
    if forms.is_none() {
        None
    } else if (pairp(head(forms)) && symbolp(head(head(forms))) && pairp(tail(head(forms)))) {
        let f = head(forms);
        let hn = string_downcase(head(f).to_string());
        let hit = (if ((hn == "trait") && pairp(nth(1, f)) && symbolp(head(nth(1, f)))) { xa_tr_macro_hit_ms(tail(tail(f)), string_downcase((head(nth(1, f))).to_string()), mset, None) } else { (if ((hn == "__xa_trait_meta") && pairp(tail(tail(tail(tail(f))))) && stringp(nth(1, f))) { xa_tr_macro_hit_ms(nth(4, f), nth(1, f), mset, true) } else { None }) });
        if hit.is_none() {
            xa_tr_macro_hit(tail(forms), mset)
        } else {
            hit
        }
    } else {
        xa_tr_macro_hit(tail(forms), mset)
    }
}

/// First method of one trait's method list (source signatures, or metadata tuples when `meta`) named like a macro.
pub fn xa_tr_macro_hit_ms(ms: Val, tlow: Val, mset: Val, meta: Val) -> Val {
    if pairp(ms).is_none() {
        None
    } else {
        let m = head(ms);
        let nm = (if (al_truthy(&(meta)) && pairp(m) && stringp(head(m))) { string_downcase(head(m)) } else { (if (meta.is_none() && pairp(m) && symbolp(head(m)) && (!head(m).is_none())) { string_downcase(head(m).to_string()) } else { None }) });
        if (al_truthy(&(nm)) && al_truthy(&(xa_sb_has_p(nm, mset)))) {
            cons(nm, tlow)
        } else {
            xa_tr_macro_hit_ms(tail(ms), tlow, mset, meta)
        }
    }
}

/// Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is in `mset`.
pub fn xa_tr_chk_macro_set(forms: Val, ifm: Val, mset: Val) -> Val {
    if mset.is_none() {
        true
    } else {
        let hit = xa_tr_macro_hit((if ifm.is_none() { forms } else { xa_append_fast(forms, ifm) }), mset);
        if hit.is_none() {
            true
        } else {
            panic!("{}", concat("Trait error: method ", concat(head(hit), concat(" of trait ", concat(tail(hit), concat(" collides with the definition of ", concat(head(hit), " in this unit")))))));
        }
    }
}

/// Rejects a trait method named like a user macro before user macros are expanded and stripped: the macro would
/// silently rewrite every call of the method (and, through a seeded trait, a sibling unit's method) into its
/// expansion. Runs on the forms `xa-expand-user-macros-if` receives, with the sibling interface's metadata.
pub fn xa_tr_chk_macro_collide(forms: Val, ifm: Val) -> Val {
    xa_tr_chk_macro_set(forms, ifm, xa_tr_macro_names(forms, None))
}

/// Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is bound by an
/// unqualified top-level `(import ...)` in `unqual` (`name -> (mod . "mod/name")`).
pub fn xa_tr_chk_unqual_imports(forms: Val, ifm: Val, unqual: Val) -> Val {
    if unqual.is_none() {
        true
    } else {
        let hit = xa_tr_macro_hit((if ifm.is_none() { forms } else { xa_append_fast(forms, ifm) }), unqual);
        if hit.is_none() {
            true
        } else {
            let uhit = xa_avl_get(head(hit), unqual);
            let qn = (if uhit.is_none() { head(hit) } else { tail(tail(uhit)) });
            panic!("{}", concat("Trait error: method ", concat(head(hit), concat(" of trait ", concat(tail(hit), concat(" collides with imported ", concat(qn, " in this unit")))))));
        }
    }
}

/// Fails closed when a trait method takes the name of a definition, macro or FFI import of this unit (generated
/// struct and ADT helpers included), or a builtin, module-qualified or reserved name. A trait seeded from a
/// sibling unit's interface is checked as well: calls resolve by head name, so such a method would silently
/// capture every call of the existing function in this unit, a private `def-` helper or a builtin alike.
pub fn xa_tr_chk_collisions(ks: Val, ctx: Val) -> Val {
    if ks.is_none() {
        true
    } else if ((head(ks).len() > 2) &&
        ((&head(ks)[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "m:")) {
        let nm = (&head(ks)[2..head(ks).len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let tlow = tail(xa_avl_get(head(ks), ctx));
        if (xa_tr_qual_name_ok_p(nm).is_none() ||
            al_truthy(&(xa_tr_reserved_name_p(nm))) ||
            al_truthy(&(xa_tr_builtin_name_p(xa_tr_base_name(nm))))) {
            panic!("{}", concat("Trait error: invalid method name ", concat(nm, concat(" in trait ", tlow))));
        } else if (al_truthy(&(xa_sb_has_p(concat("f:", nm), ctx))) ||
            al_truthy(&(xa_sb_has_p(concat("g:", nm), ctx))) ||
            al_truthy(&(xa_sb_has_p(concat("x:", nm), ctx)))) {
            panic!("{}", concat("Trait error: method ", concat(nm, concat(" of trait ", concat(tlow, concat(" collides with the definition of ", concat(nm, " in this unit")))))));
        } else {
            xa_tr_chk_collisions(tail(ks), ctx)
        }
    } else {
        xa_tr_chk_collisions(tail(ks), ctx)
    }
}

/// Splits a declared return spec into `(type . refinement-predicate)`: a two-element `(T pred)` whose predicate
/// mentions `result` or starts with a comparison or type predicate (the shapes `xa-split-ret-refinement-tp` reads as
/// refinements) yields its predicate; any other spec yields `(spec . nil)`.
pub fn xa_tr_split_ret(rawret: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(&(xa_proper_list_p(rawret))) &&
        pairp(tail(rawret)) &&
        tail(tail(rawret)).is_none() &&
        pairp(nth(1, rawret)) &&
        symbolp(head(rawret)) &&
        (!head(rawret).is_none()) &&
        (xa_str_in(string_downcase(head(rawret).to_string()), "values", "fn", "struct", "?", "tuple")).is_none() &&
        (al_truthy(&(xa_ret_mentions_result_p(nth(1, rawret)))) ||
            al_truthy(&(xa_ret_pred_head_p(nth(1, rawret)))))) {
        cons(head(rawret), nth(1, rawret))
    } else {
        cons(rawret, None)
    }
}

/// Rewrites the refinement predicate of every `(x T pred)` parameter under the parameter environment, so a trait
/// call inside an inline refinement resolves like one in the body.
pub fn xa_tr_rw_prefs(ps: Val, env: Val, tps: Val, ctx: Val, st: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        vec![reverse(acc), st]
    } else {
        let p = head(ps);
        if (pairp(p) && al_truthy(&(xa_proper_list_p(p))) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            let r = xa_tr_rw_expr(nth(2, p), env, tps, ctx, st);
            xa_tr_rw_prefs(tail(ps), env, tps, ctx, nth(2, r), cons(cons(head(p), cons(nth(1, p), cons(nth(0, r), tail(tail(tail(p)))))), acc))
        } else {
            xa_tr_rw_prefs(tail(ps), env, tps, ctx, st, cons(p, acc))
        }
    }
}

/// Rewrites the leading `requires` / `ensures` / `decreases` clauses of a definition body, an `ensures` clause seeing
/// `result` at the declared return type through `renv`; returns `(clauses remaining-body state)`.
pub fn xa_tr_rw_ctrs(body: Val, env: Val, renv: Val, tps: Val, ctx: Val, st: Val, acc: Val) -> Val {
    if (pairp(body) &&
        pairp(head(body)) &&
        symbolp(head(head(body))) &&
        (!head(head(body)).is_none()) &&
        al_truthy(&(xa_str_in(string_downcase(head(head(body)).to_string()), "requires", "ensures", "decreases")))) {
        let c = head(body);
        let r = xa_tr_rw_args(tail(c), (if (string_downcase(head(c).to_string()) == "ensures") { renv } else { env }), tps, ctx, st, None, None);
        xa_tr_rw_ctrs(tail(body), env, renv, tps, ctx, nth(2, r), cons(cons(head(c), nth(0, r)), acc))
    } else {
        vec![reverse(acc), body, st]
    }
}

/// Rewrites a definition's signature and body: parameter refinements, the return refinement `rpred` and the leading
/// contract clauses (both seeing `result` at the declared return type `rty`), then the body. Returns
/// `(params return-predicate body state)`.
pub fn xa_tr_rw_sig_body(ps: Val, body: Val, env: Val, rty: Val, rpred: Val, tps: Val, ctx: Val, st: Val) -> Val {
    let pr = xa_tr_rw_prefs(ps, env, tps, ctx, st, None);
    let renv = xa_avl_put("result", rty, env);
    let rr = if rpred.is_none() {
        vec![None, None, nth(1, pr)]
    } else {
        xa_tr_rw_expr(rpred, renv, tps, ctx, nth(1, pr))
    };
    let cr = xa_tr_rw_ctrs(body, env, renv, tps, ctx, nth(2, rr), None);
    let br = xa_tr_rw_body(nth(1, cr), env, tps, ctx, nth(2, cr), None);
    vec![nth(0, pr), nth(0, rr), xa_append_fast(nth(0, cr), nth(0, br)), nth(2, br)]
}

/// Rewrites one ordinary definition under its parameter environment: inline refinements, contracts and body.
pub fn xa_tr_rw_def(f: Val, hi: Val, ctx: Val, st: Val) -> Val {
    let ps = nth(2, f);
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let spl = (if al_truthy(&(nth(0, sig))) { xa_tr_split_ret(nth(1, sig)) } else { cons(None, None) });
    let r = xa_tr_rw_sig_body(ps, nth(4, sig), xa_tr_params_env(ps, None), head(spl), tail(spl), xa_str_list_to_avl(nth(2, hi), None), ctx, st);
    let ret = (if tail(spl).is_none() { nth(1, sig) } else { vec![head(spl), nth(1, r)] });
    let tail_2 = (if al_truthy(&(nth(2, sig))) { cons(nth(3, sig), nth(2, r)) } else { nth(2, r) });
    let full = (if al_truthy(&(nth(0, sig))) { cons(sym("->"), cons(ret, tail_2)) } else { tail_2 });
    vec![cons(head(f), cons(nth(1, f), cons(nth(0, r), full))), nth(3, r)]
}

/// Builds one monomorphized instance of a constrained generic, rewriting its body at the bound types. The
/// specialized header keeps the unconstrained type parameters and every effect parameter of the template, so a
/// `!e` capability spec carried over from the template still names a declared effect variable. The body is
/// walked with the concrete substitution in `tps`, so its local `let`, `lambda`, `bind` and `__xa_uniq`
/// annotations are instantiated as well as its header. An instance of a parameterized impl's method template
/// carries its own complete substitution, which binds every type parameter of the template and leaves none
/// abstract in the generated helper.
pub fn xa_tr_make_spec(it: Val, ctx: Val, st: Val) -> Val {
    let fnlow = nth(0, it);
    let g = tail(xa_avl_get(concat("g:", fnlow), ctx));
    let cps = nth(8, g);
    let benv = xa_nth_safe(4, it);
    let tyenv = (if benv.is_none() { xa_tr_bind_cps(cps, nth(2, it), None) } else { benv });
    let rest = (if benv.is_none() { xa_tr_free_tps(nth(10, g), cps, None) } else { None });
    let hps = xa_append_fast(xa_tr_syms(rest, None), xa_tr_eff_syms(nth(11, g), None));
    let nps = xa_tr_subst_params(nth(2, g), tyenv, None);
    let nhdr = if hps.is_none() {
        string_to_symbol(nth(1, it))
    } else {
        cons(string_to_symbol(nth(1, it)), hps)
    };
    let spl = (if al_truthy(&(nth(3, g))) { xa_tr_split_ret(nth(4, g)) } else { cons(None, None) });
    let rty = xa_tr_subst_env(head(spl), tyenv);
    let r = xa_tr_rw_sig_body(nps, nth(7, g), xa_tr_params_env(nps, None), rty, tail(spl), xa_avl_put(" ?sub", tyenv, xa_str_list_to_avl(rest, None)), ctx, vec![nth(0, st), nth(1, st), nth(3, it)]);
    let ret = (if tail(spl).is_none() { rty } else { vec![rty, nth(1, r)] });
    let tail_2 = (if al_truthy(&(nth(5, g))) { cons(nth(6, g), nth(2, r)) } else { nth(2, r) });
    let full = (if al_truthy(&(nth(3, g))) { cons(sym("->"), cons(ret, tail_2)) } else { tail_2 });
    let st2 = nth(3, r);
    cons(cons(nth(0, g), cons(nhdr, cons(nth(0, r), full))), vec![nth(0, st2), nth(1, st2), nth(2, st)])
}

/// Lowercase trait bounds of one type parameter of a template, or `t` when the template leaves it unconstrained.
pub fn xa_tr_bounds_of(nm: Val, cps: Val) -> Val {
    if cps.is_none() {
        true
    } else if (nm == head(head(cps))) {
        xa_tr_low_list(tail(head(cps)), None)
    } else {
        xa_tr_bounds_of(nm, tail(cps))
    }
}

/// Lowercases every name of a list.
pub fn xa_tr_low_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_tr_low_list(tail(xs), cons(string_downcase(head(xs)), acc))
    }
}

/// Maps every type parameter of a template to its bounds for the abstract-mode rewriter.
pub fn xa_tr_abs_tps(alltp: Val, cps: Val, acc: Val) -> Val {
    if alltp.is_none() {
        acc
    } else {
        xa_tr_abs_tps(tail(alltp), cps, xa_avl_put(head(alltp), xa_tr_bounds_of(head(alltp), cps), acc))
    }
}

/// Builds the abstract check copy `<fn>__xat__chk` of a constrained generic template: the template with its type
/// variables kept abstract (constraints dropped) and its body rewritten in abstract mode, where a trait call on a
/// type variable must be covered by that variable's bounds and becomes a typed stub, and a constrained generic
/// call checks its constraints and calls the callee's own check copy. Emitted as a private definition, the copy
/// is typechecked and capability-checked like any dead code, so a template is checked even when nothing calls
/// it, while the tree shaker drops the copy from the binary; nothing ever calls it.
pub fn xa_tr_make_chk(fnlow: Val, ctx: Val, st: Val) -> Val {
    let g = tail(xa_avl_get(concat("g:", fnlow), ctx));
    let alltp = nth(10, g);
    let tps = xa_avl_put(" ?abs", true, xa_tr_abs_tps(alltp, nth(8, g), None));
    let hps = xa_append_fast(xa_tr_syms(alltp, None), xa_tr_eff_syms(nth(11, g), None));
    let nhdr = cons(string_to_symbol(xa_tr_chk_name(fnlow)), hps);
    let spl = (if al_truthy(&(nth(3, g))) { xa_tr_split_ret(nth(4, g)) } else { cons(None, None) });
    let r = xa_tr_rw_sig_body(nth(2, g), nth(7, g), xa_tr_params_env(nth(2, g), None), head(spl), tail(spl), tps, ctx, st);
    let ret = (if tail(spl).is_none() { nth(4, g) } else { vec![head(spl), nth(1, r)] });
    let tail_2 = (if al_truthy(&(nth(5, g))) { cons(nth(6, g), nth(2, r)) } else { nth(2, r) });
    let full = (if al_truthy(&(nth(3, g))) { cons(sym("->"), cons(ret, tail_2)) } else { tail_2 });
    vec![cons(sym("defun-local"), cons(nhdr, cons(nth(0, r), full))), nth(3, r)]
}

/// Drains the specialization worklist, emitting each instance and queueing the ones it reaches.
pub fn xa_tr_drain(st: Val, ctx: Val, acc: Val) -> Val {
    if (nth(1, st)).is_none() {
        cons(reverse(acc), st)
    } else {
        let it = head(nth(1, st));
        let r = xa_tr_make_spec(it, ctx, vec![nth(0, st), tail(nth(1, st)), nth(2, st)]);
        xa_tr_drain(tail(r), ctx, cons(head(r), acc))
    }
}

/// Walks the top level, replacing each constrained generic template by its abstract check copy and rewriting
/// every other definition and expression; a form left wrapped by module flattening is rewritten inside its
/// `__xa_mod_top` wrapper the same way.
pub fn xa_tr_rw_top(forms: Val, ctx: Val, st: Val, acc: Val) -> Val {
    if forms.is_none() {
        vec![reverse(acc), st]
    } else {
        let f = head(forms);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (al_truthy(&(xa_str_in(hn, "defun", "defun-local", "def", "def-"))) && pairp(tail(tail(f)))) {
                let hi = xa_parse_fn_hdr(nth(1, f), "Function error");
                let r = if al_truthy(&(xa_sb_has_p(concat("g:", nth(0, hi)), ctx))) {
                    xa_tr_make_chk(nth(0, hi), ctx, st)
                } else {
                    xa_tr_rw_def(f, hi, ctx, st)
                };
                xa_tr_rw_top(tail(forms), ctx, nth(1, r), cons(nth(0, r), acc))
            } else if al_truthy(&(xa_str_in(
                hn,
                "export",
                "extern-c",
                "export-c",
                "defmacro",
                "__xa_mod_priv_meta",
                "__xa_type_meta",
                "__xa_struct_meta",
                "__xa_data_meta"
            ))) {
                xa_tr_rw_top(tail(forms), ctx, st, cons(f, acc))
            } else if ((hn == "__xa_mod_top") && pairp(tail(tail(f)))) {
                let r = xa_tr_rw_top1(vec![nth(2, f)], ctx, st);
                xa_tr_rw_top(tail(forms), ctx, nth(1, r), cons(vec![sym("__xa_mod_top"), nth(1, f), head(nth(0, r))], acc))
            } else {
                let r = xa_tr_rw_expr(f, None, None, ctx, st);
                xa_tr_rw_top(tail(forms), ctx, nth(2, r), cons(nth(0, r), acc))
            }
        } else {
            xa_tr_rw_top(tail(forms), ctx, st, cons(f, acc))
        }
    }
}

/// Indirection keeping `xa-tr-rw-top` free of non-tail direct self-recursion.
pub fn xa_tr_rw_top1(forms: Val, ctx: Val, st: Val) -> Val {
    xa_tr_rw_top(forms, ctx, st, None)
}

/// Start index of the last `__xat_` marker of a generated name: the split point between `<fn>` and its suffix.
pub fn xa_tr_last_xat(s: Val, i: Val, best: Val) -> Val {
    let j = string_find(s, "__xat_", i);
    if (j < 0) {
        best
    } else {
        xa_tr_last_xat(s, (j + 1), j)
    }
}

/// Lowercase names of the module-qualified definitions the trait passes generated (the specializations and check
/// copy of a module's constrained generic): exactly the `__xat_` names containing `/`, since user code can bind
/// no `__xat_` name and an impl helper name never contains `/`.
pub fn xa_tr_gen_qual_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        let nm = if (pairp(f) &&
                symbolp(head(f)) &&
                pairp(tail(f)) &&
                al_truthy(&(xa_str_in(string_downcase(head(f).to_string()), "defun", "defun-local", "def", "def-")))) {
            xa_tr_def_name(f)
        } else {
            None
        };
        xa_tr_gen_qual_names(tail(forms), if (al_truthy(&(nm)) && al_truthy(&(xa_tr_reserved_name_p(nm))) && (string_find(nm, "/", 0) >= 0)) {
            cons(nm, acc)
        } else {
            acc
        })
    }
}

/// Grants one module authorization slot per generated module-qualified name.
pub fn xa_tr_auth_counts(names: Val, ac: Val) -> Val {
    if names.is_none() {
        ac
    } else {
        xa_tr_auth_counts(tail(names), xa_mod_ac_inc(concat("fn:", head(names)), ac))
    }
}

/// Gives each generated module-qualified name the privacy of its template: a specialization or check copy of a
/// module-private generic stays private to that module.
pub fn xa_tr_auth_priv(names: Val, pm: Val) -> Val {
    if names.is_none() {
        pm
    } else {
        let nm = head(names);
        let tm = xa_avl_get(
            (&nm[0..xa_tr_last_xat(nm, 0, 0)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            pm
        );
        xa_tr_auth_priv(tail(names), (if tm.is_none() { pm } else { xa_avl_put(nm, tail(tm), pm) }))
    }
}

/// Carries the owning module of every impl helper Pass A lowered into the module privacy map, under the
/// `__xat_own:<helper>` keys the enforcement pass reads. A key of that shape names no symbol a program can
/// reference, so it extends the map without changing what it says about any name.
pub fn xa_tr_own_privs(owners: Val, pm: Val) -> Val {
    if owners.is_none() {
        pm
    } else {
        xa_tr_own_privs(tail(owners), xa_avl_put(concat("__xat_own:", head(head(owners))), tail(head(owners)), pm))
    }
}

/// Rewrites the first module privacy record with the generated names authorized and every module impl helper's
/// owning module recorded.
pub fn xa_tr_auth_mod_loop(forms: Val, names: Val, owners: Val, done: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (done.is_none() && pairp(f) && (head(f) == sym("__xa_mod_priv_meta")) && pairp(tail(f))) {
            xa_tr_auth_mod_loop(tail(forms), names, owners, true, cons(
                vec![
                    sym("__xa_mod_priv_meta"),
                    xa_tr_auth_priv(names, xa_tr_own_privs(owners, nth(1, f))),
                    xa_tr_auth_counts(names, xa_nth_safe(2, f))
                ],
                acc
            ))
        } else {
            xa_tr_auth_mod_loop(tail(forms), names, owners, done, cons(f, acc))
        }
    }
}

/// Module flattening authorizes every `mod/name` definition it emits, and the enforcement pass rejects any other
/// one as forged. A constrained generic declared inside a `(module ...)` is specialized under its qualified
/// name, so the generated names are authorized here, keeping each owned by its module for privacy; the impl
/// helpers of a module's `(impl ...)` keep that module's privacy through their recorded owner, and `extra`
/// carries the same record for the helpers a module's parameterized impl was monomorphized into.
pub fn xa_tr_auth_mod(forms: Val, ctx: Val, extra: Val) -> Val {
    let names = xa_tr_gen_qual_names(forms, None);
    let owners = xa_append_fast(xa_tr_own_ks(xa_avl_keys_stk(vec![ctx], None), ctx, None), extra);
    if (names.is_none() && owners.is_none()) {
        forms
    } else {
        xa_tr_auth_mod_loop(forms, names, owners, None, None)
    }
}

/// The owning module of every specialization Pass B built from a module's parameterized impl, read back from
/// the `so:` keys of the worklist state. Such a helper is named only when its instance is queued, so its owner
/// is carried through the worklist rather than through the trait table.
pub fn xa_tr_spec_owner_ks(ks: Val, seen: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        xa_tr_spec_owner_ks(tail(ks), seen, if ((k.len() > 3) &&
                ((&k[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "so:")) {
            cons(
                cons(
                    (&k[3..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    tail(xa_avl_get(k, seen))
                ),
                acc
            )
        } else {
            acc
        })
    }
}

/// The impl helpers a module's impl lowered to, each paired with the module that wrote it, read back from the
/// `io:` keys of the trait table.
pub fn xa_tr_own_ks(ks: Val, ctx: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        xa_tr_own_ks(tail(ks), ctx, if ((k.len() > 3) &&
                ((&k[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "io:")) {
            cons(
                cons(
                    (&k[3..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    tail(xa_avl_get(k, ctx))
                ),
                acc
            )
        } else {
            acc
        })
    }
}

/// Pass B entry point: rejects trait methods that would capture an existing name, then direct dispatch, one
/// abstract check copy per template, and every reachable monomorphized instance, appended in order.
pub fn xa_tr_pass_b(forms: Val, ctx0: Val) -> Val {
    let ctx = xa_tr_collect_sigs(forms, xa_tr_collect_dmetas(forms, ctx0));
    let _col = xa_tr_chk_collisions(xa_avl_keys_stk(vec![ctx], None), ctx);
    let r = xa_tr_rw_top(forms, ctx, vec![None, None, 0], None);
    let d = xa_tr_drain(nth(1, r), ctx, None);
    let seen = nth(0, tail(d));
    xa_tr_auth_mod(xa_append_fast(nth(0, r), head(d)), ctx, xa_tr_spec_owner_ks(xa_avl_keys_stk(vec![seen], None), seen, None))
}

/// Seeds the macro table with a sibling module's `__xa_struct_meta` declaration for separate `.xao` compilation.
pub fn xa_mac_seed_struct_meta(f: Val, stbl: Val) -> Val {
    let nstr = nth(1, f);
    let nf = nth(2, f);
    let ftypes = (if pairp(tail(tail(tail(f)))) { nth(3, f) } else { None });
    let ntparams = (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 });
    let tparams = (if pairp(tail(tail(tail(tail(tail(tail(f))))))) { nth(6, f) } else { None });
    let isf64raw = (if (ntparams == 0) { xa_typ_all_f64_fields_p(ftypes) } else { None });
    let isi64raw = if al_truthy(&(isf64raw)) {
        None
    } else {
        (if (ntparams == 0) { xa_typ_all_i64_fields_p(ftypes) } else { None })
    };
    let rk = (if al_truthy(&(isf64raw)) { sym("f64") } else { (if al_truthy(&(isi64raw)) { sym("i64") } else { None }) });
    let st1 = xa_avl_put(concat("__typ_decl:", nstr), vec![None, ntparams, tparams], stbl);
    let st2 = (if rk.is_none() { st1 } else { xa_avl_put(concat("__struct_raw:", nstr), rk, st1) });
    xa_avl_put(nstr, cons(string_to_symbol(concat("__struct_", nstr)), nf), st2)
}

/// Seeds the macro table with a sibling module's `__xa_data_meta` ADT tags and variants for separate `.xao` compilation,
/// failing closed when a different type already owns the same tag base (two units must never share a discriminant range).
pub fn xa_mac_seed_data_meta(f: Val, stbl: Val) -> Val {
    let tname = nth(1, f);
    let base = nth(2, f);
    let owner = xa_avl_get(concat("__data_base:", base.to_string()), stbl);
    let _bchk = if (owner.is_none() || (tail(owner) == tname)) {
        true
    } else {
        panic!("{}", concat("Data error: ADT tag base ", concat(base.to_string(), concat(" is shared by ", concat(tail(owner), concat(" and ", tname))))))
    };
    let vmeta = nth(3, f);
    let ntparams = (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 });
    let tparams = (if pairp(tail(tail(tail(tail(tail(f)))))) { nth(5, f) } else { None });
    let rawvars = (if pairp(tail(tail(tail(tail(tail(tail(f))))))) { nth(6, f) } else { None });
    let __th_1 = stbl;
    let __th_2 = xa_avl_put(concat("__data_base:", base.to_string()), tname, __th_1);
    let __th_3 = xa_avl_put(
        concat("__data_type:", tname),
        vec![tname, base, vmeta, ntparams, tparams, rawvars],
        __th_2
    );
    let __th_4 = xa_avl_put(concat("__typ_decl:", tname), vec![true, ntparams, tparams], __th_3);
    xa_mac_data_put_vars(vmeta, tname, base, vmeta, __th_4)
}

/// Extracts the generic type-parameter list from either `__xa_struct_meta` or `__xa_data_meta`.
pub fn xa_mac_meta_tparams(f: Val) -> Val {
    if (head(f) == sym("__xa_struct_meta")) {
        if pairp(tail(tail(tail(tail(tail(tail(f))))))) {
            nth(6, f)
        } else {
            None
        }
    } else if pairp(tail(tail(tail(tail(tail(f)))))) {
        nth(5, f)
    } else {
        None
    }
}

/// Checks whether a qualified name `mod/base` belongs to a sibling module in `seed-mods` that does NOT export `base`.
pub fn xa_mac_seed_is_priv_p(nm: Val, seed_mods: Val) -> Val {
    if seed_mods.is_none() {
        None
    } else {
        let sl = xa_mod_last_slash(nm, 0, -1);
        if (sl <= 0) {
            None
        } else {
            let mhit = xa_avl_get((&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), seed_mods);
            if mhit.is_none() {
                None
            } else {
                (xa_sb_has_p(
                    (&nm[(sl + 1)..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    nth(0, tail(mhit))
                )).is_none()
            }
        }
    }
}

/// Filters a sibling `__xa_data_meta` variant list to exclude module-private variants before registering `__data_var:` pattern heads.
pub fn xa_mac_seed_pub_vmeta(vmeta: Val, seed_mods: Val, acc: Val) -> Val {
    if vmeta.is_none() {
        reverse(acc)
    } else {
        let ent = head(vmeta);
        let vname = string_downcase(head(ent));
        xa_mac_seed_pub_vmeta(tail(vmeta), seed_mods, (if al_truthy(&(xa_mac_seed_is_priv_p(vname, seed_mods))) { acc } else { cons(ent, acc) }))
    }
}

/// Registers a sibling `__xa_data_meta` into `stbl` while omitting module-private variants from pattern matching,
/// failing closed when a different type already owns the same tag base.
pub fn xa_mac_seed_data_meta_vis(f: Val, seed_mods: Val, stbl: Val) -> Val {
    let tname = string_downcase(nth(1, f));
    let base = nth(2, f);
    let owner = xa_avl_get(concat("__data_base:", base.to_string()), stbl);
    let _bchk = if (owner.is_none() || (tail(owner) == tname)) {
        true
    } else {
        panic!("{}", concat("Data error: ADT tag base ", concat(base.to_string(), concat(" is shared by ", concat(tail(owner), concat(" and ", tname))))))
    };
    let vmeta = nth(3, f);
    let ntparams = (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 });
    let tparams = (if pairp(tail(tail(tail(tail(tail(f)))))) { nth(5, f) } else { None });
    let rawvars = (if pairp(tail(tail(tail(tail(tail(tail(f))))))) { nth(6, f) } else { None });
    let pub_vmeta = (if seed_mods.is_none() { vmeta } else { xa_mac_seed_pub_vmeta(vmeta, seed_mods, None) });
    let s0 = xa_avl_put(
        concat("__data_base:", base.to_string()),
        tname,
        xa_avl_put(
            concat("__data_type:", tname),
            vec![tname, base, vmeta, ntparams, tparams, rawvars],
            xa_avl_put(concat("__typ_decl:", tname), vec![true, ntparams, tparams], stbl)
        )
    );
    xa_mac_data_put_vars(pub_vmeta, tname, base, vmeta, s0)
}

/// Tail-recursive worker for `xa-mac-seed-metas` respecting sibling module export privacy from `seed-mods`.
pub fn xa_mac_seed_metas_loop(ms: Val, seed_mods: Val, stbl: Val, alltp: Val) -> Val {
    if ms.is_none() {
        xa_avl_put("__all_tparams", alltp, stbl)
    } else {
        let f = head(ms);
        if (pairp(f) && (head(f) == sym("__xa_struct_meta"))) {
            let nm = string_downcase(nth(1, f));
            let s1 = if al_truthy(&(xa_mac_seed_is_priv_p(nm, seed_mods))) {
                xa_avl_put(
                    concat("__typ_decl:", nm),
                    vec![
                        true,
                        (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 }),
                        xa_mac_meta_tparams(f)
                    ],
                    stbl
                )
            } else {
                xa_mac_seed_struct_meta(f, stbl)
            };
            xa_mac_seed_metas_loop(tail(ms), seed_mods, s1, xa_str_list_to_avl(xa_mac_meta_tparams(f), alltp))
        } else if (pairp(f) && (head(f) == sym("__xa_data_meta"))) {
            xa_mac_seed_metas_loop(tail(ms), seed_mods, xa_mac_seed_data_meta_vis(f, seed_mods, stbl), xa_str_list_to_avl(xa_mac_meta_tparams(f), alltp))
        } else if (pairp(f) && (head(f) == sym("__xa_data_base"))) {
            xa_mac_seed_metas_loop(tail(ms), seed_mods, xa_avl_put(concat("__data_base_pin:", string_downcase(nth(1, f))), nth(2, f), stbl), alltp)
        } else {
            xa_mac_seed_metas_loop(tail(ms), seed_mods, stbl, alltp)
        }
    }
}

/// Populates an initial macro table and `__all_tparams` set from cross-module interface metadata forms. A linker
/// `(__xa_data_base "name" base)` pin records the whole-program tag base the unit's own `data name` must take.
pub fn xa_mac_seed_metas(ms: Val, stbl: Val, alltp: Val) -> Val {
    xa_mac_seed_metas_loop(ms, xa_mod_ifm_mods(ms, None), stbl, alltp)
}

/// Runs macro expansion seeded with sibling-module `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` interfaces for
/// incremental `.xao` builds.
pub fn xa_expand_macros_seeded(forms0: Val, ifm: Val) -> Val {
    if ifm.is_none() {
        xa_expand_macros(forms0)
    } else if (xa_mac_top_needs_p(forms0).is_none() &&
        (xa_ta_has_alias_p(forms0, ifm)).is_none() &&
        xa_tr_needs_p(forms0).is_none() &&
        xa_tr_ifm_needs_p(ifm).is_none()) {
        forms0
    } else {
        let _pre = xa_mod_chk_privs_pre(forms0);
        let need = al_or(xa_tr_needs_p(forms0), || xa_tr_ifm_needs_p(ifm));
        let pa = (if al_truthy(&(need)) { xa_tr_pass_a(forms0, xa_tr_seed_ctx(ifm, None)) } else { None });
        let forms = xa_expand_type_aliases_if((if al_truthy(&(need)) { head(pa) } else { forms0 }), ifm);
        let seed = xa_mac_seed_metas(ifm, None, None);
        let alltp = {
            let h = xa_avl_get("__all_tparams", seed);
            if h.is_none() {
                None
            } else {
                tail(h)
            }
        };
        let st1 = xa_mac_collect_hdrs(forms, seed, alltp);
        let stbl = xa_mac_collect_bodies(forms, st1);
        let res0 = xa_mac_expand_top_loop(forms, stbl, cons(1, xa_mac_used_names(forms, None)), None);
        xa_mod_enforce_privs_opts(
            (if al_truthy(&(need)) { xa_tr_pass_b(res0, tail(pa)) } else { res0 }),
            None
        )
    }
}

/// Reserved stdlib names: a program may define xa-std-* only when it carries the
/// complete genuine stdlib itself (the compiler compiling its own sources).
/// Predicate testing whether a symbol name starts with the reserved `xa-std-` embedded-stdlib prefix.
pub fn xa_prep_std_name_p(s: Val) -> Val {
    let low = string_downcase(s);
    (
        (low.len() >= 7) &&
        ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
    )
}

/// Private embedded-stdlib entry points that library code (`lib/result.aln`) calls directly so a user override of the
/// public name (`pvec-len`, `pvec-ref`, `try-parse-lisp`) cannot hijack it; any reference embeds the stdlib.
pub fn xa_std_twin_name_p(nm: Val) -> Val {
    (
        (nm == "xa-pvec-ok-p") ||
        ((nm == "xa-pvec-len") || ((nm == "xa-pvec-ref") || (nm == "xa-std-parse-lisp-try")))
    )
}

/// Collects (as an AVL set) the lowercase names the embedded stdlib defines that are neither public API (users may
/// override `pvec-len`, `get-or`, ...) nor `xa-std-*` (guarded by the complete-stdlib rule): every private `xa-pvec-*`.
pub fn xa_prep_std_private_names(std: Val, acc: Val) -> Val {
    if std.is_none() {
        acc
    } else {
        let f = head(std);
        if (pairp(f) &&
            symbolp(head(f)) &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            al_truthy(&(xa_prep_def_head_p(string_downcase(head(f).to_string()))))) {
            let nm = string_downcase((nth(1, f)).to_string());
            xa_prep_std_private_names(tail(std), if (al_truthy(&(xa_pub_std_name_p(nm))) || al_truthy(&(xa_prep_std_name_p(nm)))) {
                acc
            } else {
                xa_avl_put(nm, true, acc)
            })
        } else {
            xa_prep_std_private_names(tail(std), acc)
        }
    }
}

/// Returns the first user top-level definition whose name is a private embedded-stdlib helper (which would replace
/// it for every stdlib caller, e.g. `xa-pvec-empty-node` hijacking `pvec-empty`), or nil.
pub fn xa_prep_first_private_def(forms: Val, priv_: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        let nm = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if ((!nm.is_none()) &&
            al_truthy(&(xa_prep_def_head_p(string_downcase(head(f).to_string())))) &&
            (!(xa_sb_has_p(string_downcase(nm.to_string()), priv_)).is_none())) {
            nm.to_string()
        } else {
            xa_prep_first_private_def(tail(forms), priv_)
        }
    }
}

/// Recognizes top-level value/function definition heads (`defun`, `defun-local`, `def`, `def-`, `defvar`).
pub fn xa_prep_def_head_p(hn: Val) -> Val {
    (
        (hn == "defun") ||
        ((hn == "defun-local") || ((hn == "def") || ((hn == "def-") || (hn == "defvar"))))
    )
}

/// Collects all `xa-std-*` definitions written by user code into an AVL set for complete-stdlib verification.
pub fn xa_prep_user_std_defs(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        if (pairp(f) && symbolp(head(f))) {
            if (al_truthy(&(xa_prep_def_head_p(string_downcase(head(f).to_string())))) &&
                pairp(tail(f)) &&
                (!(xa_def_hdr_name(nth(1, f))).is_none()) &&
                al_truthy(&(xa_prep_std_name_p((xa_def_hdr_name(nth(1, f))).to_string())))) {
                xa_prep_user_std_defs(tail(forms), xa_avl_put(string_downcase((xa_def_hdr_name(nth(1, f))).to_string()), true, acc))
            } else {
                xa_prep_user_std_defs(tail(forms), acc)
            }
        } else {
            xa_prep_user_std_defs(tail(forms), acc)
        }
    }
}

/// Returns the first embedded-stdlib `xa-std-*` function missing from user code, or nil if the full stdlib is present.
pub fn xa_prep_std_missing(std: Val, defs: Val) -> Val {
    if std.is_none() {
        None
    } else {
        let f = head(std);
        if (pairp(f) && symbolp(nth(1, f)) && al_truthy(&(xa_prep_std_name_p((nth(1, f)).to_string())))) {
            if (xa_sb_has_p(string_downcase((nth(1, f)).to_string()), defs)).is_none() {
                (nth(1, f)).to_string()
            } else {
                xa_prep_std_missing(tail(std), defs)
            }
        } else {
            xa_prep_std_missing(tail(std), defs)
        }
    }
}

/// Finds the first user-defined `xa-std-*` symbol name to report in reserved-name diagnostics.
pub fn xa_prep_first_std_def(forms: Val) -> Val {
    if forms.is_none() {
        "xa-std-"
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        let nm = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if ((!nm.is_none()) &&
            al_truthy(&(xa_prep_def_head_p(string_downcase(head(f).to_string())))) &&
            al_truthy(&(xa_prep_std_name_p(nm.to_string())))) {
            nm.to_string()
        } else {
            xa_prep_first_std_def(tail(forms))
        }
    }
}

/// User programs may redefine builtin names (reverse, get, str, ...), including via generic headers
/// `(def (name tv...) ...)`. The embedded stdlib is compiled in the same namespace, so its calls to such
/// builtins are respelled __xa_b_<name> (always the real builtin) before it is parsed.
/// Collects builtin names redefined by user code so embedded-stdlib calls to them can be respelled `__xa_b_<name>`.
pub fn xa_prep_shadow_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        let nm = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if ((!nm.is_none()) &&
            al_truthy(&(xa_prep_def_head_p(string_downcase(head(f).to_string())))) &&
            xa_builtin_info(string_downcase(nm.to_string())).is_none().is_none()) {
            xa_prep_shadow_names(tail(forms), cons(string_downcase(nm.to_string()), acc))
        } else {
            xa_prep_shadow_names(tail(forms), acc)
        }
    }
}

/// Tests whether the byte following a candidate builtin name in stdlib source text is a Lisp token delimiter.
pub fn xa_prep_delim_p(txt: Val, e: Val) -> Val {
    if (e >= txt.len()) {
        true
    } else {
        let c = al_at(txt, e);
        ((c == 32) || ((c == 10) || ((c == 41) || (c == 9))))
    }
}

/// Rewrites all call-position occurrences of `(<builtin>` in embedded-stdlib source text to `(__xa_b_<builtin>`.
pub fn xa_prep_rename_loop(txt: Val, pat: Val, pos: Val, acc: Val) -> Val {
    let p = string_find(txt, pat, pos);
    if (p < 0) {
        xa_join_rev(cons((&txt[pos..txt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        let e = (p + pat.len());
        if al_truthy(&(xa_prep_delim_p(txt, e))) {
            xa_prep_rename_loop(txt, pat, e, cons(
                concat("(__xa_b_", (&pat[1..pat.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                cons((&txt[pos..p] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            ))
        } else {
            xa_prep_rename_loop(txt, pat, e, cons((&txt[pos..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }
}

/// Applies `__xa_b_` call-site renaming across embedded-stdlib source text for every user-shadowed builtin.
pub fn xa_prep_rename_all(txt: Val, names: Val) -> Val {
    if names.is_none() {
        txt
    } else {
        xa_prep_rename_all(xa_prep_rename_loop(txt, concat("(", head(names)), 0, None), tail(names))
    }
}

/// Embedded-stdlib call sites (and value refs like (apply vec ...)) that a user definition would otherwise
/// hijack are spelled __xa_b_<builtin>; they always resolve to the real builtin, never a user def.
pub fn xa_bi_alias_p(hname: Val) -> Val {
    (
        (hname.len() > 7) &&
        (
            (al_at(hname, 0) == 95) &&
            (
                (al_at(hname, 1) == 95) &&
                ((&hname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")
            )
        )
    )
}

/// Strips the internal `__xa_b_` builtin-alias prefix when present to recover the canonical builtin name.
pub fn xa_bi_name(hname: Val) -> Val {
    if al_truthy(&(xa_bi_alias_p(hname))) {
        (&hname[7..hname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        hname
    }
}

/// True when `nm` is bound by a top-level `(extern-c ...)` of this module (` ?extern_c:<name>` in the struct table
/// `st`). Lowering resolves such a name before any builtin of the same name (xa-air-l-plan-call-opts), as a call and
/// as a value, so every effect, capability and purity check must read it as a foreign function (`!ffi`), never as the
/// builtin it shadows. A `__xa_b_` alias is never an `extern-c` name, so it keeps the builtin, exactly as in lowering.
pub fn xa_extern_c_p(nm: Val, st: Val) -> Val {
    if (!st.is_none()) {
        if al_truthy(&(xa_sb_has_p(" ?has_extern_c", st))) {
            xa_sb_has_p(concat(" ?extern_c:", nm), st)
        } else {
            None
        }
    } else {
        None
    }
}

/// Literal substring replacement loop used to rewrite `(apply vec ` to `(apply __xa_b_vec ` in embedded stdlib text.
pub fn xa_prep_rename_sub_loop(txt: Val, pat: Val, rep: Val, pos: Val, acc: Val) -> Val {
    let p = string_find(txt, pat, pos);
    if (p < 0) {
        xa_join_rev(cons((&txt[pos..txt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        let e = (p + pat.len());
        xa_prep_rename_sub_loop(txt, pat, rep, e, cons(rep, cons((&txt[pos..p] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    }
}

/// Returns parsed embedded-stdlib forms, reparsing with `__xa_b_` aliases only when user code shadows a builtin.
pub fn xa_prep_std_forms(expanded: Val) -> Val {
    let names = xa_prep_shadow_names(expanded, None);
    let std0 = if names.is_none() {
        xa_std_embedded_forms()
    } else {
        {
            let txt0 = xa_std_embedded_text();
            let txt1 = if al_truthy(&(xa_str_in_list_p("vec", names))) {
                xa_prep_rename_sub_loop(txt0, "(apply vec ", "(apply __xa_b_vec ", 0, None)
            } else {
                txt0
            };
            xa_std_parse_lisp(xa_prep_rename_all(txt1, names))
        }
    };
    cons(vec![sym("__xa_std_begin")], xa_append_fast(std0, vec![vec![sym("__xa_std_end")]]))
}

/// Cheap pre-filter for `xa-prep-check-reserved-std`: does any expanded top-level def name start with `xa-`?
pub fn xa_prep_has_xa_def_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        let nm = if (pairp(f) &&
                symbolp(head(f)) &&
                pairp(tail(f)) &&
                al_truthy(&(xa_prep_def_head_p(string_downcase(head(f).to_string()))))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        let ns = (if nm.is_none() { "" } else { string_downcase(nm.to_string()) });
        if ((ns.len() >= 3) &&
            ((&ns[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-") &&
            (!(ns == "xa-cli-main"))) {
            true
        } else {
            xa_prep_has_xa_def_p(tail(forms))
        }
    }
}

/// Enforces the same private-stdlib and partial-`xa-std-*` reservation as `xa-prep-embed-std` even when
/// `embed` is nil (e.g. `air-m4b` / JIT fast paths that skip stdlib prepending).
pub fn xa_prep_check_reserved_std(expanded: Val) -> Val {
    if xa_prep_has_xa_def_p(expanded).is_none() {
        expanded
    } else {
        let defs = xa_prep_user_std_defs(expanded, None);
        let std = xa_std_embedded_forms();
        if defs.is_none() {
            let pdef = xa_prep_first_private_def(expanded, xa_prep_std_private_names(std, None));
            if pdef.is_none() {
                expanded
            } else {
                panic!("{}", concat("Reserved internal name: ", concat(pdef, " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")));
            }
        } else {
            let miss = xa_prep_std_missing(std, defs);
            if miss.is_none() {
                expanded
            } else {
                panic!("{}", concat("Reserved internal name: ", concat(xa_prep_first_std_def(expanded), concat(" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing ", concat(miss, ")")))));
            }
        }
    }
}

/// Prepends the embedded stdlib to expanded user forms (rejecting user redefinitions of its private helpers), or
/// validates a complete self-hosted stdlib when user defines `xa-std-*`.
pub fn xa_prep_embed_std(expanded: Val) -> Val {
    let defs = xa_prep_user_std_defs(expanded, None);
    let std = xa_prep_std_forms(expanded);
    if defs.is_none() {
        let pdef = xa_prep_first_private_def(expanded, xa_prep_std_private_names(std, None));
        if pdef.is_none() {
            xa_append_fast(std, expanded)
        } else {
            panic!("{}", concat("Reserved internal name: ", concat(pdef, " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")));
        }
    } else {
        let miss = xa_prep_std_missing(std, defs);
        if miss.is_none() {
            expanded
        } else {
            panic!("{}", concat("Reserved internal name: ", concat(xa_prep_first_std_def(expanded), concat(" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing ", concat(miss, ")")))));
        }
    }
}

/// Code handed to the compiler as DATA (xa-jit-sandbox / --eval-fast / daemon compile / --jit-aln forms parsed with the
/// stdlib parse-lisp) carries `#(...)` literals as real vector objects, whereas the file reader produces
/// (__xa_vec_lit ...) forms. Normalise them so a vector literal means the same thing on every path (quoted or not).
/// The same pass gives f64 literals (the readers return boxed f64 atoms for 1.5, -0.0, 1e5, ...) their meaning:
/// an f64 atom in code position becomes (quote <f64>) -- a boxed constant built once at init and typed "f64" -- an
/// f64 atom inside quoted data stays as is, and an f64 case key is a compile error (case keys compare with eq/equal
/// semantics that do not exist for floats; use if with f64= instead).
/// Visit kinds: 1 = code, 4 = quoted data, 5 = case clause, 6 = case key; frame kinds 2 / 3 rebuild a list / vec literal.
pub fn xa_nvl_has_vec_list(xs: Val, rem: Val) -> Val {
    if pairp(xs) {
        let hd = head(xs);
        let tl = tail(xs);
        if (vecp(hd) || f64p(hd)) {
            true
        } else if pairp(hd) {
            xa_nvl_has_vec_list(tl, cons(hd, rem))
        } else {
            xa_nvl_has_vec_list(tl, rem)
        }
    } else if (vecp(xs) || f64p(xs)) {
        true
    } else {
        xa_nvl_has_vec(rem)
    }
}

/// Fast-path scan detecting whether an AST contains any raw vector or f64 literal atoms needing normalization.
pub fn xa_nvl_has_vec(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else if (!pairp(stk)) {
        (vecp(stk) || f64p(stk))
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if pairp(x) {
            xa_nvl_has_vec_list(x, rem)
        } else if (vecp(x) || f64p(x)) {
            true
        } else {
            xa_nvl_has_vec(rem)
        }
    }
}

/// Pushes raw vector literal elements onto the normalization worklist in index order.
pub fn xa_nvl_push_vec_elems(v: Val, i: Val, mode: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_nvl_push_vec_elems(v, (i - 1), mode, cons(cons(mode, al_vec_ref(v, i)), acc))
    }
}

/// Collects proper list spine elements in reverse order for `xa-nvl-pk3` worklist pushing.
pub fn xa_nvl_rev_kids(x: Val, acc: Val) -> Val {
    if pairp(x) {
        xa_nvl_rev_kids(tail(x), cons(head(x), acc))
    } else {
        acc
    }
}

/// push the kids of list x (first kid ends on top); kid 0 gets visit kind ma, kid 1 mb, the rest mc
pub fn xa_nvl_pk3(rev: Val, i: Val, ma: Val, mb: Val, mc: Val, stk: Val) -> Val {
    if rev.is_none() {
        stk
    } else {
        let m = (if (i == 0) { ma } else { (if (i == 1) { mb } else { mc }) });
        xa_nvl_pk3(tail(rev), (i - 1), ma, mb, mc, cons(cons(m, head(rev)), stk))
    }
}

/// Counts the proper prefix length of a possibly dotted list during literal normalization.
pub fn xa_nvl_list_len(x: Val, n: Val) -> Val {
    if pairp(x) {
        xa_nvl_list_len(tail(x), (n + 1))
    } else {
        n
    }
}

/// Returns the terminal cdr (nil or dotted atom) of a list during literal normalization.
pub fn xa_nvl_list_tail(x: Val) -> Val {
    if pairp(x) {
        xa_nvl_list_tail(tail(x))
    } else {
        x
    }
}

/// Pops `n` normalized values off the value stack and conses them onto `acc` to rebuild a list or vector literal.
pub fn xa_nvl_pop_n(n: Val, vals: Val, acc: Val) -> Val {
    if (n == 0) {
        cons(acc, vals)
    } else {
        xa_nvl_pop_n((n - 1), tail(vals), cons(head(vals), acc))
    }
}

/// True when rebuilt spine `a` has every element and its terminal tail `eq` to `b` (for O(n) copy-on-write).
pub fn xa_nvl_same_p(a: Val, b: Val) -> Val {
    if al_eq(a, b) {
        true
    } else if (pairp(a) && pairp(b) && al_eq(head(a), head(b))) {
        xa_nvl_same_p(tail(a), tail(b))
    } else {
        None
    }
}

/// Normalizes an f64 atom: stays bare inside quotes and quasiquote templates, errors as a `case` key,
/// and wraps in `(quote <f64>)` in code.
pub fn xa_nvl_f64_atom(kind: Val, x: Val) -> Val {
    if ((kind == 4) || (kind >= 10)) {
        x
    } else if (kind == 6) {
        panic!("{}", "Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)");
    } else {
        vec![sym("quote"), x]
    }
}

/// Chooses element visit mode for a raw vector literal (`6` inside `case` keys, same depth inside quasiquote, `4` otherwise).
pub fn xa_nvl_vec_mode(kind: Val) -> Val {
    if (kind == 6) {
        kind
    } else if (kind >= 10) {
        kind
    } else {
        4
    }
}

/// visit modes of (kid0 kid1 kid2+) for a list visited with `kind` whose head symbol is hn
pub fn xa_nvl_modes(kind: Val, hn: Val) -> Val {
    if (kind == 4) {
        vec![4, 4, 4]
    } else if (kind == 6) {
        vec![6, 6, 6]
    } else if (kind == 5) {
        vec![6, 1, 1]
    } else if (hn == "quote") {
        vec![1, 4, 4]
    } else if (hn == "quasiquote") {
        vec![1, 10, 10]
    } else if (hn == "case") {
        vec![1, 1, 5]
    } else if (hn == "__xa_vec_lit") {
        vec![4, 4, 4]
    } else {
        vec![1, 1, 1]
    }
}

/// Schedules child normalization for a cons pair inside a quasiquote template (kind >= 10), keeping
/// `__xa_vec_lit` elements at `kind`, stepping depth on 1-arg `unquote`/`unquote-splicing`/`quasiquote`,
/// and walking ordinary pairs cons-by-cons so dotted tails and tail unquotes normalize accurately.
pub fn xa_nvl_visit_qq_pair(kind: Val, x: Val, stk: Val, vals: Val) -> Val {
    let hd = head(x);
    let tl = tail(x);
    let hn = (if symbolp(hd) { string_downcase(hd.to_string()) } else { "" });
    if (hn == "__xa_vec_lit") {
        let n = xa_nvl_list_len(x, 0);
        let dtl = xa_nvl_list_tail(x);
        let stk1 = if (!dtl.is_none()) {
            cons(cons(kind, dtl), cons(cons(7, cons(n, x)), stk))
        } else {
            cons(cons(2, vec![n, None, x]), stk)
        };
        xa_nvl_loop(xa_nvl_pk3(xa_nvl_rev_kids(x, None), (n - 1), kind, kind, kind, stk1), vals)
    } else if (((hn == "unquote") || (hn == "unquote-splicing")) && pairp(tl) && tail(tl).is_none()) {
        let nk = (if (kind == 10) { 1 } else { (kind - 1) });
        xa_nvl_loop(cons(cons(1, hd), cons(cons(nk, head(tl)), cons(cons(2, vec![2, None, x]), stk))), vals)
    } else if ((hn == "quasiquote") && pairp(tl) && tail(tl).is_none()) {
        xa_nvl_loop(cons(cons(1, hd), cons(cons((kind + 1), head(tl)), cons(cons(2, vec![2, None, x]), stk))), vals)
    } else {
        xa_nvl_loop(cons(cons(kind, hd), cons(cons(kind, tl), cons(cons(8, x), stk))), vals)
    }
}

/// Schedules child normalization for a cons list according to `xa-nvl-modes` and handles improper dotted tails.
pub fn xa_nvl_visit_pair(kind: Val, x: Val, stk: Val, vals: Val) -> Val {
    if (kind >= 10) {
        xa_nvl_visit_qq_pair(kind, x, stk, vals)
    } else {
        let n = xa_nvl_list_len(x, 0);
        let tl = xa_nvl_list_tail(x);
        let hn = (if symbolp(head(x)) { string_downcase(head(x).to_string()) } else { "" });
        let md = xa_nvl_modes(kind, hn);
        let stk1 = if ((!tl.is_none()) && ((kind == 4) || ((kind == 6) && f64p(tl)))) {
            cons(cons(nth(2, md), tl), cons(cons(7, cons(n, x)), stk))
        } else {
            cons(cons(2, vec![n, tl, x]), stk)
        };
        xa_nvl_loop(xa_nvl_pk3(xa_nvl_rev_kids(x, None), (n - 1), head(md), nth(1, md), nth(2, md), stk1), vals)
    }
}

/// Dispatches literal normalization on pairs, raw vectors (to `__xa_vec_lit`), f64 atoms, and pass-through atoms.
pub fn xa_nvl_visit(kind: Val, x: Val, stk: Val, vals: Val) -> Val {
    if pairp(x) {
        xa_nvl_visit_pair(kind, x, stk, vals)
    } else if vecp(x) {
        let n = x.len();
        xa_nvl_loop(xa_nvl_push_vec_elems(x, (n - 1), xa_nvl_vec_mode(kind), cons(cons(3, n), stk)), vals)
    } else if f64p(x) {
        xa_nvl_loop(stk, cons(xa_nvl_f64_atom(kind, x), vals))
    } else {
        xa_nvl_loop(stk, cons(x, vals))
    }
}

/// Explicit-stack driver normalizing raw `#(...)` vectors and f64 literals identically across file and
/// data-reader paths, reusing unchanged pairs by identity (`eq`) so shared datums never split.
pub fn xa_nvl_loop(stk: Val, vals: Val) -> Val {
    if stk.is_none() {
        head(vals)
    } else {
        let fr = head(stk);
        let kind = head(fr);
        let x = tail(fr);
        if (kind == 2) {
            let pr = xa_nvl_pop_n(head(x), vals, nth(1, x));
            xa_nvl_loop(tail(stk), cons(
                (if al_truthy(&(xa_nvl_same_p(head(pr), nth(2, x)))) { nth(2, x) } else { head(pr) }),
                tail(pr)
            ))
        } else if (kind == 3) {
            let pr = xa_nvl_pop_n(x, vals, None);
            xa_nvl_loop(tail(stk), cons(cons(sym("__xa_vec_lit"), head(pr)), tail(pr)))
        } else if (kind == 7) {
            let pr = xa_nvl_pop_n(head(x), tail(vals), head(vals));
            xa_nvl_loop(tail(stk), cons((if al_truthy(&(xa_nvl_same_p(head(pr), tail(x)))) { tail(x) } else { head(pr) }), tail(pr)))
        } else if (kind == 8) {
            let a = head(tail(vals));
            let d = head(vals);
            xa_nvl_loop(tail(stk), cons((if (al_eq(a, head(x)) && al_eq(d, tail(x))) { x } else { cons(a, d) }), tail(tail(vals))))
        } else {
            xa_nvl_visit(kind, x, tail(stk), vals)
        }
    }
}

/// Entry point normalizing raw vector and f64 literals per top-level form only when `xa-nvl-has-vec` detects them.
pub fn xa_norm_vec_lits(forms: Val) -> Val {
    if al_truthy(&(xa_nvl_has_vec(vec![forms]))) {
        xa_nvl_forms(forms)
    } else {
        forms
    }
}

/// Public embedded-stdlib functions (the only stdlib names user code may call; everything else in the stdlib is
/// xa-std-* internals). --jit-aln / xa-jit-call compile only embeds the stdlib when the program mentions one of them,
/// so an in-process JIT call stays a sub-millisecond operation.
pub fn xa_pub_std_name_p(nm: Val) -> Val {
    (
        (nm == "pvec-empty") ||
        (
            (nm == "pvecp") ||
            (
                (nm == "pvec-len") ||
                (
                    (nm == "pvec-ref") ||
                    (
                        (nm == "pvec-set") ||
                        (
                            (nm == "pvec-push") ||
                            (
                                (nm == "map-get-or") ||
                                (
                                    (nm == "get-or") ||
                                    (
                                        (nm == "vec-get-or") ||
                                        ((nm == "pvec-get-or") || ((nm == "list-head-or") || (nm == "try-parse-lisp")))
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

/// Fast scan testing whether JIT user forms reference public stdlib (`pvec-*`), its private library entry points
/// (`xa-std-twin-name-p`), or `unquote-splicing`, avoiding unneeded stdlib embedding. Raw `#(...)` vectors in
/// data-built forms (`xa-jit-call` input, not yet normalized) are searched too, since a quasiquoted vector
/// template evaluates its `,`/`,@` elements.
pub fn xa_forms_use_std_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        if pairp(x) {
            xa_forms_use_std_p(cons(head(x), cons(tail(x), tail(stk))))
        } else if vecp(x) {
            xa_forms_use_std_p(cons(xa_qq_vec_to_list(x, (x.len() - 1), None), tail(stk)))
        } else if (symbolp(x) && al_truthy(&(xa_pub_std_name_p(string_downcase(x.to_string()))))) {
            true
        } else if (symbolp(x) && al_truthy(&(xa_std_twin_name_p(string_downcase(x.to_string()))))) {
            true
        } else if (symbolp(x) && (string_downcase(x.to_string()) == "unquote-splicing")) {
            true
        } else {
            xa_forms_use_std_p(tail(stk))
        }
    }
}

/// Fused single-pass frontend scan flags: 1=has_vec/f64, 2=has_mod, 4=needs_mac, 8=has_uniq.
/// Sets a feature bit in the fused frontend scan bitmask when `condp` holds.
pub fn xa_fe_flag_set(flags: Val, bit: Val, condp: Val) -> Val {
    if (al_truthy(&(condp)) && ((flags & bit) == 0)) {
        (flags | bit)
    } else {
        flags
    }
}

/// Checks `case` datum key lists for raw vector/f64 literals to set frontend bit 1.
pub fn xa_fe_case_keys_has_vec(cls: Val, flags: Val) -> Val {
    if (!((flags & 1) == 0)) {
        flags
    } else if pairp(cls).is_none() {
        flags
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(&(xa_nvl_has_vec(vec![head(cl)])))) {
            (flags | 1)
        } else {
            xa_fe_case_keys_has_vec(tail(cls), flags)
        }
    }
}

/// Checks `match`/`recv-match` patterns for raw vector/f64 literals to set frontend bit 1.
pub fn xa_fe_match_pats_has_vec(cls: Val, flags: Val) -> Val {
    if (!((flags & 1) == 0)) {
        flags
    } else if pairp(cls).is_none() {
        flags
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(&(xa_nvl_has_vec(vec![head(cl)])))) {
            (flags | 1)
        } else {
            xa_fe_match_pats_has_vec(tail(cls), flags)
        }
    }
}

/// Validates `let`/`let*` binding names and type annotations against forbidden internal ops while pushing
/// binding RHS expressions onto the frontend scan stack.
pub fn xa_chk_let_bnds_raw(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        acc
    } else if pairp(bnds).is_none() {
        cons(bnds, acc)
    } else {
        let b = head(bnds);
        if pairp(b) {
            let v = head(b);
            let _ok = (if symbolp(v) { if al_truthy(&(xa_chk_bad_bind_p(v.to_string(), true))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", v.to_string()))
            } else {
                true
            } } else { (if pairp(v) { {
                let vn = head(v);
                if symbolp(vn) {
                    let _vok = if al_truthy(&(xa_chk_bad_bind_p(vn.to_string(), true))) {
                        panic!("{}", concat("Forbidden internal compiler op in user code: ", vn.to_string()))
                    } else {
                        true
                    };
                    xa_chk_decl_loop(xa_chk_push_list(tail(v), None))
                } else {
                    xa_chk_decl_loop(vec![v])
                }
            } } else { true }) });
            xa_chk_let_bnds_raw(tail(bnds), xa_chk_push_list(tail(b), acc))
        } else {
            let _ok = if (symbolp(b) && al_truthy(&(xa_chk_bad_bind_p(b.to_string(), true)))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", b.to_string()))
            } else {
                true
            };
            xa_chk_let_bnds_raw(tail(bnds), acc)
        }
    }
}

/// Flattens `cond` clause test and body expressions onto the frontend scan stack so `xa-fe-scan-expr` validates every subform.
pub fn xa_chk_cond_cls_raw(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cls, acc)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_chk_cond_cls_raw(tail(cls), xa_chk_push_list(cl, acc))
        } else {
            xa_chk_cond_cls_raw(tail(cls), cons(cl, acc))
        }
    }
}

/// Pushes `case` clause body expressions (skipping literal key datums) onto the frontend scan stack for `xa-fe-scan-expr`.
pub fn xa_chk_case_cls_raw(cls: Val, acc: Val) -> Val {
    if cls.is_none() {
        acc
    } else if pairp(cls).is_none() {
        cons(cls, acc)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_chk_case_cls_raw(tail(cls), xa_chk_push_list(tail(cl), acc))
        } else {
            xa_chk_case_cls_raw(tail(cls), cons(cl, acc))
        }
    }
}

/// Explicit-stack expression validator and feature-flag scanner for non-top-level forms; checks special-form
/// shapes/forbidden symbols and tracks literal-normalization (bit 1) and macro-expansion (bit 4) flags.
pub fn xa_fe_scan_expr(stk: Val, flags: Val) -> Val {
    if stk.is_none() {
        flags
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if symbolp(expr) {
            let sn = expr.to_string();
            if al_truthy(&(xa_chk_bad_val_sym_p(sn))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", sn));
            } else {
                xa_fe_scan_expr(rem, flags)
            }
        } else if pairp(expr).is_none() {
            xa_fe_scan_expr(rem, xa_fe_flag_set(flags, 1, (vecp(expr) || f64p(expr))))
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd) {
                let __xar_case_k = hd;
                if __xar_case_k == sym("if") {
                    let n = xa_chk_plen(args, 0);
                    if ((n < 2) || (n > 3)) {
                        if (n < 0) {
                            panic!("{}", "Malformed if: improper argument list");
                        } else {
                            panic!("{}", "Malformed if");
                        }
                    } else {
                        xa_fe_scan_expr(xa_chk_push_list(args, rem), flags)
                    }
                } else if __xar_case_k == sym("let") {
                    let n = xa_chk_plen(args, 0);
                    if (n < 0) {
                        panic!("{}", "Malformed let: improper argument list");
                    } else if (n < 2) {
                        panic!("{}", "Malformed let");
                    } else {
                        let bnds = head(args);
                        let _sh = xa_chk_shape_let_bnds(bnds, "let");
                        let _dp = xa_chk_dup_let_bnds(bnds, None, "let");
                        let f1 = xa_fe_flag_set(flags, 4, xa_mac_bnds_typed_p(bnds));
                        let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(bnds) } else { None }));
                        xa_fe_scan_expr(xa_chk_push_list(tail(args), xa_chk_let_bnds_raw(bnds, rem)), f2)
                    }
                } else if __xar_case_k == sym("let*") {
                    let n = xa_chk_plen(args, 0);
                    if (n < 0) {
                        panic!("{}", "Malformed let*: improper argument list");
                    } else if (n < 2) {
                        panic!("{}", "Malformed let*");
                    } else {
                        let bnds = head(args);
                        let _sh = xa_chk_shape_let_bnds(bnds, "let*");
                        let f1 = xa_fe_flag_set(flags, 4, xa_mac_bnds_typed_p(bnds));
                        let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(bnds) } else { None }));
                        xa_fe_scan_expr(xa_chk_push_list(tail(args), xa_chk_let_bnds_raw(bnds, rem)), f2)
                    }
                } else if __xar_case_k == sym("cond") {
                    if (xa_chk_plen(args, 0) < 0) {
                        panic!("{}", "Malformed cond: improper argument list");
                    } else {
                        let _sh = xa_chk_shape_cond_cls(args);
                        xa_fe_scan_expr(xa_chk_cond_cls_raw(args, rem), flags)
                    }
                } else if __xar_case_k == sym("case") {
                    let n = xa_chk_plen(args, 0);
                    if (n < 0) {
                        panic!("{}", "Malformed case: improper argument list");
                    } else if (n < 1) {
                        panic!("{}", "case requires a key expression");
                    } else {
                        let _sh = xa_chk_shape_case_cls(tail(args), None);
                        let _dp = xa_chk_case_dups(tail(args), None);
                        let f1 = xa_fe_case_keys_has_vec(tail(args), flags);
                        xa_fe_scan_expr(cons(head(args), xa_chk_case_cls_raw(tail(args), rem)), f1)
                    }
                } else if __xar_case_k == sym("quote") {
                    let n = xa_chk_plen(args, 0);
                    if (n < 0) {
                        panic!("{}", "Malformed quote: improper argument list");
                    } else if (!(n == 1)) {
                        panic!("{}", "quote expects 1 arg");
                    } else {
                        let f1 = xa_fe_flag_set(flags, 1, (if ((flags & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
                        xa_fe_scan_expr(rem, f1)
                    }
                } else if __xar_case_k == sym("and") || __xar_case_k == sym("or") || __xar_case_k == sym("progn") || __xar_case_k == sym("values") || __xar_case_k == sym("catch-return") {
                    if (xa_chk_plen(args, 0) < 0) {
                        panic!("{}", concat("Malformed ", concat(hd.to_string(), ": improper argument list")));
                    } else {
                        xa_fe_scan_expr(xa_chk_push_list(args, rem), flags)
                    }
                } else if __xar_case_k == sym("->>") {
                    let n = xa_chk_plen(args, 0);
                    if (n < 0) {
                        panic!("{}", "Malformed ->>: improper argument list");
                    } else if (n < 1) {
                        panic!("{}", "Syntax error: ->> requires at least 1 argument");
                    } else {
                        let _sh = xa_chk_shape_thread_steps(tail(args));
                        xa_fe_scan_expr(xa_chk_push_list(args, rem), xa_fe_flag_set(flags, 4, true))
                    }
                } else if __xar_case_k == sym("quasiquote") || __xar_case_k == sym("defmacro") || __xar_case_k == sym("defvar") || __xar_case_k == sym("setq") || __xar_case_k == sym("while") || __xar_case_k == sym("module") || __xar_case_k == sym("import") || __xar_case_k == sym("defstruct") || __xar_case_k == sym("struct") || __xar_case_k == sym("data") || __xar_case_k == sym("type") || __xar_case_k == sym("export") || __xar_case_k == sym("defun") || __xar_case_k == sym("defun-local") || __xar_case_k == sym("def") || __xar_case_k == sym("def-") || __xar_case_k == sym("par-let") || __xar_case_k == sym("match") || __xar_case_k == sym("recv-match") || __xar_case_k == sym("lambda") || __xar_case_k == sym("mv-let") || __xar_case_k == sym("bind") || __xar_case_k == sym("future") || __xar_case_k == sym("unquote") || __xar_case_k == sym("unquote-splicing") || __xar_case_k == sym("map") || __xar_case_k == sym("with-arena") || __xar_case_k == sym("return-val") {
                    xa_fe_scan_expr(rem, xa_fe_scan_form(hd, hd.to_string(), args, None, None, flags))
                } else {
                    let raw = hd.to_string();
                    let n = raw.len();
                    if (n == 0) {
                        xa_fe_scan_expr(xa_chk_push_proper_list(args, rem), flags)
                    } else if (al_at(raw, 0) == 95) {
                        xa_fe_scan_expr(rem, xa_fe_scan_form(hd, string_downcase(raw), args, None, None, flags))
                    } else if ((n < 2) || (n > 16)) {
                        xa_fe_scan_expr(xa_chk_push_proper_list(args, rem), flags)
                    } else {
                        match al_at(raw, 0) {
                            65 | 66 | 67 | 68 | 69 | 70 | 73 | 76 | 77 | 79 | 80 | 81 | 82 | 83 | 85 | 86 | 87 => {
                                xa_fe_scan_expr(rem, xa_fe_scan_form(hd, string_downcase(raw), args, None, None, flags))
                            }
                            97 | 98 | 99 | 100 | 101 | 102 | 105 | 108 | 109 | 111 | 112 | 113 | 114 | 115 | 117 | 118 | 119 => {
                                if al_truthy(&(xa_str_has_upper_p(raw, 1, n))) {
                                    xa_fe_scan_expr(rem, xa_fe_scan_form(hd, string_downcase(raw), args, None, None, flags))
                                } else {
                                    xa_fe_scan_expr(xa_chk_push_proper_list(args, rem), flags)
                                }
                            }
                            _ => {
                                xa_fe_scan_expr(xa_chk_push_proper_list(args, rem), flags)
                            }
                        }
                    }
                }
            } else {
                xa_fe_scan_expr(xa_chk_push_proper_list(expr, rem), flags)
            }
        }
    }
}

/// Fused frontend validator/scanner for top-level `def`/`defun` forms checking internal ops, types, and pass-need flags.
pub fn xa_fe_scan_defun(hn: Val, args: Val, rem: Val, flags: Val) -> Val {
    let isgen = (pairp(args) && pairp(head(args)));
    let fn_ = (if pairp(args) { xa_def_hdr_name(head(args)) } else { None });
    let f0 = xa_fe_flag_set(flags, 4, (if al_truthy(&(isgen)) { isgen } else { ((hn == "def") || (hn == "def-")) }));
    if ((!fn_.is_none()) && pairp(tail(args)) && al_truthy(&(xa_chk_param_list_p(nth(1, args))))) {
        let _fnok = if al_truthy(&(xa_chk_bad_bind_p(fn_.to_string(), None))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", fn_.to_string()))
        } else {
            true
        };
        let _hdok = (if al_truthy(&(isgen)) { xa_chk_decl_loop(vec![head(args)]) } else { true });
        let _pok = xa_chk_typed_params(nth(1, args));
        let rest = tail(tail(args));
        let _rok = if al_truthy(&(xa_defun_has_ret_p(rest))) {
            xa_chk_decl_loop(vec![nth(1, rest)])
        } else {
            true
        };
        let sig = xa_split_defun_sig(rest);
        let _cok = (if (nth(3, sig)).is_none() { true } else { xa_chk_decl_loop(vec![nth(3, sig)]) });
        let f1 = xa_fe_flag_set(f0, 4, al_or(nth(2, sig), || xa_mac_ret_needs_p(head(sig), nth(1, sig))));
        let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(vec![nth(1, args), nth(1, sig)]) } else { None }));
        let fntps = if al_truthy(&(isgen)) {
            xa_str_list_to_avl(nth(2, xa_parse_fn_hdr(head(args), "Function error")), None)
        } else {
            None
        };
        let sp = if (al_truthy(&(head(sig))) && pairp(nth(1, sig))) {
            xa_split_ret_refinement_tp(nth(1, sig), None, None, fntps)
        } else {
            cons(None, None)
        };
        let s1 = xa_chk_push_list(nth(4, sig), None);
        let s2 = (if tail(sp).is_none() { s1 } else { cons(tail(sp), s1) });
        xa_fe_scan_loop(rem, xa_fe_scan_expr(s2, f2))
    } else {
        let f1 = if ((!fn_.is_none()) && pairp(tail(args)) && pairp(tail(tail(args)))) {
            {
                let sig = xa_split_defun_sig(tail(tail(args)));
                xa_fe_flag_set(f0, 4, al_or(
                    nth(2, sig),
                    || al_or(xa_mac_params_need_p(nth(1, args)), || xa_mac_ret_needs_p(head(sig), nth(1, sig)))
                ))
            }
        } else {
            f0
        };
        xa_fe_scan_loop(rem, xa_fe_scan_expr(xa_chk_push_list(args, None), f1))
    }
}

/// Fused single-pass dispatcher combining internal-op checks, `--pure` bans, module nesting checks, and pass-need flags.
pub fn xa_fe_scan_form_b(hd: Val, hn: Val, args: Val, istop: Val, rem: Val, flags: Val) -> Val {
    if ((hn == "quote") || (hn == "__xa_vec_lit")) {
        let f1 = xa_fe_flag_set(flags, 1, (if ((flags & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
        xa_fe_scan_loop(rem, f1)
    } else if (hn == "quasiquote") {
        let f1 = xa_fe_flag_set(flags, 4, true);
        let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
        if (pairp(args) && tail(args).is_none()) {
            xa_fe_scan_loop(xa_chk_push_qq_unq(vec![cons(head(args), 0)], rem), f2)
        } else {
            xa_fe_scan_loop(rem, f2)
        }
    } else if (al_truthy(&(istop)) && (hn == "defmacro")) {
        if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
            let _mok = if (symbolp(head(args)) && al_truthy(&(xa_chk_bad_bind_p(head(args).to_string(), None)))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", head(args).to_string()))
            } else {
                true
            };
            let _pok = xa_chk_defmacro_params_bad(nth(1, args));
            let f1 = xa_fe_flag_set(flags, 1, (if ((flags & 1) == 0) { xa_nvl_has_vec(vec![head(args), nth(1, args)]) } else { None }));
            xa_fe_scan_loop(xa_chk_push_exprs(tail(tail(args)), None, rem), f1)
        } else {
            xa_fe_scan_loop(rem, flags)
        }
    } else if al_truthy(&(xa_chk_bad_op_head_opts(hn, (!((flags & 16) == 0))))) {
        panic!("{}", concat("Forbidden internal compiler op in user code: ", hd.to_string()));
    } else if (hn == "defvar") {
        let _ok = if (pairp(args) &&
                symbolp(head(args)) &&
                al_truthy(&(xa_chk_bad_bind_p(head(args).to_string(), None)))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", head(args).to_string()))
        } else {
            true
        };
        panic!("{}", "Pure error: Alien is strictly pure; defvar is not supported");
    } else if (hn == "setq") {
        let _ok = if (pairp(args) &&
                symbolp(head(args)) &&
                al_truthy(&(xa_chk_bad_bind_p(head(args).to_string(), true)))) {
            panic!("{}", concat("Forbidden internal compiler op in user code: ", head(args).to_string()))
        } else {
            true
        };
        panic!("{}", "Pure error: Alien is strictly pure; setq is not supported");
    } else if (hn == "while") {
        panic!("{}", "Pure error: Alien is strictly pure; while is not supported");
    } else if (hn == "module") {
        if istop.is_none() {
            panic!("{}", "Module error: module must be at top level");
        } else {
            let f1 = xa_fe_flag_set(flags, 2, true);
            if pairp(args) {
                xa_fe_scan_loop(cons(cons(head(args), None), xa_chk_push_exprs(tail(args), true, rem)), f1)
            } else {
                xa_fe_scan_loop(rem, f1)
            }
        }
    } else if (hn == "import") {
        if istop.is_none() {
            panic!("{}", "Module error: (import ...) is only allowed at top level or inside (module ...)");
        } else {
            let _ok = xa_chk_decl_loop(xa_chk_push_list(args, None));
            let f1 = xa_fe_flag_set(flags, 2, true);
            let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
            xa_fe_scan_loop(rem, f2)
        }
    } else if (al_truthy(&(istop)) &&
        ((hn == "defstruct") || (hn == "struct") || (hn == "data") || (hn == "type"))) {
        let _dok = xa_chk_decl_loop(xa_chk_push_list(args, None));
        let f1 = xa_fe_flag_set(flags, 4, true);
        let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
        xa_fe_scan_loop(rem, f2)
    } else if (al_truthy(&(istop)) && (hn == "trait")) {
        let f1 = xa_fe_flag_set(flags, 4, true);
        let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
        xa_fe_scan_loop(xa_chk_trait_args(args, rem), f2)
    } else if (al_truthy(&(istop)) && (hn == "impl")) {
        if pairp(args) {
            let _dok = xa_chk_decl_loop(vec![head(args)]);
            let f1 = xa_fe_flag_set(flags, 4, true);
            let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
            xa_fe_scan_loop(xa_chk_push_exprs(tail(args), true, rem), f2)
        } else {
            panic!("{}", "Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)");
        }
    } else if (al_truthy(&(istop)) && (hn == "export")) {
        let f1 = xa_fe_flag_set(flags, 1, (if ((flags & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
        xa_fe_scan_loop(xa_chk_syms_or_exprs(args, None, rem), f1)
    } else if (al_truthy(&(istop)) && ((hn == "extern-c") || (hn == "export-c"))) {
        let _dok = xa_chk_decl_loop(xa_chk_push_list(args, None));
        xa_fe_scan_loop(rem, flags)
    } else if (al_truthy(&(istop)) &&
        ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-"))) {
        xa_fe_scan_defun(hn, args, rem, flags)
    } else if ((hn == "let") || (hn == "par-let") || (hn == "let*")) {
        if pairp(args) {
            let f1 = xa_fe_flag_set(flags, 4, (if (hn == "par-let") { true } else { xa_mac_bnds_typed_p(head(args)) }));
            let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(head(args)) } else { None }));
            xa_fe_scan_loop(xa_chk_push_exprs(tail(args), None, xa_chk_let_bnds(head(args), rem)), f2)
        } else {
            xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), xa_fe_flag_set(flags, 4, (hn == "par-let")))
        }
    } else if (hn == "cond") {
        xa_fe_scan_loop(xa_chk_cond_cls(args, rem), flags)
    } else if (hn == "case") {
        if pairp(args) {
            let f1 = xa_fe_case_keys_has_vec(tail(args), flags);
            xa_fe_scan_loop(cons(cons(head(args), None), xa_chk_case_cls(tail(args), rem)), f1)
        } else {
            xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), flags)
        }
    } else if (hn == "match") {
        let f1 = xa_fe_flag_set(flags, 4, true);
        if pairp(args) {
            let f2 = xa_fe_match_pats_has_vec(tail(args), f1);
            xa_fe_scan_loop(cons(cons(head(args), None), xa_chk_match_cls(tail(args), rem)), f2)
        } else {
            xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), f1)
        }
    } else if (hn == "recv-match") {
        let __th_1 = true;
        let __th_2 = xa_fe_flag_set(flags, 4, __th_1);
        let __th_3 = xa_fe_match_pats_has_vec(args, __th_2);
        xa_fe_scan_loop(xa_chk_recv_cls(args, rem), __th_3)
    } else if (hn == "lambda") {
        if pairp(args) {
            let _idok = xa_pure_id_chk(head(args));
            let _pok = xa_chk_typed_params(head(args));
            let lh = xa_parse_lambda_hdr(args);
            let _rok = (if al_truthy(&(nth(2, lh))) { xa_chk_decl_loop(vec![nth(3, lh)]) } else { true });
            let f1 = xa_fe_flag_set(flags, 1, (if ((flags & 1) == 0) { xa_nvl_has_vec(vec![nth(0, lh), nth(3, lh)]) } else { None }));
            xa_fe_scan_loop(xa_chk_push_exprs(nth(4, lh), None, rem), f1)
        } else {
            xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), flags)
        }
    } else if ((hn == "mv-let") || (hn == "bind")) {
        let f1 = xa_fe_flag_set(flags, 4, (hn == "bind"));
        if pairp(args) {
            let _idok = xa_pure_id_chk(head(args));
            let _pok = xa_chk_typed_params(head(args));
            let f2 = xa_fe_flag_set(f1, 1, (if ((f1 & 1) == 0) { xa_nvl_has_vec(vec![head(args)]) } else { None }));
            xa_fe_scan_loop(xa_chk_push_exprs(tail(args), None, rem), f2)
        } else {
            xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), f1)
        }
    } else if ((hn == "future") ||
        (hn == "->>") ||
        (hn == "unquote") ||
        (hn == "unquote-splicing") ||
        ((hn == "map") && al_truthy(&(xa_mac_even_len_p(args))))) {
        xa_fe_scan_loop(xa_chk_push_proper_exprs(args, None, rem), xa_fe_flag_set(flags, 4, true))
    } else if (hn == "with-arena") {
        xa_fe_scan_loop(xa_chk_push_proper_exprs(args, None, rem), xa_fe_flag_set(flags, 8, true))
    } else {
        xa_fe_scan_loop(xa_chk_push_proper_exprs(args, None, rem), flags)
    }
}

/// Runs shape, duplicate-binder, and fused frontend checks on one compound form.
pub fn xa_fe_scan_form(hd: Val, hn: Val, args: Val, istop: Val, rem: Val, flags: Val) -> Val {
    let _shape = xa_chk_shape_form(hn, args);
    if (hn == "quote") {
        let f1 = xa_fe_flag_set(flags, 1, (if ((flags & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
        xa_fe_scan_loop(rem, f1)
    } else if (hn == "__xa_vec_lit") {
        if (xa_chk_plen(args, 0) < 0) {
            panic!("{}", "Malformed vector literal: improper argument list");
        } else {
            let f1 = xa_fe_flag_set(flags, 1, (if ((flags & 1) == 0) { xa_nvl_has_vec(args) } else { None }));
            xa_fe_scan_loop(rem, f1)
        }
    } else {
        let _dup = xa_chk_dup_form(hn, args);
        xa_fe_scan_form_b(hd, hn, args, istop, rem, flags)
    }
}

/// Selectively normalizes vector/f64 literals per top-level form via `xa-nvl-loop`, skipping forms that
/// contain none and falling back on improper lists.
pub fn xa_nvl_forms_loop(xs: Val, orig: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        let f = head(xs);
        let nf = (if al_truthy(&(xa_nvl_has_vec(vec![f]))) { xa_nvl_loop(vec![cons(1, f)], None) } else { f });
        xa_nvl_forms_loop(tail(xs), orig, cons(nf, acc))
    } else {
        xa_nvl_loop(vec![cons(1, orig)], None)
    }
}

/// Entry point for vector/f64 literal normalization, dispatching single symbol-headed forms directly to
/// `xa-nvl-loop` and form lists through `xa-nvl-forms-loop`.
pub fn xa_nvl_forms(forms0: Val) -> Val {
    if (pairp(forms0) && symbolp(head(forms0))) {
        xa_nvl_loop(vec![cons(1, forms0)], None)
    } else {
        xa_nvl_forms_loop(forms0, forms0, None)
    }
}

/// Explicit-stack single-pass frontend scan validating user forms and computing `(vec|mod|mac|uniq)` feature flags.
pub fn xa_fe_scan_loop(stk: Val, flags: Val) -> Val {
    if stk.is_none() {
        flags
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let istop = tail(top);
        if symbolp(expr) {
            let sn = expr.to_string();
            if al_truthy(&(xa_chk_bad_val_sym_p(sn))) {
                panic!("{}", concat("Forbidden internal compiler op in user code: ", sn));
            } else {
                xa_fe_scan_loop(rem, flags)
            }
        } else if pairp(expr).is_none() {
            let f1 = xa_fe_flag_set(flags, 1, (vecp(expr) || f64p(expr)));
            xa_fe_scan_loop(rem, f1)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd) {
                let __xar_case_k = hd;
                if __xar_case_k == sym("if") {
                    let n = xa_chk_plen(args, 0);
                    if ((n < 2) || (n > 3)) {
                        if (n < 0) {
                            panic!("{}", "Malformed if: improper argument list");
                        } else {
                            panic!("{}", "Malformed if");
                        }
                    } else {
                        xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), flags)
                    }
                } else if __xar_case_k == sym("and") || __xar_case_k == sym("or") || __xar_case_k == sym("progn") || __xar_case_k == sym("values") || __xar_case_k == sym("catch-return") {
                    if (xa_chk_plen(args, 0) < 0) {
                        panic!("{}", concat("Malformed ", concat(hd.to_string(), ": improper argument list")));
                    } else {
                        xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), flags)
                    }
                } else if __xar_case_k == sym("quote") || __xar_case_k == sym("quasiquote") || __xar_case_k == sym("defmacro") || __xar_case_k == sym("defvar") || __xar_case_k == sym("setq") || __xar_case_k == sym("while") || __xar_case_k == sym("module") || __xar_case_k == sym("import") || __xar_case_k == sym("defstruct") || __xar_case_k == sym("struct") || __xar_case_k == sym("data") || __xar_case_k == sym("type") || __xar_case_k == sym("export") || __xar_case_k == sym("defun") || __xar_case_k == sym("defun-local") || __xar_case_k == sym("def") || __xar_case_k == sym("def-") || __xar_case_k == sym("trait") || __xar_case_k == sym("impl") || __xar_case_k == sym("let") || __xar_case_k == sym("par-let") || __xar_case_k == sym("let*") || __xar_case_k == sym("cond") || __xar_case_k == sym("case") || __xar_case_k == sym("match") || __xar_case_k == sym("recv-match") || __xar_case_k == sym("lambda") || __xar_case_k == sym("mv-let") || __xar_case_k == sym("bind") || __xar_case_k == sym("future") || __xar_case_k == sym("->>") || __xar_case_k == sym("unquote") || __xar_case_k == sym("unquote-splicing") || __xar_case_k == sym("map") || __xar_case_k == sym("with-arena") || __xar_case_k == sym("return-val") {
                    xa_fe_scan_form(hd, hd.to_string(), args, istop, rem, flags)
                } else {
                    let raw = hd.to_string();
                    let n = raw.len();
                    if ((n > 0) && (!(al_at(raw, 0) == 95)) && (xa_str_has_upper_p(raw, 0, n)).is_none()) {
                        xa_fe_scan_loop(xa_chk_push_proper_exprs(args, None, rem), flags)
                    } else {
                        xa_fe_scan_form(hd, string_downcase(raw), args, istop, rem, flags)
                    }
                }
            } else {
                xa_fe_scan_loop(xa_chk_push_proper_exprs(expr, None, rem), flags)
            }
        }
    }
}

/// Entry point executing the fused frontend validation and feature-flag scan (flag bit 16 allows host stash ops).
pub fn xa_fe_scan_forms_opts(forms: Val, allow_stash: Val) -> Val {
    xa_fe_scan_loop(xa_chk_push_exprs(forms, true, None), (if al_truthy(&(allow_stash)) { 16 } else { 0 }))
}

/// Scans reversed top-level forms one by one in the exact order `xa-chk-push-exprs` pops them, recording which
/// individual forms set flag bit 1 (vector/f64 literal) so `xa-nvl-loop` skips all remaining forms.
pub fn xa_fe_scan_rev_forms(rforms: Val, base_flags: Val, all_flags: Val, tagged: Val) -> Val {
    if rforms.is_none() {
        cons(all_flags, tagged)
    } else {
        let f = head(rforms);
        let ff = xa_fe_scan_loop(vec![cons(f, true)], base_flags);
        xa_fe_scan_rev_forms(tail(rforms), base_flags, (all_flags | ff), cons(cons(f, (!((ff & 1) == 0))), tagged))
    }
}

/// Rebuilds top-level forms from `(form . has-vec)` tags, normalizing only forms that flagged bit 1.
pub fn xa_nvl_apply_tagged(tagged: Val, acc: Val) -> Val {
    if tagged.is_none() {
        reverse(acc)
    } else {
        let it = head(tagged);
        let f = head(it);
        xa_nvl_apply_tagged(tail(tagged), cons((if al_truthy(&(tail(it))) { xa_nvl_loop(vec![cons(1, f)], None) } else { f }), acc))
    }
}

/// Frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding stdlib
/// and allowing host stash ops in trusted evaluator builds. A program the scan finds nothing to expand in still
/// runs the expansion when `xa-tr-needs-p` sees trait syntax or a binder taking the reserved `__xat_` namespace, so
/// Pass A's reserved-name check covers a program of plain `defun` / `defun-local` / `extern-c` forms too.
pub fn xa_prep_forms_opts(forms0: Val, embed: Val, allow_stash: Val) -> Val {
    let proper_top = if pairp(forms0) {
        if pairp(tail(forms0)) {
            (if (!symbolp(head(forms0))) { xa_proper_list_p(forms0) } else { None })
        } else {
            None
        }
    } else {
        None
    };
    let sr = if al_truthy(&(proper_top)) {
        xa_fe_scan_rev_forms(reverse(forms0), (if al_truthy(&(allow_stash)) { 16 } else { 0 }), (if al_truthy(&(allow_stash)) { 16 } else { 0 }), None)
    } else {
        None
    };
    let flags = (if al_truthy(&(proper_top)) { head(sr) } else { xa_fe_scan_forms_opts(forms0, allow_stash) });
    let forms = (if ((flags & 1) == 0) { forms0 } else { (if al_truthy(&(proper_top)) { xa_nvl_apply_tagged(tail(sr), None) } else { xa_nvl_forms(forms0) }) });
    let hasmod = (!((flags & 2) == 0));
    let modded = (if al_truthy(&(hasmod)) { xa_expand_modules(forms) } else { forms });
    let expanded = (if al_truthy(&(hasmod)) { xa_expand_macros(modded) } else { (if (!((flags & 4) == 0)) { xa_expand_macros_body(modded, 0) } else { (if al_truthy(&(xa_tr_needs_p(modded))) { xa_expand_macros_body(modded, 0) } else { modded }) }) });
    if al_truthy(&(embed)) {
        xa_prep_embed_std(expanded)
    } else {
        xa_prep_check_reserved_std(expanded)
    }
}

/// Standard frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding the stdlib.
pub fn xa_prep_forms_with(forms0: Val, embed: Val) -> Val {
    xa_prep_forms_opts(forms0, embed, None)
}

/// Recognizes an applied packed vector head (`(f64-vec N)`, `(!u8-vec N)`), the only shape in which a packed
/// vector carries a compile-time length index and therefore needs its raw signature kept.
pub fn xa_vecn_packed_head_p(hs: Val) -> Val {
    if ((hs.len() > 1) && (al_at(hs, 0) == 33)) {
        xa_vecn_packed_kind_p((&hs[1..hs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        xa_vecn_packed_kind_p(hs)
    }
}

/// Explicit-stack scan testing whether a raw type expression tree contains any parameterized container
/// constructor (`vec`, `list`, `pvec`, `map`, `pair`, `!vec`, `!map`) that requires `xa-gtyp-check-mod-lim`.
pub fn xa_raw_type_has_param_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (pairp(x) && symbolp(head(x))) {
            let hs = string_downcase(head(x).to_string());
            if ((hs == "vec") ||
                (hs == "list") ||
                (hs == "pvec") ||
                (hs == "map") ||
                (hs == "pair") ||
                (hs == "!vec") ||
                (hs == "!map") ||
                (hs == "fn") ||
                (hs == "values") ||
                (hs == "?") ||
                (hs == "tuple") ||
                (hs == "pid") ||
                (hs == "or") ||
                al_truthy(&(xa_vecn_packed_head_p(hs))) ||
                (hs == "future")) {
                true
            } else {
                xa_raw_type_has_param_loop(xa_rev_prepend_safe(tail(x), rem))
            }
        } else if pairp(x) {
            xa_raw_type_has_param_loop(cons(head(x), cons(tail(x), rem)))
        } else {
            xa_raw_type_has_param_loop(rem)
        }
    }
}

/// Predicate checking whether a single raw type expression mentions a parameterized container type.
pub fn xa_raw_type_has_param_p(rawt: Val) -> Val {
    xa_raw_type_has_param_loop(vec![rawt])
}

/// Checks whether any ADT variant's raw field type list uses a parameterized container type.
pub fn xa_raw_data_vars_has_param_p(rawvars: Val) -> Val {
    if rawvars.is_none() {
        None
    } else if (pairp(head(rawvars)) && al_truthy(&(xa_raw_type_has_param_loop(tail(head(rawvars)))))) {
        true
    } else {
        xa_raw_data_vars_has_param_p(tail(rawvars))
    }
}

/// Checks whether any parameter in a `defun` parameter list carries a parameterized container annotation.
pub fn xa_scan_pre_params_has_param_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && al_truthy(&(xa_raw_type_has_param_p(nth(1, p))))) {
            true
        } else {
            xa_scan_pre_params_has_param_p(tail(ps))
        }
    }
}

/// Checks whether a `defun`/`defun-local` signature uses function-level type parameters or any parameterized
/// container/function type so `" ?has_gen"` can be set before `xa-scan-top-raw` scans any function.
pub fn xa_scan_pre_defun_has_param_p(f: Val, stypes: Val) -> Val {
    if (!(pairp(tail(f)) && pairp(tail(tail(f))))) {
        None
    } else if pairp(nth(1, f)) {
        true
    } else if al_truthy(&(xa_scan_pre_params_has_param_p(nth(2, f)))) {
        true
    } else {
        let sig = xa_split_defun_sig(tail(tail(tail(f))));
        if (al_truthy(&(head(sig))) && pairp(nth(1, sig))) {
            let retsp = xa_split_ret_refinement_in(nth(1, sig), stypes, true);
            xa_raw_type_has_param_p(head(retsp))
        } else {
            None
        }
    }
}

/// Idempotently sets the `" ?has_gen"` flag in `mod`'s `stypes` table to enable `xa-gtyp-check-mod-lim`.
pub fn xa_scan_pre_mark_gen(mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if ((!st.is_none()) && al_truthy(&(xa_sb_has_p(" ?has_gen", st)))) {
        mod_
    } else {
        xa_cmod_set_typtbl(mod_, vec![ft, xa_sb_put(" ?has_gen", true, st)])
    }
}

/// Registers a `__xa_struct_meta` form into `xa-cmod`'s `stypes` table, interning its tag symbol and generic metadata.
pub fn xa_scan_pre_struct_meta(f: Val, mod_: Val) -> Val {
    let nstr = nth(1, f);
    let nf = nth(2, f);
    let ftypes = nth(3, f);
    let ntparams = (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 });
    let rawftypes = (if pairp(tail(tail(tail(tail(tail(f)))))) { nth(5, f) } else { None });
    let tparams = (if pairp(tail(tail(tail(tail(tail(tail(f))))))) { nth(6, f) } else { None });
    let sname = concat("struct:", nstr);
    let sp = xa_cmod_intern_sym(concat("__struct_", nstr), mod_);
    let mod1 = tail(sp);
    let tt = xa_cmod_typtbl(mod1);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    let st1 = xa_sb_put(sname, cons(nf, ftypes), st);
    let _effok = xa_validate_tdecl_effs(rawftypes, xa_hdr_effparams_only(tparams, None));
    let hasgen = (if (ntparams > 0) { true } else { xa_raw_type_has_param_loop(rawftypes) });
    let st2a = xa_sb_put(concat(" ?typmeta:", nstr), vec![ntparams, tparams, rawftypes, None], st1);
    let st2 = (if al_truthy(&(hasgen)) { xa_sb_put(" ?has_gen", true, st2a) } else { st2a });
    let oldall = {
        let ah = xa_sb_get(" ?all_tparams", st2);
        if ah.is_none() {
            None
        } else {
            tail(ah)
        }
    };
    let newall = xa_str_list_to_avl(tparams, oldall);
    let st3 = xa_sb_put(" ?all_tparams", newall, st2);
    xa_cmod_set_typtbl(mod1, vec![ft, st3])
}

/// Flattens an ADT's `(VariantName FieldType ...)` list into one list of raw field type expressions.
pub fn xa_data_vars_raw_types(rawvars: Val, acc: Val) -> Val {
    if rawvars.is_none() {
        acc
    } else {
        xa_data_vars_raw_types(tail(rawvars), (if pairp(head(rawvars)) { xa_rev_prepend(tail(head(rawvars)), acc) } else { acc }))
    }
}

/// Registers a `__xa_data_meta` ADT into `stypes` (data record, negative-arity struct entry, variant tags,
/// and generic metadata).
pub fn xa_scan_pre_data_meta(f: Val, mod_: Val) -> Val {
    let tname = nth(1, f);
    let base = nth(2, f);
    let vmeta = nth(3, f);
    let ntparams = (if (pairp(tail(tail(tail(tail(f))))) && numberp(nth(4, f))) { nth(4, f) } else { 0 });
    let tparams = (if pairp(tail(tail(tail(tail(tail(f)))))) { nth(5, f) } else { None });
    let rawvars = (if pairp(tail(tail(tail(tail(tail(tail(f))))))) { nth(6, f) } else { None });
    let dkey = concat("data:", tname);
    let skey = concat("struct:", tname);
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    let rec = vec![base, vmeta];
    let st1 = xa_sb_put(dkey, rec, st);
    let st2 = xa_sb_put(skey, cons(-1, rec), st1);
    let st3 = xa_scan_data_put_tags(vmeta, skey, st2);
    let _effok = xa_validate_tdecl_effs(xa_data_vars_raw_types(rawvars, None), xa_hdr_effparams_only(tparams, None));
    let hasgen = (if (ntparams > 0) { true } else { xa_raw_data_vars_has_param_p(rawvars) });
    let st4a = xa_sb_put(concat(" ?typmeta:", tname), vec![ntparams, tparams, rawvars, true], st3);
    let st4 = (if al_truthy(&(hasgen)) { xa_sb_put(" ?has_gen", true, st4a) } else { st4a });
    let oldall = {
        let ah = xa_sb_get(" ?all_tparams", st4);
        if ah.is_none() {
            None
        } else {
            tail(ah)
        }
    };
    let newall = xa_str_list_to_avl(tparams, oldall);
    let st5 = xa_sb_put(" ?all_tparams", newall, st4);
    xa_cmod_set_typtbl(mod_, vec![ft, st5])
}

/// Records that user code defined a function shadowing a public stdlib name so polymorphic stdlib typing
/// does not override the user's definition.
pub fn xa_scan_pre_mark_user_std(fname: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    xa_cmod_set_typtbl(mod_, vec![ft, xa_sb_put(concat(" ?user_std:", fname), true, st)])
}

/// Explicit-stack scan testing whether any nested expression (e.g. inside `xa-try`) contains a typed
/// `lambda` or typed `mv-let` binder without triggering `has_ho` / `has_ho_strong` on untyped `xa-try` thunks.
pub fn xa_scan_pre_has_typed_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e).is_none() {
            xa_scan_pre_has_typed_p(rem)
        } else {
            let hd = head(e);
            let args = tail(e);
            if symbolp(hd).is_none() {
                xa_scan_pre_has_typed_p(xa_rev_prepend(e, rem))
            } else {
                let hn = xa_bi_name(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_scan_pre_has_typed_p(rem)
                } else if ((hn == "lambda") && pairp(args)) {
                    let lh = xa_parse_lambda_hdr(args);
                    if (al_truthy(&(xa_pure_typed_binder_p(nth(0, lh)))) || al_truthy(&(nth(2, lh)))) {
                        true
                    } else {
                        xa_scan_pre_has_typed_p(xa_rev_prepend(nth(4, lh), rem))
                    }
                } else if ((hn == "mv-let") && pairp(args) && pairp(tail(args))) {
                    if al_truthy(&(xa_pure_typed_binder_p(head(args)))) {
                        true
                    } else {
                        xa_scan_pre_has_typed_p(cons(nth(1, args), xa_rev_prepend(tail(tail(args)), rem)))
                    }
                } else {
                    xa_scan_pre_has_typed_p(xa_rev_prepend(args, rem))
                }
            }
        }
    }
}

/// Explicit-stack scan classifying user higher-order constructs: `3` for typed lambda/mv-let, `2` for strong HO,
/// `1` for soft HO, `0` for none; keeps scanning past `2` so nested typed binders still trigger `" ?has_gen"`.
pub fn xa_scan_pre_ho_loop(stk: Val, best: Val) -> Val {
    if stk.is_none() {
        best
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let lex = tail(it);
        if pairp(e).is_none() {
            xa_scan_pre_ho_loop(rem, best)
        } else {
            let hd = head(e);
            let args = tail(e);
            if symbolp(hd).is_none() {
                let nb = (if (pairp(hd) && symbolp(head(hd)) && (head(hd).to_string() == "lambda")) { (if (best < 2) { 2 } else { best }) } else { (if (best < 1) { 1 } else { best }) });
                xa_scan_pre_ho_loop(cons(cons(hd, lex), xa_scan_pre_push_lex(args, lex, rem)), nb)
            } else {
                let hn = xa_bi_name(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_scan_pre_ho_loop(rem, best)
                } else if (hn == "xa-try") {
                    if al_truthy(&(xa_scan_pre_has_typed_p(args))) {
                        3
                    } else {
                        xa_scan_pre_ho_loop(rem, best)
                    }
                } else if ((hn == "funcall") || (hn == "pfold") || (hn == "pmap") || (hn == "pmap-vec")) {
                    xa_scan_pre_ho_loop(xa_scan_pre_push_lex(args, lex, rem), (if (best < 2) { 2 } else { best }))
                } else if (!(xa_sb_has_p(hd.to_string(), lex)).is_none()) {
                    xa_scan_pre_ho_loop(xa_scan_pre_push_lex(args, lex, rem), (if (best < 2) { 2 } else { best }))
                } else if (hn == "lambda") {
                    if pairp(args) {
                        let lh = xa_parse_lambda_hdr(args);
                        if (al_truthy(&(xa_pure_typed_binder_p(nth(0, lh)))) || al_truthy(&(nth(2, lh)))) {
                            3
                        } else {
                            let nlex = xa_scan_pre_add_syms(nth(1, lh), lex);
                            xa_scan_pre_ho_loop(xa_scan_pre_push_lex(nth(4, lh), nlex, rem), (if (best < 1) { 1 } else { best }))
                        }
                    } else {
                        xa_scan_pre_ho_loop(rem, (if (best < 1) { 1 } else { best }))
                    }
                } else if ((hn == "let") || (hn == "let*")) {
                    if pairp(args).is_none() {
                        xa_scan_pre_ho_loop(rem, best)
                    } else {
                        xa_scan_pre_ho_let(head(args), (hn == "let*"), lex, lex, tail(args), rem, best)
                    }
                } else if (hn == "mv-let") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        xa_scan_pre_ho_loop(rem, best)
                    } else if al_truthy(&(xa_pure_typed_binder_p(head(args)))) {
                        3
                    } else {
                        let nlex = xa_scan_pre_add_syms(head(args), lex);
                        xa_scan_pre_ho_loop(cons(cons(nth(1, args), lex), xa_scan_pre_push_lex(tail(tail(args)), nlex, rem)), best)
                    }
                } else if (hn == "case") {
                    if pairp(args).is_none() {
                        xa_scan_pre_ho_loop(rem, best)
                    } else {
                        xa_scan_pre_ho_loop(cons(cons(head(args), lex), xa_scan_pre_push_case(tail(args), lex, rem)), best)
                    }
                } else if (hn == "cond") {
                    xa_scan_pre_ho_loop(xa_scan_pre_push_cond(args, lex, rem), best)
                } else if ((hn == "if") && pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
                    xa_scan_pre_ho_loop(xa_scan_pre_push_lex(args, lex, rem), (if (best < 1) { 1 } else { best }))
                } else if (hn == "__xa_uniq") {
                    if pairp(tail(args)) {
                        xa_scan_pre_ho_loop(cons(cons(nth(1, args), lex), rem), best)
                    } else {
                        xa_scan_pre_ho_loop(rem, best)
                    }
                } else if (hn == "__xa_setq") {
                    if pairp(tail(args)) {
                        xa_scan_pre_ho_loop(cons(cons(nth(1, args), lex), rem), best)
                    } else {
                        xa_scan_pre_ho_loop(rem, best)
                    }
                } else {
                    xa_scan_pre_ho_loop(xa_scan_pre_push_lex(args, lex, rem), best)
                }
            }
        }
    }
}

/// Adds bare or typed parameter names into an AVL lexical set for `xa-scan-pre-ho-loop`.
pub fn xa_scan_pre_add_syms(ps: Val, lex: Val) -> Val {
    if pairp(ps).is_none() {
        lex
    } else {
        let p = head(ps);
        let s = (if pairp(p) { head(p) } else { p });
        xa_scan_pre_add_syms(tail(ps), (if symbolp(s) { xa_avl_put(s.to_string(), true, lex) } else { lex }))
    }
}

/// Pushes a list of expressions paired with `lex` onto the higher-order pre-scan stack.
pub fn xa_scan_pre_push_lex(xs: Val, lex: Val, stk: Val) -> Val {
    if pairp(xs).is_none() {
        stk
    } else {
        xa_scan_pre_push_lex(tail(xs), lex, cons(cons(head(xs), lex), stk))
    }
}

/// Pushes `case` clause bodies (skipping key datums) onto the higher-order pre-scan stack.
pub fn xa_scan_pre_push_case(cls: Val, lex: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        xa_scan_pre_push_case(tail(cls), lex, (if pairp(cl) { xa_scan_pre_push_lex(tail(cl), lex, stk) } else { stk }))
    }
}

/// Pushes `cond` clause tests and bodies onto the higher-order pre-scan stack.
pub fn xa_scan_pre_push_cond(cls: Val, lex: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        xa_scan_pre_push_cond(tail(cls), lex, (if pairp(cl) { xa_scan_pre_push_lex(cl, lex, stk) } else { stk }))
    }
}

/// Pushes `let`/`let*` initializers and body onto the higher-order pre-scan stack with accurate local scoping.
pub fn xa_scan_pre_ho_let(bnds: Val, isstar: Val, olex: Val, clex: Val, body: Val, stk: Val, best: Val) -> Val {
    if pairp(bnds).is_none() {
        xa_scan_pre_ho_loop(xa_scan_pre_push_lex(body, clex, stk), best)
    } else {
        let b = head(bnds);
        let vn = (if pairp(b) { xa_mac_bnd_var(b) } else { None });
        let nlex = (if symbolp(vn) { xa_avl_put(vn.to_string(), true, clex) } else { clex });
        let evallex = (if al_truthy(&(isstar)) { clex } else { olex });
        let nstk = (if (pairp(b) && pairp(tail(b))) { cons(cons(nth(1, b), evallex), stk) } else { stk });
        xa_scan_pre_ho_let(tail(bnds), isstar, olex, nlex, body, nstk, best)
    }
}

/// Classifies higher-order constructs inside a `defun`/`defun-local` body (`2` strong, `1` soft, `0` none).
pub fn xa_scan_pre_defun_ho(f: Val) -> Val {
    if (!(pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f)))))) {
        0
    } else {
        let sig = xa_split_defun_sig(tail(tail(tail(f))));
        let lex0 = xa_scan_pre_add_syms(nth(2, f), None);
        xa_scan_pre_ho_loop(xa_scan_pre_push_lex(nth(4, sig), lex0, None), 0)
    }
}

/// Records `" ?has_ho"` in the module's struct table so typed modules with lambdas/non-sym calls run `xa-gtyp-check-mod-lim`.
pub fn xa_scan_pre_mark_ho(mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if ((!st.is_none()) &&
        (al_truthy(&(xa_sb_has_p(" ?has_gen", st))) || al_truthy(&(xa_sb_has_p(" ?has_ho", st))))) {
        mod_
    } else {
        xa_cmod_set_typtbl(mod_, vec![ft, xa_sb_put(" ?has_ho", true, st)])
    }
}

/// Records `" ?has_ho_strong"` (without setting `" ?has_gen"`) for modules using `funcall`, `pmap`, `pfold`, or local-var calls.
pub fn xa_scan_pre_mark_ho_strong(mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if ((!st.is_none()) &&
        (al_truthy(&(xa_sb_has_p(" ?has_gen", st))) || al_truthy(&(xa_sb_has_p(" ?has_ho_strong", st))))) {
        mod_
    } else {
        xa_cmod_set_typtbl(mod_, vec![ft, xa_sb_put(" ?has_ho_strong", true, st)])
    }
}

/// Records `" ?has_gen"` and `" ?has_let_ann"` in `stypes` so typed `lambda`/`bind`/`mv-let` always run generic checking and stripping.
pub fn xa_scan_pre_mark_let_ann(mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    xa_cmod_set_typtbl(
        mod_,
        vec![ft, xa_sb_put(" ?has_let_ann", true, xa_sb_put(" ?has_gen", true, st))]
    )
}

/// Records one key->val metadata flag in `mod`'s `stypes` table during pre-scanning.
pub fn xa_scan_pre_st_put(k: Val, v: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    xa_cmod_set_typtbl(mod_, vec![ft, xa_sb_put(k, v, st)])
}

/// Appends one entry onto a list-valued metadata key in `mod`'s `stypes` table.
pub fn xa_scan_pre_st_cons(k: Val, item: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    let old = (if st.is_none() { None } else { xa_sb_get_val(k, st) });
    xa_cmod_set_typtbl(mod_, vec![ft, xa_sb_put(k, cons(item, old), st)])
}

/// Counts the total compiler-generated `defun`s emitted after a `__xa_data_meta` (type predicate plus per-variant ctors/preds/accessors).
pub fn xa_data_genfn_count(vmeta: Val, acc: Val) -> Val {
    if vmeta.is_none() {
        acc
    } else {
        xa_data_genfn_count(tail(vmeta), (acc + (2 + xa_list_len(nth(2, head(vmeta))))))
    }
}

/// Tail-recursive pre-pass registering `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta`, tracking stdlib/generated defs
/// under `--strict-types`, and setting `" ?has_gen"` / `" ?has_let_ann"` / `" ?has_ho"` / `" ?has_ho_strong"`.
pub fn xa_scan_pre_metas_loop(forms: Val, mod_: Val, instd: Val, genleft: Val, strict_p: Val) -> Val {
    if forms.is_none() {
        mod_
    } else {
        let f0 = head(forms);
        let f = if (pairp(f0) && (head(f0) == sym("__xa_mod_top")) && pairp(tail(tail(f0)))) {
            nth(2, f0)
        } else {
            f0
        };
        if (pairp(f) && (head(f) == sym("__xa_std_begin"))) {
            xa_scan_pre_metas_loop(tail(forms), mod_, true, 0, strict_p)
        } else if (pairp(f) && (head(f) == sym("__xa_std_end"))) {
            xa_scan_pre_metas_loop(tail(forms), mod_, None, 0, strict_p)
        } else if (pairp(f) && (head(f) == sym("__xa_type_meta"))) {
            let m1 = if (al_truthy(&(strict_p)) && instd.is_none() && pairp(tail(tail(tail(tail(f)))))) {
                xa_scan_pre_st_cons(" ?user_taliases", cons(nth(1, f), nth(4, f)), mod_)
            } else {
                mod_
            };
            xa_scan_pre_metas_loop(tail(forms), m1, instd, 0, strict_p)
        } else if (pairp(f) && (head(f) == sym("__xa_struct_meta"))) {
            let m1 = xa_scan_pre_struct_meta(f, mod_);
            let m2 = if (al_truthy(&(strict_p)) && instd.is_none()) {
                xa_scan_pre_st_cons(" ?user_types", nth(1, f), m1)
            } else {
                m1
            };
            let nf = (if (pairp(tail(tail(f))) && numberp(nth(2, f))) { nth(2, f) } else { 0 });
            xa_scan_pre_metas_loop(tail(forms), m2, instd, (if al_truthy(&(strict_p)) { (2 + (2 * nf)) } else { 0 }), strict_p)
        } else if (pairp(f) && (head(f) == sym("__xa_data_meta"))) {
            let m1 = xa_scan_pre_data_meta(f, mod_);
            let m2 = if (al_truthy(&(strict_p)) && instd.is_none()) {
                xa_scan_pre_st_cons(" ?user_types", nth(1, f), m1)
            } else {
                m1
            };
            let vm = (if pairp(tail(tail(tail(f)))) { nth(3, f) } else { None });
            xa_scan_pre_metas_loop(tail(forms), m2, instd, (if al_truthy(&(strict_p)) { (1 + xa_data_genfn_count(vm, 0)) } else { 0 }), strict_p)
        } else if (pairp(f) && ((head(f) == sym("defun")) || (head(f) == sym("defun-local")))) {
            let fn0 = (if pairp(tail(f)) { xa_def_hdr_name(nth(1, f)) } else { None });
            let mod0a = (if (al_truthy(&(strict_p)) && al_truthy(&(instd)) && (!fn0.is_none())) { xa_scan_pre_st_put(concat(" ?std_fn:", fn0.to_string()), true, mod_) } else { (if (al_truthy(&(strict_p)) && instd.is_none() && (genleft == 0) && (!fn0.is_none())) { xa_scan_pre_st_put(concat(" ?std_fn:", fn0.to_string()), None, mod_) } else { mod_ }) });
            let mod0b = (if (al_truthy(&(strict_p)) && (genleft > 0) && (!fn0.is_none())) { xa_scan_pre_st_put(concat(" ?genfn:", fn0.to_string()), true, mod0a) } else { (if (al_truthy(&(strict_p)) && instd.is_none() && (genleft == 0) && (!fn0.is_none())) { xa_scan_pre_st_put(concat(" ?genfn:", fn0.to_string()), None, mod0a) } else { mod0a }) });
            let ngl = (if (genleft > 0) { (genleft - 1) } else { 0 });
            let mod1 = if (instd.is_none() && (!fn0.is_none()) && al_truthy(&(xa_pub_std_name_p(fn0.to_string())))) {
                xa_scan_pre_mark_user_std(fn0.to_string(), mod0b)
            } else {
                mod0b
            };
            let tt = xa_cmod_typtbl(mod1);
            let st = (if tt.is_none() { None } else { head(tail(tt)) });
            let hasg = (if (!st.is_none()) { xa_sb_has_p(" ?has_gen", st) } else { None });
            let hasla = (if (!st.is_none()) { xa_sb_has_p(" ?has_let_ann", st) } else { None });
            if (al_truthy(&(hasg)) && al_truthy(&(hasla))) {
                xa_scan_pre_metas_loop(tail(forms), mod1, instd, ngl, strict_p)
            } else if (hasg.is_none() && al_truthy(&(xa_scan_pre_defun_has_param_p(f, st)))) {
                let mod2 = xa_scan_pre_mark_gen(mod1);
                let mod3 = if (instd.is_none() && hasla.is_none() && (xa_scan_pre_defun_ho(f) == 3)) {
                    xa_scan_pre_mark_let_ann(mod2)
                } else {
                    mod2
                };
                xa_scan_pre_metas_loop(tail(forms), mod3, instd, ngl, strict_p)
            } else if instd.is_none() {
                let hk = xa_scan_pre_defun_ho(f);
                if (hk == 3) {
                    xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_let_ann(mod1), instd, ngl, strict_p)
                } else if al_truthy(&(hasg)) {
                    xa_scan_pre_metas_loop(tail(forms), mod1, instd, ngl, strict_p)
                } else if (hk == 2) {
                    xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_ho_strong(mod1), instd, ngl, strict_p)
                } else if (hk == 1) {
                    xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_ho(mod1), instd, ngl, strict_p)
                } else {
                    xa_scan_pre_metas_loop(tail(forms), mod1, instd, ngl, strict_p)
                }
            } else {
                xa_scan_pre_metas_loop(tail(forms), mod1, instd, ngl, strict_p)
            }
        } else {
            let tt = xa_cmod_typtbl(mod_);
            let st = (if tt.is_none() { None } else { head(tail(tt)) });
            let hasg = (if (!st.is_none()) { xa_sb_has_p(" ?has_gen", st) } else { None });
            let hasla = (if (!st.is_none()) { xa_sb_has_p(" ?has_let_ann", st) } else { None });
            if (instd.is_none() && (hasg.is_none() || hasla.is_none())) {
                let hk = xa_scan_pre_ho_loop(vec![cons(f, None)], 0);
                if (hk == 3) {
                    xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_let_ann(mod_), instd, 0, strict_p)
                } else if al_truthy(&(hasg)) {
                    xa_scan_pre_metas_loop(tail(forms), mod_, instd, 0, strict_p)
                } else if (hk == 2) {
                    xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_ho_strong(mod_), instd, 0, strict_p)
                } else if (hk == 1) {
                    xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_ho(mod_), instd, 0, strict_p)
                } else {
                    xa_scan_pre_metas_loop(tail(forms), mod_, instd, 0, strict_p)
                }
            } else {
                xa_scan_pre_metas_loop(tail(forms), mod_, instd, 0, strict_p)
            }
        }
    }
}

/// Pre-pass populating struct/data metas, user-shadowed stdlib names, and `" ?has_gen"` before scanning signatures; the
/// defmacro expander's scratch sandbox compile (`xa-macro-scratch-caps`) drops the host's `--strict-types`.
pub fn xa_scan_pre_metas(forms: Val, mod00: Val) -> Val {
    let _chk = xa_check_strict_notc_conflict(mod00);
    let cspec = xa_cmod_caps(mod00);
    let mod_ = if (al_truthy(&(xa_cmod_strict_types_p(mod00))) &&
            al_truthy(&(xa_cmod_sandbox_p(mod00))) &&
            pairp(cspec) &&
            al_eq(head(cspec), sym("xa-macro-scratch"))) {
        xa_cmod_set_cflags(mod00, xa_cflags_drop_strict(xa_cmod_cflags(mod00)))
    } else {
        mod00
    };
    let strict_p = xa_cmod_strict_types_p(mod_);
    let mod0 = (if al_truthy(&(strict_p)) { xa_scan_pre_mark_gen(mod_) } else { mod_ });
    xa_scan_pre_metas_loop(forms, mod0, None, 0, strict_p)
}

/// Returns `cflags` with slot 8 (`strict-tc`) cleared, preserving slots 0..7 (`no-tc` and `pend` included).
pub fn xa_cflags_drop_strict(cf: Val) -> Val {
    vec![
        xa_nth_safe(0, cf),
        xa_nth_safe(1, cf),
        xa_nth_safe(2, cf),
        xa_nth_safe(3, cf),
        xa_nth_safe(4, cf),
        xa_nth_safe(5, cf),
        xa_nth_safe(6, cf),
        xa_nth_safe(7, cf)
    ]
}

/// Full compiler scan entry point running pure/module/seeded-macro expansion before collecting functions and metadata.
pub fn xa_scan_top_loop_if(forms: Val, mod_: Val, ifm: Val) -> Val {
    let _pchk = xa_check_pure_syntax(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let mforms = (if al_truthy(&(xa_mod_has_forms_p(forms))) { xa_expand_modules_if(forms, ifm) } else { forms });
    let xforms = xa_expand_macros_seeded(mforms, ifm);
    xa_scan_top_raw(xforms, xa_scan_pre_metas(xforms, mod_))
}

/// Whole-program compiler scan entry point expanding modules/macros and building the `xa-cmod` symbol/function tables.
pub fn xa_scan_top_loop(forms: Val, mod_: Val) -> Val {
    xa_scan_top_loop_if(forms, mod_, None)
}

/// Fast entry when FORMS is already the exact output of xa-prep-forms-opts /
/// xa-prep-forms-with (pure-syntax, nested-modimp,
/// module expansion, and macro expansion have already run).
pub fn xa_scan_top_loop_pre(forms: Val, mod_: Val) -> Val {
    xa_scan_top_raw(forms, xa_scan_pre_metas(forms, mod_))
}

/// Walks already-expanded top-level forms to register functions, exports, FFI declarations, and top-level expressions in `xa-cmod`.
pub fn xa_scan_top_raw(forms: Val, mod_: Val) -> Val {
    if forms.is_none() {
        let v = tail(tail(tail(mod_)));
        let ffi0 = xa_cmod_ffi(mod_);
        let mod0 = xa_cmod_with_v(
            mod_,
            map_put(map_put(map_put(v, 1, reverse(al_at(v, 1))), 4, reverse(al_at(v, 4))), 16, reverse(al_at(v, 16)))
        );
        let mod1 = if pairp(ffi0) {
            xa_cmod_set_ffi(mod0, cons(reverse(head(ffi0)), reverse(tail(ffi0))))
        } else {
            mod0
        };
        xa_scan_finish_pending_contracts(mod1)
    } else {
        let rw = xa_scan_cb_rewrite_top(head(forms));
        if (!tail(rw).is_none()) {
            xa_scan_top_raw(cons(head(rw), tail(forms)), xa_scan_cb_note(tail(rw), mod_))
        } else {
            let f = head(forms);
            let rem = tail(forms);
            if (pairp(f) &&
                ((head(f) == sym("__xa_struct_meta")) ||
                    (head(f) == sym("__xa_type_meta")) ||
                    (head(f) == sym("__xa_mod_priv_meta")) ||
                    (head(f) == sym("__xa_std_begin")) ||
                    (head(f) == sym("__xa_std_end")))) {
                xa_scan_top_raw(rem, mod_)
            } else if (pairp(f) && (head(f) == sym("__xa_data_meta"))) {
                xa_scan_top_raw(rem, mod_)
            } else if (pairp(f) && (head(f) == sym("__xa_mod_top"))) {
                xa_scan_top_raw(cons(nth(2, f), rem), mod_)
            } else if (pairp(f) && (head(f) == sym("defun"))) {
                xa_scan_defun(f, None, rem, mod_)
            } else if (pairp(f) && (head(f) == sym("defun-local"))) {
                xa_scan_defun(f, true, rem, mod_)
            } else if (pairp(f) && (head(f) == sym("export"))) {
                xa_scan_export(tail(f), rem, mod_)
            } else if (pairp(f) && (head(f) == sym("extern-c"))) {
                xa_scan_extern_c(f, rem, mod_)
            } else if (pairp(f) && (head(f) == sym("export-c"))) {
                xa_scan_export_c(f, rem, mod_)
            } else if (pairp(f) && (head(f) == sym("defvar"))) {
                xa_scan_defvar(f, rem, mod_)
            } else {
                let v = tail(tail(tail(mod_)));
                let mod2 = xa_cmod_with_v(mod_, map_put(v, 4, cons(f, al_at(v, 4))));
                xa_scan_top_raw(rem, mod2)
            }
        }
    }
}

/// Zero-allocation spine-walking step for `xa-scan-has-ffi-cb-p`, pushing only nested compound subforms.
pub fn xa_scan_ffi_cb_spine(e: Val, stk: Val) -> Val {
    if pairp(e) {
        let a = head(e);
        xa_scan_ffi_cb_spine(tail(e), (if pairp(a) { cons(a, stk) } else { stk }))
    } else {
        xa_scan_has_ffi_cb_p(stk)
    }
}

/// Fast explicit-stack predicate testing whether any raw `(ffi-callback ...)` form occurs outside quoted data.
pub fn xa_scan_has_ffi_cb_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e).is_none() {
            xa_scan_has_ffi_cb_p(rem)
        } else {
            let hd = head(e);
            if symbolp(hd) {
                if (al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit"))) {
                    xa_scan_has_ffi_cb_p(rem)
                } else if al_eq(hd, sym("ffi-callback")) {
                    true
                } else {
                    let s = hd.to_string();
                    let n = s.len();
                    if ((n > 0) && al_truthy(&(xa_str_has_upper_p(s, 0, n)))) {
                        let low = string_downcase(s);
                        if ((low == "quote") || (low == "__xa_vec_lit")) {
                            xa_scan_has_ffi_cb_p(rem)
                        } else if (low == "ffi-callback") {
                            true
                        } else {
                            xa_scan_ffi_cb_spine(tail(e), rem)
                        }
                    } else {
                        xa_scan_ffi_cb_spine(tail(e), rem)
                    }
                }
            } else if pairp(hd) {
                xa_scan_ffi_cb_spine(tail(e), cons(hd, rem))
            } else {
                xa_scan_ffi_cb_spine(tail(e), rem)
            }
        }
    }
}

/// Rewrites raw `(ffi-callback ...)` forms in the code of top-level form `f` into opaque `__xa_ffi_cb` forms,
/// returning `(new-form . callback-target-names)` (names nil when nothing was rewritten).
pub fn xa_scan_cb_rewrite_top(f: Val) -> Val {
    if pairp(f).is_none() {
        cons(f, None)
    } else if ((al_eq(head(f), sym("defun")) || al_eq(head(f), sym("defun-local"))) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f)))) {
        let bd = tail(tail(tail(f)));
        if xa_scan_has_ffi_cb_p(bd).is_none() {
            cons(f, None)
        } else {
            let r = xa_ffi_cb_rewrite_body(bd);
            if tail(r).is_none() {
                cons(f, None)
            } else {
                cons(cons(head(f), cons(nth(1, f), cons(nth(2, f), head(r)))), tail(r))
            }
        }
    } else if (al_eq(head(f), sym("extern-c")) ||
        al_eq(head(f), sym("export-c")) ||
        al_eq(head(f), sym("export")) ||
        al_eq(head(f), sym("__xa_struct_meta")) ||
        al_eq(head(f), sym("__xa_type_meta")) ||
        al_eq(head(f), sym("__xa_data_meta")) ||
        al_eq(head(f), sym("__xa_mod_priv_meta")) ||
        al_eq(head(f), sym("__xa_std_begin")) ||
        al_eq(head(f), sym("__xa_std_end"))) {
        cons(f, None)
    } else if al_eq(head(f), sym("__xa_mod_top")) {
        cons(f, None)
    } else {
        if xa_scan_has_ffi_cb_p(vec![f]).is_none() {
            cons(f, None)
        } else {
            let r = xa_ffi_cb_rewrite_body(vec![f]);
            if tail(r).is_none() {
                cons(f, None)
            } else {
                cons(head(head(r)), tail(r))
            }
        }
    }
}

/// Records callback target functions as export roots (kept by tree shaking, excluded from closed-world rewrites)
/// and sets the `" ?ffi_cb_used"` marker in `stypes` so callback collection can skip callback-free modules.
pub fn xa_scan_cb_note(afns: Val, mod_: Val) -> Val {
    let v = tail(tail(tail(mod_)));
    let mod1 = xa_cmod_with_v(mod_, map_put(v, 16, xa_rev_prepend(afns, al_at(v, 16))));
    let tt = xa_cmod_typtbl(mod1);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    xa_cmod_set_typtbl(mod1, vec![ft, xa_sb_put(" ?ffi_cb_used", true, st)])
}

/// Maps FFI parameter descriptors `((name . ffi-ty) ...)` into normalized gradual parameter types for `ftypes`.
pub fn xa_scan_ffi_param_norms(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_scan_ffi_param_norms(tail(ps), cons(xa_ffi_type_to_alien_norm(tail(head(ps))), acc))
    }
}

/// Parses and registers a top-level `(extern-c ...)` declaration in `xa-cmod`'s FFI list, `ftypes`, and `stypes`.
pub fn xa_scan_extern_c(f: Val, rem: Val, mod_: Val) -> Val {
    let decl = xa_ffi_parse_extern(f);
    let anm = xa_ffi_ext_alien_name(decl);
    let ps = xa_ffi_ext_params(decl);
    let rty = xa_ffi_ext_ret(decl);
    let ffi0 = xa_cmod_ffi(mod_);
    let exts0 = (if pairp(ffi0) { head(ffi0) } else { None });
    let exps0 = (if pairp(ffi0) { tail(ffi0) } else { None });
    let mod1 = xa_cmod_set_ffi(mod_, cons(cons(decl, exts0), exps0));
    let pnorms = xa_scan_ffi_param_norms(ps, None);
    let rnorm = xa_ffi_type_to_alien_norm(rty);
    let mod2 = xa_scan_record_fntype(anm, pnorms, rnorm, true, mod1);
    let tt = xa_cmod_typtbl(mod2);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let __th_1 = (if tt.is_none() { None } else { head(tail(tt)) });
    let __th_2 = xa_sb_put(" ?has_extern_c", true, __th_1);
    let __th_3 = xa_sb_put(concat(" ?extern_c:", anm), true, __th_2);
    let __th_4 = vec![ft, __th_3];
    let __th_5 = xa_cmod_set_typtbl(mod2, __th_4);
    xa_scan_top_raw(rem, __th_5)
}

/// Parses and registers a top-level `(export-c ...)` declaration in `xa-cmod`'s FFI list and export roots.
pub fn xa_scan_export_c(f: Val, rem: Val, mod_: Val) -> Val {
    let decl = xa_ffi_parse_export(f);
    let afn = xa_ffi_exp_alien_fn(decl);
    let ffi0 = xa_cmod_ffi(mod_);
    let exts0 = (if pairp(ffi0) { head(ffi0) } else { None });
    let exps0 = (if pairp(ffi0) { tail(ffi0) } else { None });
    let mod1 = xa_cmod_set_ffi(mod_, cons(exts0, cons(decl, exps0)));
    let v = tail(tail(tail(mod1)));
    let mod2 = xa_cmod_with_v(mod1, map_put(v, 16, cons(afn, al_at(v, 16))));
    xa_scan_top_raw(rem, mod2)
}

/// Maps each ADT variant's integer discriminant tag under `"datatag:<tag>"` in `stypes` for type inference.
pub fn xa_scan_data_put_tags(vmeta: Val, tkey: Val, st: Val) -> Val {
    if vmeta.is_none() {
        st
    } else {
        let tagk = nth(1, head(vmeta));
        xa_scan_data_put_tags(tail(vmeta), tkey, xa_sb_put(concat("datatag:", tagk.to_string()), tkey, st))
    }
}

/// Appends symbols from an `(export ...)` form into `xa-cmod`'s export list (slot 16).
pub fn xa_scan_export(syms: Val, rem: Val, mod_: Val) -> Val {
    if syms.is_none() {
        xa_scan_top_raw(rem, mod_)
    } else {
        let sname = head(syms).to_string();
        let v = tail(tail(tail(mod_)));
        let mod2 = xa_cmod_with_v(mod_, map_put(v, 16, cons(sname, al_at(v, 16))));
        xa_scan_export(tail(syms), rem, mod2)
    }
}

/// Parses bare, typed `(x T)`, and refined `(x T pred)` `defun` parameters under an optional function `tpset`
/// into names, normalized types, preds, and raw types.
pub fn xa_parse_typed_params_tp(ps: Val, stypes: Val, tpset: Val, nacc: Val, tacc: Val, reqacc: Val, rawacc: Val, hastyp: Val) -> Val {
    if ps.is_none() {
        vec![reverse(nacc), reverse(tacc), hastyp, reverse(reqacc), reverse(rawacc)]
    } else {
        let p = head(ps);
        if pairp(p) {
            if (xa_proper_list_p(p).is_none() || symbolp(head(p)).is_none() || pairp(tail(p)).is_none()) {
                panic!("{}", "Invalid parameter specification");
            } else {
                let nm = head(p);
                let rawt = nth(1, p);
                let _vchk = xa_chk_not_values_type(rawt);
                let tp = xa_norm_type_val_in(rawt, stypes, true, tpset, true);
                let tl2 = tail(tail(p));
                if tl2.is_none() {
                    xa_parse_typed_params_tp(tail(ps), stypes, tpset, cons(nm, nacc), cons(tp, tacc), reqacc, cons(rawt, rawacc), (if al_truthy(&(hastyp)) { hastyp } else { (!(tp == 0)) }))
                } else if (pairp(tl2) && tail(tl2).is_none()) {
                    xa_parse_typed_params_tp(tail(ps), stypes, tpset, cons(nm, nacc), cons(tp, tacc), cons(head(tl2), reqacc), cons(rawt, rawacc), (if al_truthy(&(hastyp)) { hastyp } else { (!(tp == 0)) }))
                } else {
                    panic!("{}", "Invalid parameter specification");
                }
            }
        } else if al_truthy(&(xa_rest_marker_p(p))) {
            let _rok = xa_chk_rest_tail_type(tail(ps));
            xa_parse_typed_params_tp(tail(ps), stypes, tpset, nacc, tacc, reqacc, rawacc, hastyp)
        } else {
            xa_parse_typed_params_tp(tail(ps), stypes, tpset, cons(p, nacc), cons(0, tacc), reqacc, cons(None, rawacc), hastyp)
        }
    }
}

/// Stores or clears a function's normalized `(param-types . ret-type)` signature in `xa-cmod`'s gradual type table.
pub fn xa_scan_record_fntype(fname: Val, ptypes: Val, rtype: Val, hastyp: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if (al_truthy(&(hastyp)) || (!(rtype == 0))) {
        xa_cmod_set_typtbl(mod_, vec![xa_sb_put(fname, cons(ptypes, rtype), ft), st])
    } else if ((!ft.is_none()) && (!(xa_sb_get(fname, ft)).is_none())) {
        xa_cmod_set_typtbl(mod_, vec![xa_sb_put(fname, cons(ptypes, 0), ft), st])
    } else {
        mod_
    }
}

/// Records the 0-based `&rest` marker position of a variadic function under `" ?rest:<name>"` and marks
/// `" ?has_gen"` so its raw signature is kept and the precise checker drives its call sites, plus
/// `" ?has_rest"` so `xa-rest-any-p` lets every later `&rest` lookup run. A later non-variadic
/// redefinition of the same name clears the entry instead of leaving the stale one behind, so the
/// redefinition's call sites stop packing a rest list the new parameter list has no slot for.
pub fn xa_scan_record_rest(fname: Val, rawps: Val, mod_: Val) -> Val {
    let ridx = xa_rest_marker_idx(rawps, 0);
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if (ridx >= 0) {
        let __th_1 = st;
        let __th_2 = xa_sb_put(concat(" ?rest:", fname), ridx, __th_1);
        let __th_3 = xa_sb_put(" ?has_gen", true, __th_2);
        let __th_4 = xa_sb_put(" ?has_rest", true, __th_3);
        let __th_5 = vec![ft, __th_4];
        xa_cmod_set_typtbl(mod_, __th_5)
    } else if (al_truthy(&(xa_rest_any_p(st))) && al_truthy(&(xa_sb_has_p(concat(" ?rest:", fname), st)))) {
        xa_cmod_set_typtbl(mod_, vec![ft, map_del(st, concat(" ?rest:", fname))])
    } else {
        mod_
    }
}

/// True when a module's struct table may hold a `" ?rest:<name>"` entry: the scanner recorded a variadic
/// definition (`" ?has_rest"`) or an imported variadic sibling was registered (`" ?rest_ext"`). Without either,
/// the `&rest` lookups are skipped, so a module without `&rest` builds no `" ?rest:"` key strings at all.
pub fn xa_rest_any_p(st: Val) -> Val {
    al_or(xa_sb_has_p(" ?has_rest", st), || xa_sb_has_p(" ?rest_ext", st))
}

/// Records un-erased raw parameter/return types under `" ?gfn:<name>"` when the module defines generic structs, ADTs, or functions.
pub fn xa_scan_record_raw_fntype(fname: Val, rawptypes: Val, rawrtype: Val, hasret: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if (st.is_none() || (xa_sb_get(" ?has_gen", st)).is_none()) {
        mod_
    } else {
        let nst = xa_sb_put(
            concat(" ?gfn:", fname),
            cons(rawptypes, (if al_truthy(&(hasret)) { rawrtype } else { None })),
            st
        );
        xa_cmod_set_typtbl(mod_, vec![ft, nst])
    }
}

/// Records explicit function-level type parameters under `" ?gfntp:<name>"` and marks `" ?has_gen"` in `stypes`.
pub fn xa_scan_record_fntparams(fname: Val, fntparams: Val, mod_: Val) -> Val {
    if fntparams.is_none() {
        mod_
    } else {
        let tt = xa_cmod_typtbl(mod_);
        let ft = (if tt.is_none() { None } else { head(tt) });
        let __th_1 = (if tt.is_none() { None } else { head(tail(tt)) });
        let __th_2 = xa_sb_put(concat(" ?gfntp:", fname), fntparams, __th_1);
        let __th_3 = xa_sb_put(" ?has_gen", true, __th_2);
        let __th_4 = vec![ft, __th_3];
        xa_cmod_set_typtbl(mod_, __th_4)
    }
}

/// Extracts per-parameter `!T` uniqueness base types from a `defun` parameter list for affine ownership checking.
pub fn xa_parse_param_uniques(ps: Val, uacc: Val, hasu: Val) -> Val {
    if ps.is_none() {
        cons(reverse(uacc), hasu)
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p))) {
            let rawt = nth(1, p);
            if al_truthy(&(xa_type_is_unique_p(rawt))) {
                xa_parse_param_uniques(tail(ps), cons(xa_type_unique_base(rawt), uacc), true)
            } else {
                xa_parse_param_uniques(tail(ps), cons(None, uacc), hasu)
            }
        } else {
            xa_parse_param_uniques(tail(ps), cons(None, uacc), hasu)
        }
    }
}

/// Records a function's uniqueness signature in `utbl` (marking `?has_uniq` when used) and its capability
/// spec in `fncaps`.
pub fn xa_scan_record_fnmeta(fname: Val, paramu: Val, runiq: Val, cspec: Val, mod_: Val) -> Val {
    let haspu = head(paramu);
    let hasu = (if al_truthy(&(haspu)) { haspu } else { (!runiq.is_none()) });
    let uval = (if al_truthy(&(hasu)) { cons(tail(paramu), runiq) } else { None });
    let ut0 = xa_sb_put(fname, uval, xa_cmod_utbl(mod_));
    let low = string_downcase(fname);
    let ut1 = (if (low == fname) { ut0 } else { xa_sb_put(low, uval, ut0) });
    let ut2 = if al_truthy(&(xa_sb_has_p(" ?saw_fnmeta", ut1))) {
        ut1
    } else {
        xa_sb_put(" ?saw_fnmeta", true, ut1)
    };
    let ut3 = if (al_truthy(&(hasu)) && (xa_sb_has_p(" ?has_uniq", ut2)).is_none()) {
        xa_sb_put(" ?has_uniq", true, ut2)
    } else {
        ut2
    };
    let ut4 = if al_truthy(&(haspu)) {
        xa_sb_put(" ?uq_pfns", cons(fname, xa_sb_get_val(" ?uq_pfns", ut3)), ut3)
    } else {
        ut3
    };
    let mod1 = xa_cmod_set_utbl(mod_, ut4);
    xa_cmod_set_fncaps(mod1, xa_sb_put(fname, cspec, xa_cmod_fncaps(mod1)))
}

/// The inferred type describes the primary value independently of its arity.
/// Returns the declared multi-value return count for a function from `cflags` slot 5, or nil if single/undeclared.
pub fn xa_cmod_declared_retcnt(fname: Val, mod_: Val) -> Val {
    xa_sb_get_val(fname, xa_nth_safe(5, xa_cmod_cflags(mod_)))
}

/// Explicit-stack validator checking that every `(fn (A ...) R eff)` and effect-list type argument inside `stk`
/// only references effect variables declared in `effset`.
pub fn xa_validate_fn_type_effs(stk: Val, effset: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (pairp(x) && al_truthy(&(xa_proper_list_p(x))) && symbolp(head(x))) {
            let hs = string_downcase(head(x).to_string());
            let args = tail(x);
            if ((hs == "fn") && (xa_list_len(args) == 3) && al_truthy(&(xa_proper_list_p(head(args))))) {
                let _eok = xa_parse_fn_type_eff(nth(2, args), effset, true);
                xa_validate_fn_type_effs(xa_rev_prepend(head(args), cons(nth(1, args), rem)), effset)
            } else if ((hs == "fn") && (xa_list_len(args) == 2) && al_truthy(&(xa_proper_list_p(head(args))))) {
                xa_validate_fn_type_effs(xa_rev_prepend(head(args), cons(nth(1, args), rem)), effset)
            } else if al_truthy(&(xa_eff_list_targ_p(x))) {
                let _eok = xa_parse_fn_type_eff(x, effset, true);
                xa_validate_fn_type_effs(rem, effset)
            } else {
                xa_validate_fn_type_effs(xa_rev_prepend(args, rem), effset)
            }
        } else {
            let ev = xa_eff_token_name(x);
            if (stringp(ev) && (effset.is_none() || (xa_sb_has_p(ev, effset)).is_none())) {
                panic!("{}", concat("Capability error: undeclared effect variable !", ev));
            } else {
                xa_validate_fn_type_effs(rem, effset)
            }
        }
    }
}

/// Validates that a `struct`/`data`/`type` body only mentions effect variables its header declares,
/// rejecting a stray `!e` in a field, variant, or alias type with the same error a `def` signature raises.
pub fn xa_validate_tdecl_effs(rawts: Val, effparams: Val) -> Val {
    xa_validate_fn_type_effs(rawts, (if effparams.is_none() { None } else { xa_str_list_to_avl(effparams, None) }))
}

/// Records function-level effect parameters (` ?gfneff:`) and declared effect-var caps (` ?fneffdecl:`) in `stypes`.
pub fn xa_scan_record_fneff(fname: Val, fneffparams: Val, fneffdecl: Val, mod_: Val) -> Val {
    if (fneffparams.is_none() && fneffdecl.is_none()) {
        mod_
    } else {
        let tt = xa_cmod_typtbl(mod_);
        let ft = (if tt.is_none() { None } else { head(tt) });
        let st0 = (if tt.is_none() { None } else { head(tail(tt)) });
        let st1 = if fneffparams.is_none() {
            st0
        } else {
            xa_sb_put(" ?has_gen", true, xa_sb_put(concat(" ?gfneff:", fname), fneffparams, st0))
        };
        let st2 = if fneffdecl.is_none() {
            st1
        } else {
            xa_sb_put(" ?has_fneffdecl", true, xa_sb_put(concat(" ?fneffdecl:", fname), fneffdecl, st1))
        };
        xa_cmod_set_typtbl(mod_, vec![ft, st2])
    }
}

/// Records raw parameter and return type annotations under `" ?ffi_raw:<name>"` in `stypes` for exact `export-c` checking.
pub fn xa_scan_record_ffi_raw_fntype(fname: Val, rawptypes: Val, rawrtype: Val, hasret: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let __th_1 = (if tt.is_none() { None } else { head(tail(tt)) });
    let __th_2 = xa_sb_put(
        concat(" ?ffi_raw:", fname),
        cons(rawptypes, (if al_truthy(&(hasret)) { rawrtype } else { None })),
        __th_1
    );
    let __th_3 = vec![ft, __th_2];
    xa_cmod_set_typtbl(mod_, __th_3)
}

/// Records a function's declared `values` return arity in `cflags` slot 5 while preserving slots 6..9 (`no-tc`, `pend`, `strict-tc`, `mt-opts`).
pub fn xa_scan_record_declared_retcnt(fname: Val, hasret: Val, rawret: Val, mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    let declared = xa_nth_safe(5, cf);
    let pend = xa_nth_safe(7, cf);
    let strict = xa_nth_safe(8, cf);
    let mt = xa_nth_safe(9, cf);
    if (hasret.is_none() && (!(al_truthy(&(xa_sb_has_p(fname, declared)))))) {
        mod_
    } else {
        let arity = (if al_truthy(&(hasret)) { xa_air_l_ret_count_from_type(rawret) } else { None });
        let updated = xa_sb_put(fname, arity, declared);
        let ncf = (if (!mt.is_none()) { vec![
            xa_nth_safe(0, cf),
            xa_nth_safe(1, cf),
            xa_nth_safe(2, cf),
            xa_nth_safe(3, cf),
            None,
            updated,
            xa_nth_safe(6, cf),
            pend,
            strict,
            mt
        ] } else { (if (!strict.is_none()) { vec![
            xa_nth_safe(0, cf),
            xa_nth_safe(1, cf),
            xa_nth_safe(2, cf),
            xa_nth_safe(3, cf),
            None,
            updated,
            xa_nth_safe(6, cf),
            pend,
            strict
        ] } else { (if (!pend.is_none()) { vec![
            xa_nth_safe(0, cf),
            xa_nth_safe(1, cf),
            xa_nth_safe(2, cf),
            xa_nth_safe(3, cf),
            None,
            updated,
            xa_nth_safe(6, cf),
            pend
        ] } else { vec![
            xa_nth_safe(0, cf),
            xa_nth_safe(1, cf),
            xa_nth_safe(2, cf),
            xa_nth_safe(3, cf),
            None,
            updated,
            xa_nth_safe(6, cf)
        ] }) }) });
        xa_cmod_set_cflags(mod_, ncf)
    }
}

/// Records or clears a deferred multi-value `ensures` contract spec in `cflags` slot 7 while preserving slots 8..9 (`strict-tc`, `mt-opts`).
pub fn xa_scan_record_pending_contract(fname: Val, spec: Val, mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    let pend = xa_nth_safe(7, cf);
    let strict = xa_nth_safe(8, cf);
    let mt = xa_nth_safe(9, cf);
    if (spec.is_none() && (pend.is_none() || (!(al_truthy(&(xa_sb_has_p(fname, pend))))))) {
        mod_
    } else {
        let updated = xa_sb_put(fname, spec, pend);
        xa_cmod_set_cflags(
            mod_,
            (if (!mt.is_none()) { vec![
                xa_nth_safe(0, cf),
                xa_nth_safe(1, cf),
                xa_nth_safe(2, cf),
                xa_nth_safe(3, cf),
                xa_nth_safe(4, cf),
                xa_nth_safe(5, cf),
                xa_nth_safe(6, cf),
                updated,
                strict,
                mt
            ] } else { (if (!strict.is_none()) { vec![
                xa_nth_safe(0, cf),
                xa_nth_safe(1, cf),
                xa_nth_safe(2, cf),
                xa_nth_safe(3, cf),
                xa_nth_safe(4, cf),
                xa_nth_safe(5, cf),
                xa_nth_safe(6, cf),
                updated,
                strict
            ] } else { vec![
                xa_nth_safe(0, cf),
                xa_nth_safe(1, cf),
                xa_nth_safe(2, cf),
                xa_nth_safe(3, cf),
                xa_nth_safe(4, cf),
                xa_nth_safe(5, cf),
                xa_nth_safe(6, cf),
                updated
            ] }) })
        )
    }
}

/// Builds AIR return-arity definition records from scanned module functions for deferred multi-value contract wrapping.
pub fn xa_contract_retcnt_defs(names: Val, funs: Val, declarations: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let fn_ = xa_sb_get_val(name, funs);
        let body = nth(3, fn_);
        let extern_p = body.is_none();
        let params = xa_param_names_list(nth(2, fn_), None);
        let scalar_p = (xa_sb_get_val(name, declarations) == 1);
        let arity = (if (al_truthy(&(extern_p)) && (!al_truthy(&(scalar_p)))) { -1 } else { 1 });
        let item = vec![
            name,
            None,
            arity,
            0,
            body,
            None,
            None,
            None,
            (if al_truthy(&(extern_p)) { extern_p } else { scalar_p }),
            params
        ];
        xa_contract_retcnt_defs(tail(names), funs, declarations, cons(item, acc))
    }
}

/// Wrap deferred `ensures` after all ownership signatures and return counts are known.
pub fn xa_wrap_pending_contracts_loop(names: Val, pend: Val, counts: Val, declarations: Val, state: Val, funs: Val) -> Val {
    if names.is_none() {
        funs
    } else {
        let fname = head(names);
        let spec = xa_sb_get_val(fname, pend);
        if spec.is_none() {
            xa_wrap_pending_contracts_loop(tail(names), pend, counts, declarations, state, funs)
        } else {
            let frec = xa_sb_get_val(fname, funs);
            let params = nth(2, frec);
            let real_body = nth(3, frec);
            let decl = xa_sb_get_val(fname, declarations);
            let inf_rc = xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(real_body, xa_param_names_list(params, None), counts));
            let retcnt = (if (decl == 1) { 1 } else { (if ((!decl.is_none()) && (decl > inf_rc)) { decl } else { inf_rc }) });
            let enss = nth(1, spec);
            let results = xa_contract_result_names((if (retcnt > 8) { 8 } else { retcnt }), 0, None);
            let copies = xa_cc_copy_binds(fname, params, nth(3, spec), enss, real_body, results, state);
            let wbody = xa_wrap_contracts_mv_uq(
                fname,
                nth(0, spec),
                enss,
                nth(2, spec),
                real_body,
                retcnt,
                copies,
                nth(4, spec)
            );
            let nfrec = vec![nth(0, frec), nth(1, frec), params, wbody];
            xa_wrap_pending_contracts_loop(tail(names), pend, counts, declarations, state, xa_sb_put(fname, nfrec, funs))
        }
    }
}

/// Wraps deferred `ensures` contracts once all module functions and return declarations are scanned, clearing slot 7 and preserving slot 8 (`strict-tc`).
pub fn xa_scan_finish_pending_contracts(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    let pend = xa_nth_safe(7, cf);
    let strict = xa_nth_safe(8, cf);
    if pend.is_none() {
        mod_
    } else {
        let funs = xa_cmod_xcmfuns(mod_);
        let names = xa_cmod_xcmfunord(mod_);
        let declarations = xa_nth_safe(5, cf);
        let defs = xa_contract_retcnt_defs(names, funs, declarations, None);
        let seed = xa_air_l_fnsigs_to_retmap_defs(defs, HashMap::new());
        let counts = xa_air_l_retcnt_fp_loop(defs, seed, al_wrap((xa_list_len(defs) + 2)));
        let globs = xa_cmod_xcmglobs(mod_);
        let utbl = xa_uq_build_tbl(funs, xa_cmod_utbl(mod_), globs);
        let stypes = nth(1, xa_cmod_typtbl(mod_));
        let nfuns = xa_wrap_pending_contracts_loop(names, pend, counts, declarations, vec![funs, utbl, globs, stypes], funs);
        let v = tail(tail(tail(mod_)));
        let mod1 = xa_cmod_with_v(mod_, map_put(v, 0, nfuns));
        xa_cmod_set_cflags(
            mod1,
            if (!strict.is_none()) {
                vec![
                    xa_nth_safe(0, cf),
                    xa_nth_safe(1, cf),
                    xa_nth_safe(2, cf),
                    xa_nth_safe(3, cf),
                    xa_nth_safe(4, cf),
                    declarations,
                    xa_nth_safe(6, cf),
                    None,
                    strict
                ]
            } else {
                vec![
                    xa_nth_safe(0, cf),
                    xa_nth_safe(1, cf),
                    xa_nth_safe(2, cf),
                    xa_nth_safe(3, cf),
                    xa_nth_safe(4, cf),
                    declarations,
                    xa_nth_safe(6, cf)
                ]
            }
        )
    }
}

/// Records pre-`-O2` compiler-generated raw-i64 struct accessors and constructors/updaters in `stypes` so
/// downstream `-O2` body rewrites on user wrapper functions never drop 61-bit `i64` runtime guards.
pub fn xa_scan_record_raw_i64_fn(fname: Val, body: Val, rtype: Val, mod_: Val) -> Val {
    let isref = xa_typ_body_is_raw_i64_ref_p(body);
    let isctor = if (!al_truthy(&(isref))) {
        if al_truthy(&(xa_typ_struct_all_i64_p(rtype, mod_))) {
            xa_typ_body_is_raw_i64_ctor_p(body)
        } else {
            None
        }
    } else {
        None
    };
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st0 = (if tt.is_none() { None } else { head(tail(tt)) });
    let rk = concat(" ?ri64ref:", fname);
    let ck = concat(" ?ri64ctor:", fname);
    if (al_truthy(&(isref)) || al_truthy(&(isctor))) {
        let __th_1 = st0;
        let __th_2 = xa_sb_put(" ?ri64_tracked", true, __th_1);
        let __th_3 = xa_sb_put(rk, (if al_truthy(&(isref)) { true } else { None }), __th_2);
        let __th_4 = xa_sb_put(ck, (if al_truthy(&(isctor)) { true } else { None }), __th_3);
        let __th_5 = vec![ft, __th_4];
        xa_cmod_set_typtbl(mod_, __th_5)
    } else if ((!st0.is_none()) && (al_truthy(&(xa_sb_has_p(rk, st0))) || al_truthy(&(xa_sb_has_p(ck, st0))))) {
        let st1 = (if al_truthy(&(xa_sb_has_p(rk, st0))) { xa_sb_put(rk, None, st0) } else { st0 });
        let st2 = (if al_truthy(&(xa_sb_has_p(ck, st1))) { xa_sb_put(ck, None, st1) } else { st1 });
        xa_cmod_set_typtbl(mod_, vec![ft, st2])
    } else {
        mod_
    }
}

/// True when list `xs` contains at least one non-nil element (e.g. a raw parameter type normalizing to `any`).
pub fn xa_list_has_nonnil_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (!head(xs).is_none()) {
        true
    } else {
        xa_list_has_nonnil_p(tail(xs))
    }
}

/// Register a function after validating its name, parameters, contracts, and capabilities.
pub fn xa_scan_defun(f: Val, isloc: Val, rem: Val, mod_: Val) -> Val {
    let hdr = nth(1, f);
    let isgenfn = pairp(hdr);
    let hinfo = (if al_truthy(&(isgenfn)) { xa_parse_fn_hdr(hdr, "Function error") } else { None });
    let fname = (if al_truthy(&(isgenfn)) { head(hdr).to_string() } else { hdr.to_string() });
    let _fok = if ((fname.len() == 12) && (string_downcase(fname) == "ffi-callback")) {
        panic!("{}", "Cannot define ffi-callback: it is a reserved form")
    } else {
        true
    };
    let fntparams = (if al_truthy(&(isgenfn)) { nth(2, hinfo) } else { None });
    let fneffparams = (if al_truthy(&(isgenfn)) { nth(3, hinfo) } else { None });
    let fntpset = (if fntparams.is_none() { None } else { xa_str_list_to_avl(fntparams, None) });
    let fneffset = (if fneffparams.is_none() { None } else { xa_str_list_to_avl(fneffparams, None) });
    let _sbok = if al_truthy(&(xa_cmod_sandbox_p(mod_))) {
        {
            let low = string_downcase(fname);
            if ((low.len() >= 5) &&
                ((&low[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")) {
                panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
            } else if ((low.len() >= 7) &&
                (((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-") ||
                    ((low.len() >= 8) &&
                        ((&low[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-"))) &&
                (!(xa_sb_get(fname, xa_cmod_xcmfuns(mod_))).is_none())) {
                panic!("{}", "Sandbox forbids redefining stdlib/internal functions");
            } else {
                true
            }
        }
    } else {
        true
    };
    let tt0 = xa_cmod_typtbl(mod_);
    let stypes = (if tt0.is_none() { None } else { head(tail(tt0)) });
    let pr = xa_parse_typed_params_tp(nth(2, f), stypes, fntpset, None, None, None, None, None);
    let pu = xa_parse_param_uniques(nth(2, f), None, None);
    let params = head(pr);
    let ptypes = nth(1, pr);
    let hastyp = nth(2, pr);
    let preqs = nth(3, pr);
    let rawptypes = nth(4, pr);
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let retsp = if al_truthy(&(head(sig))) {
        xa_split_ret_refinement_tp(nth(1, sig), stypes, true, fntpset)
    } else {
        cons(None, None)
    };
    let rawret = head(retsp);
    let retpred = tail(retsp);
    let rtype = if al_truthy(&(head(sig))) {
        xa_norm_type_val_in(rawret, stypes, true, fntpset, true)
    } else {
        0
    };
    let _effok = if (al_truthy(&(hastyp)) ||
            al_truthy(&(head(sig))) ||
            al_truthy(&(xa_list_has_nonnil_p(rawptypes)))) {
        xa_validate_fn_type_effs((if al_truthy(&(head(sig))) { cons(rawret, rawptypes) } else { rawptypes }), fneffset)
    } else {
        true
    };
    let runiq = if (al_truthy(&(head(sig))) && al_truthy(&(xa_type_is_unique_p(rawret)))) {
        xa_type_unique_base(rawret)
    } else {
        None
    };
    let cres = (if al_truthy(&(nth(2, sig))) { xa_parse_fn_cap_spec_in(nth(3, sig), fneffset) } else { None });
    let cspec = (if cres.is_none() { None } else { nth(0, cres) });
    let fneffdecl = (if cres.is_none() { None } else { nth(1, cres) });
    let cr = xa_split_defun_contracts(nth(4, sig), None, None, None);
    let reqs = xa_append_fast(preqs, head(cr));
    let enss = (if retpred.is_none() { nth(1, cr) } else { cons(retpred, nth(1, cr)) });
    let decs = nth(2, cr);
    let real_body = nth(3, cr);
    let hascon = ((!reqs.is_none()) || ((!enss.is_none()) || (!decs.is_none())));
    let decl_rc = (if al_truthy(&(head(sig))) { xa_air_l_ret_count_from_type(rawret) } else { None });
    let puniq = (if al_truthy(&(tail(pu))) { head(pu) } else { None });
    let defer_ens = if al_truthy(&(xa_cmod_contracts_p(mod_))) {
        if (!enss.is_none()) {
            (if al_truthy(&(puniq)) { puniq } else { (!(decl_rc == 1)) })
        } else {
            None
        }
    } else {
        None
    };
    let body = if (al_truthy(&(xa_cmod_contracts_p(mod_))) && al_truthy(&(hascon)) && defer_ens.is_none()) {
        xa_wrap_contracts_mv_uq(fname, reqs, enss, decs, real_body, 1, None, runiq)
    } else {
        real_body
    };
    let arity = (if (xa_rest_marker_idx(params, 0) < 0) { xa_list_len(params) } else { -1 });
    let v0 = tail(tail(tail(mod_)));
    let isnew = (xa_sb_get(fname, al_at(v0, 0))).is_none();
    let nlocs = xa_scan_defun_locflag(fname, isloc, al_at(v0, 15));
    let mod0a0 = xa_cmod_with_v(mod_, map_put(v0, 15, nlocs));
    let mod0a = if (isnew.is_none() || al_truthy(&(hastyp)) || (!(rtype == 0))) {
        xa_scan_record_fntype(fname, ptypes, rtype, hastyp, mod0a0)
    } else {
        mod0a0
    };
    let mod0r = if (al_truthy(&(isnew)) && (rtype == 0)) {
        mod0a
    } else {
        xa_scan_record_raw_i64_fn(fname, real_body, rtype, mod0a)
    };
    let mod0gt = if (al_truthy(&(isnew)) && fntparams.is_none()) {
        mod0r
    } else {
        xa_scan_record_fntparams(fname, fntparams, mod0r)
    };
    let mod0g = if (al_truthy(&(isnew)) && fneffparams.is_none() && fneffdecl.is_none()) {
        mod0gt
    } else {
        xa_scan_record_fneff(fname, fneffparams, fneffdecl, mod0gt)
    };
    let mod0gr = xa_scan_record_rest(fname, nth(2, f), mod0g);
    let mod0b = xa_scan_record_raw_fntype(fname, rawptypes, rawret, head(sig), mod0gr);
    let mod0f = if (al_truthy(&(hastyp)) || al_truthy(&(head(sig)))) {
        xa_scan_record_ffi_raw_fntype(fname, rawptypes, rawret, head(sig), mod0b)
    } else {
        mod0b
    };
    let mod0t = if (al_truthy(&(isnew)) && head(sig).is_none()) {
        mod0f
    } else {
        xa_scan_record_declared_retcnt(fname, head(sig), rawret, mod0f)
    };
    let mod0p = if (al_truthy(&(isnew)) && defer_ens.is_none()) {
        mod0t
    } else {
        xa_scan_record_pending_contract(fname, (if al_truthy(&(defer_ens)) { vec![reqs, enss, decs, puniq, runiq] } else { None }), mod0t)
    };
    let mod0 = xa_scan_record_fnmeta(fname, cons(tail(pu), head(pu)), runiq, cspec, mod0p);
    let hit = xa_sb_get(fname, xa_cmod_xcmfuns(mod0));
    if hit.is_none().is_none() {
        xa_scan_defun_update(fname, tail(hit), arity, params, body, rem, mod0)
    } else {
        let pair = xa_cmod_next_id(mod0);
        let fid = head(pair);
        let mod2 = tail(pair);
        let rec = vec![fid, arity, params, body];
        let v2 = tail(tail(tail(mod2)));
        let nfuns = xa_sb_put(fname, rec, al_at(v2, 0));
        let __th_1 = 1;
        let __th_2 = al_at(v2, __th_1);
        let __th_3 = cons(fname, __th_2);
        let __th_4 = map_put(map_put(v2, 0, nfuns), 1, __th_3);
        let __th_5 = xa_cmod_with_v(mod2, __th_4);
        xa_scan_top_raw(rem, __th_5)
    }
}

/// Updates the module's local-function visibility table (`xcmlocals`) for `defun` vs `defun-local`.
pub fn xa_scan_defun_locflag(fname: Val, isloc: Val, locs: Val) -> Val {
    if al_truthy(&(isloc)) {
        xa_sb_put(fname, true, locs)
    } else {
        xa_sb_put(fname, None, locs)
    }
}

/// Updates an already-registered function's arity, params, and body in place while preserving its assigned function id.
pub fn xa_scan_defun_update(fname: Val, oldrec: Val, arity: Val, params: Val, body: Val, rem: Val, mod_: Val) -> Val {
    let fid = head(oldrec);
    let rec = vec![fid, arity, params, body];
    let v = tail(tail(tail(mod_)));
    let __th_1 = 0;
    let __th_2 = al_at(v, __th_1);
    let __th_3 = xa_sb_put(fname, rec, __th_2);
    let __th_4 = map_put(v, 0, __th_3);
    let __th_5 = xa_cmod_with_v(mod_, __th_4);
    xa_scan_top_raw(rem, __th_5)
}

/// Rejects `defvar` during top-level scanning because Alien enforces strict purity.
pub fn xa_scan_defvar(f: Val, rem: Val, mod_: Val) -> Val {
    panic!("{}", "Pure error: Alien is strictly pure; defvar is not supported");
}

/// Inserts a list of symbols (by string name) into a lexical-binding AVL set.
pub fn xa_sym_set_add_list(syms: Val, set_2: Val) -> Val {
    if syms.is_none() {
        set_2
    } else {
        let nm = head(syms).to_string();
        xa_sym_set_add_list(tail(syms), xa_avl_put(nm, true, set_2))
    }
}

/// Extracts the ordered list of variable symbols from a `let`/`let*` binding list.
pub fn xa_let_bind_names(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        reverse(acc)
    } else {
        let b = head(bnds);
        xa_let_bind_names(tail(bnds), cons(head(b), acc))
    }
}

/// Pushes expressions paired with their active lexical bound-var set onto an explicit analysis stack.
pub fn xa_push_exprs_with(bnd: Val, stk: Val, xs: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        let item = cons(head(xs), bnd);
        xa_push_exprs_with(bnd, cons(item, stk), tail(xs))
    }
}

/// Pushes `let` initializer RHS expressions paired with the outer lexical scope onto an analysis stack.
pub fn xa_push_let_rhss(bnds: Val, bnd: Val, stk: Val) -> Val {
    if bnds.is_none() {
        stk
    } else {
        let b = head(bnds);
        let item = cons(nth(1, b), bnd);
        xa_push_let_rhss(tail(bnds), bnd, cons(item, stk))
    }
}

/// Pushes `let*` initializer RHSs with incrementally extended lexical scope and returns `(final-bnd . stack)`.
pub fn xa_push_letstar(bnds: Val, bnd: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(bnd, stk)
    } else {
        let b = head(bnds);
        let item = cons(nth(1, b), bnd);
        let nbnd = xa_avl_put(head(b).to_string(), true, bnd);
        xa_push_letstar(tail(bnds), nbnd, cons(item, stk))
    }
}

/// Pushes all test and body expressions of `cond` clauses onto an analysis stack under `bnd`.
pub fn xa_push_cond_clauses(cls: Val, bnd: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let __th_1 = cls;
        let __th_2 = head(__th_1);
        let __th_3 = xa_push_exprs_with(bnd, stk, __th_2);
        xa_push_cond_clauses(tail(cls), bnd, __th_3)
    }
}

/// Explicit-stack free-variable collector returning `(free-set . ordered-free-names)` for closure capture analysis.
pub fn xa_free_vars_loop(stk: Val, outer: Val, fset: Val, forder: Val) -> Val {
    if stk.is_none() {
        cons(fset, reverse(forder))
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let bnd = tail(top);
        if symbolp(expr) {
            xa_free_var_sym(expr.to_string(), bnd, rem, outer, fset, forder)
        } else if pairp(expr).is_none() {
            xa_free_vars_loop(rem, outer, fset, forder)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd) {
                xa_free_var_form(hd.to_string(), args, bnd, rem, outer, fset, forder)
            } else {
                let s1 = xa_push_exprs_with(bnd, rem, expr);
                xa_free_vars_loop(s1, outer, fset, forder)
            }
        }
    }
}

/// Records a symbol as free if unbound locally (ignoring unshadowed `t`/`nil` constants) and not yet collected.
pub fn xa_free_var_sym(nm: Val, bnd: Val, rem: Val, outer: Val, fset: Val, forder: Val) -> Val {
    if (xa_sb_has_p(nm, bnd)).is_none().is_none() {
        xa_free_vars_loop(rem, outer, fset, forder)
    } else if (((nm == "t") || (nm == "nil")) && (xa_sb_has_p(nm, outer)).is_none()) {
        xa_free_vars_loop(rem, outer, fset, forder)
    } else if (xa_sb_has_p(nm, fset)).is_none().is_none() {
        xa_free_vars_loop(rem, outer, fset, forder)
    } else {
        let nfset = xa_avl_put(nm, true, fset);
        xa_free_vars_loop(rem, outer, nfset, cons(nm, forder))
    }
}

/// Pushes `case` clause bodies onto the free-variable analysis stack while skipping literal keys.
pub fn xa_push_case_clauses(cls: Val, bnd: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let __th_1 = cls;
        let __th_2 = head(__th_1);
        let __th_3 = tail(__th_2);
        let __th_4 = xa_push_exprs_with(bnd, stk, __th_3);
        xa_push_case_clauses(tail(cls), bnd, __th_4)
    }
}

/// Special-form dispatcher for explicit-stack free-variable analysis across `let*`, `mv-let`, `lambda`,
/// `case`, and calls.
pub fn xa_free_var_form(hname: Val, args: Val, bnd: Val, rem: Val, outer: Val, fset: Val, forder: Val) -> Val {
    if ((hname == "quote") || (hname == "__xa_vec_lit")) {
        xa_free_vars_loop(rem, outer, fset, forder)
    } else if (hname == "let") {
        xa_free_var_let(args, bnd, rem, outer, fset, forder)
    } else if (hname == "let*") {
        xa_free_var_letstar(args, bnd, rem, outer, fset, forder)
    } else if (hname == "mv-let") {
        xa_free_var_mvlet(args, bnd, rem, outer, fset, forder)
    } else if (hname == "lambda") {
        xa_free_var_lambda(args, bnd, rem, outer, fset, forder)
    } else if (hname == "cond") {
        xa_free_vars_loop(xa_push_cond_clauses(args, bnd, rem), outer, fset, forder)
    } else if (hname == "case") {
        xa_free_var_case(args, bnd, rem, outer, fset, forder)
    } else if (hname == "__xa_setq") {
        xa_free_var_setq(args, bnd, rem, outer, fset, forder)
    } else if (hname == "__xa_uniq") {
        xa_free_vars_loop(xa_push_exprs_with(bnd, rem, (if pairp(tail(args)) { vec![nth(1, args)] } else { None })), outer, fset, forder)
    } else if ((hname == "if") ||
        (hname == "and") ||
        (hname == "or") ||
        (hname == "progn") ||
        (hname == "__xa_while") ||
        (hname == "catch-return") ||
        (hname == "return-val") ||
        (hname == "values") ||
        (hname == "with-arena")) {
        xa_free_vars_loop(xa_push_exprs_with(bnd, rem, args), outer, fset, forder)
    } else {
        let s1 = xa_push_exprs_with(bnd, rem, args);
        let hsym = string_to_symbol(hname);
        let hpair = cons(hsym, bnd);
        let s2 = cons(hpair, s1);
        xa_free_vars_loop(s2, outer, fset, forder)
    }
}

/// Free-variable step for `mv-let`: analyzes producer in outer scope and body with bound multi-value vars added.
pub fn xa_free_var_mvlet(args: Val, bnd: Val, rem: Val, outer: Val, fset: Val, forder: Val) -> Val {
    let vars = xa_pure_param_names(head(args), None);
    let prod = nth(1, args);
    let body = tail(tail(args));
    let s1 = cons(cons(prod, bnd), rem);
    let nbnd = xa_sym_set_add_list(vars, bnd);
    let s2 = xa_push_exprs_with(nbnd, s1, body);
    xa_free_vars_loop(s2, outer, fset, forder)
}

/// Free-variable step for `case`: queues scrutinee and all clause bodies under `bnd`.
pub fn xa_free_var_case(args: Val, bnd: Val, rem: Val, outer: Val, fset: Val, forder: Val) -> Val {
    let keye = head(args);
    let cls = tail(args);
    let s1 = cons(cons(keye, bnd), rem);
    let s2 = xa_push_case_clauses(cls, bnd, s1);
    xa_free_vars_loop(s2, outer, fset, forder)
}

/// Free-variable step for `let`: analyzes initializers in outer scope and body with all bound names added.
pub fn xa_free_var_let(args: Val, bnd: Val, rem: Val, outer: Val, fset: Val, forder: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let s1 = xa_push_let_rhss(bnds, bnd, rem);
    let bnames = xa_let_bind_names(bnds, None);
    let nbnd = xa_sym_set_add_list(bnames, bnd);
    let s2 = xa_push_exprs_with(nbnd, s1, body);
    xa_free_vars_loop(s2, outer, fset, forder)
}

/// Free-variable step for `let*`: analyzes initializers sequentially and body in the final extended scope.
pub fn xa_free_var_letstar(args: Val, bnd: Val, rem: Val, outer: Val, fset: Val, forder: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let res = xa_push_letstar(bnds, bnd, rem);
    let nbnd = head(res);
    let s1 = tail(res);
    let s2 = xa_push_exprs_with(nbnd, s1, body);
    xa_free_vars_loop(s2, outer, fset, forder)
}

/// Free-variable step for nested `lambda`: extends `bnd` with its parameters before queueing its body.
pub fn xa_free_var_lambda(args: Val, bnd: Val, rem: Val, outer: Val, fset: Val, forder: Val) -> Val {
    let lh = xa_parse_lambda_hdr(args);
    let ps = nth(1, lh);
    let body = nth(4, lh);
    let nbnd = xa_sym_set_add_list(ps, bnd);
    let s1 = xa_push_exprs_with(nbnd, rem, body);
    xa_free_vars_loop(s1, outer, fset, forder)
}

/// Free-variable step for `__xa_setq`: treats both target variable and RHS expression as variable references.
pub fn xa_free_var_setq(args: Val, bnd: Val, rem: Val, outer: Val, fset: Val, forder: Val) -> Val {
    let v = head(args);
    let rhs = nth(1, args);
    let s1 = cons(cons(rhs, bnd), rem);
    let s2 = cons(cons(v, bnd), s1);
    xa_free_vars_loop(s2, outer, fset, forder)
}

/// Explicit-stack scan collecting mutated (`__xa_setq`) and closure-captured variable sets within a function body.
pub fn xa_scan_mutcap_loop(stk: Val, mset: Val, cset: Val) -> Val {
    if stk.is_none() {
        cons(mset, cset)
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let outer = tail(top);
        if pairp(expr).is_none() {
            xa_scan_mutcap_loop(rem, mset, cset)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_scan_mutcap_loop(xa_push_exprs_with(outer, rem, expr), mset, cset)
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    xa_scan_mutcap_loop(rem, mset, cset)
                } else if __xar_case_k == sym("lambda") {
                    xa_scan_mc_lam(args, outer, rem, mset, cset)
                } else if __xar_case_k == sym("let") {
                    xa_scan_mc_let(args, outer, rem, mset, cset)
                } else if __xar_case_k == sym("let*") {
                    xa_scan_mc_letstar(args, outer, rem, mset, cset)
                } else if __xar_case_k == sym("mv-let") {
                    let nouter = xa_sym_set_add_list(xa_pure_param_names(head(args), None), outer);
                    let s1 = xa_push_exprs_with(nouter, rem, tail(tail(args)));
                    xa_scan_mutcap_loop(cons(cons(nth(1, args), outer), s1), mset, cset)
                } else if __xar_case_k == sym("cond") {
                    xa_scan_mc_cond(args, outer, rem, mset, cset)
                } else if __xar_case_k == sym("case") {
                    xa_scan_mc_case(args, outer, rem, mset, cset)
                } else {
                    let hname = hd.to_string();
                    if ((hname.len() > 0) && (al_at(hname, 0) == 95)) {
                        if (hname == "__xa_vec_lit") {
                            xa_scan_mutcap_loop(rem, mset, cset)
                        } else if (hname == "__xa_setq") {
                            xa_scan_mc_setq(args, outer, rem, mset, cset)
                        } else {
                            xa_scan_mutcap_loop(xa_push_exprs_with(outer, rem, args), mset, cset)
                        }
                    } else {
                        xa_scan_mutcap_loop(xa_push_exprs_with(outer, rem, args), mset, cset)
                    }
                }
            }
        }
    }
}

/// Mutated/captured scan step for `case`, queueing scrutinee and clause bodies.
pub fn xa_scan_mc_case(args: Val, outer: Val, rem: Val, mset: Val, cset: Val) -> Val {
    let s1 = cons(cons(head(args), outer), rem);
    xa_scan_mc_case_cls(tail(args), outer, s1, mset, cset)
}

/// Queues every `case` clause body onto the mutated/captured scan worklist.
pub fn xa_scan_mc_case_cls(cls: Val, outer: Val, rem: Val, mset: Val, cset: Val) -> Val {
    if cls.is_none() {
        xa_scan_mutcap_loop(rem, mset, cset)
    } else {
        let cl = head(cls);
        let s1 = xa_push_exprs_with(outer, rem, tail(cl));
        xa_scan_mc_case_cls(tail(cls), outer, s1, mset, cset)
    }
}

/// Records an `__xa_setq` target variable in the mutated-variables set and queues its RHS.
pub fn xa_scan_mc_setq(args: Val, outer: Val, rem: Val, mset: Val, cset: Val) -> Val {
    let vname = head(args).to_string();
    let nmset = xa_avl_put(vname, true, mset);
    xa_scan_mutcap_loop(cons(cons(nth(1, args), outer), rem), nmset, cset)
}

/// Records a nested `lambda`'s outer free variables in the captured set and continues scanning its body.
pub fn xa_scan_mc_lam(args: Val, outer: Val, rem: Val, mset: Val, cset: Val) -> Val {
    let lh = xa_parse_lambda_hdr(args);
    let ps = nth(1, lh);
    let body = nth(4, lh);
    let bnd = xa_sym_set_add_list(ps, None);
    let fstk = xa_push_exprs_with(bnd, None, body);
    let fres = xa_free_vars_loop(fstk, outer, None, None);
    let ncset = xa_add_names_to_set(tail(fres), cset);
    let nouter = xa_sym_set_add_list(ps, outer);
    xa_scan_mutcap_loop(xa_push_exprs_with(nouter, rem, body), mset, ncset)
}

/// Inserts a list of variable-name strings into an AVL set.
pub fn xa_add_names_to_set(names: Val, set_2: Val) -> Val {
    if names.is_none() {
        set_2
    } else {
        xa_add_names_to_set(tail(names), xa_avl_put(head(names), true, set_2))
    }
}

/// Mutated/captured scan step for `let` tracking outer lexical scope across RHSs and body.
pub fn xa_scan_mc_let(args: Val, outer: Val, rem: Val, mset: Val, cset: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let s1 = xa_push_let_rhss(bnds, outer, rem);
    let nouter = xa_sym_set_add_list(xa_let_bind_names(bnds, None), outer);
    xa_scan_mutcap_loop(xa_push_exprs_with(nouter, s1, body), mset, cset)
}

/// Mutated/captured scan step for `let*` extending outer scope sequentially across bindings.
pub fn xa_scan_mc_letstar(args: Val, outer: Val, rem: Val, mset: Val, cset: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let res = xa_push_letstar(bnds, outer, rem);
    xa_scan_mutcap_loop(xa_push_exprs_with(head(res), tail(res), body), mset, cset)
}

/// Pushes all binding RHS expressions of a well-formed `let` onto a flat analysis stack.
pub fn xa_push_mc_rhss(bnds: Val, stk: Val) -> Val {
    if bnds.is_none() {
        stk
    } else {
        let b = head(bnds);
        xa_push_mc_rhss(tail(bnds), cons(nth(1, b), stk))
    }
}

/// Malformed-tolerant helper pushing binding RHSs of `(var init)` pairs onto a flat analysis stack.
pub fn xa_push_mc_rhss_safe(bnds: Val, stk: Val) -> Val {
    if pairp(bnds).is_none() {
        stk
    } else {
        let b = head(bnds);
        let ns = (if (pairp(b) && pairp(tail(b))) { cons(nth(1, b), stk) } else { stk });
        xa_push_mc_rhss_safe(tail(bnds), ns)
    }
}

/// Queues all expressions in `cond` clauses onto the mutated/captured scan stack.
pub fn xa_scan_mc_cond(cls: Val, outer: Val, rem: Val, mset: Val, cset: Val) -> Val {
    if cls.is_none() {
        xa_scan_mutcap_loop(rem, mset, cset)
    } else {
        let cl = head(cls);
        let s1 = xa_push_exprs_with(outer, rem, cl);
        xa_scan_mc_cond(tail(cls), outer, s1, mset, cset)
    }
}

/// Computes the AVL intersection of a key list against a second AVL set (used to detect mutated captures).
pub fn xa_intersect_sets(names: Val, s2: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let nm = head(names);
        if (xa_sb_has_p(nm, s2)).is_none().is_none() {
            xa_intersect_sets(tail(names), s2, xa_avl_put(nm, true, acc))
        } else {
            xa_intersect_sets(tail(names), s2, acc)
        }
    }
}

/// Explicit-stack traversal collecting all keys from an AVL tree without recursion depth risk.
pub fn xa_avl_keys_stk(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let tr = head(stk);
        let rem = tail(stk);
        if tr.is_none() {
            xa_avl_keys_stk(rem, acc)
        } else {
            xa_avl_keys_stk(rem, xa_rev_prepend(map_keys(tr), acc))
        }
    }
}

/// Analyzes a function body for mutations and captures, rejecting any mutated-and-captured variable
/// (`TAG_CELL` forbidden).
pub fn xa_analyze_fn_body_with(params: Val, body: Val) -> Val {
    let outer0 = xa_sym_set_add_list(params, None);
    let res = xa_scan_mutcap_loop(xa_push_exprs_with(outer0, None, body), None, None);
    let mset = head(res);
    let cset = tail(res);
    if (mset.is_none() || cset.is_none()) {
        vec![None, cset, mset]
    } else {
        let ckeys = map_keys(cset);
        let boxed = xa_intersect_sets(ckeys, mset, None);
        if boxed.is_none() {
            vec![None, cset, mset]
        } else {
            panic!("{}", "Pure error: TAG_CELL mutable closure box is not supported");
        }
    }
}

/// Converts a list of formal parameter symbols into an ordered list of parameter name strings.
pub fn xa_param_names_list(params: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_param_names_list(tail(params), cons(head(params).to_string(), acc))
    }
}

/// Linear string membership test used by capability allowlists and stdlib shadow detection.
pub fn xa_str_in_list_p(s: String, xs: XaCompAnaStrList) -> bool {
    if xs.is_none() {
        None
    } else if (s == head(xs)) {
        true
    } else {
        xa_str_in_list_p(s, tail(xs))
    }
}

/// Maps a builtin (or `__xa_b_` alias) to its required static capability (`io`, `fs-ro`, `fs-rw`, `net`,
/// `exec`, `actors`, `jit`, `try`).
pub fn xa_op_required_cap(hname0: Val) -> Val {
    let nm = xa_bi_name(hname0);
    let n = nm.len();
    if (n < 4) {
        None
    } else {
        match al_at(nm, 0) {
            95 => {
                if ((nm == "__xa_recv_stash_take") ||
                    (nm == "__xa_recv_stash_put") ||
                    (nm == "__xa_recv_deadline") ||
                    (nm == "__xa_recv_mbox_raw")) {
                    "actors"
                } else if (nm == "__xa_ffi_cb") {
                    "ffi"
                } else {
                    None
                }
            }
            97 => {
                if (nm == "append-file") {
                    "fs-rw"
                } else {
                    None
                }
            }
            98 => {
                if (nm == "bytes-write-file") {
                    "fs-rw"
                } else {
                    None
                }
            }
            99 => {
                if (nm == "cli-args") {
                    "io"
                } else {
                    None
                }
            }
            102 => {
                if ((nm == "ffi-ptr-add") ||
                    (nm == "ffi-read-bytes") ||
                    (nm == "ffi-write-bytes") ||
                    (nm == "ffi-read-str") ||
                    (nm == "ffi-read-cstr") ||
                    (nm == "ffi-read-i64") ||
                    (nm == "ffi-write-i64") ||
                    (nm == "ffi-read-f64") ||
                    (nm == "ffi-write-f64") ||
                    (nm == "ffi-alloc-buf") ||
                    (nm == "ffi-free-buf") ||
                    (nm == "ffi-read-u8") ||
                    (nm == "ffi-write-u8") ||
                    (nm == "ffi-memcpy") ||
                    (nm == "ffi-copy-at") ||
                    (nm == "ffi-memset") ||
                    (nm == "ffi-find-json-special") ||
                    (nm == "ffi-skip-json-ws") ||
                    (nm == "ffi-span-eq") ||
                    (nm == "ffi-scan-copy-json-str") ||
                    (nm == "ffi-parse-i64-to") ||
                    (nm == "ffi-parse-f64-to") ||
                    (nm == "ffi-read-f64-vec") ||
                    (nm == "ffi-read-f64-vec-into!") ||
                    (nm == "ffi-write-f64-vec") ||
                    (nm == "ffi-read-i64-vec") ||
                    (nm == "ffi-write-i64-vec") ||
                    (nm == "ffi-f64-dot-ptr") ||
                    (nm == "ffi-f64-dot-norm-ptr")) {
                    "ffi"
                } else if ((nm == "fd-pread") ||
                    (nm == "fd-pread-u8") ||
                    (nm == "fd-size") ||
                    (nm == "fd-mmap-ro") ||
                    (nm == "fd-munmap") ||
                    (nm == "fd-mmap-len") ||
                    (nm == "fd-mmap-read-u8") ||
                    (nm == "fd-mmap-read-i64") ||
                    (nm == "fd-mmap-read-i64-vec") ||
                    (nm == "fd-mmap-read-f64-vec")) {
                    "fs-ro"
                } else if ((nm == "fd-open") ||
                    (nm == "fd-close") ||
                    (nm == "fd-pwrite") ||
                    (nm == "fd-write-append") ||
                    (nm == "fd-pwrite-u8") ||
                    (nm == "fd-fdatasync") ||
                    (nm == "fd-ftruncate") ||
                    (nm == "fd-fsync-dir") ||
                    (nm == "fd-flock")) {
                    "fs-rw"
                } else {
                    None
                }
            }
            109 => {
                if (nm == "mmap-file") {
                    "fs-ro"
                } else if (nm == "make-pid") {
                    "net"
                } else if (nm == "monitor") {
                    "actors"
                } else {
                    None
                }
            }
            110 => {
                if ((nm == "node-listen") || (nm == "node-connect")) {
                    "net"
                } else {
                    None
                }
            }
            112 => {
                if ((nm == "print") || (nm == "print-err")) {
                    "io"
                } else if (nm == "pmap") {
                    "actors"
                } else if ((nm == "proc-spawn") ||
                    (nm == "proc-write") ||
                    (nm == "proc-read-line") ||
                    (nm == "proc-wait")) {
                    "exec"
                } else {
                    None
                }
            }
            114 => {
                if (nm == "read-line") {
                    "io"
                } else if (nm == "read-file") {
                    "fs-ro"
                } else if ((nm == "recv") || (nm == "recv-timeout")) {
                    "actors"
                } else {
                    None
                }
            }
            115 => {
                if ((nm == "sys-argv") || (nm == "sys-time-ns")) {
                    "io"
                } else if (nm == "sys-fd-read-bytes") {
                    "io+fs-ro"
                } else if (nm == "sys-fd-write-bytes") {
                    "io+fs-rw"
                } else if ((nm == "sys-fd-read-ptr") || (nm == "sys-fd-read-exact-ptr") || (nm == "sys-fd-write-ptr")) {
                    "io+ffi"
                } else if ((nm == "sys-stat") ||
                    (nm == "sys-readdir") ||
                    (nm == "sys-lstat") ||
                    (nm == "sys-readlink") ||
                    (nm == "sys-getcwd") ||
                    (nm == "sys-random-bytes")) {
                    "fs-ro"
                } else if ((nm == "sys-mkdir") || (nm == "sys-rename") || (nm == "sys-unlink")) {
                    "fs-rw"
                } else if (nm == "sys-exec") {
                    "exec"
                } else if ((nm == "spawn") || (nm == "self") || (nm == "send")) {
                    "actors"
                } else if ((nm == "shm-ring-attach") || (nm == "shm-ring-call") || (nm == "shm-ring-close")) {
                    "net"
                } else {
                    None
                }
            }
            117 => {
                if ((nm == "unix-listen") ||
                    (nm == "unix-accept") ||
                    (nm == "unix-connect") ||
                    (nm == "unix-read-line") ||
                    (nm == "unix-read-line-bounded") ||
                    (nm == "unix-write") ||
                    (nm == "unix-write-bounded") ||
                    (nm == "unix-close")) {
                    "net"
                } else if ((nm == "uring-probe") || (nm == "uring-batch-pread-u8")) {
                    "fs-ro"
                } else if (nm == "uring-batch-pwrite-sync") {
                    "fs-rw"
                } else {
                    None
                }
            }
            119 => {
                if (nm == "write-file") {
                    "fs-rw"
                } else if (nm == "write-stdout") {
                    "io"
                } else {
                    None
                }
            }
            120 => {
                if (nm == "xa-try") {
                    "try"
                } else if (nm == "xa-write-elf-raw") {
                    "fs-rw"
                } else if ((nm == "xa-jit-call") ||
                    (nm == "xa-jit-sandbox") ||
                    (nm == "xa-jit-sandbox-stats") ||
                    (nm == "xa-jit-sandbox-isolated")) {
                    "jit"
                } else {
                    None
                }
            }
            _ => {
                None
            }
        }
    }
}

/// Literal stdio fd test for a raw-fd byte builtin call: the first argument is the fixnum 0, 1 or 2.
pub fn xa_op_stdio_fd_lit_p(args: Val) -> Val {
    if pairp(args) {
        {
            let a = head(args);
            (numberp(a) && ((!f64p(a)) && ((a == 0) || ((a == 1) || (a == 2)))))
        }
    } else {
        None
    }
}

/// Whether `(nm . args)` is a `sys-fd-read-bytes` / `sys-fd-write-bytes` call on a literal stdin, stdout or stderr fd.
pub fn xa_op_stdio_fd_call_p(nm: Val, args: Val) -> Val {
    if ((nm == "sys-fd-read-bytes") || (nm == "sys-fd-write-bytes")) {
        xa_op_stdio_fd_lit_p(args)
    } else {
        None
    }
}

/// Call-site capability of builtin `hname0` on `args`: a raw-fd byte call on a literal stdio fd needs only `io`; any other
/// call or first-class reference keeps `xa-op-required-cap` (`io+fs-ro` / `io+fs-rw` contain `io`, so -O2 only weakens it).
pub fn xa_op_call_required_cap(hname0: Val, args: Val) -> Val {
    if al_truthy(&(xa_op_stdio_fd_call_p(xa_bi_name(hname0), args))) {
        "io"
    } else {
        xa_op_required_cap(hname0)
    }
}

/// A sandbox can never be granted "jit" or "ffi" (both escape sandbox containment), nor an unknown or internal composite
/// token (`io+ffi`): only the single capability names the Tier-1 runtime parser (rt_sb_parse_cap_tok) grants survive.
pub fn xa_caps_drop_jit(xs: XaCompAnaStrList, acc: XaCompAnaStrList) -> XaCompAnaStrList {
    if xs.is_none() {
        reverse(acc)
    } else if ((head(xs) == "jit") || (head(xs) == "ffi") || (!al_truthy(&(xa_cap_name_valid_p(head(xs)))))) {
        xa_caps_drop_jit(tail(xs), acc)
    } else {
        xa_caps_drop_jit(tail(xs), cons(head(xs), acc))
    }
}

/// Checks whether a required capability is granted by an allowlist, including hierarchy rules (`fs` implies
/// `fs-ro`/`fs-rw`). A composite requirement (`io+ffi`, `io+fs-ro`, `io+fs-rw`) is always split into its parts first, so a
/// literal composite token in a caller-supplied allowlist (an `xa-jit-sandbox` caps string) never grants it.
pub fn xa_cap_allowed_p(reqcap: String, allowed_list: XaCompAnaStrList) -> bool {
    if (reqcap == "io+ffi") {
        if al_truthy(&(xa_str_in_list_p("io", allowed_list))) {
            xa_str_in_list_p("ffi", allowed_list)
        } else {
            None
        }
    } else if (reqcap == "io+fs-ro") {
        if al_truthy(&(xa_str_in_list_p("io", allowed_list))) {
            al_or(
                xa_str_in_list_p("fs-ro", allowed_list),
                || al_or(xa_str_in_list_p("fs", allowed_list), || xa_str_in_list_p("fs-rw", allowed_list))
            )
        } else {
            None
        }
    } else if (reqcap == "io+fs-rw") {
        if al_truthy(&(xa_str_in_list_p("io", allowed_list))) {
            al_or(xa_str_in_list_p("fs-rw", allowed_list), || xa_str_in_list_p("fs", allowed_list))
        } else {
            None
        }
    } else if al_truthy(&(xa_str_in_list_p(reqcap, allowed_list))) {
        true
    } else if (reqcap == "fs-ro") {
        al_or(xa_str_in_list_p("fs", allowed_list), || xa_str_in_list_p("fs-rw", allowed_list))
    } else if (reqcap == "fs-rw") {
        xa_str_in_list_p("fs", allowed_list)
    } else {
        if (reqcap == "fs") {
            if al_truthy(&(xa_str_in_list_p("fs-ro", allowed_list))) {
                xa_str_in_list_p("fs-rw", allowed_list)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Tail-recursive splitter breaking a comma-delimited `--caps` string into non-empty capability tokens.
pub fn xa_split_comma_loop(s: String, n: i64, start: i64, i: i64, acc: XaCompAnaStrList) -> XaCompAnaStrList {
    if (i >= n) {
        let part = (&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (part.len() > 0) {
            reverse(cons(part, acc))
        } else {
            reverse(acc)
        }
    } else if (al_at(s, i) == 44) {
        let part = (&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let nacc = (if (part.len() > 0) { cons(part, acc) } else { acc });
        xa_split_comma_loop(s, n, (i + 1), (i + 1), nacc)
    } else {
        xa_split_comma_loop(s, n, start, (i + 1), acc)
    }
}

/// Splits a comma-separated capability specification string into a list of capability names.
pub fn xa_split_comma(s: String) -> XaCompAnaStrList {
    xa_split_comma_loop(s, s.len(), 0, 0, None)
}

/// Converts a list of capability symbols or strings into plain strings.
pub fn xa_caps_to_strs(xs: Val, acc: XaCompAnaStrList) -> XaCompAnaStrList {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        let s = (if stringp(x) { x } else { x.to_string() });
        xa_caps_to_strs(tail(xs), cons(s, acc))
    }
}

/// Parses a `--caps` flag (`all`/`*` -> nil unchecked, `none`/`""` -> `(t)`, or allowlist `(t . caps)`).
pub fn xa_parse_caps_spec(caps: Val) -> Val {
    if caps.is_none() {
        cons(true, None)
    } else if (stringp(caps) || symbolp(caps)) {
        let s = (if stringp(caps) { caps } else { caps.to_string() });
        if ((s == "all") || (s == "*")) {
            None
        } else if ((s == "") || (s == "none")) {
            cons(true, None)
        } else {
            cons(true, xa_split_comma(s))
        }
    } else if pairp(caps) {
        let lst = xa_caps_to_strs(caps, None);
        if (pairp(lst) && tail(lst).is_none()) {
            let s0 = head(lst);
            if ((s0 == "all") || (s0 == "*")) {
                None
            } else if ((s0 == "") || (s0 == "none")) {
                cons(true, None)
            } else {
                cons(true, lst)
            }
        } else {
            cons(true, lst)
        }
    } else {
        cons(true, None)
    }
}

/// "all" / "*" parse to nil (= no static checks); for a sandbox they become an explicit allow-list that
/// still omits "jit", so the static check rejects xa-jit-call / xa-jit-sandbox(-stats) under every caps value.
/// The defmacro expander's `xa-macro-scratch-caps` also grants nothing but tags the spec (car `'xa-macro-scratch`).
pub fn xa_sandbox_caps_spec(caps: Val) -> Val {
    if al_truthy(&(xa_macro_scratch_caps_p(caps))) {
        vec![sym("xa-macro-scratch")]
    } else {
        let cspec = xa_parse_caps_spec(caps);
        if cspec.is_none() {
            cons(true, vec!["io", "fs-ro", "fs", "net", "exec", "actors", "try"])
        } else {
            cons(true, xa_caps_drop_jit(tail(cspec), None))
        }
    }
}

/// Unforgeable compiler-private sentinel closure for defmacro scratch sandbox compiles (never exported).
// local
fn xa_macro_scratch_sentinel() -> Val {
    None
}

/// Returns the unforgeable compiler-private sentinel closure for defmacro scratch sandboxes: the runtime treats
/// non-string/non-list caps as "none" (zero capabilities), and untrusted callers cannot forge `eq` identity with it.
pub fn xa_macro_scratch_caps() -> Val {
    xa_macro_scratch_sentinel
}

/// Recognizes `xa-macro-scratch-caps` by exact static closure pointer identity (`eq`).
pub fn xa_macro_scratch_caps_p(caps: Val) -> Val {
    al_eq(caps, xa_macro_scratch_sentinel)
}

/// Extracts bound variable symbols from `let` bindings for lexical shadowing during static capability checking.
pub fn xa_cap_let_names(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        reverse(acc)
    } else {
        xa_cap_let_names(tail(bnds), cons(xa_mac_bnd_var(head(bnds)), acc))
    }
}

/// Queues `let*` initializer RHSs with incrementally shadowed lexical scope for static capability checking.
pub fn xa_cap_push_letstar(bnds: Val, bnd: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(bnd, stk)
    } else {
        let b = head(bnds);
        let item = cons(nth(1, b), bnd);
        let nbnd = xa_avl_put(xa_mac_bnd_var(b).to_string(), true, bnd);
        xa_cap_push_letstar(tail(bnds), nbnd, cons(item, stk))
    }
}

/// Static `--caps` checker step for `let`: checks RHSs in outer scope and body with bound names shadowing builtins.
pub fn xa_cap_check_let(args: Val, bnd: Val, rem: Val, allowed: Val, exts: Val, fnname: Val) -> Val {
    if pairp(args).is_none() {
        xa_cap_check_loop(rem, allowed, exts, fnname)
    } else {
        let bnds = head(args);
        let body = tail(args);
        let s1 = xa_push_let_rhss(bnds, bnd, rem);
        let bnames = xa_cap_let_names(bnds, None);
        let nbnd = xa_sym_set_add_list(bnames, bnd);
        let s2 = xa_push_exprs_with(nbnd, s1, body);
        xa_cap_check_loop(s2, allowed, exts, fnname)
    }
}

/// Static `--caps` checker step for `let*` propagating lexical shadowing across sequential bindings.
pub fn xa_cap_check_letstar(args: Val, bnd: Val, rem: Val, allowed: Val, exts: Val, fnname: Val) -> Val {
    if pairp(args).is_none() {
        xa_cap_check_loop(rem, allowed, exts, fnname)
    } else {
        let bnds = head(args);
        let body = tail(args);
        let res = xa_cap_push_letstar(bnds, bnd, rem);
        let nbnd = head(res);
        let s1 = tail(res);
        let s2 = xa_push_exprs_with(nbnd, s1, body);
        xa_cap_check_loop(s2, allowed, exts, fnname)
    }
}

/// Static `--caps` checker step for `mv-let`, shadowing bound variables inside the body.
pub fn xa_cap_check_mvlet(args: Val, bnd: Val, rem: Val, allowed: Val, exts: Val, fnname: Val) -> Val {
    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
        xa_cap_check_loop(rem, allowed, exts, fnname)
    } else {
        let vars = xa_pure_param_names(head(args), None);
        let prod = nth(1, args);
        let body = tail(tail(args));
        let s1 = cons(cons(prod, bnd), rem);
        let nbnd = xa_sym_set_add_list(vars, bnd);
        let s2 = xa_push_exprs_with(nbnd, s1, body);
        xa_cap_check_loop(s2, allowed, exts, fnname)
    }
}

/// Static `--caps` checker step for `lambda`, shadowing parameter names inside the body.
pub fn xa_cap_check_lambda(args: Val, bnd: Val, rem: Val, allowed: Val, exts: Val, fnname: Val) -> Val {
    if pairp(args).is_none() {
        xa_cap_check_loop(rem, allowed, exts, fnname)
    } else {
        let lh = xa_parse_lambda_hdr(args);
        let ps = nth(1, lh);
        let body = nth(4, lh);
        let nbnd = xa_sym_set_add_list(ps, bnd);
        let s1 = xa_push_exprs_with(nbnd, rem, body);
        xa_cap_check_loop(s1, allowed, exts, fnname)
    }
}

/// Per-special-form dispatcher for static `--caps` verification; checks call heads as value/op references.
pub fn xa_cap_check_form(hd: Val, hname: Val, args: Val, bnd: Val, rem: Val, allowed: Val, exts: Val, fnname: Val) -> Val {
    if ((hname == "quote") || (hname == "__xa_vec_lit")) {
        xa_cap_check_loop(rem, allowed, exts, fnname)
    } else if (hname == "let") {
        xa_cap_check_let(args, bnd, rem, allowed, exts, fnname)
    } else if (hname == "let*") {
        xa_cap_check_letstar(args, bnd, rem, allowed, exts, fnname)
    } else if (hname == "mv-let") {
        xa_cap_check_mvlet(args, bnd, rem, allowed, exts, fnname)
    } else if (hname == "lambda") {
        xa_cap_check_lambda(args, bnd, rem, allowed, exts, fnname)
    } else if (hname == "cond") {
        xa_cap_check_loop(xa_push_cond_clauses(args, bnd, rem), allowed, exts, fnname)
    } else if (hname == "case") {
        if pairp(args).is_none() {
            xa_cap_check_loop(rem, allowed, exts, fnname)
        } else {
            let s1 = cons(cons(head(args), bnd), rem);
            xa_cap_check_loop(xa_push_case_clauses(tail(args), bnd, s1), allowed, exts, fnname)
        }
    } else if (hname == "__xa_setq") {
        if pairp(tail(args)) {
            xa_cap_check_loop(cons(cons(nth(1, args), bnd), rem), allowed, exts, fnname)
        } else {
            xa_cap_check_loop(rem, allowed, exts, fnname)
        }
    } else if (hname == "__xa_uniq") {
        xa_cap_check_loop(xa_push_exprs_with(bnd, rem, (if pairp(tail(args)) { vec![nth(1, args)] } else { None })), allowed, exts, fnname)
    } else if ((hname == "if") ||
        (hname == "and") ||
        (hname == "or") ||
        (hname == "progn") ||
        (hname == "__xa_while") ||
        (hname == "catch-return") ||
        (hname == "return-val") ||
        (hname == "values") ||
        (hname == "with-arena")) {
        xa_cap_check_loop(xa_push_exprs_with(bnd, rem, args), allowed, exts, fnname)
    } else if (al_truthy(&(xa_op_stdio_fd_call_p(xa_bi_name(hname), args))) &&
        (al_truthy(&(xa_bi_alias_p(hname))) ||
            ((xa_sb_has_p(hname, bnd)).is_none() && (xa_extern_c_p(hname, exts)).is_none()))) {
        if al_truthy(&(xa_cap_allowed_p("io", allowed))) {
            xa_cap_check_loop(xa_push_exprs_with(bnd, rem, args), allowed, exts, fnname)
        } else {
            panic!("{}", concat("Capability error in ", concat(fnname, concat(": ", concat(hname, " requires capability io")))));
        }
    } else {
        let s1 = xa_push_exprs_with(bnd, rem, args);
        xa_cap_check_loop(cons(cons(hd, bnd), s1), allowed, exts, fnname)
    }
}

/// Explicit-stack static `--caps` verifier rejecting any unshadowed reference to a builtin lacking its capability.
/// A name bound by an `(extern-c ...)` of this module (`exts`) is a foreign function, not the builtin it shadows, so
/// it carries no builtin capability here: `xa-check-caps-mod` already gates every `extern-c` module on `ffi`.
pub fn xa_cap_check_loop(stk: Val, allowed: Val, exts: Val, fnname: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let bnd = tail(top);
        if symbolp(expr) {
            let nm = expr.to_string();
            if ((xa_sb_has_p(nm, bnd)).is_none() && (xa_extern_c_p(nm, exts)).is_none()) {
                let rc = xa_op_required_cap(nm);
                if ((!rc.is_none()) && (xa_cap_allowed_p(rc, allowed)).is_none()) {
                    panic!("{}", concat("Capability error in ", concat(fnname, concat(": ", concat(nm, concat(" requires capability ", rc))))));
                } else {
                    xa_cap_check_loop(rem, allowed, exts, fnname)
                }
            } else {
                xa_cap_check_loop(rem, allowed, exts, fnname)
            }
        } else if pairp(expr).is_none() {
            xa_cap_check_loop(rem, allowed, exts, fnname)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd) {
                xa_cap_check_form(hd, hd.to_string(), args, bnd, rem, allowed, exts, fnname)
            } else {
                xa_cap_check_loop(xa_push_exprs_with(bnd, rem, expr), allowed, exts, fnname)
            }
        }
    }
}

/// Runs static `--caps` verification across every compiled function body in the module.
pub fn xa_cap_check_funs(names: Val, funs: Val, allowed: Val, exts: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let fname = head(names);
        let hit = xa_sb_get(fname, funs);
        if hit.is_none() {
            xa_cap_check_funs(tail(names), funs, allowed, exts)
        } else {
            let frec = tail(hit);
            let params = nth(2, frec);
            let body = nth(3, frec);
            let bnd0 = xa_sym_set_add_list(params, None);
            let stk0 = xa_push_exprs_with(bnd0, None, body);
            let ok = xa_cap_check_loop(stk0, allowed, exts, fname);
            if al_truthy(&(ok)) {
                xa_cap_check_funs(tail(names), funs, allowed, exts)
            } else {
                None
            }
        }
    }
}

/// Compute an allowlist of all non-denied capabilities from a target `deny-mask` (10-bit mask 0..1023).
pub fn xa_caps_from_deny_mask(deny_mask: Val) -> Val {
    xa_mask_to_caps((1023 & (1023 ^ deny_mask)))
}

/// Return the target-level capability deny mask enforced on mod. Static zero-libc ELF builds allow PAL-backed
/// `!ffi` raw-buffer/FD builtins (while `extern-c` / `export-c` remain strictly gated on `--out-obj` / `--lib`).
pub fn xa_caps_eff_deny_mask(mod_: Val) -> Val {
    xa_tgt_caps_deny(xa_cmod_target_desc(mod_))
}

/// Module-level static `--caps`, target-denied capability, and FFI validation gate. Target denial walks every function
/// body and the top-level forms for builtin references the target denies: declared capabilities alone are not enough,
/// since a denied builtin passed as a value to a callee that never invokes it (an effect-polymorphic `!e` or typed
/// `!ffi` callback parameter) adds no capability to the caller yet still links its runtime closure.
pub fn xa_check_caps_mod(mod_: Val) -> Val {
    let _fok = xa_ffi_validate_mod(mod_);
    let eff_deny = xa_caps_eff_deny_mask(mod_);
    let tt0 = xa_cmod_typtbl(mod_);
    let exts = (if tt0.is_none() { None } else { head(tail(tt0)) });
    let _tok = if (eff_deny == 0) {
        true
    } else {
        {
            let tallow = xa_caps_from_deny_mask(eff_deny);
            let _t1 = xa_cap_check_funs(xa_cmod_xcmfunord(mod_), xa_cmod_xcmfuns(mod_), tallow, exts);
            let _t2 = xa_cap_check_loop(xa_push_exprs_with(None, None, xa_cmod_xcmtops(mod_)), tallow, exts, "<top-level>");
            true
        }
    };
    let cspec = xa_cmod_caps(mod_);
    if cspec.is_none() {
        mod_
    } else {
        let allowed = tail(cspec);
        let tfn = xa_cmod_trace_fn(mod_);
        let ffi = xa_cmod_ffi(mod_);
        let has_exts = (pairp(ffi) && (!head(ffi).is_none()));
        if ((!tfn.is_none()) && (xa_cap_allowed_p("io", allowed)).is_none()) {
            panic!("{}", "Capability error: --trace requires capability io");
        } else if (al_truthy(&(has_exts)) && (xa_cap_allowed_p("ffi", allowed)).is_none()) {
            panic!("{}", "Capability error: extern-c requires capability ffi");
        } else {
            let ok1 = xa_cap_check_funs(xa_cmod_xcmfunord(mod_), xa_cmod_xcmfuns(mod_), allowed, exts);
            let ok2 = xa_cap_check_loop(xa_push_exprs_with(None, None, xa_cmod_xcmtops(mod_)), allowed, exts, "<top-level>");
            if (al_truthy(&(ok1)) && al_truthy(&(ok2))) {
                mod_
            } else {
                mod_
            }
        }
    }
}

/// Pushes all test and body forms of `cond` clauses onto a flat analysis stack.
pub fn xa_leaf_cond_push(cls: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        xa_leaf_cond_push(tail(cls), xa_rev_prepend(cl, stk))
    }
}

/// Detects quoted pairs/vectors/maps whose static construction disqualifies a function from simple AST inlining.
pub fn xa_inline_compound_quote_p(args: Val) -> Val {
    (pairp(args) && (pairp(head(args)) || (vecp(head(args)) || mapp(head(args)))))
}

/// Pushes `case` clause bodies onto the reachability/reference scan stack while skipping datum keys.
pub fn xa_ref_scan_push_case(cls: Val, stk: Val) -> Val {
    if cls.is_none() {
        stk
    } else {
        let cl = head(cls);
        xa_ref_scan_push_case(tail(cls), xa_rev_prepend(tail(cl), stk))
    }
}

/// Explicit-stack reachability scanner finding all defined functions referenced by an expression or function body.
pub fn xa_ref_scan_loop(stk: Val, funs: Val, vis: Val, work: Val) -> Val {
    if stk.is_none() {
        cons(vis, work)
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if symbolp(expr) {
            xa_ref_scan_sym(expr.to_string(), rem, funs, vis, work)
        } else if pairp(expr).is_none() {
            xa_ref_scan_loop(rem, funs, vis, work)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_ref_scan_loop(xa_rev_prepend(expr, rem), funs, vis, work)
            } else {
                let hname = hd.to_string();
                if ((hname == "quote") || (hname == "__xa_vec_lit")) {
                    xa_ref_scan_loop(rem, funs, vis, work)
                } else if ((hname == "__xa_ffi_cb") && pairp(args) && stringp(head(args))) {
                    xa_ref_scan_sym(head(args), rem, funs, vis, work)
                } else if (hname == "__xa_uniq") {
                    xa_ref_scan_loop((if pairp(tail(args)) { cons(nth(1, args), rem) } else { rem }), funs, vis, work)
                } else if (hname == "case") {
                    xa_ref_scan_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), funs, vis, work)
                } else if ((hname == "let") || (hname == "let*")) {
                    xa_ref_scan_let(args, rem, funs, vis, work)
                } else if (hname == "mv-let") {
                    xa_ref_scan_loop(xa_rev_prepend(tail(args), rem), funs, vis, work)
                } else if (hname == "lambda") {
                    xa_ref_scan_loop(xa_rev_prepend(nth(4, xa_parse_lambda_hdr(args)), rem), funs, vis, work)
                } else if (hname == "cond") {
                    xa_ref_scan_loop(xa_leaf_cond_push(args, rem), funs, vis, work)
                } else {
                    let s1 = xa_rev_prepend(args, rem);
                    xa_ref_scan_sym(hname, s1, funs, vis, work)
                }
            }
        }
    }
}

/// Queues `let`/`let*` RHSs and body forms during tree-shaking reference scanning.
pub fn xa_ref_scan_let(args: Val, rem: Val, funs: Val, vis: Val, work: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let s1 = xa_push_mc_rhss(bnds, rem);
    xa_ref_scan_loop(xa_rev_prepend(body, s1), funs, vis, work)
}

/// Marks a referenced defined function visited and enqueues it onto the tree-shaking BFS worklist.
pub fn xa_ref_scan_sym(nm: Val, rem: Val, funs: Val, vis: Val, work: Val) -> Val {
    if (xa_sb_has_p(nm, funs)).is_none() {
        xa_ref_scan_loop(rem, funs, vis, work)
    } else if al_truthy(&(xa_sb_has_p(nm, vis))) {
        xa_ref_scan_loop(rem, funs, vis, work)
    } else {
        let nvis = xa_sb_put(nm, true, vis);
        xa_ref_scan_loop(rem, funs, nvis, cons(nm, work))
    }
}

/// BFS reachability closure over the module call graph for dead-function elimination (tree shaking).
pub fn xa_shake_bfs_loop(work: Val, funs: Val, vis: Val) -> Val {
    if work.is_none() {
        vis
    } else {
        let fname = head(work);
        let rem = tail(work);
        let frec = xa_sb_get_val(fname, funs);
        if frec.is_none() {
            xa_shake_bfs_loop(rem, funs, vis)
        } else {
            let body = nth(3, frec);
            let res = xa_ref_scan_loop(body, funs, vis, rem);
            xa_shake_bfs_loop(tail(res), funs, head(res))
        }
    }
}

/// Seeds the tree-shaking visited set and BFS queue with root function names present in `funs`.
pub fn xa_shake_seed_names(names: Val, funs: Val, vis: Val, work: Val) -> Val {
    if names.is_none() {
        cons(vis, work)
    } else {
        let nm = head(names);
        if (xa_sb_has_p(nm, funs)).is_none() {
            xa_shake_seed_names(tail(names), funs, vis, work)
        } else if al_truthy(&(xa_sb_has_p(nm, vis))) {
            xa_shake_seed_names(tail(names), funs, vis, work)
        } else {
            let nvis = xa_sb_put(nm, true, vis);
            xa_shake_seed_names(tail(names), funs, nvis, cons(nm, work))
        }
    }
}

/// Collects all non-`defun-local` functions as default roots when no explicit `(export ...)` list is given.
pub fn xa_shake_collect_pub(names: Val, locs: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        let hit = xa_sb_get(nm, locs);
        if (hit.is_none().is_none() && al_truthy(&(tail(hit)))) {
            xa_shake_collect_pub(tail(names), locs, acc)
        } else {
            xa_shake_collect_pub(tail(names), locs, cons(nm, acc))
        }
    }
}

/// Filters `xcmfunord` down to reachable functions while preserving original deterministic emission order.
pub fn xa_shake_filter_ord(names: Val, vis: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        if al_truthy(&(xa_sb_has_p(nm, vis))) {
            xa_shake_filter_ord(tail(names), vis, cons(nm, acc))
        } else {
            xa_shake_filter_ord(tail(names), vis, acc)
        }
    }
}

/// Tree-shaking pass pruning unreachable functions from `xcmfunord` while keeping exports, top-levels, and
/// runtime/trace stdlib hooks.
pub fn xa_shake_mod_opts(mod_: Val, force_2: Val, include_std_roots: Val) -> Val {
    let exps = xa_cmod_xcmexports(mod_);
    if (exps.is_none() && force_2.is_none()) {
        mod_
    } else {
        let funs = xa_cmod_xcmfuns(mod_);
        let stds0 = if al_truthy(&(include_std_roots)) {
            vec![
                "xa-std-parse-lisp",
                "xa-std-format-sexp",
                "xa-std-format-program",
                "xa-std-sort-keys",
                "xa-std-f64-parse"
            ]
        } else {
            None
        };
        let tfn = xa_cmod_trace_fn(mod_);
        let stds = (if ((!tfn.is_none()) && (tfn.len() > 0)) { cons("xa-std-json-str", stds0) } else { stds0 });
        let r0 = xa_shake_seed_names(stds, funs, None, None);
        let roots = exps;
        if roots.is_none() {
            xa_shake_mod_pub(mod_, r0)
        } else {
            xa_shake_mod_finish(mod_, roots, r0)
        }
    }
}

/// Default tree-shaking entry point including mandatory stdlib runtime hooks (`parse-lisp`, `format-*`,
/// `sort-keys`, `f64-parse`).
pub fn xa_shake_mod(mod_: Val, force_2: Val) -> Val {
    xa_shake_mod_opts(mod_, force_2, true)
}

/// Finishes tree shaking using all public (non-local) functions as roots when no explicit exports exist.
pub fn xa_shake_mod_pub(mod_: Val, r0: Val) -> Val {
    let pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None);
    xa_shake_mod_finish(mod_, pubs, r0)
}

/// Runs BFS reachability from root names plus top-level forms and installs the pruned `xcmfunord` in `xa-cmod`.
pub fn xa_shake_mod_finish(mod_: Val, roots: Val, r0: Val) -> Val {
    let funs = xa_cmod_xcmfuns(mod_);
    let r1 = xa_shake_seed_names(roots, funs, head(r0), tail(r0));
    let r2 = xa_ref_scan_loop(xa_cmod_xcmtops(mod_), funs, head(r1), tail(r1));
    let vis = xa_shake_bfs_loop(tail(r2), funs, head(r2));
    let kept = xa_shake_filter_ord(xa_cmod_xcmfunord(mod_), vis, None);
    let v = tail(tail(tail(mod_)));
    xa_cmod_with_v(mod_, map_put(v, 1, kept))
}

/// Identifies expressions statically guaranteed to evaluate to a 61-bit tagged fixnum (literals and
/// unshadowed fixnum builtins).
pub fn xa_static_fix_expr_p(expr: Val, pfix: Val, funs: Val) -> Val {
    if numberp(expr) {
        xa_fixnum_fits(expr)
    } else if pairp(expr).is_none() {
        None
    } else {
        let hd = head(expr);
        if symbolp(hd).is_none() {
            None
        } else {
            let hn = hd.to_string();
            if ((!(xa_sb_has_p(hn, pfix)).is_none()) || al_truthy(&(xa_sb_has_p(hn, funs)))) {
                None
            } else {
                xa_str_in(
                    hn,
                    "fx+",
                    "fx-",
                    "fx*",
                    "fx/",
                    "fxmod",
                    "fxand",
                    "fxor",
                    "fxxor",
                    "fxshl",
                    "fxshr",
                    "string-length",
                    "char-code",
                    "char-code-at",
                    "byte",
                    "length",
                    "len",
                    "vec-len",
                    "map-len",
                    "string-find",
                    "bytes-skip-ws",
                    "bytes-scan-atom",
                    "bytes-find-byte",
                    "slice-len",
                    "slice-ref",
                    "f64-vec-len",
                    "i64-vec-len",
                    "f32-vec-len",
                    "i32-vec-len",
                    "i32-vec-ref",
                    "u8-vec-len",
                    "u8-vec-ref",
                    "u8-vec-sum"
                )
            }
        }
    }
}

/// Identifies runtime-invoked stdlib hook functions excluded from internal fixnum-parameter specialization.
pub fn xa_fp_std_hook_p(fn_: Val) -> Val {
    (
        (fn_ == "xa-std-parse-lisp") ||
        (
            (fn_ == "xa-std-format-sexp") ||
            (
                (fn_ == "xa-std-sort-keys") ||
                ((fn_ == "xa-std-format-program") || (fn_ == "xa-std-f64-parse"))
            )
        )
    )
}

/// Builds an AVL set of exported function names whose calling conventions must stay polymorphic.
pub fn xa_fp_build_exp_set(exps: Val, set_2: Val) -> Val {
    if exps.is_none() {
        set_2
    } else {
        xa_fp_build_exp_set(tail(exps), xa_avl_put(head(exps), true, set_2))
    }
}

/// Decides whether a function has closed call sites (local or unexported in whole-program build) eligible
/// for fixparam inference.
pub fn xa_fp_can_seed_p(fn_: Val, mod_: Val, hasexps: Val, expset: Val) -> Val {
    if (al_truthy(&(hasexps)) && (xa_sb_has_p(fn_, expset)).is_none().is_none()) {
        None
    } else {
        let lhit = xa_sb_get(fn_, xa_cmod_xcmlocals(mod_));
        if (lhit.is_none().is_none() && al_truthy(&(tail(lhit)))) {
            true
        } else if (al_truthy(&(hasexps)) && (xa_cmod_xcmobjpfx(mod_).len() == 0)) {
            if al_truthy(&(xa_fp_std_hook_p(fn_))) {
                None
            } else {
                true
            }
        } else {
            None
        }
    }
}

/// Seeds candidate internal functions into the fixparam table with initial per-parameter flags (1 if
/// unmutated, 0 if mutated).
pub fn xa_fp_seed_locals(names: Val, mod_: Val, hasexps: Val, expset: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        let fn_ = head(names);
        if (xa_fp_can_seed_p(fn_, mod_, hasexps, expset)).is_none() {
            xa_fp_seed_locals(tail(names), mod_, hasexps, expset, tbl)
        } else {
            let frec = xa_sb_get_val(fn_, xa_cmod_xcmfuns(mod_));
            let arity = nth(1, frec);
            if (arity == 0) {
                xa_fp_seed_locals(tail(names), mod_, hasexps, expset, tbl)
            } else {
                let body = nth(3, frec);
                let mres = xa_analyze_fn_body_with(nth(2, frec), body);
                let mset = nth(2, mres);
                let flags = xa_fp_init_flags(nth(2, frec), mset, None);
                let ent = vec![0, 0, flags];
                xa_fp_seed_locals(tail(names), mod_, hasexps, expset, xa_sb_put(fn_, ent, tbl))
            }
        }
    }
}

/// Initializes per-parameter fixnum candidate flags to `1` for unmutated parameters and `0` for mutated ones.
pub fn xa_fp_init_flags(params: Val, mset: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let pn = head(params).to_string();
        if (xa_sb_has_p(pn, mset)).is_none() {
            xa_fp_init_flags(tail(params), mset, cons(1, acc))
        } else {
            xa_fp_init_flags(tail(params), mset, cons(0, acc))
        }
    }
}

/// Checks whether a variable name is currently proven fixnum in the local `pfix` AVL map.
pub fn xa_fp_pfix_has_p(nm: Val, pfix: Val) -> Val {
    let hit = xa_avl_get(nm, pfix);
    (if hit.is_none().is_none() { tail(hit) } else { None })
}

/// Tests whether a call argument is statically a fixnum expression or a known fixnum local variable.
pub fn xa_fp_arg_fix_p(expr: Val, pfix: Val, funs: Val) -> Val {
    if al_truthy(&(xa_static_fix_expr_p(expr, pfix, funs))) {
        true
    } else if symbolp(expr) {
        xa_fp_pfix_has_p(expr.to_string(), pfix)
    } else {
        None
    }
}

/// Intersects a call site's argument fixnum-ness with the callee's parameter flags (preserving self-passing
/// params in self-recursion).
pub fn xa_fp_merge_args(args: Val, pnames: Val, flags: Val, isself: Val, pfix: Val, funs: Val, acc: Val) -> Val {
    if flags.is_none() {
        reverse(acc)
    } else {
        let flg = head(flags);
        if (flg == 0) {
            xa_fp_merge_args(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(0, acc))
        } else {
            let a0 = head(args);
            let pn = head(pnames);
            if (al_truthy(&(isself)) && symbolp(a0) && (a0.to_string() == pn)) {
                xa_fp_merge_args(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(1, acc))
            } else if al_truthy(&(xa_fp_arg_fix_p(a0, pfix, funs))) {
                xa_fp_merge_args(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(1, acc))
            } else {
                xa_fp_merge_args(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(0, acc))
            }
        }
    }
}

/// Marks a function as escaped (first-class value or arity mismatch) so none of its parameters are assumed fixnum.
pub fn xa_fp_mark_escape(nm: Val, tbl: Val) -> Val {
    let ent = xa_sb_get_val(nm, tbl);
    if ent.is_none() {
        tbl
    } else {
        let nent = vec![head(ent), 1, nth(2, ent)];
        xa_sb_put(nm, nent, tbl)
    }
}

/// Records a direct call site against the fixparam table, intersecting argument fixnum proofs or marking
/// escape on arity mismatch.
pub fn xa_fp_record_call(hname: Val, args: Val, curfn: Val, pfix: Val, mod_: Val, tbl: Val) -> Val {
    let ent = xa_sb_get_val(hname, tbl);
    if ent.is_none() {
        tbl
    } else if (nth(1, ent) == 1) {
        tbl
    } else {
        let funs = xa_cmod_xcmfuns(mod_);
        let frec = xa_sb_get_val(hname, funs);
        if (!(xa_list_len(args) == nth(1, frec))) {
            xa_fp_mark_escape(hname, tbl)
        } else {
            let pnames = xa_param_names_list(nth(2, frec), None);
            let isself = (hname == curfn);
            let nflags = xa_fp_merge_args(args, pnames, nth(2, ent), isself, pfix, funs, None);
            if ((head(ent) == 1) && (nflags == nth(2, ent))) {
                tbl
            } else {
                xa_sb_put(hname, vec![1, 0, nflags], tbl)
            }
        }
    }
}

/// Clears fixnum knowledge for newly bound local variables (`mv-let`/`lambda`) that shadow outer bindings.
pub fn xa_fp_shadow_syms(syms: Val, pfix: Val) -> Val {
    if syms.is_none() {
        pfix
    } else {
        xa_fp_shadow_syms(tail(syms), xa_avl_put(head(syms).to_string(), None, pfix))
    }
}

/// Seeds a function's local `pfix` map from the previous pass's proven fixnum-parameter flags.
pub fn xa_fp_seed_pfix(params: Val, flags: Val, acc: Val) -> Val {
    if params.is_none() {
        acc
    } else {
        let pn = head(params).to_string();
        let is1 = (pairp(flags) && (head(flags) == 1));
        let rflags = (if pairp(flags) { tail(flags) } else { None });
        xa_fp_seed_pfix(tail(params), rflags, xa_avl_put(pn, is1, acc))
    }
}

/// Extends `pfix` for a `let` body with unmutated bindings whose RHS expressions are proven fixnums.
pub fn xa_fp_let_body_pfix(bnds: Val, outerpfix: Val, mset: Val, funs: Val, npfix: Val) -> Val {
    if bnds.is_none() {
        npfix
    } else {
        let b = head(bnds);
        let vn = head(b).to_string();
        let rhs = nth(1, b);
        if ((xa_sb_has_p(vn, mset)).is_none() && al_truthy(&(xa_fp_arg_fix_p(rhs, outerpfix, funs)))) {
            xa_fp_let_body_pfix(tail(bnds), outerpfix, mset, funs, xa_avl_put(vn, true, npfix))
        } else {
            xa_fp_let_body_pfix(tail(bnds), outerpfix, mset, funs, xa_avl_put(vn, None, npfix))
        }
    }
}

/// Queues `let*` RHSs and incrementally propagates proven fixnum bindings into `pfix`.
pub fn xa_fp_push_letstar(bnds: Val, curpfix: Val, mset: Val, funs: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(curpfix, stk)
    } else {
        let b = head(bnds);
        let vn = head(b).to_string();
        let rhs = nth(1, b);
        let s1 = cons(cons(rhs, curpfix), stk);
        let npfix = if ((xa_sb_has_p(vn, mset)).is_none() && al_truthy(&(xa_fp_arg_fix_p(rhs, curpfix, funs)))) {
            xa_avl_put(vn, true, curpfix)
        } else {
            xa_avl_put(vn, None, curpfix)
        };
        xa_fp_push_letstar(tail(bnds), npfix, mset, funs, s1)
    }
}

/// Pushes only compound forms and symbols present in `tbl` paired with `pfix` onto the fixparam scan stack.
pub fn xa_fp_push_exprs_tbl(pfix: Val, tbl: Val, acc: Val, xs: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let x = head(xs);
        xa_fp_push_exprs_tbl(pfix, tbl, if (pairp(x) || (symbolp(x) && al_truthy(&(xa_sb_has_p(x.to_string(), tbl))))) {
            cons(cons(x, pfix), acc)
        } else {
            acc
        }, tail(xs))
    }
}

/// Explicit-stack call-site and escape scanner driving inter-procedural fixnum-parameter inference.
pub fn xa_fp_scan_loop(stk: Val, curfn: Val, mset: Val, mod_: Val, tbl: Val) -> Val {
    if stk.is_none() {
        tbl
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let expr = head(top);
        let pfix = tail(top);
        if symbolp(expr) {
            let nm = expr.to_string();
            xa_fp_scan_loop(rem, curfn, mset, mod_, (if al_truthy(&(xa_sb_has_p(nm, tbl))) { xa_fp_mark_escape(nm, tbl) } else { tbl }))
        } else if pairp(expr).is_none() {
            xa_fp_scan_loop(rem, curfn, mset, mod_, tbl)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_fp_scan_loop(xa_fp_push_exprs_tbl(pfix, tbl, rem, expr), curfn, mset, mod_, tbl)
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    xa_fp_scan_loop(rem, curfn, mset, mod_, tbl)
                } else if __xar_case_k == sym("case") {
                    xa_fp_scan_loop(cons(cons(head(args), pfix), xa_push_case_clauses(tail(args), pfix, rem)), curfn, mset, mod_, tbl)
                } else if __xar_case_k == sym("let") {
                    xa_fp_scan_let(args, pfix, rem, curfn, mset, mod_, tbl)
                } else if __xar_case_k == sym("let*") {
                    xa_fp_scan_letstar(args, pfix, rem, curfn, mset, mod_, tbl)
                } else if __xar_case_k == sym("mv-let") {
                    xa_fp_scan_mvlet(args, pfix, rem, curfn, mset, mod_, tbl)
                } else if __xar_case_k == sym("lambda") {
                    xa_fp_scan_lam(args, pfix, rem, curfn, mset, mod_, tbl)
                } else if __xar_case_k == sym("cond") {
                    xa_fp_scan_loop(xa_push_cond_clauses(args, pfix, rem), curfn, mset, mod_, tbl)
                } else {
                    let hname = hd.to_string();
                    if ((hname.len() > 0) && (al_at(hname, 0) == 95)) {
                        if (hname == "__xa_vec_lit") {
                            xa_fp_scan_loop(rem, curfn, mset, mod_, tbl)
                        } else if (hname == "__xa_uniq") {
                            xa_fp_scan_loop((if pairp(tail(args)) { cons(cons(nth(1, args), pfix), rem) } else { rem }), curfn, mset, mod_, tbl)
                        } else {
                            let tbl2 = if (al_truthy(&(xa_sb_has_p(hname, tbl))) && (xa_sb_has_p(hname, pfix)).is_none()) {
                                xa_fp_record_call(hname, args, curfn, pfix, mod_, tbl)
                            } else {
                                tbl
                            };
                            xa_fp_scan_loop(xa_fp_push_exprs_tbl(pfix, tbl2, rem, args), curfn, mset, mod_, tbl2)
                        }
                    } else {
                        let tbl2 = if (al_truthy(&(xa_sb_has_p(hname, tbl))) && (xa_sb_has_p(hname, pfix)).is_none()) {
                            xa_fp_record_call(hname, args, curfn, pfix, mod_, tbl)
                        } else {
                            tbl
                        };
                        xa_fp_scan_loop(xa_fp_push_exprs_tbl(pfix, tbl2, rem, args), curfn, mset, mod_, tbl2)
                    }
                }
            }
        }
    }
}

/// Fixparam scan step for `let`: scans RHSs in outer `pfix` and body with inferred fixnum bindings.
pub fn xa_fp_scan_let(args: Val, pfix: Val, rem: Val, curfn: Val, mset: Val, mod_: Val, tbl: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let s1 = xa_push_let_rhss(bnds, pfix, rem);
    let bpfix = xa_fp_let_body_pfix(bnds, pfix, mset, xa_cmod_xcmfuns(mod_), pfix);
    xa_fp_scan_loop(xa_push_exprs_with(bpfix, s1, body), curfn, mset, mod_, tbl)
}

/// Fixparam scan step for `let*` threading sequential fixnum binding facts through RHSs and body.
pub fn xa_fp_scan_letstar(args: Val, pfix: Val, rem: Val, curfn: Val, mset: Val, mod_: Val, tbl: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    let res = xa_fp_push_letstar(bnds, pfix, mset, xa_cmod_xcmfuns(mod_), rem);
    xa_fp_scan_loop(xa_push_exprs_with(head(res), tail(res), body), curfn, mset, mod_, tbl)
}

/// Fixparam scan step for `mv-let`, shadowing multi-value bound names to unknown in the body.
pub fn xa_fp_scan_mvlet(args: Val, pfix: Val, rem: Val, curfn: Val, mset: Val, mod_: Val, tbl: Val) -> Val {
    let vars = xa_pure_param_names(head(args), None);
    let prod = nth(1, args);
    let body = tail(tail(args));
    let s1 = cons(cons(prod, pfix), rem);
    let npfix = xa_fp_shadow_syms(vars, pfix);
    xa_fp_scan_loop(xa_push_exprs_with(npfix, s1, body), curfn, mset, mod_, tbl)
}

/// Fixparam scan step for `lambda`, shadowing parameter names to unknown in the body.
pub fn xa_fp_scan_lam(args: Val, pfix: Val, rem: Val, curfn: Val, mset: Val, mod_: Val, tbl: Val) -> Val {
    let lh = xa_parse_lambda_hdr(args);
    let ps = nth(1, lh);
    let body = nth(4, lh);
    let npfix = xa_fp_shadow_syms(ps, pfix);
    xa_fp_scan_loop(xa_push_exprs_with(npfix, rem, body), curfn, mset, mod_, tbl)
}

/// Precomputes `(fn params body mset)` records for functions mentioning any candidate in `raw0`, reusing `mres-tbl`.
pub fn xa_fp_prepare_defuns_with(names: Val, funs: Val, raw0: Val, mres_tbl: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let body = nth(3, frec);
        if (body.is_none() || (xa_o2_body_mentions_tbl_loop(body, raw0)).is_none()) {
            xa_fp_prepare_defuns_with(tail(names), funs, raw0, mres_tbl, acc)
        } else {
            let params = nth(2, frec);
            let mhit = xa_sb_get_val(fn_, mres_tbl);
            let mset = (if (!mhit.is_none()) { nth(2, mhit) } else { nth(2, xa_analyze_fn_body_with(params, body)) });
            xa_fp_prepare_defuns_with(tail(names), funs, raw0, mres_tbl, cons(vec![fn_, params, body, mset], acc))
        }
    }
}

/// Scans all prepared function bodies using the current known fixparam table to refine callee parameter flags.
pub fn xa_fp_scan_defuns(defs: Val, known: Val, mod_: Val, tbl: Val) -> Val {
    if defs.is_none() {
        tbl
    } else {
        let rec = head(defs);
        let fn_ = head(rec);
        let params = nth(1, rec);
        let body = nth(2, rec);
        let mset = nth(3, rec);
        let pfix0 = xa_fp_seed_pfix(params, xa_sb_get_val(fn_, known), None);
        let stk0 = xa_push_exprs_with(pfix0, None, body);
        xa_fp_scan_defuns(tail(defs), known, mod_, xa_fp_scan_loop(stk0, fn_, mset, mod_, tbl))
    }
}

/// Extracts proven fixparam flag lists for non-escaped functions that were called at least once.
pub fn xa_fp_finalize(names: Val, rawtbl: Val, out: Val) -> Val {
    if names.is_none() {
        out
    } else {
        let fn_ = head(names);
        let ent = xa_sb_get_val(fn_, rawtbl);
        if ent.is_none() {
            xa_fp_finalize(tail(names), rawtbl, out)
        } else if ((head(ent) == 1) && (nth(1, ent) == 0)) {
            xa_fp_finalize(tail(names), rawtbl, xa_sb_put(fn_, nth(2, ent), out))
        } else {
            xa_fp_finalize(tail(names), rawtbl, out)
        }
    }
}

/// Executes one full fixparam analysis sweep over all functions and top-level forms and finalizes proven flags.
pub fn xa_fp_run_pass(names: Val, defs: Val, tops: Val, known: Val, mod_: Val, raw0: Val) -> Val {
    let r1 = xa_fp_scan_defuns(defs, known, mod_, raw0);
    let r2 = if (tops.is_none() || (xa_o2_body_mentions_tbl_loop(tops, r1)).is_none()) {
        r1
    } else {
        xa_fp_scan_loop(xa_push_exprs_with(None, None, tops), "", None, mod_, r1)
    };
    xa_fp_finalize(names, r2, None)
}

/// Up-to-3-pass inter-procedural fixnum-parameter inference reusing precomputed `mres-tbl` entries.
pub fn xa_infer_fixparams_with(mod_: Val, mres_tbl: Val) -> Val {
    let exps = xa_cmod_xcmexports(mod_);
    let hasexps = exps.is_none().is_none();
    let expset = xa_fp_build_exp_set(exps, None);
    let names = xa_cmod_xcmfunord(mod_);
    let raw0 = xa_fp_seed_locals(names, mod_, hasexps, expset, None);
    if raw0.is_none() {
        mod_
    } else {
        let tops = xa_cmod_xcmtops(mod_);
        let defs = xa_fp_prepare_defuns_with(names, xa_cmod_xcmfuns(mod_), raw0, mres_tbl, None);
        let fix1 = xa_fp_run_pass(names, defs, tops, None, mod_, raw0);
        let fix2 = (if fix1.is_none() { None } else { xa_fp_run_pass(names, defs, tops, fix1, mod_, raw0) });
        let fix3 = (if (fix1 == fix2) { fix2 } else { xa_fp_run_pass(names, defs, tops, fix2, mod_, raw0) });
        let v = tail(tail(tail(mod_)));
        xa_cmod_with_v(mod_, map_put(v, 17, fix3))
    }
}

/// Up-to-3-pass inter-procedural fixnum-parameter inference populating `xcmfixparams` (slot 17) to skip
/// fixnum tag checks.
pub fn xa_infer_fixparams(mod_: Val) -> Val {
    xa_infer_fixparams_with(mod_, None)
}

