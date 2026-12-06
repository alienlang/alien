# [Alien pure view (python) | 541 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Caps the monomorphization chain so mutually instantiating constrained generics fail closed instead of
# specializing forever.
def xa_tr_depth_cap():
    return 16

# Tests whether a character code is ASCII lowercase or a digit, the bytes a z-encoded component keeps verbatim
# (`z` itself excepted, which `xa-tr-zenc-loop` doubles).
def xa_tr_mangle_ok_p(c):
    return ((al_bool((c >= 97)) and al_bool((c <= 122))) or (al_bool((c >= 48)) and al_bool((c <= 57))))

# Lowercase hex digit of one nibble, the alphabet of the `z<hh>` byte escape.
def xa_tr_hex_digit(v):
    return al_sub("0123456789abcdef", v, (v + 1))

# Z-encodes a lowercased component byte by byte: `z` doubles to `zz`, `[a-y0-9]` is kept and any other byte
# becomes `z` plus its two hex digits. Decoding is left to right and unambiguous (a `z` is followed by `z` or by
# a hex digit), and the result never contains `_`, the separator of every generated name.
def xa_tr_zenc_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        return xa_tr_zenc_loop(s, (i + 1), n, (acc + ("zz" if al_equal(c, 122) else (al_sub(s, i, (i + 1)) if al_truthy(xa_tr_mangle_ok_p(c)) else ("z" + (xa_tr_hex_digit(al_div(c, 16)) + xa_tr_hex_digit((c - (16 * al_div(c, 16))))))))))

# Lowercases a trait, type or method name and z-encodes it into one component of a generated name.
def xa_tr_zenc(s):
    low = string_downcase(s)
    return xa_tr_zenc_loop(low, 0, al_len(low), "")

# Value of one lowercase hex digit of a `z<hh>` escape, or -1 for any other byte.
def xa_tr_hex_val(c):
    if ((c >= 48) and (c <= 57)):
        return (c - 48)
    elif ((c >= 97) and (c <= 102)):
        return (c - 87)
    else:
        return -1

# Decodes one z-encoded component left to right, the inverse of `xa-tr-zenc-loop` (`zz` is `z`, `z<hh>` the byte
# with those hex digits, any other byte itself); nil when the component is not a well-formed encoding.
def xa_tr_zdec_loop(s, i, n, acc):
    if (i >= n):
        return acc
    elif (not al_equal(al_at(s, i), 122)):
        return xa_tr_zdec_loop(s, (i + 1), n, (acc + al_sub(s, i, (i + 1))))
    elif (((i + 1) < n) and al_equal(al_at(s, (i + 1)), 122)):
        return xa_tr_zdec_loop(s, (i + 2), n, (acc + "z"))
    elif ((i + 2) >= n):
        return None
    else:
        hi = xa_tr_hex_val(al_at(s, (i + 1)))
        lo = xa_tr_hex_val(al_at(s, (i + 2)))
        if ((hi < 0) or (lo < 0)):
            return None
        else:
            return xa_tr_zdec_loop(s, (i + 3), n, (acc + bytes_byte(((hi * 16) + lo))))

# Trait an impl helper `__xat_impl_<trait>_<type>_<method>` implements a method of, decoded from the first component
# (`mz2ford` -> `m/ord`), or nil for any other name: a z-encoded component never contains `_`, so the first `_` after
# the prefix ends it. Module privacy checks a helper reference as this trait (`xa-mod-priv-fail`).
def xa_tr_helper_trait(nm):
    if ((al_len(nm) > 11) and
        al_equal(al_at(nm, 0), 95) and
        al_equal(al_at(nm, 4), 116) and
        al_equal(al_sub(nm, 0, 11), "__xat_impl_")):
        e = string_find(nm, "_", 11)
        if (e < 12):
            return None
        else:
            return xa_tr_zdec_loop(al_sub(nm, 11, e), 0, (e - 11), "")
    else:
        return None

# Base name of a possibly module-qualified lowercase name: everything after the last `/`, the name itself when
# it carries no module prefix.
def xa_tr_base_name(nm):
    sl = xa_mod_last_slash(nm, 0, -1)
    if (sl < 0):
        return nm
    else:
        return al_sub(nm, (sl + 1), al_len(nm))

# Module a qualified lowercase name belongs to, or nil for an unqualified one.
def xa_tr_name_mod(nm):
    sl = xa_mod_last_slash(nm, 0, -1)
    if (sl <= 0):
        return None
    else:
        return al_sub(nm, 0, sl)

# Tests whether a declared trait or trait-method name is a plain name, or the `mod/name` form module flattening
# gives a declaration written inside `(module ...)`: one `/`, a valid module name before it and a non-empty base
# name after it. User source can spell neither (`xa-mod-rw-mem-name` rejects a `/` in a declared name), so this
# keeps a forged qualified name out of the trait table.
def xa_tr_qual_name_ok_p(nm):
    sl = xa_mod_last_slash(nm, 0, -1)
    if al_equal(al_len(nm), 0):
        return None
    elif (sl < 0):
        return True
    elif (al_equal(sl, 0) or al_equal(sl, (al_len(nm) - 1))):
        return None
    elif (string_find(al_sub(nm, 0, sl), "/", 0) >= 0):
        return None
    else:
        return xa_mod_valid_name_p(al_sub(nm, 0, sl))

# Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract from an
# already-mangled type component, which is one z-encoded name for a named target and the `_`-joined components
# of the constructor and its arguments for a structured one (`list_i64`).
def xa_tr_impl_name_c(tr, comp, m):
    return ("__xat_impl_" + (xa_tr_zenc(tr) + ("_" + (comp + ("_" + xa_tr_zenc(xa_tr_base_name(m)))))))

# Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract. The method
# component is the trait's own base name: a trait declared inside `(module m ...)` names its methods `m/cmp`
# and an impl written inside another module defines them under its own prefix, while both describe the one
# method `cmp` of the one trait `m/Ord`, whose qualified name already keeps the helper apart from every other
# trait's.
def xa_tr_impl_name(tr, ty, m):
    return xa_tr_impl_name_c(tr, xa_tr_zenc(ty), m)

# Name of the template definition one method of a parameterized impl lowers to. The template is an ordinary
# constrained generic over the impl's own type parameters, from which Pass B monomorphizes the
# `__xat_impl_<trait>_<target>_<method>` helper of each concrete target type it is asked for.
def xa_tr_bimpl_name(tr, hcomp, m):
    return ("__xat_bimpl_" + (xa_tr_zenc(tr) + ("_" + (hcomp + ("_" + xa_tr_zenc(xa_tr_base_name(m)))))))

# Tests whether a lowered name is a parameterized impl's method template. Pass B registers one as a
# constrained generic even when the impl constrains none of its type parameters, so an unconstrained blanket
# impl is monomorphized through the same worklist as a constrained one.
def xa_tr_bimpl_name_p(nm):
    return (
        al_bool((not (nm is None))) and
        (al_bool((al_len(nm) > 12)) and al_equal(al_sub(nm, 0, 12), "__xat_bimpl_"))
    )

# Appends one `_<component>` per concrete type argument of a monomorphized instance.
def xa_tr_spec_sfx(comps, acc):
    if (comps is None):
        return acc
    else:
        return xa_tr_spec_sfx(tail(comps), (acc + ("_" + head(comps))))

# Builds the specialization name `<fn>__xat_<type>...` of the shared naming contract from the mangled
# components of its concrete type arguments.
def xa_tr_spec_name(fn, comps):
    return (string_downcase(fn) + ("__xat" + xa_tr_spec_sfx(comps, "")))

# Builds the name `<fn>__xat__chk` of a template's abstract check copy. Its empty first type component sets it
# apart from every specialization, whose components are never empty.
def xa_tr_chk_name(fn):
    return (string_downcase(fn) + "__xat__chk")

# Primitive types a trait may be implemented for, alongside named struct and ADT types. `int` and `num` are the
# long-form spellings of the numeric builtins: an impl may target either, and a trait method signature or a
# specialization may name either. Each keys as itself, so `int` and `i64` never share one impl.
def xa_tr_prim_type_p(s):
    return xa_str_in(s, "i64", "f64", "str", "sym", "bool", "int", "num")

# Tests whether a type expression is a `(struct X)` reference, the spelling the alias expander gives a bare struct
# or ADT name inside an alias body.
def xa_tr_struct_ref_p(ty):
    return (
        pairp(ty) and
        (
            symbolp(head(ty)) and
            (
                al_bool((not (head(ty) is None))) and
                (
                    al_equal(string_downcase(str(head(ty))), "struct") and
                    (
                        pairp(tail(ty)) and
                        (
                            al_bool((tail(tail(ty)) is None)) and
                            (symbolp(head(tail(ty))) and al_bool((not (head(tail(ty)) is None))))
                        )
                    )
                )
            )
        )
    )

# Returns the lowercase name of a named type expression (a `(struct X)` reference names `x`), or nil for compound
# and non-type shapes.
def xa_tr_tyname(ty):
    if (ty is None):
        return None
    elif symbolp(ty):
        return string_downcase(str(ty))
    elif al_truthy(xa_tr_struct_ref_p(ty)):
        return string_downcase(str(head(tail(ty))))
    else:
        return None

# Renders a type expression for an error message or for structural type comparison.
def xa_tr_ty_show(ty):
    if (ty is None):
        return "?"
    elif symbolp(ty):
        return str(ty)
    elif stringp(ty):
        return ty
    else:
        return format_sexp(ty)

# Case-insensitive structural key of a type expression, the comparison used by every signature check. A
# `(struct X)` reference left by alias expansion keys as `x`, the type it names.
def xa_tr_ty_key(ty):
    return string_downcase(xa_tr_ty_show(xa_tr_unstruct(ty, None)))

# Replaces every `(struct X)` reference inside a type expression with `X` itself, unless `X` is one of the type
# variables `tvs` in scope (there the reference is what keeps the struct apart from the variable).
def xa_tr_unstruct(ty, tvs):
    if (pairp(ty) is None):
        return ty
    elif al_truthy(xa_tr_struct_ref_p(ty)):
        if al_truthy(xa_str_in_list_p(string_downcase(str(head(tail(ty)))), tvs)):
            return ty
        else:
            return head(tail(ty))
    else:
        return xa_tr_unstruct_list(ty, tvs, None)

# Spine walk of `xa-tr-unstruct`, preserving a dotted tail.
def xa_tr_unstruct_list(xs, tvs, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        return xa_tr_rev_onto(acc, xs)
    else:
        return xa_tr_unstruct_list(tail(xs), tvs, cons(xa_tr_unstruct(head(xs), tvs), acc))

# Canonical identity of an impl target type: the lowercase name of a named type, or the structural key of a
# constructor application such as `(list i64)`. It keys the `i:` impl table and the `im:` method table, so a
# concrete impl and the call site that dispatches to it always agree on one spelling for one type.
def xa_tr_ty_ident(ty):
    nm = xa_tr_tyname(ty)
    if (not (nm is None)):
        return nm
    elif pairp(ty):
        return xa_tr_ty_key(ty)
    else:
        return None

# Mangled name component of a type expression: a named type gives its own z-encoding, and a constructor
# application joins the z-encoded head and arguments with `_`, so `(list i64)` reads `list_i64` and
# `(pair i64 str)` reads `pair_i64_str`. A `_` separator is the one byte a component may contain that a
# z-encoded name may not, so two types of different nesting could in principle share a component;
# `xa-tr-chk-impl-name-uniq` and `xa-tr-enqueue` compare the canonical owner key and reject that fail-closed,
# which keeps one generated helper from silently answering two targets. nil for a non-type shape.
def xa_tr_ty_comp(ty):
    nm = xa_tr_tyname(ty)
    if (not (nm is None)):
        return xa_tr_zenc(nm)
    elif (pairp(ty) and
        al_truthy(xa_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (head(ty) is None)) and
        pairp(tail(ty))):
        return xa_tr_ty_comp_args(tail(ty), xa_tr_zenc(str(head(ty))))
    else:
        return None

# Appends one `_<component>` per type argument of a constructor application, nil when any argument has none.
def xa_tr_ty_comp_args(xs, acc):
    if (xs is None):
        return acc
    elif ((pairp(xs) is None) or (acc is None)):
        return None
    else:
        return xa_tr_ty_comp_args(tail(xs), xa_tr_ty_comp_join(acc, xa_tr_ty_comp(head(xs))))

# Joins one more mangled component onto a constructor's, propagating the nil of an unmangleable argument.
def xa_tr_ty_comp_join(acc, c):
    if (c is None):
        return None
    else:
        return (acc + ("_" + c))

# Arity of a built-in impl target constructor, or -1 when the head names no built-in container. These are the
# container types a parameterized or structured impl may target besides the program's own generic types.
def xa_tr_ctor_arity(h):
    if al_truthy(xa_str_in(h, "list", "vec", "pvec", "?")):
        return 1
    elif al_equal(h, "pair"):
        return 2
    else:
        return -1

# Diagnostic for a structured impl target whose constructor is applied to the wrong number of arguments.
def xa_tr_ctor_arity_err(h, n, tdisp, tydisp):
    raise RuntimeError(("Impl error: target " + (tydisp + (" of trait " + (tdisp + (" applies " + (h + (" to " + (str(n) + " type arguments")))))))))

# Validates the constructor of a structured impl target: one of the built-in containers at its own arity, or a
# declared generic struct or ADT at its declared arity. A type seeded from a sibling interface publishes no
# arity, so any non-empty one is accepted there and the typechecker reports a wrong one.
def xa_tr_chk_ctor(h, n, tdisp, tydisp, ctx):
    a = xa_tr_ctor_arity(h)
    hit = xa_avl_get(("tyn:" + h), ctx)
    if (a >= 0):
        if al_equal(a, n):
            return True
        else:
            return xa_tr_ctor_arity_err(h, n, tdisp, tydisp)
    elif (xa_sb_has_p(("ty:" + h), ctx) is None):
        raise RuntimeError(("Impl error: unknown target constructor " + (h + (" in " + (tydisp + (" for trait " + tdisp))))))
    elif ((hit is None) or al_equal(tail(hit), n)):
        return True
    else:
        return xa_tr_ctor_arity_err(h, n, tdisp, tydisp)

# Records the program's type aliases in the trait table when it has any: its own `(type ...)` declarations and the
# `__xa_type_meta` records of the sibling interface `xa-tr-seed-ctx` stashed, with the struct and ADT names they
# may not shadow. Pass A runs before the alias pass, so it expands trait signatures, impl signatures and field
# types with the same tables the alias pass then applies to the rest of the program.
def xa_tr_alias_env(forms, ctx):
    hit = xa_avl_get(" ?ifm", ctx)
    ifm = (None if (hit is None) else tail(hit))
    if (xa_ta_has_alias_p(forms, ifm) is None):
        return ctx
    else:
        sdmap = xa_ta_collect_sd_loop(ifm, xa_ta_collect_sd_loop(forms, None))
        tamap = head(xa_ta_collect_aliases(forms, sdmap, xa_ta_seed_metas(ifm, sdmap, None), None))
        ctx1 = xa_avl_put(" ?ta", cons(sdmap, tamap), ctx)
        return xa_tr_exp_seeded(xa_avl_keys_stk([ctx1], None), ctx1)

# Re-reads every trait seeded from a sibling interface through the alias tables, so a sibling's signature written
# against an alias it exports compares like this unit's own (expansion is idempotent on expanded types).
def xa_tr_exp_seeded(ks, ctx):
    if (ks is None):
        return ctx
    else:
        k = head(ks)
        hit = (
            xa_avl_get(k, ctx)
            if (stringp(k) and (al_len(k) > 2) and al_equal(al_sub(k, 0, 2), "t:"))
            else None
        )
        return xa_tr_exp_seeded(tail(ks), (
            ctx
            if (hit is None)
            else (
                lambda rec:
                    xa_avl_put(k, [nth(0, rec), nth(1, rec), xa_tr_exp_recs(nth(2, rec), nth(1, rec), ctx, None)], ctx)
            )(tail(hit))
        ))

# Expands the type aliases of one type expression the trait passes compare, the type variables `tvs` in scope
# shadowing aliases of the same name, and unwraps the `(struct X)` references expansion writes. The identity
# when the program declares no alias.
def xa_tr_exp_ty(ty, tvs, ctx):
    ta = xa_avl_get(" ?ta", ctx)
    if ((ta is None) or (ty is None)):
        return ty
    else:
        return xa_tr_unstruct(xa_ta_rw_type(ty, xa_ta_tpset_submap(tvs, None), head(tail(ta)), tail(tail(ta)), xa_ta_type_lim(0)), tvs)

# Expands the declared type of every `(name . type)` parameter pair.
def xa_tr_exp_params(ps, tvs, ctx, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        return xa_tr_exp_params(tail(ps), tvs, ctx, cons(cons(head(head(ps)), xa_tr_exp_ty(tail(head(ps)), tvs, ctx)), acc))

# Re-reads a trait's method signatures after alias expansion (the trait parameter shadowing any alias of the same
# name), so call sites, impl checks and interface metadata all see the types the alias pass gives the program: a
# `(k Num)` parameter under `(type Num i64)` then accepts an `i64` argument as an ordinary function does. A
# defaulted method keeps its body in the eighth slot untouched: only its signature is expanded.
def xa_tr_exp_recs(recs, tp, ctx, acc):
    if (xa_avl_get(" ?ta", ctx) is None):
        return recs
    elif (recs is None):
        return reverse(acc)
    else:
        r = head(recs)
        return xa_tr_exp_recs(tail(recs), tp, ctx, cons(
            [
                nth(0, r),
                nth(1, r),
                xa_tr_exp_params(nth(2, r), [tp], ctx, None),
                xa_tr_exp_ty(nth(3, r), [tp], ctx),
                nth(4, r),
                nth(5, r),
                xa_nth_safe(6, r),
                xa_nth_safe(7, r)
            ],
            acc
        ))

# Lowercase names of the type parameters of a struct or ADT header `(Name a ...)`, nil for a plain name.
def xa_tr_hdr_tvs(hdr, acc):
    if (pairp(hdr) is None):
        return reverse(acc)
    elif (symbolp(head(hdr)) and (not (head(hdr) is None))):
        return xa_tr_hdr_tvs(tail(hdr), cons(string_downcase(str(head(hdr))), acc))
    else:
        return xa_tr_hdr_tvs(tail(hdr), acc)

# Tests whether any `!`-prefixed uniqueness or effect token appears inside a type expression.
def xa_tr_has_bang_loop(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if (x is None):
            return xa_tr_has_bang_loop(rem)
        elif symbolp(x):
            if al_truthy(xa_sym_bang_p(x)):
                return True
            else:
                return xa_tr_has_bang_loop(rem)
        elif pairp(x):
            return xa_tr_has_bang_loop(cons(head(x), cons(tail(x), rem)))
        else:
            return xa_tr_has_bang_loop(rem)

# Entry point of the `!unique` / `!effect` ban inside trait method parameter and return types.
def xa_tr_has_bang_p(x):
    return xa_tr_has_bang_loop([x])

# Substitutes one type-parameter name with a concrete type inside a declared type expression.
def xa_tr_subst_tp(ty, tp, tysym):
    if (ty is None):
        return ty
    elif symbolp(ty):
        if al_equal(string_downcase(str(ty)), tp):
            return tysym
        else:
            return ty
    elif pairp(ty):
        return cons(xa_tr_subst_tp1(head(ty), tp, tysym), xa_tr_subst_tp1(tail(ty), tp, tysym))
    else:
        return ty

# Indirection keeping `xa-tr-subst-tp` free of non-tail direct self-recursion.
def xa_tr_subst_tp1(ty, tp, tysym):
    return xa_tr_subst_tp(ty, tp, tysym)

# Substitutes a whole type-parameter environment inside a declared type expression.
def xa_tr_subst_env(ty, tyenv):
    if (ty is None):
        return ty
    elif symbolp(ty):
        hit = xa_avl_get(string_downcase(str(ty)), tyenv)
        if (hit is None):
            return ty
        else:
            return tail(hit)
    elif pairp(ty):
        return cons(xa_tr_subst_one(head(ty), tyenv), xa_tr_subst_one(tail(ty), tyenv))
    else:
        return ty

# Indirection keeping `xa-tr-subst-env` free of non-tail direct self-recursion.
def xa_tr_subst_one(ty, tyenv):
    return xa_tr_subst_env(ty, tyenv)

# Flattens a `(!io !fs)` capability list into lowercase names for order-insensitive comparison.
def xa_tr_norm_effs_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xa_tr_norm_effs_loop(tail(xs), cons(string_downcase(str(head(xs))), acc))
    else:
        return reverse(acc)

# Normalizes the optional effect clause of a trait or impl method into a comparable name list.
def xa_tr_norm_effs(has, raw):
    if (has is None):
        return None
    elif symbolp(raw):
        return [string_downcase(str(raw))]
    else:
        return xa_tr_norm_effs_loop(raw, None)

# Tests membership of one effect name inside a normalized clause.
def xa_tr_eff_member_p(e, xs):
    if (xs is None):
        return None
    elif al_equal(e, head(xs)):
        return True
    else:
        return xa_tr_eff_member_p(e, tail(xs))

# Tests that every effect of the first clause appears in the second.
def xa_tr_eff_subset_p(as_, bs):
    if (as_ is None):
        return True
    elif al_truthy(xa_tr_eff_member_p(head(as_), bs)):
        return xa_tr_eff_subset_p(tail(as_), bs)
    else:
        return None

# Compares two effect clauses as sets so declaration order never changes acceptance.
def xa_tr_eff_same_p(as_, bs):
    return (xa_tr_eff_subset_p(bs, as_) if al_truthy(xa_tr_eff_subset_p(as_, bs)) else None)

# Validates one typed trait method parameter, returning `(name . type)`. A parameter may not be named `result`,
# the name a contract gives the return value: carried onto an impl, an `ensures` clause would read the argument.
def xa_tr_parse_param(p, mdisp, tdisp):
    if (pairp(p) and
        al_truthy(xa_proper_list_p(p)) and
        symbolp(head(p)) and
        pairp(tail(p)) and
        (tail(tail(p)) is None)):
        if al_equal(string_downcase(str(head(p))), "result"):
            raise RuntimeError(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " may not name a parameter result (result names the return value in contracts)")))))
        else:
            return cons(string_downcase(str(head(p))), nth(1, p))
    else:
        raise RuntimeError(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " requires typed parameters ((x a) ...)")))))

# Tests whether a parameter list binds the name `result`.
def xa_tr_params_bind_result_p(ps):
    if (pairp(ps) is None):
        return None
    elif (symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "result")):
        return True
    elif (pairp(head(ps)) and
        symbolp(head(head(ps))) and
        al_equal(string_downcase(str(head(head(ps)))), "result")):
        return True
    else:
        return xa_tr_params_bind_result_p(tail(ps))

# Collects and validates the typed parameter list of one trait method.
def xa_tr_parse_params(ps, mdisp, tdisp, seen, acc):
    if (ps is None):
        return reverse(acc)
    elif (pairp(ps) is None):
        raise RuntimeError(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " has a malformed parameter list")))))
    else:
        pr = xa_tr_parse_param(head(ps), mdisp, tdisp)
        _dup = (
            raise_err(("Trait error: duplicate parameter " + (head(pr) + (" in method " + (mdisp + (" of trait " + tdisp))))))
            if al_truthy(xa_sb_has_p(head(pr), seen))
            else True
        )
        return xa_tr_parse_params(tail(ps), mdisp, tdisp, xa_avl_put(head(pr), True, seen), cons(pr, acc))

# Index of the first parameter declared with the trait's own type parameter: the dispatch position.
def xa_tr_disp_idx(ps, tp, i):
    if (ps is None):
        return -1
    elif al_equal(xa_tr_tyname(tail(head(ps))), tp):
        return i
    else:
        return xa_tr_disp_idx(tail(ps), tp, (i + 1))

# Tests whether a lowercase name belongs to the language itself: a runtime builtin, a special form or definition
# keyword, a builtin type, a public embedded-stdlib helper, or a contract or declaration keyword. Calls resolve
# by head name, so a trait method so named would redirect every ordinary call of the builtin (in this unit and in
# every sibling seeded with the trait) to an impl of the trait author's choosing.
def xa_tr_builtin_name_p(nm):
    return (
        True
        if (not (xa_builtin_info(nm) is None))
        else al_or(
            xa_mac_thread_bad_head_p(nm),
            lambda: al_or(
                xa_chk_shape_special_p(nm),
                lambda: al_or(
                    xa_builtin_type_name_p(nm),
                    lambda: al_or(
                        xa_pub_std_name_p(nm),
                        lambda: xa_str_in(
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
    )

# Tests whether a datum is a capability clause: a `!cap` symbol or a list headed by one.
def xa_tr_cap_spec_p(x):
    return al_or(xa_sym_bang_p(x), lambda: (xa_sym_bang_p(head(x)) if pairp(x) else None))

# Validates the contract clauses that may follow a trait method's return type and effect clause: each must be a
# `(requires e)`, `(ensures e)` or `(decreases e ...)` form; anything else is a malformed effect clause.
def xa_tr_chk_contracts(cs, mdisp, tdisp):
    if (cs is None):
        return True
    elif (pairp(cs) and
        pairp(head(cs)) and
        al_truthy(xa_proper_list_p(head(cs))) and
        symbolp(head(head(cs))) and
        pairp(tail(head(cs))) and
        al_truthy(xa_str_in(string_downcase(str(head(head(cs)))), "requires", "ensures", "decreases"))):
        return xa_tr_chk_contracts(tail(cs), mdisp, tdisp)
    else:
        raise RuntimeError(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " has a malformed effect clause")))))

# Validates one trait method form `(m ((x a) ...) -> R [!eff] [(requires ...) (ensures ...) ...])` into
# `(mlow mdisp params ret effs dispatch-index contracts)`. The method name may not contain `/`, take a reserved
# `__xat_` name, or name a builtin, so a trait can never capture a module helper or a builtin call.
def xa_tr_parse_method(m, tdisp, tp):
    _sh = (
        True
        if (pairp(m) and
            al_truthy(xa_proper_list_p(m)) and
            symbolp(head(m)) and
            (not (head(m) is None)) and
            pairp(tail(m)))
        else raise_err(("Trait error: malformed method in trait " + tdisp))
    )
    mdisp = str(head(m))
    mlow = string_downcase(mdisp)
    _nm = (raise_err(("Trait error: invalid method name " + (mdisp + (" in trait " + tdisp)))) if (al_equal(al_len(mdisp), 0) or
        (xa_tr_qual_name_ok_p(mlow) is None) or
        al_truthy(xa_sym_bang_p(head(m)))) else (raise_err(("Trait error: forbidden internal compiler name " + (mlow + ": the __xat_ prefix is reserved for trait lowering"))) if al_truthy(xa_tr_reserved_name_p(mlow)) else (raise_err(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " may not take the name of a builtin, special form or keyword"))))) if al_truthy(xa_tr_builtin_name_p(xa_tr_base_name(mlow))) else True)))
    ps = nth(1, m)
    rest = tail(tail(m))
    _ret = (
        True
        if (pairp(rest) and symbolp(head(rest)) and al_equal(str(head(rest)), "->") and pairp(tail(rest)))
        else raise_err(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " must declare a return type")))))
    )
    ret = nth(1, rest)
    tail_2 = tail(tail(rest))
    has = (xa_tr_cap_spec_p(head(tail_2)) if pairp(tail_2) else None)
    ctrs = (tail(tail_2) if al_truthy(has) else tail_2)
    _eok = xa_tr_chk_contracts(ctrs, mdisp, tdisp)
    effs = xa_tr_norm_effs(has, (head(tail_2) if al_truthy(has) else None))
    _bang = (
        raise_err(("Trait error: uniqueness annotation ! is not supported in the signature of method " + (mdisp + (" of trait " + tdisp))))
        if (al_truthy(xa_tr_has_bang_p(ps)) or al_truthy(xa_tr_has_bang_p(ret)))
        else True
    )
    params = xa_tr_parse_params(ps, mdisp, tdisp, None, None)
    idx = xa_tr_disp_idx(params, tp, 0)
    _idx = (
        raise_err(("Trait error: method " + (mdisp + (" of trait " + (tdisp + (" must take a parameter of type " + tp))))))
        if (idx < 0)
        else True
    )
    return [mlow, mdisp, params, ret, effs, idx, ctrs]

# Tests whether a trait body entry is a default method definition rather than a body-less method header. The
# head is matched by base name: module flattening qualifies the method name (`m/le`) and leaves the `def`
# keyword bare, but a lowered form carrying an older qualified head (`m/def`) still reads as a default.
def xa_tr_dmethod_p(m):
    return (
        (
            (
                (
                    (
                        (
                            pairp(tail(m)) and
                            (symbolp(nth(1, m)) and (al_bool((not (nth(1, m) is None))) and pairp(tail(tail(m)))))
                        )
                        if al_truthy(xa_str_in(xa_tr_base_name(string_downcase(str(head(m)))), "def", "defun"))
                        else None
                    )
                    if (not (head(m) is None))
                    else None
                )
                if symbolp(head(m))
                else None
            )
            if al_truthy(xa_proper_list_p(m))
            else None
        )
        if pairp(m)
        else None
    )

# Splits the leading `requires` / `ensures` / `decreases` clauses off a default method body, returning
# `(contract-clauses . remaining-body)`.
def xa_tr_split_ctrs(body, acc):
    if (pairp(body) and
        pairp(head(body)) and
        symbolp(head(head(body))) and
        (not (head(head(body)) is None)) and
        al_truthy(xa_str_in(string_downcase(str(head(head(body)))), "requires", "ensures", "decreases"))):
        return xa_tr_split_ctrs(tail(body), cons(head(body), acc))
    else:
        return cons(reverse(acc), body)

# Validates one default method `(def m ((x a) ...) -> R [!eff] [contracts] body ...)` written inside a trait.
# Its signature is rebuilt into the body-less header shape and validated by `xa-tr-parse-method`, so a default
# is held to the same rules as a required method (declared return type, typed parameters, no `!unique`, a
# parameter at the trait's own type parameter). The record's eighth slot keeps the body, which an impl that
# omits the method inherits at its own target type.
def xa_tr_parse_dmethod(m, tdisp, tp):
    mdisp = str(nth(1, m))
    sig = xa_split_defun_sig(tail(tail(tail(m))))
    _r = (
        True
        if al_truthy(nth(0, sig))
        else raise_err(("Trait error: default method " + (mdisp + (" of trait " + (tdisp + " must declare a return type")))))
    )
    sp = xa_tr_split_ctrs(nth(4, sig), None)
    body = tail(sp)
    _b = (
        True
        if pairp(body)
        else raise_err(("Trait error: default method " + (mdisp + (" of trait " + (tdisp + " has no body")))))
    )
    hdr = xa_append_fast(
        [nth(1, m), nth(2, m), sym("->"), nth(1, sig)],
        xa_append_fast(([nth(3, sig)] if al_truthy(nth(2, sig)) else None), head(sp))
    )
    return xa_append_fast(xa_tr_parse_method(hdr, tdisp, tp), [body])

# Validates every method of one trait, rejecting duplicates and collisions with other traits in scope. A
# `(def m ...)` entry declares a default method, a bare `(m ((x a) ...) -> R)` entry a required one.
# True for the two definition heads a `(trait ...)` body may use to introduce a default method. A trait method
# is always a member of the trait, so the private `def-` and `defun-local` heads are not among them. Module
# flattening, the interface scanner, the CLI scanners, the self-test audit and Stage-0 all answer this same
# question, so none of them ever reads an entry as a default method that Pass A then rejects.
def xa_tr_trait_def_head_p(hn):
    return xa_str_in(xa_tr_base_name(hn), "def", "defun")

# Rejects a `def-` or `defun-local` entry in a trait body by name, instead of letting it fall through to the
# bare-signature parser and be reported as a method called `def-`.
def xa_tr_chk_trait_entry(m, tdisp):
    if (pairp(m) and
        symbolp(head(m)) and
        (not (head(m) is None)) and
        al_truthy(xa_str_in(xa_tr_base_name(string_downcase(str(head(m)))), "def-", "defun-local"))):
        raise RuntimeError(("Trait error: trait " + (tdisp + (" may not declare a private " + (str(head(m)) + " method; every method of a trait is a member of it, so a default method is written (def ...)")))))
    else:
        return True

def xa_tr_parse_methods(ms, tdisp, tp, ctx, seen, acc):
    if (ms is None):
        return reverse(acc)
    elif (pairp(ms) is None):
        raise RuntimeError(("Trait error: malformed trait " + tdisp))
    else:
        _pv = xa_tr_chk_trait_entry(head(ms), tdisp)
        rec = (
            xa_tr_parse_dmethod(head(ms), tdisp, tp)
            if al_truthy(xa_tr_dmethod_p(head(ms)))
            else xa_tr_parse_method(head(ms), tdisp, tp)
        )
        mlow = nth(0, rec)
        _dup = (
            raise_err(("Trait error: duplicate method " + (nth(1, rec) + (" in trait " + tdisp))))
            if al_truthy(xa_sb_has_p(mlow, seen))
            else True
        )
        hit = xa_avl_get(("m:" + mlow), ctx)
        _col = (
            True
            if (hit is None)
            else raise_err(("Trait error: method " + (nth(1, rec) + (" of trait " + (tdisp + (" collides with trait " + tail(hit)))))))
        )
        return xa_tr_parse_methods(tail(ms), tdisp, tp, ctx, xa_avl_put(mlow, True, seen), cons(rec, acc))

# Registers each method of a trait in the global method-to-trait index.
def xa_tr_add_methods(recs, tlow, ctx):
    if (recs is None):
        return ctx
    else:
        return xa_tr_add_methods(tail(recs), tlow, xa_avl_put(("m:" + nth(0, head(recs))), tlow, ctx))

# Fails closed when a trait method is not owned by the trait's own module: module flattening qualifies every
# method of a trait declared inside `(module m ...)` with that module, so a record naming another module (or a
# qualified method on an unqualified trait) could only come from a forged lowered form. A default method is
# the one exception: module flattening puts the module prefix on the `def` keyword that heads its entry
# rather than on the method name, so its name arrives unqualified and stays a plain global call name.
def xa_tr_chk_method_mods(recs, tmod, tdisp):
    if (recs is None):
        return True
    elif al_equal(xa_tr_name_mod(nth(0, head(recs))), tmod):
        return xa_tr_chk_method_mods(tail(recs), tmod, tdisp)
    elif ((not (xa_nth_safe(7, head(recs)) is None)) and (xa_tr_name_mod(nth(0, head(recs))) is None)):
        return xa_tr_chk_method_mods(tail(recs), tmod, tdisp)
    else:
        raise RuntimeError(("Trait error: method " + (nth(1, head(recs)) + (" of trait " + (tdisp + " is not owned by the module declaring the trait")))))

# Bound on the supertrait closure walk, so a forged or future cyclic trait table stops instead of looping.
def xa_tr_super_cap():
    return 256

# Tests whether a trait body entry is the `:super` keyword introducing the supertrait clause.
def xa_tr_super_kw_p(x):
    return (symbolp(x) and (al_bool((not (x is None))) and al_equal(string_downcase(str(x)), ":super")))

# Splits an optional `:super <spec>` clause off a trait body, returning `(spec-entries . remaining-methods)`.
# A single supertrait may be written `(Eq a)` and several `((Eq a) (Show a))`; the two are told apart by
# whether the first element of the spec is the trait name or a nested clause.
def xa_tr_split_super(xs, disp):
    if ((xa_tr_super_kw_p(head(xs)) if pairp(xs) else None) is None):
        return cons(None, xs)
    else:
        _p = (
            True
            if pairp(tail(xs))
            else raise_err(("Trait error: trait " + (disp + " declares :super with no supertrait")))
        )
        spec = nth(1, xs)
        _s = (
            True
            if (pairp(spec) and al_truthy(xa_proper_list_p(spec)))
            else raise_err(("Trait error: trait " + (disp + " has a malformed :super clause")))
        )
        entries = ([spec] if symbolp(head(spec)) else spec)
        return cons(entries, tail(tail(xs)))

# Validates one `(Super a)` entry of a `:super` clause into the supertrait's lowercase name: the name must be
# a trait already declared (a module-qualified `m/Eq` included) and must be applied to the declaring trait's
# own type parameter, so a supertrait can never constrain an unrelated type.
def xa_tr_super_name(e, disp, tp, low, ctx):
    _sh = (
        True
        if (pairp(e) and
            al_truthy(xa_proper_list_p(e)) and
            symbolp(head(e)) and
            (not (head(e) is None)) and
            pairp(tail(e)) and
            (tail(tail(e)) is None) and
            symbolp(nth(1, e)) and
            (not (nth(1, e) is None)))
        else raise_err(("Trait error: trait " + (disp + " has a malformed :super clause")))
    )
    sdisp = str(head(e))
    slow = string_downcase(sdisp)
    _tv = (
        True
        if al_equal(string_downcase(str(nth(1, e))), tp)
        else raise_err(("Trait error: supertrait " + (sdisp + (" of trait " + (disp + (" must be applied to the type parameter " + tp))))))
    )
    _self = (
        raise_err(("Trait error: trait " + (disp + " is its own supertrait")))
        if al_equal(slow, low)
        else True
    )
    _k = (
        True
        if al_truthy(xa_sb_has_p(("t:" + slow), ctx))
        else raise_err(("Trait error: unknown supertrait " + (sdisp + (" of trait " + disp))))
    )
    _cy = (
        raise_err(("Trait error: supertrait cycle between " + (disp + (" and " + sdisp))))
        if al_truthy(xa_tr_eff_member_p(low, xa_tr_all_supers(slow, ctx)))
        else True
    )
    return slow

# Validates every entry of a `:super` clause, dropping a repeated supertrait.
def xa_tr_super_names(es, disp, tp, low, ctx, acc):
    if (pairp(es) is None):
        return reverse(acc)
    else:
        s = xa_tr_super_name(head(es), disp, tp, low, ctx)
        return xa_tr_super_names(tail(es), disp, tp, low, ctx, (acc if al_truthy(xa_tr_eff_member_p(s, acc)) else cons(s, acc)))

# Direct supertraits recorded for one trait, nil for a trait with none and for one seeded from a sibling
# interface (the XIF1 metadata carries no supertrait slot, so a seeded trait is read as having none).
def xa_tr_supers_of(tlow, ctx):
    h = xa_avl_get(("t:" + tlow), ctx)
    if (h is None):
        return None
    else:
        return xa_nth_safe(3, tail(h))

# Breadth-first supertrait closure of a work list, each trait visited once and the walk bounded.
def xa_tr_super_close(work, ctx, seen, acc, n):
    if ((pairp(work) is None) or (n > xa_tr_super_cap())):
        return reverse(acc)
    elif al_truthy(xa_sb_has_p(head(work), seen)):
        return xa_tr_super_close(tail(work), ctx, seen, acc, (n + 1))
    else:
        return xa_tr_super_close(xa_append_fast(tail(work), xa_tr_supers_of(head(work), ctx)), ctx, xa_avl_put(head(work), True, seen), cons(head(work), acc), (n + 1))

# Every supertrait of one trait, transitively and without the trait itself: the constraints a `(a Ord)` bound
# implies and the impls an `(impl (Ord T) ...)` must find for `T`.
def xa_tr_all_supers(tlow, ctx):
    return xa_tr_super_close(xa_tr_supers_of(tlow, ctx), ctx, xa_avl_put(tlow, True, None), None, 0)

# Display name of a declared trait, falling back to its lowercase name for one seeded without a record.
def xa_tr_trait_disp(tlow, ctx):
    h = xa_avl_get(("t:" + tlow), ctx)
    if (h is None):
        return tlow
    else:
        return nth(0, tail(h))

# Validates one `(trait (Name a) [:super ...] (method ...) ...)` declaration into the shared trait table.
def xa_tr_add_trait(f, ctx):
    hdr = (nth(1, f) if pairp(tail(f)) else None)
    _sh = (
        True
        if (al_truthy(xa_proper_list_p(f)) and
            pairp(hdr) and
            al_truthy(xa_proper_list_p(hdr)) and
            symbolp(head(hdr)))
        else raise_err("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)")
    )
    disp = str(head(hdr))
    low = string_downcase(disp)
    tps = tail(hdr)
    _np = (
        True
        if (pairp(tps) and (tail(tps) is None) and symbolp(head(tps)))
        else raise_err(("Trait error: trait " + (disp + " expects exactly 1 type parameter")))
    )
    _eff = (
        raise_err(("Trait error: effect parameters are not supported in the header of trait " + disp))
        if al_truthy(xa_sym_bang_p(head(tps)))
        else True
    )
    tpraw = str(head(tps))
    tp = string_downcase(tpraw)
    _tpok = (
        raise_err(("Trait error: invalid type parameter " + (tpraw + (" in trait " + disp))))
        if (al_truthy(xa_prim_type_name_p(tp)) or (string_find(tpraw, "/", 0) >= 0))
        else True
    )
    _nmok = (
        raise_err(("Trait error: invalid trait name " + disp))
        if (al_truthy(xa_builtin_type_name_p(xa_tr_base_name(low))) or (xa_tr_qual_name_ok_p(low) is None))
        else True
    )
    _dup = (
        raise_err(("Trait error: duplicate trait " + disp))
        if al_truthy(xa_sb_has_p(("t:" + low), ctx))
        else True
    )
    sp = xa_tr_split_super(tail(tail(f)), disp)
    supers = xa_tr_super_names(head(sp), disp, tp, low, ctx, None)
    ms = tail(sp)
    _m0 = (True if pairp(ms) else raise_err(("Trait error: trait " + (disp + " declares no methods"))))
    recs = xa_tr_exp_recs(xa_tr_parse_methods(ms, disp, tp, ctx, None, None), tp, ctx, None)
    _mm = xa_tr_chk_method_mods(recs, xa_tr_name_mod(low), disp)
    ctx1 = xa_avl_put(("t:" + low), [disp, tp, recs, supers], ctx)
    return xa_tr_add_methods(recs, low, ctx1)

# Records a struct or variant field accessor so monomorphization can infer the type it reads back (after alias
# expansion, the owner's type parameters `tvs` shadowing aliases of the same name).
def xa_tr_add_fields(owner, fields, tvs, ctx):
    if (pairp(fields) is None):
        return ctx
    else:
        fl = head(fields)
        fname = (string_downcase(str(fl)) if symbolp(fl) else (string_downcase(str(head(fl))) if (pairp(fl) and symbolp(head(fl))) else None))
        fty = (xa_tr_exp_ty(nth(1, fl), tvs, ctx) if (pairp(fl) and pairp(tail(fl))) else None)
        ctx1 = (ctx if (fname is None) else xa_avl_put(("acc:" + (owner + ("-" + fname))), fty, ctx))
        return xa_tr_add_fields(owner, tail(fields), tvs, ctx1)

# Records every ADT variant constructor and its accessors under the owning data type.
def xa_tr_add_variants(tlow, vars, tvs, ctx):
    if (pairp(vars) is None):
        return ctx
    else:
        v = head(vars)
        vlow = (string_downcase(str(v)) if symbolp(v) else (string_downcase(str(head(v))) if (pairp(v) and symbolp(head(v))) else None))
        ctx1 = (ctx if (vlow is None) else xa_avl_put(("var:" + vlow), tlow, ctx))
        ctx2 = (xa_tr_add_fields(vlow, tail(v), tvs, ctx1) if (al_truthy(vlow) and pairp(v)) else ctx1)
        return xa_tr_add_variants(tlow, tail(vars), tvs, ctx2)

# Display name of a user type header, or nil when the header is malformed.
def xa_tr_hdr_disp(hdr):
    if (hdr is None):
        return None
    elif symbolp(hdr):
        return str(hdr)
    elif (pairp(hdr) and symbolp(head(hdr))):
        return str(head(hdr))
    else:
        return None

# Collects every user type name, constructor and accessor a trait impl or type inference may name.
def xa_tr_collect_types(forms, ctx):
    if (forms is None):
        return ctx
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            disp = xa_tr_hdr_disp(nth(1, f))
            if (al_truthy(disp) and (al_equal(hn, "struct") or al_equal(hn, "defstruct"))):
                low = string_downcase(disp)
                tvs = xa_tr_hdr_tvs((tail(nth(1, f)) if pairp(nth(1, f)) else None), None)
                c1 = xa_avl_put(("ty:" + low), disp, ctx)
                c2 = xa_avl_put(("tyn:" + low), xa_list_len(tvs), xa_avl_put(("mk:make-" + low), low, c1))
                return xa_tr_collect_types(tail(forms), xa_tr_add_fields(low, tail(tail(f)), tvs, c2))
            elif (al_truthy(disp) and al_equal(hn, "data")):
                low = string_downcase(disp)
                tvs = xa_tr_hdr_tvs((tail(nth(1, f)) if pairp(nth(1, f)) else None), None)
                c1 = xa_avl_put(("tyn:" + low), xa_list_len(tvs), xa_avl_put(("ty:" + low), disp, ctx))
                return xa_tr_collect_types(tail(forms), xa_tr_add_variants(low, tail(tail(f)), tvs, c1))
            elif (al_equal(hn, "__xa_struct_meta") and stringp(nth(1, f))):
                low = string_downcase(nth(1, f))
                return xa_tr_collect_types(tail(forms), xa_avl_put(("mk:make-" + low), low, xa_avl_put(("ty:" + low), low, ctx)))
            elif (al_equal(hn, "__xa_data_meta") and stringp(nth(1, f))):
                low = string_downcase(nth(1, f))
                return xa_tr_collect_types(tail(forms), xa_avl_put(("ty:" + low), low, ctx))
            else:
                return xa_tr_collect_types(tail(forms), ctx)
        else:
            return xa_tr_collect_types(tail(forms), ctx)

# Collects and validates every `(trait ...)` declaration of the program.
def xa_tr_collect_traits(forms, ctx):
    if (forms is None):
        return ctx
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "trait")):
            return xa_tr_collect_traits(tail(forms), xa_tr_add_trait(f, ctx))
        else:
            return xa_tr_collect_traits(tail(forms), ctx)

# Display name of an impl target type, falling back to the lowercase name for primitives.
def xa_tr_type_disp(tylow, ctx):
    hit = (None if (tylow is None) else xa_avl_get(("ty:" + tylow), ctx))
    if (hit is None):
        if (tylow is None):
            return "?"
        else:
            return tylow
    else:
        return tail(hit)

# Looks up one declared method of a trait by its lowercase name.
def xa_tr_find_method(recs, mlow):
    if (recs is None):
        return None
    elif al_equal(nth(0, head(recs)), mlow):
        return head(recs)
    elif al_equal(xa_tr_base_name(nth(0, head(recs))), xa_tr_base_name(mlow)):
        return head(recs)
    else:
        return xa_tr_find_method(tail(recs), mlow)

# Validates that an impl method's declared parameters match the trait signature at the target type, both sides
# compared after type alias expansion.
def xa_tr_chk_params(ips, tps, tp, tysym, mdisp, tdisp, tydisp, i, ctx):
    if ((ips is None) and (tps is None)):
        return True
    elif ((ips is None) or (tps is None)):
        raise RuntimeError(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " has the wrong parameter count")))))))
    else:
        ip = head(ips)
        want = xa_tr_subst_tp(tail(head(tps)), tp, tysym)
        _sh = (
            True
            if (pairp(ip) and al_truthy(xa_proper_list_p(ip)) and symbolp(head(ip)) and pairp(tail(ip)))
            else raise_err(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " requires typed parameters")))))))
        )
        _ty = (
            True
            if al_equal(xa_tr_ty_key(xa_tr_exp_ty(nth(1, ip), None, ctx)), xa_tr_ty_key(want))
            else raise_err(("Impl error: parameter " + (str(head(ip)) + (" of method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + (" must have type " + xa_tr_ty_show(want)))))))))))
        )
        return xa_tr_chk_params(tail(ips), tail(tps), tp, tysym, mdisp, tdisp, tydisp, (i + 1), ctx)

# Generated name of one lowered impl method: the shared `__xat_impl_` contract for a concrete target, or the
# `__xat_bimpl_` template name when `hps` names the type parameters of a parameterized impl.
def xa_tr_method_sym(tlow, tycomp, mlow, hps):
    return string_to_symbol((
        xa_tr_impl_name_c(tlow, tycomp, mlow)
        if (hps is None)
        else xa_tr_bimpl_name(tlow, tycomp, mlow)
    ))

# Header of one lowered impl method: the bare helper name, or a constrained generic header over the type
# parameters of a parameterized impl.
def xa_tr_method_hdr(nm, hps):
    if (hps is None):
        return nm
    else:
        return cons(nm, hps)

# Lowers one impl method `def` to its mangled definition after checking it against the trait signature.
def xa_tr_lower_method(d, trec, tlow, tdisp, tycomp, tydisp, tysym, hps, seen, ctx):
    _sh = (
        True
        if (pairp(d) and
            symbolp(head(d)) and
            al_truthy(xa_proper_list_p(d)) and
            al_truthy(xa_str_in(string_downcase(str(head(d))), "def", "defun")) and
            pairp(tail(d)) and
            symbolp(nth(1, d)) and
            pairp(tail(tail(d))))
        else raise_err(("Impl error: expected (def method ((x T) ...) -> R body) in impl of trait " + (tdisp + (" for " + tydisp))))
    )
    mdisp = str(nth(1, d))
    mlow0 = string_downcase(mdisp)
    tp = nth(1, trec)
    mrec = xa_tr_find_method(nth(2, trec), mlow0)
    mlow = (mlow0 if (mrec is None) else nth(0, mrec))
    _known = (
        raise_err(("Impl error: trait " + (tdisp + (" has no method " + mdisp))))
        if (mrec is None)
        else True
    )
    _dup = (
        raise_err(("Impl error: duplicate method " + (mdisp + (" in impl of trait " + (tdisp + (" for " + tydisp))))))
        if al_truthy(xa_sb_has_p(mlow, seen))
        else True
    )
    ips = nth(2, d)
    sig = xa_split_defun_sig(tail(tail(tail(d))))
    hasret = nth(0, sig)
    rawret = nth(1, sig)
    hascap = nth(2, sig)
    rawcap = nth(3, sig)
    body = nth(4, sig)
    _r = (
        True
        if al_truthy(hasret)
        else raise_err(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " must declare a return type")))))))
    )
    _b = (
        True
        if pairp(body)
        else raise_err(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " has no body")))))))
    )
    _res = (
        raise_err(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " may not name a parameter result (result names the return value in contracts)")))))))
        if al_truthy(xa_tr_params_bind_result_p(ips))
        else True
    )
    _p = xa_tr_chk_params(ips, nth(2, mrec), tp, tysym, mdisp, tdisp, tydisp, 0, ctx)
    want = xa_tr_subst_tp(nth(3, mrec), tp, tysym)
    _rt = (
        True
        if al_equal(xa_tr_ty_key(xa_tr_exp_ty(rawret, None, ctx)), xa_tr_ty_key(want))
        else raise_err(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + (" must return " + xa_tr_ty_show(want)))))))))
    )
    _ef = (
        True
        if al_truthy(xa_tr_eff_same_p(xa_tr_norm_effs(hascap, rawcap), nth(4, mrec)))
        else raise_err(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " declares effects that differ from the trait")))))))
    )
    nm = xa_tr_method_sym(tlow, tycomp, mlow, hps)
    tctr = xa_tr_carry_ctrs(xa_nth_safe(6, mrec), xa_tr_ctr_binds(nth(2, mrec), ips, None), None)
    body2 = xa_append_fast(tctr, body)
    tail_2 = (cons(rawcap, body2) if al_truthy(hascap) else body2)
    return cons(
        mlow,
        cons(sym("def"), cons(xa_tr_method_hdr(nm, hps), cons(ips, cons(sym("->"), cons(rawret, tail_2)))))
    )

# Positional `let` bindings carrying a trait method's parameters onto one impl's: `(x n)` binds the trait's name
# `x` to the impl parameter `n` in the same slot. Slots whose names agree, and `result`, need no binding.
def xa_tr_ctr_binds(tps, ips, acc):
    if ((pairp(tps) is None) or (pairp(ips) is None)):
        return reverse(acc)
    else:
        tn = head(head(tps))
        ip = head(ips)
        in_ = (head(ip) if (pairp(ip) and symbolp(head(ip)) and (not (head(ip) is None))) else None)
        return xa_tr_ctr_binds(tail(tps), tail(ips), (
            acc
            if ((in_ is None) or
                (tn is None) or
                al_equal(tn, string_downcase(str(in_))) or
                al_equal(tn, "result"))
            else cons([string_to_symbol(tn), in_], acc)
        ))

# Pushes the reversed prefix back onto a list tail, rebuilding a list in source order.
def xa_tr_rev_onto(acc, tail_2):
    if (acc is None):
        return tail_2
    else:
        return xa_tr_rev_onto(tail(acc), cons(head(acc), tail_2))

# Wraps every predicate of one contract clause in the `let` of `binds`.
def xa_tr_wrap_preds(ps, binds, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        return xa_tr_wrap_preds(tail(ps), binds, cons([sym("let"), binds, head(ps)], acc))

# The `requires`/`ensures` clauses of a trait method carried onto one impl, in declaration order, every predicate
# in scope of the trait's parameter names bound to the impl's: capture-free by construction (a local binder of the
# contract shadows nothing it should not), the meaning alien-lean's capture-avoiding substitution gives the same
# contract. They precede the impl's own contracts in its lowered body, so `--check-contracts` checks every impl
# against the trait; a `decreases` clause only describes the trait and is skipped.
def xa_tr_carry_ctrs(cs, binds, acc):
    if (pairp(cs) is None):
        return reverse(acc)
    elif al_truthy(xa_str_in(string_downcase(str(head(head(cs)))), "requires", "ensures")):
        return xa_tr_carry_ctrs(tail(cs), binds, cons(
            (
                head(cs)
                if (binds is None)
                else cons(head(head(cs)), xa_tr_wrap_preds(tail(head(cs)), binds, None))
            ),
            acc
        ))
    else:
        return xa_tr_carry_ctrs(tail(cs), binds, acc)

# Lowers each method of one impl, returning `(lowered-defs . implemented-method-set)`.
def xa_tr_lower_methods(ds, trec, tlow, tdisp, tycomp, tydisp, tysym, hps, seen, acc, ctx):
    if (ds is None):
        return cons(reverse(acc), seen)
    else:
        r = xa_tr_lower_method(head(ds), trec, tlow, tdisp, tycomp, tydisp, tysym, hps, seen, ctx)
        return xa_tr_lower_methods(tail(ds), trec, tlow, tdisp, tycomp, tydisp, tysym, hps, xa_avl_put(head(r), True, seen), cons(tail(r), acc), ctx)

# Typed parameters of an inherited default method at one impl's target type: the trait's own parameter names
# keep their spelling, so the default body binds exactly the names it was written against.
def xa_tr_default_params(ps, tp, tysym, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        return xa_tr_default_params(tail(ps), tp, tysym, cons([string_to_symbol(head(head(ps))), xa_tr_subst_tp(tail(head(ps)), tp, tysym)], acc))

# Substitutes the trait's type parameter `tp` with one impl's target type inside every type annotation of an
# inherited default method body. Module flattening already qualified the body's member references when the
# trait was declared inside `(module m ...)` (`xa-mod-rw-trait-method` rewrites a default entry exactly as an
# impl method), so nothing here touches a call head, a binder name or quoted data: re-qualifying them here
# renamed the `cmp` of `(let ((cmp ...)) ...)` into a module member and unbound the body's own local.
def xa_tr_dm_subst(xs, tp, tysym):
    if (pairp(xs) is None):
        return xs
    else:
        return xa_tr_dm_list(xs, tp, tysym, None)

# Rewrites each element of a form's spine, preserving a dotted tail.
def xa_tr_dm_list(xs, tp, tysym, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        return xa_tr_rev_onto(acc, xs)
    else:
        return xa_tr_dm_list(tail(xs), tp, tysym, cons(xa_tr_dm_expr(head(xs), tp, tysym), acc))

# Rewrites one expression, descending into the binding forms that carry type annotations and stopping at
# quoted data.
def xa_tr_dm_expr(x, tp, tysym):
    if (pairp(x) is None):
        return x
    else:
        hn = (string_downcase(str(head(x))) if symbolp(head(x)) else None)
        if (hn is None):
            return xa_tr_dm_list(x, tp, tysym, None)
        elif al_truthy(xa_str_in(hn, "quote", "quasiquote", "__xa_vec_lit")):
            return x
        elif (al_truthy(xa_str_in(hn, "let", "let*", "par-let")) and pairp(tail(x)) and pairp(nth(1, x))):
            return cons(
                head(x),
                cons(xa_tr_dm_bnds(nth(1, x), tp, tysym, None), xa_tr_dm_list(tail(tail(x)), tp, tysym, None))
            )
        elif (al_equal(hn, "lambda") and pairp(tail(x))):
            return xa_tr_dm_lambda(x, tp, tysym)
        elif (al_truthy(xa_str_in(hn, "bind", "mv-let")) and pairp(tail(x)) and pairp(tail(tail(x)))):
            return cons(
                head(x),
                cons(xa_tr_dm_binders(nth(1, x), tp, tysym, None), xa_tr_dm_list(tail(tail(x)), tp, tysym, None))
            )
        else:
            return xa_tr_dm_list(x, tp, tysym, None)

# Rewrites one `let`/`let*`/`par-let` binding list: a typed `((x T) init)` binder substitutes `T` and every
# initializer is rewritten, while the binder's own name is left exactly as written.
def xa_tr_dm_bnds(bs, tp, tysym, acc):
    if (pairp(bs) is None):
        return reverse(acc)
    else:
        return xa_tr_dm_bnds(tail(bs), tp, tysym, cons(xa_tr_dm_bnd(head(bs), tp, tysym), acc))

# Rewrites one binding entry's binder and initializer.
def xa_tr_dm_bnd(b, tp, tysym):
    if (pairp(b) is None):
        return b
    else:
        return cons(xa_tr_dm_binder(head(b), tp, tysym), xa_tr_dm_list(tail(b), tp, tysym, None))

# Rewrites one binder: `(x T)` and `(x T pred)` substitute `T` (and rewrite the refinement predicate); a bare
# `x` is a value name and is never substituted, so a local spelled like the type parameter keeps its name.
def xa_tr_dm_binder(v, tp, tysym):
    if (pairp(v) and pairp(tail(v))):
        return cons(
            head(v),
            cons(xa_tr_subst_tp(nth(1, v), tp, tysym), xa_tr_dm_list(tail(tail(v)), tp, tysym, None))
        )
    else:
        return v

# Rewrites a typed binder list (`lambda` parameters, `bind` and `mv-let` binders).
def xa_tr_dm_binders(ps, tp, tysym, acc):
    if (ps is None):
        return reverse(acc)
    elif (pairp(ps) is None):
        return xa_tr_rev_onto(acc, ps)
    else:
        return xa_tr_dm_binders(tail(ps), tp, tysym, cons(xa_tr_dm_binder(head(ps), tp, tysym), acc))

# Rewrites a nested `lambda`: its typed parameters, then its optional `-> R` return annotation and body.
def xa_tr_dm_lambda(x, tp, tysym):
    return cons(
        head(x),
        cons(xa_tr_dm_binders(nth(1, x), tp, tysym, None), xa_tr_dm_lam_rest(tail(tail(x)), tp, tysym))
    )

# Rewrites a lambda's optional `-> R` return annotation and then everything after it.
def xa_tr_dm_lam_rest(rest, tp, tysym):
    if (pairp(rest) and symbolp(head(rest)) and al_equal(str(head(rest)), "->") and pairp(tail(rest))):
        return cons(
            head(rest),
            cons(xa_tr_subst_tp(nth(1, rest), tp, tysym), xa_tr_dm_list(tail(tail(rest)), tp, tysym, None))
        )
    else:
        return xa_tr_dm_list(rest, tp, tysym, None)

# Capability clause of an inherited default method, or nil when the trait declares it pure: the clause a `def`
# takes, which names no capability at all for a pure method.
def xa_tr_default_caps(effs):
    if (effs is None):
        return None
    elif (tail(effs) is None):
        return string_to_symbol(head(effs))
    else:
        return xa_tr_syms(effs, None)

# Builds the lowered definition one impl inherits for a defaulted trait method it omits: the trait's own
# parameter names, signature, contracts and body at the impl's target type, under the impl helper name of the
# shared naming contract. Every parameter is concrete there, so Pass B resolves the sibling and supertrait
# method calls of the body to the target's own impls and the inherited method dispatches no more than a
# written one. The trait's `requires`/`ensures`/`decreases` clauses travel with the body, exactly as
# `xa-tr-lower-method` carries them onto a written impl method, and the trait's type parameter is substituted
# through every type annotation the body declares.
def xa_tr_default_def(mrec, tlow, tp, tycomp, tysym, hps, ctx):
    nm = xa_tr_method_sym(tlow, tycomp, nth(0, mrec), hps)
    ps = xa_tr_default_params(nth(2, mrec), tp, tysym, None)
    ret = xa_tr_subst_tp(nth(3, mrec), tp, tysym)
    cap = xa_tr_default_caps(nth(4, mrec))
    ctrs = xa_tr_dm_subst(xa_tr_carry_ctrs(xa_nth_safe(6, mrec), None, None), tp, tysym)
    body = xa_tr_dm_subst(nth(7, mrec), tp, tysym)
    body2 = xa_append_fast(ctrs, body)
    tail_2 = (body2 if (cap is None) else cons(cap, body2))
    return cons(sym("def"), cons(xa_tr_method_hdr(nm, hps), cons(ps, cons(sym("->"), cons(ret, tail_2)))))

# Fails closed when an impl leaves a required trait method unimplemented, and generates the inherited
# definition of every defaulted method it omits.
def xa_tr_inherit_methods(recs, seen, tlow, tp, tdisp, tycomp, tydisp, tysym, hps, ctx, acc):
    if (recs is None):
        return reverse(acc)
    elif al_truthy(xa_sb_has_p(nth(0, head(recs)), seen)):
        return xa_tr_inherit_methods(tail(recs), seen, tlow, tp, tdisp, tycomp, tydisp, tysym, hps, ctx, acc)
    elif (xa_nth_safe(7, head(recs)) is None):
        raise RuntimeError(("Impl error: impl of trait " + (tdisp + (" for " + (tydisp + (" is missing method " + nth(1, head(recs))))))))
    else:
        return xa_tr_inherit_methods(tail(recs), seen, tlow, tp, tdisp, tycomp, tydisp, tysym, hps, ctx, cons(xa_tr_default_def(head(recs), tlow, tp, tycomp, tysym, hps, ctx), acc))

# Fail-closed backstop for the naming contract: rejects two distinct `(trait, type, method)` triples that would
# generate one `__xat_impl_` name. The z-encoding of `xa-tr-zenc` is injective, so `(impl (Ord A-B) ...)` and
# `(impl (Ord A_B) ...)` lower to `__xat_impl_ord_az2db_cmp` and `__xat_impl_ord_az5fb_cmp` and this never fires;
# it keeps a later generated `def` from silently answering both dispatch sites should the encoding ever regress.
def xa_tr_chk_impl_name_uniq(mangled, owner, ctx):
    prev = xa_avl_get(("mn:" + mangled), ctx)
    if ((prev is None) or al_equal(tail(prev), owner)):
        return xa_avl_put(("mn:" + mangled), owner, ctx)
    else:
        raise RuntimeError(("Impl error: trait impl methods " + (tail(prev) + (" and " + (owner + (" both generate " + (mangled + "; rename one so the generated names stay distinct")))))))

# Binds each of a trait's methods for one impl target to its generated helper name, checking first that no
# other impl method already claims that name.
def xa_tr_reg_impl_methods(recs, tlow, tyident, tycomp, ctx):
    if (recs is None):
        return ctx
    else:
        m = nth(0, head(recs))
        owner = (tlow + ("|" + (tyident + ("|" + m))))
        mangled = xa_tr_impl_name_c(tlow, tycomp, m)
        ctx1 = xa_tr_chk_impl_name_uniq(mangled, owner, ctx)
        return xa_tr_reg_impl_methods(tail(recs), tlow, tyident, tycomp, xa_avl_put(("im:" + owner), mangled, ctx1))

# Records one impl of the program for the supertrait check that runs once the whole top level is lowered.
def xa_tr_note_impl(tlow, tdisp, tysym, tydisp, pat, ctx):
    return xa_avl_put(" ?impls", cons([tlow, tdisp, tysym, tydisp, pat], xa_tr_impl_notes(ctx)), ctx)

# The impl records noted so far, in reverse declaration order.
def xa_tr_impl_notes(ctx):
    h = xa_avl_get(" ?impls", ctx)
    if (h is None):
        return None
    else:
        return tail(h)

# Validates one `(impl (Trait Type) (def method ...) ...)` and returns `(lowered-defs . ctx)`. The target is a
# named type: a structured one such as `(list i64)` is implemented through a parameterized impl of its
# constructor (`xa-tr-lower-pimpl`), which keeps one impl per trait and constructor and so keeps coherence
# decidable without an overlap search.
def xa_tr_lower_impl(f, ctx):
    hdr = (nth(1, f) if pairp(tail(f)) else None)
    _sh = (
        True
        if (al_truthy(xa_proper_list_p(f)) and
            pairp(hdr) and
            al_truthy(xa_proper_list_p(hdr)) and
            symbolp(head(hdr)) and
            pairp(tail(hdr)) and
            (tail(tail(hdr)) is None))
        else raise_err("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
    )
    tdisp = str(head(hdr))
    tlow = string_downcase(tdisp)
    trhit = xa_avl_get(("t:" + tlow), ctx)
    _tk = (raise_err(("Impl error: unknown trait " + tdisp)) if (trhit is None) else True)
    trec = tail(trhit)
    tysym = nth(1, hdr)
    tydisp = xa_tr_ty_show(tysym)
    tylow = xa_tr_tyname(tysym)
    tyhit = (None if (tylow is None) else xa_avl_get(("ty:" + tylow), ctx))
    _tyk = (
        True
        if ((al_truthy(tylow) and al_truthy(xa_tr_prim_type_p(tylow))) or (not (tyhit is None)))
        else raise_err(("Impl error: invalid target type " + (tydisp + (" for trait " + (tdisp + "; a structured target is implemented by (impl ((a Trait) ...) (Trait (C a ...)) ...)")))))
    )
    tycomp = xa_tr_zenc(tylow)
    ikey = ("i:" + (tlow + ("|" + tylow)))
    _dup = (
        raise_err(("Impl error: duplicate impl of trait " + (tdisp + (" for " + tydisp))))
        if al_truthy(xa_sb_has_p(ikey, ctx))
        else True
    )
    ds = tail(tail(f))
    _d0 = (
        True
        if pairp(ds)
        else raise_err(("Impl error: impl of trait " + (tdisp + (" for " + (tydisp + " has no methods")))))
    )
    lr = xa_tr_lower_methods(ds, trec, tlow, tdisp, tycomp, tydisp, tysym, None, None, None, ctx)
    inh = xa_tr_inherit_methods(nth(2, trec), tail(lr), tlow, nth(1, trec), tdisp, tycomp, tydisp, tysym, None, ctx, None)
    ctx1 = xa_avl_put(ikey, tydisp, ctx)
    return cons(
        xa_append_fast(head(lr), inh),
        xa_tr_reg_impl_methods(nth(2, trec), tlow, tylow, tycomp, xa_tr_note_impl(tlow, tdisp, tysym, tydisp, None, xa_tr_note_inherited(inh, xa_tr_name_mod(tlow), ctx1)))
    )

# Tests whether an `(impl ...)` form is parameterized: its second element is the trait application and its
# first the type-parameter list, where a concrete impl already holds a method definition.
def xa_tr_pimpl_form_p(f):
    return (
        pairp(tail(f)) and
        (
            pairp(tail(tail(f))) and
            (
                pairp(nth(1, f)) and
                (
                    pairp(nth(2, f)) and
                    (
                        symbolp(head(nth(2, f))) and
                        (
                            al_bool((not (head(nth(2, f)) is None))) and
                            al_bool((xa_str_in(string_downcase(str(head(nth(2, f)))), "def", "defun") is None))
                        )
                    )
                )
            )
        )
    )

# Parses the type-parameter list of a parameterized impl into `((name Trait ...) ...)` in declaration order,
# accepting a bare `a` for an unconstrained parameter and `(a Ord ...)` for a constrained one.
def xa_tr_pimpl_tps(xs, disp, seen, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        raise RuntimeError(("Impl error: malformed type parameter list of impl of trait " + disp))
    else:
        p = head(xs)
        s = (p if (symbolp(p) and (not (p is None))) else (head(p) if (pairp(p) and al_truthy(xa_proper_list_p(p)) and symbolp(head(p)) and (not (head(p) is None))) else raise_err(("Impl error: malformed type parameter list of impl of trait " + disp))))
        nm = string_downcase(str(s))
        _v = (
            raise_err(("Impl error: invalid type parameter " + (str(s) + (" of impl of trait " + disp))))
            if (al_truthy(xa_prim_type_name_p(nm)) or
                al_truthy(xa_sym_bang_p(s)) or
                (string_find(str(s), "/", 0) >= 0) or
                al_truthy(xa_sb_has_p(nm, seen)))
            else True
        )
        ts = (xa_tr_cnames(tail(p), ("impl of trait " + disp), str(s), None) if pairp(p) else None)
        return xa_tr_pimpl_tps(tail(xs), disp, xa_avl_put(nm, True, seen), cons(cons(nm, ts), acc))

# Header type parameters of the templates one parameterized impl lowers to, mirroring its own declaration.
def xa_tr_pimpl_hps(tps, acc):
    if (tps is None):
        return reverse(acc)
    else:
        p = head(tps)
        return xa_tr_pimpl_hps(tail(tps), cons(
            (
                string_to_symbol(head(p))
                if (tail(p) is None)
                else cons(string_to_symbol(head(p)), xa_tr_syms(tail(p), None))
            ),
            acc
        ))

# Lowercase names of the target arguments of a parameterized impl `(C a b)`, or nil when any argument is not a
# distinct type parameter the impl declares: a blanket impl abstracts over its whole target, never over part.
def xa_tr_targ_names(xs, tps, seen, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        return None
    elif ((symbolp(head(xs)) and al_bool((not (head(xs) is None)))) is None):
        return None
    else:
        nm = string_downcase(str(head(xs)))
        if ((xa_tr_cp_member_p(nm, tps) is None) or al_truthy(xa_sb_has_p(nm, seen))):
            return None
        else:
            return xa_tr_targ_names(tail(xs), tps, xa_avl_put(nm, True, seen), cons(nm, acc))

# Validates every constraint of a parameterized impl's type parameters against the declared traits.
def xa_tr_chk_pimpl_tps(tps, disp, ctx):
    if (tps is None):
        return True
    else:
        _c = xa_tr_chk_traits(tail(head(tps)), head(head(tps)), ("impl of trait " + disp), ctx)
        return xa_tr_chk_pimpl_tps(tail(tps), disp, ctx)

# Validates one `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` and returns
# `(method-templates . ctx)`. Coherence is enforced here: one parameterized impl per trait and constructor,
# and never alongside a concrete impl of the same trait for a target of that constructor.
def xa_tr_lower_pimpl(f, ctx):
    tpsraw = nth(1, f)
    hdr = nth(2, f)
    _sh = (
        True
        if (al_truthy(xa_proper_list_p(f)) and
            al_truthy(xa_proper_list_p(hdr)) and
            symbolp(head(hdr)) and
            pairp(tail(hdr)) and
            (tail(tail(hdr)) is None))
        else raise_err("Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)")
    )
    tdisp = str(head(hdr))
    tlow = string_downcase(tdisp)
    trhit = xa_avl_get(("t:" + tlow), ctx)
    _tk = (raise_err(("Impl error: unknown trait " + tdisp)) if (trhit is None) else True)
    trec = tail(trhit)
    tps = xa_tr_pimpl_tps(tpsraw, tdisp, None, None)
    _ct = xa_tr_chk_pimpl_tps(tps, tdisp, ctx)
    tysym = nth(1, hdr)
    tydisp = xa_tr_ty_show(tysym)
    _tc = (
        True
        if (pairp(tysym) and
            al_truthy(xa_proper_list_p(tysym)) and
            symbolp(head(tysym)) and
            (not (head(tysym) is None)) and
            pairp(tail(tysym)))
        else raise_err(("Impl error: invalid target type " + (tydisp + (" for trait " + tdisp))))
    )
    chead = string_downcase(str(head(tysym)))
    targs = xa_tr_targ_names(tail(tysym), tps, None, None)
    _ta = (
        True
        if (al_truthy(targs) and al_equal(xa_list_len(targs), xa_list_len(tps)))
        else raise_err(("Impl error: target " + (tydisp + (" of trait " + (tdisp + " must apply its constructor to each declared type parameter exactly once")))))
    )
    _ca = xa_tr_chk_ctor(chead, xa_list_len(targs), tdisp, tydisp, ctx)
    pkey = ("p:" + (tlow + ("|" + chead)))
    _dup = (
        raise_err(("Impl error: overlapping impls of trait " + (tdisp + (" for " + (tydisp + " and for an earlier target of the same constructor")))))
        if al_truthy(xa_sb_has_p(pkey, ctx))
        else True
    )
    hps = xa_tr_pimpl_hps(tps, None)
    hcomp = xa_tr_zenc(chead)
    ds = tail(tail(tail(f)))
    _d0 = (
        True
        if pairp(ds)
        else raise_err(("Impl error: impl of trait " + (tdisp + (" for " + (tydisp + " has no methods")))))
    )
    lr = xa_tr_lower_methods(ds, trec, tlow, tdisp, hcomp, tydisp, tysym, hps, None, None, ctx)
    inh = xa_tr_inherit_methods(nth(2, trec), tail(lr), tlow, nth(1, trec), tdisp, hcomp, tydisp, tysym, hps, ctx, None)
    ctx1 = xa_avl_put(pkey, [tps, targs, tysym, tydisp], ctx)
    return cons(
        xa_append_fast(head(lr), inh),
        xa_tr_note_impl(tlow, tdisp, tysym, tydisp, tps, xa_tr_note_inherited(inh, xa_tr_name_mod(tlow), ctx1))
    )

# Tests whether any header parameter carries a `(a Trait ...)` constraint list.
def xa_tr_cparam_list_p(ps):
    if (ps is None):
        return None
    elif (pairp(ps) is None):
        return None
    elif pairp(head(ps)):
        return True
    else:
        return xa_tr_cparam_list_p(tail(ps))

# Tests whether a `def` header declares at least one trait-constrained type parameter.
def xa_tr_cparam_hdr_p(hdr):
    if (pairp(hdr) and al_truthy(xa_proper_list_p(hdr))):
        return xa_tr_cparam_list_p(tail(hdr))
    else:
        return None

# Lowercase name a `def`/`def-`/`defun`/`defun-local` header declares, or nil for a malformed header; both the
# plain `(def f ...)` and the generic `(def (f a) ...)` spellings are accepted without validating them yet.
def xa_tr_def_name(f):
    nm = xa_def_hdr_name(nth(1, f))
    if ((nm is None) or (symbolp(nm) is None)):
        return None
    else:
        return string_downcase(str(nm))

# Tests whether a name intrudes on the `__xat_` namespace the trait lowering owns (impl helpers
# `__xat_impl_<trait>_<type>_<method>`, specializations `<fn>__xat_<type>...` and template checks).
def xa_tr_reserved_name_p(nm):
    if (nm is None):
        return None
    else:
        return al_bool((string_find(nm, "__xat_", 0) >= 0))

# Lowercase names of the fields of a struct or of one ADT variant (`f` or `(f T)` entries): every generated
# accessor and updater name is derived from one of them.
def xa_tr_field_names(fields, acc):
    if (pairp(fields) is None):
        return acc
    else:
        fl = head(fields)
        nm = (string_downcase(str(fl)) if (symbolp(fl) and (not (fl is None))) else (string_downcase(str(head(fl))) if (pairp(fl) and symbolp(head(fl)) and (not (head(fl) is None))) else None))
        return xa_tr_field_names(tail(fields), (acc if (nm is None) else cons(nm, acc)))

# Lowercase names the variants of one `data` declaration bind: each constructor and its field names.
def xa_tr_variant_names(vars, acc):
    if (pairp(vars) is None):
        return acc
    else:
        v = head(vars)
        return xa_tr_variant_names(tail(vars), (cons(string_downcase(str(v)), acc) if (symbolp(v) and (not (v is None))) else (xa_tr_field_names(tail(v), cons(string_downcase(str(head(v))), acc)) if (pairp(v) and symbolp(head(v)) and (not (head(v) is None))) else acc)))

# Lowercase names of the methods a trait declaration introduces as global call names, a default method's own
# name included (its entry is headed by the `def` keyword, not by the method name).
def xa_tr_method_names(ms, acc):
    if (pairp(ms) is None):
        return acc
    else:
        return xa_tr_method_names(tail(ms), xa_tr_cons_method_name(head(ms), acc))

# Name one trait body entry binds as a global call name, or the accumulator unchanged for an entry that binds
# none (the `:super` keyword and the supertrait clauses that follow it).
def xa_tr_cons_method_name(m, acc):
    if al_truthy(xa_tr_dmethod_p(m)):
        return cons(string_downcase(str(nth(1, m))), acc)
    elif (pairp(m) and symbolp(head(m)) and (not (head(m) is None))):
        return cons(string_downcase(str(head(m))), acc)
    else:
        return acc

# Lowercase names one top-level form binds: a definition, macro, FFI import or `defvar` name, a struct or ADT
# with its fields, variants and variant fields, a type alias, or a trait with its methods. A form left wrapped
# by module flattening is read through its `__xa_mod_top` wrapper. Every name a generated helper (`make-`, `-p`,
# accessor, updater, constructor) can be derived from is included.
def xa_tr_binder_names(f):
    if ((pairp(f) and (symbolp(head(f)) and pairp(tail(f)))) is None):
        return None
    else:
        hn = string_downcase(str(head(f)))
        disp = xa_tr_hdr_disp(nth(1, f))
        if al_equal(hn, "__xa_mod_top"):
            if pairp(tail(tail(f))):
                return xa_tr_binder_names(nth(2, f))
            else:
                return None
        elif al_truthy(xa_str_in(hn, "def", "def-", "defun", "defun-local")):
            nm = xa_tr_def_name(f)
            if (nm is None):
                return None
            else:
                return [nm]
        elif al_truthy(xa_str_in(hn, "defmacro", "extern-c", "defvar")):
            if (symbolp(nth(1, f)) and (not (nth(1, f) is None))):
                return [string_downcase(str(nth(1, f)))]
            else:
                return None
        elif (disp is None):
            return None
        elif al_truthy(xa_str_in(hn, "struct", "defstruct")):
            return xa_tr_field_names(tail(tail(f)), [string_downcase(disp)])
        elif al_equal(hn, "data"):
            return xa_tr_variant_names(tail(tail(f)), [string_downcase(disp)])
        elif al_equal(hn, "type"):
            return [string_downcase(disp)]
        elif al_equal(hn, "trait"):
            return xa_tr_method_names(tail(tail(f)), [string_downcase(disp)])
        else:
            return None

# First name of a list that intrudes on the reserved `__xat_` namespace, or nil.
def xa_tr_first_reserved(nms):
    if (nms is None):
        return None
    elif al_truthy(xa_tr_reserved_name_p(head(nms))):
        return head(nms)
    else:
        return xa_tr_first_reserved(tail(nms))

# Fails closed before the trait passes lower anything when user source binds a `__xat_` name at the top level:
# a definition, an ADT constructor or field, a struct, macro, FFI import or alias so named would otherwise
# silently take the place of a generated impl helper or specialization. Only binders are rejected, so a program
# may still call a generated name by the shared naming contract.
def xa_tr_chk_reserved(forms):
    if (forms is None):
        return True
    else:
        bad = xa_tr_first_reserved(xa_tr_binder_names(head(forms)))
        if (bad is None):
            return xa_tr_chk_reserved(tail(forms))
        else:
            raise RuntimeError(("Trait error: forbidden internal compiler name " + (bad + ": the __xat_ prefix is reserved for trait lowering")))

# Detects forms the compiler itself prepared: the embedded stdlib region `(__xa_std_begin)` is only added by
# `xa-prep-std-forms` after a full expansion, and user source can never spell an `__xa_` form. The sandbox and
# JIT front ends re-scan their own expansion through `xa-scan-top-loop`, so this marks a second run in which
# every `__xat_` definition is a helper the first run generated.
def xa_tr_prepared_p(forms):
    if (forms is None):
        return None
    elif (pairp(head(forms)) and al_equal(head(head(forms)), sym("__xa_std_begin"))):
        return True
    else:
        return xa_tr_prepared_p(tail(forms))

# Scans the top level for trait syntax, constrained generic headers, or a binder taking a reserved name.
def xa_tr_needs_loop(forms):
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "trait") or al_equal(hn, "impl")):
                return True
            elif (al_truthy(xa_str_in(hn, "def", "def-", "defun", "defun-local")) and
                al_truthy(xa_tr_cparam_hdr_p(nth(1, f)))):
                return True
            elif (not (xa_tr_first_reserved(xa_tr_binder_names(f)) is None)):
                return True
            else:
                return xa_tr_needs_loop(tail(forms))
        else:
            return xa_tr_needs_loop(tail(forms))

# Whole-program gate: both trait passes are skipped unless the program uses the feature at all. A binder taking
# a reserved `__xat_` name counts, so Pass A reaches it and rejects it even in a trait-free program. Forms the
# compiler already expanded (`xa-tr-prepared-p`) never need the passes again: re-running Pass A there would
# reject the impl helpers and specializations the first run generated, so the passes are idempotent.
def xa_tr_needs_p(forms):
    if al_truthy(xa_tr_prepared_p(forms)):
        return None
    else:
        return xa_tr_needs_loop(forms)

# Separate-compilation gate: a unit with no trait syntax of its own still needs both passes when a sibling's
# XIF1 preamble carries trait or impl metadata, which is the only way its trait-method calls resolve.
def xa_tr_ifm_needs_p(ifm):
    if (ifm is None):
        return None
    else:
        f = head(ifm)
        if (pairp(f) and
            symbolp(head(f)) and
            al_truthy(xa_str_in(string_downcase(str(head(f))), "__xa_trait_meta", "__xa_impl_meta"))):
            return True
        else:
            return xa_tr_ifm_needs_p(tail(ifm))

# Module a surface `(impl ...)` block was written in: the prefix module flattening gave its method definitions,
# or nil for an impl written at the top level. The lowered helpers of a module's impl keep that module's
# privacy, so its methods may call the module's own private helpers exactly as its functions do.
def xa_tr_impl_owner(f):
    return xa_tr_impl_owner_loop(tail(f))

# First module prefix a method definition inside an impl block carries, skipping the header forms that
# precede it (a parameterized impl writes its type parameters and target before the first `def`).
def xa_tr_impl_owner_loop(xs):
    if (pairp(xs) is None):
        return None
    elif (pairp(head(xs)) and
        symbolp(head(head(xs))) and
        (not (head(head(xs)) is None)) and
        al_truthy(xa_str_in(string_downcase(str(head(head(xs)))), "def", "defun")) and
        pairp(tail(head(xs))) and
        symbolp(nth(1, head(xs))) and
        (not (nth(1, head(xs)) is None))):
        return xa_tr_name_mod(string_downcase(str(nth(1, head(xs)))))
    else:
        return xa_tr_impl_owner_loop(tail(xs))

# Records the module that wrote one impl against each helper its methods lowered to, under the `io:` keys
# `xa-tr-own-privs` reads back. The helpers carry the shared global naming contract, so their own names cannot
# say which module's private helpers their bodies may call.
def xa_tr_note_owners(ds, owner, ctx):
    if (ds is None):
        return ctx
    else:
        nm = xa_tr_def_name(head(ds))
        return xa_tr_note_owners(tail(ds), owner, (
            ctx
            if ((nm is None) or al_truthy(xa_sb_has_p(("io:" + nm), ctx)))
            else xa_avl_put(("io:" + nm), owner, ctx)
        ))

# Records the trait's own module as the owner of every default method body an impl inherits. That body is the
# trait declaration's code, copied verbatim from inside `(module m ...)`, so it keeps the privacy of the
# module that wrote it and may call that module's `def-` helpers even when the impl itself is written outside
# `m`. A written impl method records the module that wrote the impl instead, which `xa-tr-lower-loop` does
# afterwards and which never overwrites an owner recorded here.
def xa_tr_note_inherited(ds, tmod, ctx):
    if (tmod is None):
        return ctx
    else:
        return xa_tr_note_owners(ds, tmod, ctx)

# Rewrites the program, dropping trait declarations and replacing each impl with its lowered methods.
def xa_tr_lower_loop(forms, ctx, acc):
    if (forms is None):
        return cons(reverse(acc), ctx)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "trait"):
                return xa_tr_lower_loop(tail(forms), ctx, acc)
            elif al_equal(hn, "impl"):
                r = (xa_tr_lower_pimpl(f, ctx) if al_truthy(xa_tr_pimpl_form_p(f)) else xa_tr_lower_impl(f, ctx))
                own = xa_tr_impl_owner(f)
                ctx1 = (tail(r) if (own is None) else xa_tr_note_owners(head(r), own, tail(r)))
                return xa_tr_lower_loop(tail(forms), ctx1, xa_append_fast(reverse(head(r)), acc))
            else:
                return xa_tr_lower_loop(tail(forms), ctx, cons(f, acc))
        else:
            return xa_tr_lower_loop(tail(forms), ctx, cons(f, acc))

# Tests whether a type implements a trait through a registered impl of its exact shape, or through the
# parameterized impl of its constructor: the structural coherence question a supertrait obligation asks.
def xa_tr_has_any_impl_p(tlow, ty, ctx):
    ident = xa_tr_ty_ident(ty)
    head_2 = xa_tr_ty_head(ty)
    return al_or(
        (xa_sb_has_p(("i:" + (tlow + ("|" + ident))), ctx) if al_truthy(ident) else None),
        lambda: (
            (xa_sb_has_p(("p:" + (tlow + ("|" + head_2))), ctx) if al_truthy(head_2) else None)
            if pairp(ty)
            else None
        )
    )

# Fails closed when one impl's target type implements the trait but not every supertrait the trait requires.
def xa_tr_chk_super_list(ss, rec, ctx):
    if (ss is None):
        return True
    elif al_truthy(xa_tr_super_ok_p(head(ss), rec, ctx)):
        return xa_tr_chk_super_list(tail(ss), rec, ctx)
    else:
        raise RuntimeError(("Impl error: type " + (nth(3, rec) + (" must implement supertrait " + (xa_tr_trait_disp(head(ss), ctx) + (" required by " + nth(1, rec)))))))

# Tests one supertrait obligation of one impl. A concrete impl asks only whether its target implements the
# supertrait; a parameterized impl is held to the same obligation structurally, over its whole constructor.
def xa_tr_super_ok_p(slow, rec, ctx):
    ty = nth(2, rec)
    cps = xa_nth_safe(4, rec)
    if (cps is None):
        return xa_tr_has_any_impl_p(slow, ty, ctx)
    else:
        return xa_tr_psuper_ok_p(slow, ty, cps, ctx)

# Tests the supertrait obligation of a parameterized impl `(impl ((a Bounds) ...) (Trait (C a ...)) ...)`.
# A concrete impl of the exact target satisfies it; otherwise the supertrait needs a parameterized impl of
# the same constructor whose own element constraints this impl's bounds already entail. That is what rejects
# `(impl (a) (Ord (list a)) ...)` beside `(impl ((a Eq)) (Eq (list a)) ...)`: the unconstrained `a` cannot
# promise the `Eq a` the supertrait's impl demands, so no `Eq (list a)` exists for every `a`.
def xa_tr_psuper_ok_p(slow, ty, cps, ctx):
    ident = xa_tr_ty_ident(ty)
    head_2 = (xa_tr_ty_head(ty) if (pairp(ty) and al_truthy(xa_proper_list_p(ty))) else None)
    hit = (None if (head_2 is None) else xa_avl_get(("p:" + (slow + ("|" + head_2))), ctx))
    if (al_truthy(ident) and al_truthy(xa_sb_has_p(("i:" + (slow + ("|" + ident))), ctx))):
        return True
    elif (hit is None):
        return None
    else:
        return xa_tr_entail_args(nth(0, tail(hit)), tail(ty), cps, ctx)

# Tests that every element constraint the supertrait's parameterized impl places on its type argument in one
# position is already carried by the bound this impl declares on the parameter in that position.
def xa_tr_entail_args(stps, targs, cps, ctx):
    if (stps is None):
        return True
    elif (pairp(targs) is None):
        return None
    elif al_truthy(xa_tr_entail_one(tail(head(stps)), head(targs), cps, ctx)):
        return xa_tr_entail_args(tail(stps), tail(targs), cps, ctx)
    else:
        return None

# Tests that the bounds this impl declares on one of its type parameters cover every trait `need` lists, the
# supertrait closure of those bounds included.
def xa_tr_entail_one(need, a, cps, ctx):
    nm = (string_downcase(str(a)) if (symbolp(a) and (not (a is None))) else None)
    hit = (None if (nm is None) else xa_tr_cp_assoc(nm, cps))
    have = (None if (hit is None) else xa_tr_low_list(xa_tr_close_bounds(tail(hit), ctx), None))
    return xa_tr_traits_cover_p(xa_tr_low_list(need, None), have)

# The `(name . bounds)` entry one type parameter has in a constraint list, or nil when it is not there.
def xa_tr_cp_assoc(nm, cps):
    if (cps is None):
        return None
    elif al_equal(nm, head(head(cps))):
        return head(cps)
    else:
        return xa_tr_cp_assoc(nm, tail(cps))

# Tests that every lowercase trait name of `need` occurs in `have`.
def xa_tr_traits_cover_p(need, have):
    if (need is None):
        return True
    elif al_truthy(xa_tr_eff_member_p(head(need), have)):
        return xa_tr_traits_cover_p(tail(need), have)
    else:
        return None

# Checks the supertrait obligation of every impl the unit lowered, concrete and parameterized alike. It runs
# once the whole top level is lowered, so an `(impl (Eq T) ...)` may be written after the `(impl (Ord T) ...)`
# whose supertrait it satisfies, and a parameterized target is satisfied by a parameterized supertrait impl of
# the same constructor.
def xa_tr_chk_supers(notes, ctx):
    if (notes is None):
        return True
    else:
        _c = xa_tr_chk_super_list(xa_tr_all_supers(nth(0, head(notes)), ctx), head(notes), ctx)
        return xa_tr_chk_supers(tail(notes), ctx)

# Pass A entry point: `(forms . ctx)` with traits validated, impls lowered and declarations removed.
def xa_tr_pass_a(forms, seedctx):
    _rsv = xa_tr_chk_reserved(forms)
    ctx0 = xa_tr_alias_env(forms, seedctx)
    r = xa_tr_lower_loop(forms, xa_tr_collect_traits(forms, xa_tr_collect_types(forms, ctx0)), None)
    _sup = xa_tr_chk_supers(xa_tr_impl_notes(tail(r)), tail(r))
    return r

# Renders one trait method as its metadata tuple `(<method> ((<param> <type>) ...) <ret> (<effect> ...))`, with a
# fifth `((requires ...) (ensures ...) ...)` slot when the method declares contracts, so an impl in a sibling
# unit carries the trait's contracts exactly as an impl in the declaring unit does.
def xa_tr_meta_methods(recs, acc):
    if (recs is None):
        return reverse(acc)
    else:
        r = head(recs)
        ctrs = xa_nth_safe(6, r)
        base = [nth(1, r), xa_tr_meta_params(nth(2, r), None), nth(3, r), nth(4, r)]
        return xa_tr_meta_methods(tail(recs), cons((base if (ctrs is None) else xa_append_fast(base, [ctrs])), acc))

# Renders a trait method's parameters as `(<name> <type>)` lists, the one shape the XIF1 line protocol, the
# linker's validator and `xa-tr-seed-params` all agree on (the trait table's own `(name . type)` pairs never
# cross a unit boundary).
def xa_tr_meta_params(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        return xa_tr_meta_params(tail(ps), cons([head(head(ps)), tail(head(ps))], acc))

# Rebuilds the `(name . type)` parameter pairs of a seeded trait method from its metadata tuple.
def xa_tr_seed_params(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        return xa_tr_seed_params(tail(ps), cons(cons(nth(0, head(ps)), nth(1, head(ps))), acc))

# Metadata record of one trait the unit declares itself, read back from the validated trait table. A trait
# with supertraits carries them in a sixth slot, so a sibling unit's `(impl (Ord T) ...)` is held to the same
# supertrait obligation as one written beside the declaration; a trait with none keeps the five-slot record.
def xa_tr_trait_meta(tlow, ctx):
    hit = xa_avl_get(("t:" + tlow), ctx)
    if (hit is None):
        return None
    else:
        v = tail(hit)
        sup = xa_nth_safe(3, v)
        base = [sym("__xa_trait_meta"), tlow, nth(0, v), nth(1, v), xa_tr_meta_methods(nth(2, v), None)]
        if (sup is None):
            return base
        else:
            return xa_append_fast(base, [sup])

# Metadata record of one impl the unit provides, naming each method it defines under the shared mangling contract,
# read from the impl block itself rather than the trait table. A parameterized impl passes its type-parameter list as `bp`: its record names the target CONSTRUCTOR, lists the `__xat_bimpl_` templates and carries a fifth constraint slot, so the linker rejects two units implementing one trait for one whole constructor.
def xa_tr_impl_meta(f, tlow, tylow, bp):
    ms = (
        None
        if (tylow is None)
        else xa_tr_impl_meta_methods((tail(tail(tail(f))) if al_truthy(bp) else tail(tail(f))), tlow, tylow, bp, None)
    )
    if (ms is None):
        return None
    elif al_truthy(bp):
        return [sym("__xa_impl_meta"), tlow, tylow, ms, xa_tr_bimpl_cons(bp, None)]
    else:
        return [sym("__xa_impl_meta"), tlow, tylow, ms]

# Collects the `(<method> <mangled>)` pairs of the methods one impl block defines.
def xa_tr_impl_meta_methods(ds, tlow, tylow, bp, acc):
    if (pairp(ds) is None):
        return reverse(acc)
    else:
        d = head(ds)
        nm = (
            xa_tr_base_name(string_downcase(str(nth(1, d))))
            if (pairp(d) and
                symbolp(head(d)) and
                pairp(tail(d)) and
                symbolp(nth(1, d)) and
                al_truthy(xa_str_in(string_downcase(str(head(d))), "def", "defun")))
            else None
        )
        return xa_tr_impl_meta_methods(tail(ds), tlow, tylow, bp, (
            acc
            if (nm is None)
            else cons(
                [
                    nm,
                    (
                        xa_tr_bimpl_name(tlow, xa_tr_zenc(tylow), nm)
                        if al_truthy(bp)
                        else xa_tr_impl_name(tlow, tylow, nm)
                    )
                ],
                acc
            )
        ))

# Walks the unit's own top level, emitting one metadata record per `trait` and per `impl` it declares. A trait
# or impl seeded from a sibling's interface is deliberately not re-emitted: exactly one unit owns each, which
# is what lets the linker reject a duplicate across units.
def xa_tr_metas_loop(forms, ctx, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            hdr = nth(1, f)
            hok = (pairp(hdr) and symbolp(head(hdr)))
            if (al_equal(hn, "trait") and al_truthy(hok)):
                return xa_tr_metas_loop(tail(forms), ctx, xa_tr_cons_meta(xa_tr_trait_meta(string_downcase(str(head(hdr))), ctx), acc))
            elif al_equal(hn, "impl"):
                return xa_tr_metas_loop(tail(forms), ctx, xa_tr_cons_meta(xa_tr_impl_any_meta(f, hdr), acc))
            else:
                return xa_tr_metas_loop(tail(forms), ctx, acc)
        else:
            return xa_tr_metas_loop(tail(forms), ctx, acc)

# Accumulates one metadata record, dropping the nil a malformed declaration yields (the unit's own compile
# reports it; interface derivation never turns a diagnostic into a crash).
def xa_tr_cons_meta(m, acc):
    if (m is None):
        return acc
    else:
        return cons(m, acc)

# Exposes a unit's own trait and impl metadata for cross-unit seeding, nil for the common unit that declares
# neither. `xa-xao-iface` emits each record as an XIF1 `M` line.
def xa_tr_metas(forms):
    if (xa_tr_decl_p(forms) is None):
        return None
    else:
        return xa_tr_metas_loop(forms, xa_tr_collect_traits(forms, xa_tr_alias_env(forms, None)), None)

# Cheap gate: does the unit declare any `trait` or `impl` of its own?
def xa_tr_decl_p(forms):
    if (forms is None):
        return None
    elif (pairp(head(forms)) and
        symbolp(head(head(forms))) and
        pairp(tail(head(forms))) and
        al_truthy(xa_str_in(string_downcase(str(head(head(forms)))), "trait", "impl"))):
        return True
    else:
        return xa_tr_decl_p(tail(forms))

# Rebuilds the trait table of a sibling unit from its `__xa_trait_meta` records, the supertraits of its
# optional sixth slot included, so a supertrait obligation a sibling unit declared is enforced on an impl
# written here exactly as on one written beside the declaration.
def xa_tr_seed_trait(f, ctx):
    tlow = nth(1, f)
    recs = xa_tr_seed_methods(nth(4, f), nth(3, f), None)
    sup = xa_tr_seed_supers(xa_nth_safe(5, f), None)
    ctx1 = xa_avl_put(("t:" + tlow), [nth(2, f), nth(3, f), recs, sup], ctx)
    return xa_tr_add_methods(recs, tlow, ctx1)

# Lowercases the supertrait names of a seeded trait record; the trait table holds every trait name lowercased.
def xa_tr_seed_supers(ss, acc):
    if (pairp(ss) is None):
        return reverse(acc)
    elif stringp(head(ss)):
        return xa_tr_seed_supers(tail(ss), cons(string_downcase(head(ss)), acc))
    else:
        return xa_tr_seed_supers(tail(ss), acc)

# Rebuilds the method records of a seeded trait, recomputing each dispatch index and keeping the contracts its
# optional fifth slot carries.
def xa_tr_seed_methods(ms, tp, acc):
    if (ms is None):
        return reverse(acc)
    else:
        m = head(ms)
        ps = xa_tr_seed_params(nth(1, m), None)
        return xa_tr_seed_methods(tail(ms), tp, cons(
            [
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

# Registers one seeded `__xa_impl_meta` record so its methods dispatch like a local impl. Seeded impls always name a
# plain type, so the mangled component is that name's own z-encoding; a 5-slot blanket-impl coherence record names a constructor, not a type, and seeds nothing (the linker alone enforces it).
def xa_tr_seed_impl(f, ctx):
    trhit = xa_avl_get(("t:" + nth(1, f)), ctx)
    if ((trhit is None) or al_equal(xa_list_len(f), 5)):
        return ctx
    else:
        return xa_tr_reg_impl_methods(nth(2, tail(trhit)), nth(1, f), nth(2, f), xa_tr_zenc(nth(2, f)), xa_avl_put(("i:" + (nth(1, f) + ("|" + nth(2, f)))), nth(2, f), ctx))

# Tests whether a metadata slot holds a non-empty string, the shape every name slot of a trait or impl record
# must take before it may seed this unit's trait table.
def xa_tr_meta_str_p(x):
    return (stringp(x) and al_bool((al_len(x) > 0)))

# Validates the `(("<param>" <type>) ...)` parameter list of one seeded trait method.
def xa_tr_valid_params_p(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    elif (pairp(head(ps)) and
        al_truthy(xa_proper_list_p(head(ps))) and
        al_equal(xa_list_len(head(ps)), 2) and
        al_truthy(xa_tr_meta_str_p(head(head(ps))))):
        return xa_tr_valid_params_p(tail(ps))
    else:
        return None

# Validates the effect clause of one seeded trait method: a list of lowercase effect names.
def xa_tr_valid_effs_p(es):
    if (es is None):
        return True
    elif (pairp(es) is None):
        return None
    elif al_truthy(xa_tr_meta_str_p(head(es))):
        return xa_tr_valid_effs_p(tail(es))
    else:
        return None

# Validates the optional contract slot of a seeded trait method: a non-empty proper list of `requires` / `ensures`
# / `decreases` clauses, each a proper list with at least one predicate.
def xa_tr_valid_ctrs_p(cs):
    if (cs is None):
        return True
    elif (pairp(cs) is None):
        return None
    elif (pairp(head(cs)) and
        al_truthy(xa_proper_list_p(head(cs))) and
        symbolp(head(head(cs))) and
        pairp(tail(head(cs))) and
        al_truthy(xa_str_in(string_downcase(str(head(head(cs)))), "requires", "ensures", "decreases"))):
        return xa_tr_valid_ctrs_p(tail(cs))
    else:
        return None

# Validates the optional supertrait slot of a seeded `__xa_trait_meta` record: a proper list of non-empty
# trait names. It mirrors `xal-xif-trait-supers-p` in `tools/xa_xao_linker.aln` exactly, so both ends of the
# XIF1 interface accept the same records.
def xa_tr_valid_supers_p(ss):
    if (ss is None):
        return True
    elif (pairp(ss) is None):
        return None
    elif al_truthy(xa_tr_meta_str_p(head(ss))):
        return xa_tr_valid_supers_p(tail(ss))
    else:
        return None

# Validates the method list of a seeded `__xa_trait_meta` record (four slots, or five with contracts).
def xa_tr_valid_methods_p(ms):
    if (ms is None):
        return True
    elif (pairp(ms) is None):
        return None
    elif (pairp(head(ms)) and
        al_truthy(xa_proper_list_p(head(ms))) and
        (al_equal(xa_list_len(head(ms)), 4) or
            (al_equal(xa_list_len(head(ms)), 5) and
                pairp(nth(4, head(ms))) and
                al_truthy(xa_tr_valid_ctrs_p(nth(4, head(ms)))))) and
        al_truthy(xa_tr_meta_str_p(nth(0, head(ms)))) and
        al_truthy(xa_tr_valid_params_p(nth(1, head(ms)))) and
        (not (nth(2, head(ms)) is None)) and
        al_truthy(xa_tr_valid_effs_p(nth(3, head(ms))))):
        return xa_tr_valid_methods_p(tail(ms))
    else:
        return None

# Validates the `(("<method>" "<mangled>") ...)` list of a seeded `__xa_impl_meta` record.
def xa_tr_valid_impl_methods_p(ms):
    if (ms is None):
        return True
    elif (pairp(ms) is None):
        return None
    elif (pairp(head(ms)) and
        al_truthy(xa_proper_list_p(head(ms))) and
        al_equal(xa_list_len(head(ms)), 2) and
        al_truthy(xa_tr_meta_str_p(nth(0, head(ms)))) and
        al_truthy(xa_tr_meta_str_p(nth(1, head(ms))))):
        return xa_tr_valid_impl_methods_p(tail(ms))
    else:
        return None

# Tests whether a sibling unit's interface record is a well-formed trait or impl record; `xa-xao-chk-ifitems`
# fails closed on anything else, so `xa-tr-seed-ctx` only ever walks shapes it can trust. The checks mirror
# `xal-xif-valid-meta-p` in `tools/xa_xao_linker.aln` exactly, so both ends accept the same records.
def xa_tr_valid_meta_p(m):
    h = string_downcase(str(head(m)))
    if al_equal(h, "__xa_trait_meta"):
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                True
                                                if al_equal(xa_list_len(m), 5)
                                                else (xa_tr_valid_supers_p(nth(5, m)) if al_truthy(xa_proper_list_p(nth(5, m))) else None)
                                            )
                                            if al_truthy(xa_tr_valid_methods_p(nth(4, m)))
                                            else None
                                        )
                                        if al_truthy(xa_proper_list_p(nth(4, m)))
                                        else None
                                    )
                                    if pairp(nth(4, m))
                                    else None
                                )
                                if al_truthy(xa_tr_meta_str_p(nth(3, m)))
                                else None
                            )
                            if al_truthy(xa_tr_meta_str_p(nth(2, m)))
                            else None
                        )
                        if al_truthy(xa_tr_meta_str_p(nth(1, m)))
                        else None
                    )
                    if (xa_list_len(m) <= 6)
                    else None
                )
                if (xa_list_len(m) >= 5)
                else None
            )
            if al_truthy(xa_proper_list_p(m))
            else None
        )
    elif al_equal(h, "__xa_impl_meta"):
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (True if al_equal(xa_list_len(m), 4) else xa_tr_valid_impl_cons_p(nth(4, m)))
                                        if al_truthy(xa_tr_valid_impl_methods_p(nth(3, m)))
                                        else None
                                    )
                                    if al_truthy(xa_proper_list_p(nth(3, m)))
                                    else None
                                )
                                if pairp(nth(3, m))
                                else None
                            )
                            if al_truthy(xa_tr_meta_str_p(nth(2, m)))
                            else None
                        )
                        if al_truthy(xa_tr_meta_str_p(nth(1, m)))
                        else None
                    )
                    if (xa_list_len(m) <= 5)
                    else None
                )
                if (xa_list_len(m) >= 4)
                else None
            )
            if al_truthy(xa_proper_list_p(m))
            else None
        )
    else:
        return None

# Seeds the trait table from a sibling unit's interface metadata before Pass A validates this unit, stashing the
# interface forms themselves so `xa-tr-alias-env` can read the type aliases they export.
def xa_tr_seed_ctx(forms, ctx):
    return xa_tr_seed_loop(forms, xa_avl_put(" ?ifm", forms, ctx))

# Records the variant constructors of a sibling ADT (`(("<variant>" tag (field ...) ...) ...)` of its
# `__xa_data_meta`) so a constructor call there infers the data type, as for a local `data` declaration.
def xa_tr_seed_variants(vs, tlow, ctx):
    if (pairp(vs) is None):
        return ctx
    elif (pairp(head(vs)) and stringp(head(head(vs)))):
        return xa_tr_seed_variants(tail(vs), tlow, xa_avl_put(("var:" + string_downcase(head(head(vs)))), tlow, ctx))
    else:
        return xa_tr_seed_variants(tail(vs), tlow, ctx)

# Seeds the trait table with every trait and impl the sibling interface exports, and with the struct and ADT types
# its `__xa_struct_meta` / `__xa_data_meta` records declare, so this unit may implement a trait for a sibling's type.
def xa_tr_seed_loop(forms, ctx):
    if (forms is None):
        return ctx
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "__xa_trait_meta"):
                return xa_tr_seed_loop(tail(forms), xa_tr_seed_trait(f, ctx))
            elif al_equal(hn, "__xa_impl_meta"):
                return xa_tr_seed_loop(tail(forms), xa_tr_seed_impl(f, ctx))
            elif (al_equal(hn, "__xa_struct_meta") and stringp(nth(1, f))):
                low = string_downcase(nth(1, f))
                return xa_tr_seed_loop(tail(forms), xa_avl_put(("mk:make-" + low), low, xa_avl_put(("ty:" + low), low, ctx)))
            elif (al_equal(hn, "__xa_data_meta") and stringp(nth(1, f))):
                low = string_downcase(nth(1, f))
                return xa_tr_seed_loop(tail(forms), xa_tr_seed_variants((nth(3, f) if pairp(tail(tail(tail(f)))) else None), low, xa_avl_put(("ty:" + low), low, ctx)))
            else:
                return xa_tr_seed_loop(tail(forms), ctx)
        else:
            return xa_tr_seed_loop(tail(forms), ctx)

# Returns the recorded gradual type of a local binding, or nil when it is unknown.
def xa_tr_env_ty(nm, env):
    hit = xa_avl_get(nm, env)
    if (hit is None):
        return None
    else:
        return tail(hit)

# Tests whether a name is bound by an enclosing parameter, `let` or `lambda` binder, which shadows
# both trait methods and constrained generics in head position.
def xa_tr_env_has_p(nm, env):
    return al_bool((not (xa_avl_get(nm, env) is None)))

# Rejects a local binder taking a reserved `__xat_` name: locals shadow globals in head position, so such a
# binder would capture the impl helper or specialization calls Pass B writes inside its scope.
def xa_tr_chk_local(nm):
    if al_truthy(xa_tr_reserved_name_p(nm)):
        raise RuntimeError(("Trait error: forbidden internal compiler name " + (nm + ": the __xat_ prefix is reserved for trait lowering")))
    else:
        return nm

# Binds every parameter of a definition or lambda to its declared type for call-site inference.
def xa_tr_params_env(ps, env):
    if (pairp(ps) is None):
        return env
    else:
        p = head(ps)
        nm = (xa_tr_chk_local(string_downcase(str(p))) if symbolp(p) else (xa_tr_chk_local(string_downcase(str(head(p)))) if (pairp(p) and symbolp(head(p))) else None))
        ty = (nth(1, p) if (pairp(p) and pairp(tail(p))) else None)
        return xa_tr_params_env(tail(ps), (env if (nm is None) else xa_avl_put(nm, ty, env)))

# Binds every symbol of a `match` pattern as an unknown local so pattern binders shadow trait methods.
def xa_tr_pat_env(stk, env):
    if (stk is None):
        return env
    else:
        x = head(stk)
        rem = tail(stk)
        if (x is None):
            return xa_tr_pat_env(rem, env)
        elif symbolp(x):
            return xa_tr_pat_env(rem, xa_avl_put(xa_tr_chk_local(string_downcase(str(x))), None, env))
        elif pairp(x):
            return xa_tr_pat_env(cons(head(x), cons(tail(x), rem)), env)
        else:
            return xa_tr_pat_env(rem, env)

# Type arguments a scrutinee type supplies to its own declared type parameters: `(Box i64)` at owner `box`
# yields `(i64)`, a bare `Box` or an unrelated type yields nil, leaving every parameter unbound.
def xa_tr_ty_args(ty, owner):
    if (pairp(ty) and
        al_truthy(xa_proper_list_p(ty)) and
        symbolp(head(ty)) and
        al_equal(string_downcase(str(head(ty))), owner)):
        return tail(ty)
    else:
        return None

# Binds a user type's declared parameters to the scrutinee's type arguments, stopping at the shorter list.
def xa_tr_bind_ty_args(tps, tys, acc):
    if ((pairp(tps) is None) or (pairp(tys) is None)):
        return acc
    else:
        return xa_tr_bind_ty_args(tail(tps), tail(tys), xa_avl_put(head(tps), head(tys), acc))

# Tests whether a call head reads a vector slot, the shape the ADT `match` expansion emits for a field.
def xa_tr_vecref_head_p(hn):
    return xa_str_in(hn, "vec-ref", "__xa_b_vec-ref")

# Lowercase name of the variable a constant-index vector read targets, or nil for any other expression.
def xa_tr_vecref_var(e):
    if (pairp(e) and
        symbolp(head(e)) and
        al_truthy(xa_proper_list_p(e)) and
        al_truthy(xa_tr_vecref_head_p(string_downcase(str(head(e))))) and
        pairp(tail(e)) and
        symbolp(nth(1, e)) and
        (not (nth(1, e) is None)) and
        pairp(tail(tail(e))) and
        numberp(nth(2, e)) and
        (f64p(nth(2, e)) is None)):
        return string_downcase(str(nth(1, e)))
    else:
        return None

# Scrutinee variable of the tag-extraction expression the ADT `match` expansion puts in `case` key position
# (`(if (and (vecp v) ...) (vec-ref v 0) -1)`), or nil for an ordinary `case`.
def xa_tr_case_tag_var(e):
    if (pairp(e) and
        symbolp(head(e)) and
        al_equal(string_downcase(str(head(e))), "if") and
        pairp(tail(e)) and
        pairp(tail(tail(e)))):
        v = xa_tr_vecref_var(nth(2, e))
        if (al_truthy(v) and al_equal(nth(2, nth(2, e)), 0)):
            return v
        else:
            return None
    else:
        return None

# Extends a `case` arm's environment with the single ADT tag it selects, under a key no source name can take.
def xa_tr_case_arm_env(sv, keys, env):
    if (al_truthy(sv) and
        pairp(keys) and
        al_truthy(xa_proper_list_p(keys)) and
        numberp(head(keys)) and
        (f64p(head(keys)) is None) and
        (tail(keys) is None)):
        return xa_avl_put((" ?tag:" + sv), head(keys), env)
    else:
        return env

# Lowercase name of a metadata entry's variant, which arrives as a string or a symbol.
def xa_tr_name_low(x):
    if (x is None):
        return None
    elif stringp(x):
        return string_downcase(x)
    elif symbolp(x):
        return string_downcase(str(x))
    else:
        return None

# Declared field types of one variant of an expanded `__xa_data_meta`, by variant name.
def xa_tr_rawvar_tys(vname, rvs):
    if (pairp(rvs) is None):
        return None
    elif (pairp(head(rvs)) and al_equal(xa_tr_name_low(head(head(rvs))), vname)):
        return tail(head(rvs))
    else:
        return xa_tr_rawvar_tys(vname, tail(rvs))

# Normalizes a metadata type-parameter list into lowercase names.
def xa_tr_meta_tps(xs, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    else:
        return xa_tr_meta_tps(tail(xs), cons(xa_tr_name_low(head(xs)), acc))

# Records `(owner tparams field-types)` under each variant's runtime tag.
def xa_tr_add_vtags(vm, rvs, owner, tps, ctx):
    if (pairp(vm) is None):
        return ctx
    else:
        ve = head(vm)
        vname = (xa_tr_name_low(nth(0, ve)) if pairp(ve) else None)
        tag = (
            nth(1, ve)
            if (pairp(ve) and pairp(tail(ve)) and numberp(nth(1, ve)) and (f64p(nth(1, ve)) is None))
            else None
        )
        return xa_tr_add_vtags(tail(vm), rvs, owner, tps, (
            ctx
            if ((vname is None) or (tag is None))
            else xa_avl_put(("vtag:" + str(tag)), [owner, tps, xa_tr_rawvar_tys(vname, rvs)], ctx)
        ))

# Indexes one expanded `__xa_data_meta` by variant tag, the only handle Pass B has on a lowered ADT pattern,
# and by owning type so a field read the arm's tag does not cover can still resolve when every variant
# declares the same type there (always so for the single-variant ADTs a nested pattern leaves untagged).
def xa_tr_collect_dmeta(f, ctx):
    owner = xa_tr_name_low(nth(1, f))
    tps = xa_tr_meta_tps((nth(5, f) if pairp(tail(tail(tail(tail(tail(f)))))) else None), None)
    rvs = (nth(6, f) if pairp(tail(tail(tail(tail(tail(tail(f))))))) else None)
    if (owner is None):
        return ctx
    else:
        return xa_tr_add_vtags(nth(3, f), rvs, owner, tps, xa_avl_put(("dv:" + owner), [tps, xa_tr_rawvar_list(rvs, None)], ctx))

# Field-type lists of every variant of an expanded `__xa_data_meta`, in declaration order.
def xa_tr_rawvar_list(rvs, acc):
    if (pairp(rvs) is None):
        return reverse(acc)
    else:
        return xa_tr_rawvar_list(tail(rvs), cons((tail(head(rvs)) if pairp(head(rvs)) else None), acc))

# Collects every expanded ADT's variant tags before Pass B rewrites the program.
def xa_tr_collect_dmetas(forms, ctx):
    if (forms is None):
        return ctx
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            pairp(tail(f)) and
            stringp(nth(1, f)) and
            al_equal(string_downcase(str(head(f))), "__xa_data_meta") and
            pairp(tail(tail(tail(f))))):
            return xa_tr_collect_dmetas(tail(forms), xa_tr_collect_dmeta(f, ctx))
        else:
            return xa_tr_collect_dmetas(tail(forms), ctx)

# Lowercase head name of a type expression: `box` for both `Box` and `(Box i64)`.
def xa_tr_ty_head(ty):
    if (ty is None):
        return None
    elif symbolp(ty):
        return string_downcase(str(ty))
    elif (pairp(ty) and symbolp(head(ty)) and (not (head(ty) is None))):
        return string_downcase(str(head(ty)))
    else:
        return None

# Field type every variant declares at index `i`, or nil when one lacks that field or they disagree.
def xa_tr_common_field_ty(vs, i, cur, first):
    if (pairp(vs) is None):
        if al_truthy(first):
            return None
        else:
            return cur
    else:
        fty = xa_nth_safe(i, head(vs))
        if (fty is None):
            return None
        elif ((first is None) and (al_equal(xa_tr_ty_key(fty), xa_tr_ty_key(cur)) is None)):
            return None
        else:
            return xa_tr_common_field_ty(tail(vs), i, fty, None)

# `(owner tparams field-type)` of the field at index `i` of the variant the arm's tag selected.
def xa_tr_vtag_field(vt, i):
    fty = xa_nth_safe(i, nth(2, vt))
    if (fty is None):
        return None
    else:
        return [nth(0, vt), nth(1, vt), fty]

# The same, resolved from the scrutinee's own ADT type when every variant agrees at index `i`.
def xa_tr_dv_field(owner, i, ctx):
    h = (None if (owner is None) else xa_avl_get(("dv:" + owner), ctx))
    if (h is None):
        return None
    else:
        fty = xa_tr_common_field_ty(nth(1, tail(h)), i, None, True)
        if (fty is None):
            return None
        else:
            return [owner, nth(0, tail(h)), fty]

# Type of the ADT field a lowered `match` arm reads with `(vec-ref <scrutinee> <k>)`: the arm's tag names the
# variant and the scrutinee's own type supplies its type arguments. nil whenever the shape, the variant or
# the instantiation is unknown, which leaves the binding untyped exactly as before.
def xa_tr_adt_field_ty(e, env, ctx):
    v = xa_tr_vecref_var(e)
    i = (-1 if (v is None) else (nth(2, e) - 1))
    if (i < 0):
        return None
    else:
        vty = xa_tr_env_ty(v, env)
        th = xa_avl_get((" ?tag:" + v), env)
        vt = (None if (th is None) else xa_avl_get(("vtag:" + str(tail(th))), ctx))
        fr = (xa_tr_dv_field(xa_tr_ty_head(vty), i, ctx) if (vt is None) else xa_tr_vtag_field(tail(vt), i))
        if (fr is None):
            return None
        else:
            tps = nth(1, fr)
            return xa_tr_inst_ty(nth(2, fr), xa_tr_bind_ty_args(tps, xa_tr_ty_args(vty, nth(0, fr)), None), xa_str_list_to_avl(tps, None))

# Keeps the type parameters of `tpset` that `tyenv` leaves unbound.
def xa_tr_unbound_loop(ks, tyenv, acc):
    if (ks is None):
        return acc
    elif (xa_avl_get(head(ks), tyenv) is None):
        return xa_tr_unbound_loop(tail(ks), tyenv, xa_avl_put(head(ks), True, acc))
    else:
        return xa_tr_unbound_loop(tail(ks), tyenv, acc)

# Instantiates a declared type over its own type parameters `tpset` bound by `tyenv`, or nil when it mentions a
# parameter that stays unbound. Openness is decided before substitution, so an argument type that is one of
# the caller's own type variables (a constrained generic's template check, where `a` may meet an ADT's `a`) is
# never mistaken for an unbound parameter of the callee.
def xa_tr_inst_ty(raw, tyenv, tpset):
    if al_truthy(xa_tr_ty_open_p(raw, xa_tr_unbound_loop(xa_avl_keys_stk([tpset], None), tyenv, None))):
        return None
    else:
        return xa_tr_subst_env(raw, tyenv)

# Joins the result types of two branches: identical types survive, anything else widens to unknown.
def xa_tr_join_ty(a, b):
    if (a is None):
        return None
    elif (b is None):
        return None
    elif al_equal(xa_tr_ty_key(a), xa_tr_ty_key(b)):
        return a
    else:
        return None

# Type of a quoted datum, so dispatch resolves on quoted literal arguments too. `'t` is the boolean `t` and types
# as `bool`, exactly as the typechecker (`xa-gtyp-quote-eval`) and the evaluator see it, never as `sym`.
def xa_tr_quote_ty(args):
    if (pairp(args) is None):
        return None
    else:
        q = head(args)
        if (q is None):
            return None
        elif al_eq(q, True):
            return sym("bool")
        elif stringp(q):
            return sym("str")
        elif f64p(q):
            return sym("f64")
        elif numberp(q):
            if al_truthy(xa_fixnum_fits(q)):
                return sym("i64")
            else:
                return None
        elif symbolp(q):
            return sym("sym")
        else:
            return None

# Element type of a `(list T)`, `(vec T)`, `(vec T N)` or `(pvec T)` container, used to see through `car` and
# every constant-index element read. A fixed-size `(vec T N)` carries the same element type as `(vec T)`.
def xa_tr_elem_ty(ty):
    if (pairp(ty) and
        al_truthy(xa_proper_list_p(ty)) and
        symbolp(head(ty)) and
        al_truthy(xa_str_in(string_downcase(str(head(ty))), "list", "vec", "pvec")) and
        (al_equal(xa_list_len(ty), 2) or
            (al_equal(xa_list_len(ty), 3) and al_equal(string_downcase(str(head(ty))), "vec")))):
        return nth(1, ty)
    else:
        return None

# Component types of a positionally typed container: the two sides of a `(pair A B)` or the slots of a
# `(tuple T0 T1 ...)`. nil for every other type expression, element containers included.
def xa_tr_slot_tys(ty):
    if (pairp(ty) and
        al_truthy(xa_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (head(ty) is None)) and
        al_truthy(xa_str_in(string_downcase(str(head(ty))), "pair", "tuple")) and
        pairp(tail(ty))):
        return tail(ty)
    else:
        return None

# The two component types of a `(pair A B)`, nil for anything else: the shape `car` and `cdr` take apart.
def xa_tr_pair_tys(ty):
    if (pairp(ty) and
        al_truthy(xa_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (head(ty) is None)) and
        al_equal(string_downcase(str(head(ty))), "pair") and
        al_equal(xa_list_len(ty), 3)):
        return tail(ty)
    else:
        return None

# Literal index of a constant-index element read `(at v 0)`, or -1 when the second argument is not a
# non-negative fixnum literal; only a literal index can name a slot of a `pair` or `tuple`.
def xa_tr_lit_idx(args):
    i = xa_nth_safe(1, args)
    if (numberp(i) and (f64p(i) is None) and (i >= 0)):
        return i
    else:
        return -1

# Call heads that read one element of a typed container: the slot readers `alien-verify` sees through, so a
# receiver inferred here matches the one the verifier infers for the same call. `pvec-ref` is the persistent
# vector's own reader, which `at` is statically rejected on.
def xa_tr_elem_read_head_p(hn):
    return xa_str_in(hn, "vec-ref", "at", "vec-get-or", "pvec-ref", "pvec-get", "pvec-get-or", "list-head-or")

# Type one element read yields: the element type of a `(list T)` / `(vec T)` / `(vec T N)` / `(pvec T)`, or the
# component a literal index selects inside a `(pair A B)` or `(tuple T0 ...)`. nil when the container type, or
# the index into a positional one, is unknown, which leaves the call untyped exactly as before.
def xa_tr_elem_read_ty(cty, args):
    e = xa_tr_elem_ty(cty)
    if (not (e is None)):
        return e
    else:
        slots = xa_tr_slot_tys(cty)
        i = xa_tr_lit_idx(args)
        if ((slots is None) or (i < 0)):
            return None
        else:
            return xa_nth_safe(i, slots)

# Type `car` reads: the element type of a container, or the left side of a `(pair A B)`.
def xa_tr_car_ty(cty):
    e = xa_tr_elem_ty(cty)
    if (not (e is None)):
        return e
    else:
        p = xa_tr_pair_tys(cty)
        if (p is None):
            return None
        else:
            return nth(0, p)

# Type `cdr` reads: a `(list T)` spine keeps its own type and a `(pair A B)` yields `B`. A vector or tuple tail
# has no type expression of its own, so it stays unknown.
def xa_tr_cdr_ty(cty):
    if al_truthy(xa_tr_list_ty_p(cty)):
        return cty
    else:
        p = xa_tr_pair_tys(cty)
        if (p is None):
            return None
        else:
            return nth(1, p)

# Tests whether a type expression is a `(list T)` spine that `cdr` preserves.
def xa_tr_list_ty_p(ty):
    return (pairp(ty) and (symbolp(head(ty)) and al_equal(string_downcase(str(head(ty))), "list")))

# Tests whether every type of a list equals `want`, used by the numeric builtin rules.
def xa_tr_all_ty_p(tys, want):
    if (tys is None):
        return True
    elif (al_truthy(head(tys)) and al_equal(xa_tr_ty_key(head(tys)), want)):
        return xa_tr_all_ty_p(tail(tys), want)
    else:
        return None

# The one type every element of an argument list shares, or nil when any is unknown or two disagree.
def xa_tr_uniform_ty(tys, first):
    if (tys is None):
        return first
    elif (head(tys) is None):
        return None
    elif (first is None):
        return xa_tr_uniform_ty(tail(tys), head(tys))
    elif al_equal(xa_tr_ty_key(head(tys)), xa_tr_ty_key(first)):
        return xa_tr_uniform_ty(tail(tys), first)
    else:
        return None

# Conservative result types of the builtins monomorphization must see through to resolve dispatch.
def xa_tr_builtin_ty(hn, tys):
    if al_truthy(xa_str_in(hn, "len", "fx+", "fx-", "fx*", "fx/", "string-find", "int", "byte")):
        return sym("i64")
    elif al_truthy(xa_str_in(hn, "cat", "str", "sub", "string-downcase", "string-upcase", "format-sexp")):
        return sym("str")
    elif al_equal(hn, "sym"):
        return sym("sym")
    elif al_truthy(xa_str_in(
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
    )):
        return sym("bool")
    elif al_truthy(xa_str_in(hn, "f64+", "f64-", "f64*", "f64/", "float")):
        return sym("f64")
    elif al_equal(hn, "list"):
        u = xa_tr_uniform_ty(tys, None)
        if (u is None):
            return None
        else:
            return [sym("list"), u]
    elif al_truthy(xa_str_in(hn, "+", "-", "*")):
        if al_truthy(xa_tr_all_ty_p(tys, "i64")):
            return sym("i64")
        elif al_truthy(xa_tr_all_ty_p(tys, "f64")):
            return sym("f64")
        else:
            return None
    else:
        return None

# Result type of an ordinary call: a declared return type, a constructor, an accessor, a container element read
# or a builtin. A plain generic's open return type (an ADT accessor's `a`) is instantiated from the argument
# types at this call site, so reading a field of a `(Box i64)` yields `i64` and a trait method can dispatch on
# it. `args` carries the call's own arguments, the only place a literal slot index can be read from.
def xa_tr_call_ty(hn0, tys, args, ctx):
    hn = xa_bi_name(hn0)
    fh = xa_avl_get(("f:" + hn0), ctx)
    mk = xa_avl_get(("mk:" + hn0), ctx)
    vr = xa_avl_get(("var:" + hn0), ctx)
    ac = xa_avl_get(("acc:" + hn0), ctx)
    if (not (fh is None)):
        rec = tail(fh)
        if (nth(2, rec) is None):
            return nth(1, rec)
        else:
            return xa_tr_inst_ret(nth(3, rec), nth(0, rec), tys, nth(2, rec))
    elif (not (mk is None)):
        return string_to_symbol(tail(mk))
    elif (not (vr is None)):
        return string_to_symbol(tail(vr))
    elif (not (ac is None)):
        return tail(ac)
    elif (al_equal(hn, "car") and pairp(tys)):
        return xa_tr_car_ty(head(tys))
    elif (al_equal(hn, "cdr") and pairp(tys)):
        return xa_tr_cdr_ty(head(tys))
    elif (al_truthy(xa_tr_elem_read_head_p(hn)) and pairp(tys)):
        return xa_tr_elem_read_ty(head(tys), args)
    else:
        return xa_tr_builtin_ty(hn, tys)

# Instantiates a generic function's declared return type from one call site's argument types; nil when the
# result still mentions an unbound type parameter, exactly as an unannotated return does.
def xa_tr_inst_ret(rawret, ps, tys, tpset):
    if (rawret is None):
        return None
    else:
        return xa_tr_inst_ty(rawret, xa_tr_unify_params(ps, tys, tpset, None), tpset)

# Binds a type parameter to the first concrete argument type that reaches its declared position.
def xa_tr_unify(pat, ty, tpset, tyenv):
    if (pat is None):
        return tyenv
    elif (ty is None):
        return tyenv
    elif symbolp(pat):
        s = string_downcase(str(pat))
        if (al_truthy(xa_sb_has_p(s, tpset)) and (xa_avl_get(s, tyenv) is None)):
            return xa_avl_put(s, ty, tyenv)
        else:
            return tyenv
    elif (pairp(pat) and pairp(ty)):
        return xa_tr_unify_l(tail(pat), tail(ty), tpset, xa_tr_unify1(head(pat), head(ty), tpset, tyenv))
    else:
        return tyenv

# Indirection keeping `xa-tr-unify` free of non-tail direct self-recursion.
def xa_tr_unify1(pat, ty, tpset, tyenv):
    return xa_tr_unify(pat, ty, tpset, tyenv)

# Unifies the tails of two type expressions position by position.
def xa_tr_unify_l(ps, ts, tpset, tyenv):
    if (pairp(ps) and pairp(ts)):
        return xa_tr_unify_l(tail(ps), tail(ts), tpset, xa_tr_unify1(head(ps), head(ts), tpset, tyenv))
    else:
        return tyenv

# Unifies every declared parameter type of a constrained generic with its inferred argument type.
def xa_tr_unify_params(ps, tys, tpset, tyenv):
    if (pairp(ps) is None):
        return tyenv
    else:
        pty = (nth(1, head(ps)) if (pairp(head(ps)) and pairp(tail(head(ps)))) else None)
        aty = (head(tys) if pairp(tys) else None)
        return xa_tr_unify_params(tail(ps), (tail(tys) if pairp(tys) else None), tpset, xa_tr_unify(pty, aty, tpset, tyenv))

# Resolves each constrained type parameter to the concrete type the call site inferred.
def xa_tr_cp_types(cps, tyenv, fname, acc):
    if (cps is None):
        return reverse(acc)
    else:
        nm = head(head(cps))
        hit = xa_avl_get(nm, tyenv)
        if (hit is None):
            raise RuntimeError(("Type error: cannot infer type argument " + (nm + (" of constrained generic " + fname))))
        else:
            return xa_tr_cp_types(tail(cps), tyenv, fname, cons(tail(hit), acc))

# Rejects a type argument that cannot key one generated specialization, and returns the canonical identity of
# each: a named type's own name, or the structural key of a constructor application such as `(list i64)`.
def xa_tr_cp_idents(tys, cps, fname, acc):
    if (tys is None):
        return reverse(acc)
    else:
        nm = xa_tr_ty_ident(head(tys))
        if (nm is None):
            raise RuntimeError(("Type error: type " + (xa_tr_ty_show(head(tys)) + (" cannot instantiate type parameter " + (head(head(cps)) + (" of " + fname))))))
        else:
            return xa_tr_cp_idents(tail(tys), tail(cps), fname, cons(nm, acc))

# The mangled name component of each type argument of one instantiation, in declaration order.
def xa_tr_cp_comps(tys, cps, fname, acc):
    if (tys is None):
        return reverse(acc)
    else:
        c = xa_tr_ty_comp(head(tys))
        if (c is None):
            raise RuntimeError(("Type error: type " + (xa_tr_ty_show(head(tys)) + (" cannot instantiate type parameter " + (head(head(cps)) + (" of " + fname))))))
        else:
            return xa_tr_cp_comps(tail(tys), tail(cps), fname, cons(c, acc))

# Binds the type parameters of a parameterized impl to the type arguments of one concrete target.
def xa_tr_zip_env(ns, tys, acc):
    if ((ns is None) or (pairp(tys) is None)):
        return acc
    else:
        return xa_tr_zip_env(tail(ns), tail(tys), xa_avl_put(head(ns), head(tys), acc))

# The concrete type bound to each type parameter of a parameterized impl, in declaration order.
def xa_tr_env_tys(tps, tyenv, acc):
    if (tps is None):
        return reverse(acc)
    else:
        h = xa_avl_get(head(head(tps)), tyenv)
        return xa_tr_env_tys(tail(tps), tyenv, cons((None if (h is None) else tail(h)), acc))

# Tests whether `ty` implements trait `tlow`: directly, through a registered impl of its own shape, or through
# the parameterized impl of its constructor once every element constraint that impl declares holds in turn.
# The recursion is bounded by the monomorphization depth cap, so a constraint chain that never bottoms out
# fails closed here exactly as the instantiation it would have driven does.
def xa_tr_has_impl_p(tlow, ty, ctx, d):
    ident = xa_tr_ty_ident(ty)
    if (d > xa_tr_depth_cap()):
        return None
    elif (al_truthy(ident) and al_truthy(xa_sb_has_p(("i:" + (tlow + ("|" + ident))), ctx))):
        return True
    else:
        return xa_tr_has_pimpl_p(tlow, ty, ctx, d)

# Resolution of one trait obligation through the parameterized impl of the type's own constructor.
def xa_tr_has_pimpl_p(tlow, ty, ctx, d):
    head_2 = (xa_tr_ty_head(ty) if (pairp(ty) and al_truthy(xa_proper_list_p(ty))) else None)
    pr = (None if (head_2 is None) else xa_avl_get(("p:" + (tlow + ("|" + head_2))), ctx))
    if (pr is None):
        return None
    else:
        rec = tail(pr)
        args = tail(ty)
        if (al_equal(xa_list_len(nth(1, rec)), xa_list_len(args)) is None):
            return None
        else:
            return xa_tr_has_cps_p(nth(0, rec), xa_tr_env_tys(nth(0, rec), xa_tr_zip_env(nth(1, rec), args, None), None), ctx, (d + 1))

# Tests every element constraint of a parameterized impl against the types one target binds to it.
def xa_tr_has_cps_p(tps, tys, ctx, d):
    if (tps is None):
        return True
    elif al_truthy(xa_tr_has_traits_p(tail(head(tps)), head(tys), ctx, d)):
        return xa_tr_has_cps_p(tail(tps), tail(tys), ctx, d)
    else:
        return None

# Tests every trait of one bound against a concrete element type; an element whose type stayed unknown
# satisfies nothing.
def xa_tr_has_traits_p(traits, ty, ctx, d):
    if (traits is None):
        return True
    elif (ty is None):
        return None
    elif al_truthy(xa_tr_has_impl_p(string_downcase(head(traits)), ty, ctx, d)):
        return xa_tr_has_traits_p(tail(traits), ty, ctx, d)
    else:
        return None

# Display name of a type in a diagnostic: a declared type's own spelling, or the type expression itself.
def xa_tr_ty_disp_of(ty, ctx):
    nm = xa_tr_tyname(ty)
    if (nm is None):
        return xa_tr_ty_show(ty)
    else:
        return xa_tr_type_disp(nm, ctx)

# Enforces every trait constraint of one type parameter against the registered impls, resolving a structured
# type argument through the parameterized impl of its constructor.
def xa_tr_chk_one_impl(traits, ty, ctx):
    if (traits is None):
        return True
    elif al_truthy(xa_tr_has_impl_p(string_downcase(head(traits)), ty, ctx, 0)):
        return xa_tr_chk_one_impl(tail(traits), ty, ctx)
    else:
        raise RuntimeError(("Type error: type " + (xa_tr_ty_disp_of(ty, ctx) + (" does not implement trait " + head(traits)))))

# Enforces the trait constraints of every type parameter of one instantiation.
def xa_tr_chk_impls(cps, tys, ctx):
    if (cps is None):
        return True
    else:
        _c = xa_tr_chk_one_impl(tail(head(cps)), head(tys), ctx)
        return xa_tr_chk_impls(tail(cps), tail(tys), ctx)

# Binds the constrained type parameters of a specialization to their concrete type arguments.
def xa_tr_bind_cps(cps, tys, tyenv):
    if (cps is None):
        return tyenv
    else:
        return xa_tr_bind_cps(tail(cps), tail(tys), xa_avl_put(head(head(cps)), head(tys), tyenv))

# Tests whether one type parameter carries a trait constraint on this generic.
def xa_tr_cp_member_p(nm, cps):
    if (cps is None):
        return None
    elif al_equal(nm, head(head(cps))):
        return True
    else:
        return xa_tr_cp_member_p(nm, tail(cps))

# Keeps the unconstrained type parameters of a generic, which survive into the specialized header.
def xa_tr_free_tps(alltp, cps, acc):
    if (alltp is None):
        return reverse(acc)
    elif al_truthy(xa_tr_cp_member_p(head(alltp), cps)):
        return xa_tr_free_tps(tail(alltp), cps, acc)
    else:
        return xa_tr_free_tps(tail(alltp), cps, cons(head(alltp), acc))

# Converts a list of type-parameter names back into header symbols.
def xa_tr_syms(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_tr_syms(tail(xs), cons(string_to_symbol(head(xs)), acc))

# Converts effect-parameter names back into `!e` header symbols, so a specialization re-declares every effect
# parameter its inherited capability spec still mentions.
def xa_tr_eff_syms(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_tr_eff_syms(tail(xs), cons(string_to_symbol(("!" + head(xs))), acc))

# Substitutes the concrete type arguments into the declared parameter list of a specialization.
def xa_tr_subst_params(ps, tyenv, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        p = head(ps)
        return xa_tr_subst_params(tail(ps), tyenv, cons(
            (
                cons(head(p), cons(xa_tr_subst_env(nth(1, p), tyenv), tail(tail(p))))
                if (pairp(p) and pairp(tail(p)))
                else p
            ),
            acc
        ))

# Builds the canonical owner key `<fn>|<t1>|<t2>...` of a monomorphized instance so two distinct concrete
# type-argument tuples whose z-encoded `<fn>__xat_...` symbols ever collide are detected as defense in depth.
def xa_tr_spec_owner_loop(names, acc):
    if (names is None):
        return acc
    else:
        return xa_tr_spec_owner_loop(tail(names), (acc + ("|" + head(names))))

# Queues one monomorphized instance, rejecting z-encoded specialization name collisions and depth cap
# overflow. `benv` carries the complete type substitution of a parameterized impl's instance, which binds
# every type parameter of its template rather than only the constrained ones; `owner` names the module that
# wrote such an impl, so the generated helper keeps that module's privacy.
def xa_tr_enqueue(fnlow, spec, names, tyargs, benv, owner, st):
    okey = xa_tr_spec_owner_loop(names, fnlow)
    prev = xa_avl_get(("s:" + spec), nth(0, st))
    if ((not (prev is None)) and al_equal(tail(prev), okey)):
        return st
    elif (not (prev is None)):
        raise RuntimeError(("Impl error: trait specializations " + (tail(prev) + (" and " + (okey + (" both generate " + (spec + "; rename one so the generated names stay distinct")))))))
    else:
        d = (nth(2, st) + 1)
        if (d > xa_tr_depth_cap()):
            raise RuntimeError(("Type error: trait specialization depth exceeded while instantiating " + fnlow))
        else:
            return [
                xa_avl_put(
                    ("s:" + spec),
                    okey,
                    (nth(0, st) if (owner is None) else xa_avl_put(("so:" + spec), owner, nth(0, st)))
                ),
                cons([fnlow, spec, tyargs, d, benv], nth(1, st)),
                nth(2, st)
            ]

# Concrete type-parameter substitution of the specialization being rewritten, or nil outside one.
def xa_tr_sub_of(tps):
    h = xa_avl_get(" ?sub", tps)
    if (h is None):
        return None
    else:
        return tail(h)

# Tests whether the rewriter is walking a template's abstract check copy.
def xa_tr_abs_p(tps):
    return xa_sb_has_p(" ?abs", tps)

# Tests whether a template type variable carries a given trait among its declared bounds (abstract mode only).
def xa_tr_tv_bound_p(nm, tlow, tps):
    h = xa_avl_get(nm, tps)
    return ((xa_tr_eff_member_p(tlow, tail(h)) if pairp(tail(h)) else None) if (not (h is None)) else None)

# Rewrites the declared type of one `(name T)` / `(name . T)` binder under a specialization's substitution.
def xa_tr_subst_binder(v, sub):
    if ((sub is None) or (pairp(v) is None)):
        return v
    elif pairp(tail(v)):
        return cons(head(v), cons(xa_tr_subst_env(nth(1, v), sub), tail(tail(v))))
    elif (tail(v) is None):
        return v
    else:
        return cons(head(v), xa_tr_subst_env(tail(v), sub))

# Rewrites the declared types of a proper binder list (lambda parameters, `bind` binders) under a substitution.
def xa_tr_subst_plist(ps, sub):
    if (al_truthy(sub) and pairp(ps) and al_truthy(xa_proper_list_p(ps))):
        return xa_tr_subst_params(ps, sub, None)
    else:
        return ps

# Rewrites a list of argument expressions, returning `(arguments types state)`.
def xa_tr_rw_args(xs, env, tps, ctx, st, acc, tacc):
    if (pairp(xs) is None):
        return [reverse(acc), reverse(tacc), st]
    else:
        r = xa_tr_rw_expr(head(xs), env, tps, ctx, st)
        return xa_tr_rw_args(tail(xs), env, tps, ctx, nth(2, r), cons(nth(0, r), acc), cons(nth(1, r), tacc))

# Rewrites a body form list, returning `(forms type-of-last state)`.
def xa_tr_rw_body(xs, env, tps, ctx, st, acc):
    if (pairp(xs) is None):
        return [reverse(acc), None, st]
    else:
        r = xa_tr_rw_expr(head(xs), env, tps, ctx, st)
        if pairp(tail(xs)):
            return xa_tr_rw_body(tail(xs), env, tps, ctx, nth(2, r), cons(nth(0, r), acc))
        else:
            return [reverse(cons(nth(0, r), acc)), nth(1, r), nth(2, r)]

# Rewrites `let` / `let*` / `par-let` bindings, extending the inference environment as it goes. Inside a
# specialization each binder's declared type is instantiated, so `((tmp a) x)` binds `tmp` at the concrete type.
def xa_tr_rw_bnds(bnds, ienv, benv, seq, tps, ctx, st, acc):
    if (pairp(bnds) is None):
        return [reverse(acc), benv, st]
    else:
        b = head(bnds)
        v = xa_tr_subst_binder((head(b) if pairp(b) else b), xa_tr_sub_of(tps))
        init = (nth(1, b) if (pairp(b) and pairp(tail(b))) else None)
        nm = (xa_tr_chk_local(string_downcase(str(v))) if symbolp(v) else (xa_tr_chk_local(string_downcase(str(head(v)))) if (pairp(v) and symbolp(head(v))) else None))
        dty = (None if (pairp(v) is None) else (nth(1, v) if pairp(tail(v)) else (None if (tail(v) is None) else tail(v))))
        r = xa_tr_rw_expr(init, ienv, tps, ctx, st)
        ity = (xa_tr_adt_field_ty(init, ienv, ctx) if (nth(1, r) is None) else nth(1, r))
        ty = (ity if (dty is None) else dty)
        benv2 = (benv if (nm is None) else xa_avl_put(nm, ty, benv))
        nb = (cons(v, cons(nth(0, r), tail(tail(b)))) if pairp(b) else b)
        return xa_tr_rw_bnds(tail(bnds), (benv2 if al_truthy(seq) else ienv), benv2, seq, tps, ctx, nth(2, r), cons(nb, acc))

# Rewrites `cond` clauses, joining the result types of every arm.
def xa_tr_rw_cls(cls, env, tps, ctx, st, acc, ty, first):
    if (pairp(cls) is None):
        return [reverse(acc), ty, st]
    else:
        c = head(cls)
        r = xa_tr_rw_body((c if pairp(c) else None), env, tps, ctx, st, None)
        return xa_tr_rw_cls(tail(cls), env, tps, ctx, nth(2, r), cons((nth(0, r) if pairp(c) else c), acc), (nth(1, r) if al_truthy(first) else xa_tr_join_ty(ty, nth(1, r))), None)

# Rewrites `case` clause bodies while leaving the key datums of each clause intact; `sv` names the scrutinee
# variable when this `case` is a lowered ADT `match`, so each arm knows the variant its tag selects.
def xa_tr_rw_case_cls(cls, sv, env, tps, ctx, st, acc):
    if (pairp(cls) is None):
        return [reverse(acc), st]
    else:
        c = head(cls)
        benv = (xa_tr_case_arm_env(sv, head(c), env) if pairp(c) else env)
        r = xa_tr_rw_body((tail(c) if pairp(c) else None), benv, tps, ctx, st, None)
        return xa_tr_rw_case_cls(tail(cls), sv, env, tps, ctx, nth(2, r), cons((cons(head(c), nth(0, r)) if pairp(c) else c), acc))

# Rewrites `match` clause bodies with every pattern binder bound as an unknown local.
def xa_tr_rw_match_cls(cls, env, tps, ctx, st, acc):
    if (pairp(cls) is None):
        return [reverse(acc), st]
    else:
        c = head(cls)
        benv = (xa_tr_pat_env([head(c)], env) if pairp(c) else env)
        r = xa_tr_rw_body((tail(c) if pairp(c) else None), benv, tps, ctx, st, None)
        return xa_tr_rw_match_cls(tail(cls), env, tps, ctx, nth(2, r), cons((cons(head(c), nth(0, r)) if pairp(c) else c), acc))

# Checks every argument of a resolved trait method call against the instantiated signature.
def xa_tr_chk_args(ps, tys, tp, dty, mdisp, i):
    if (ps is None):
        return True
    else:
        want = xa_tr_subst_tp(tail(head(ps)), tp, dty)
        got = (head(tys) if pairp(tys) else None)
        if ((got is None) or
            al_equal(xa_tr_ty_key(want), "any") or
            al_equal(xa_tr_ty_key(got), xa_tr_ty_key(want))):
            return xa_tr_chk_args(tail(ps), (tail(tys) if pairp(tys) else None), tp, dty, mdisp, (i + 1))
        else:
            raise RuntimeError(("Type error: argument " + (str((i + 1)) + (" of trait method " + (mdisp + (" expects " + (xa_tr_ty_show(want) + (" but got " + xa_tr_ty_show(got)))))))))

# Declared parameter types of a trait method instantiated at the receiver type.
def xa_tr_stub_ptys(ps, tp, dty, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        return xa_tr_stub_ptys(tail(ps), tp, dty, cons(xa_tr_subst_tp(tail(head(ps)), tp, dty), acc))

# Typed stub parameters `((p0 T0) (p1 T1) ...)` over a list of parameter types.
def xa_tr_stub_params(ptys, i, acc):
    if (pairp(ptys) is None):
        return reverse(acc)
    else:
        return xa_tr_stub_params(tail(ptys), (i + 1), cons([string_to_symbol(("p" + str(i))), head(ptys)], acc))

# Binds each argument of a stubbed call to a fresh `__xat_a<i>` temporary, returning the `let` binding list.
def xa_tr_stub_tmps(args, i, acc):
    if (pairp(args) is None):
        return reverse(acc)
    else:
        return xa_tr_stub_tmps(tail(args), (i + 1), cons([string_to_symbol(("__xat_a" + str(i))), head(args)], acc))

# Capability clause re-declaring a trait method's normalized effects (lowercase `!cap` names) on its stub type, or
# `!pure` when it is pure (omitting the 3rd `fn` slot would leave the stub unannotated and require `!dyn` in any
# module that also has escaping effectful closures).
def xa_tr_stub_caps(effs):
    if (effs is None):
        return sym("!pure")
    elif (tail(effs) is None):
        return string_to_symbol(head(effs))
    else:
        return xa_tr_syms(effs, None)

# Stands in for a trait method call on a template type variable inside the template's abstract check copy:
#   (let ((__xat_a0 arg0) ...)
#     (let ((__xat_stub (__xa_uniq nil (lambda ((p0 T0) ...) -> R (error ...)) '(fn (T0 ...) R !eff))))
#       (funcall __xat_stub __xat_a0 ...)))
# (the typed binder in the shape macro expansion gives every annotated `let`). The arguments are evaluated first,
# outside every generated binder, and the declared function type carries the method's exact signature and
# effects (`!pure` when pure) at that type variable, so the typechecker and capability checker see the call the
# trait declares while no impl is chosen. The copy is never called, so the stub body never runs.
def xa_tr_stub_call(mrec, tp, dty, args):
    ptys = xa_tr_stub_ptys(nth(2, mrec), tp, dty, None)
    rty = xa_tr_subst_tp(nth(3, mrec), tp, dty)
    fty = [sym("fn"), ptys, rty, xa_tr_stub_caps(nth(4, mrec))]
    lam = [
        sym("lambda"),
        xa_tr_stub_params(ptys, 0, None),
        sym("->"),
        rty,
        [sym("error"), ("unreachable trait method stub " + nth(1, mrec))]
    ]
    tmps = xa_tr_stub_tmps(args, 0, None)
    return [
        sym("let"),
        tmps,
        [
            sym("let"),
            [[sym("__xat_stub"), [sym("__xa_uniq"), None, lam, [sym("quote"), fty]]]],
            cons(sym("funcall"), cons(sym("__xat_stub"), xa_tr_binder_syms(tmps, None)))
        ]
    ]

# The binder symbols of a `let` binding list, in order.
def xa_tr_binder_syms(bnds, acc):
    if (pairp(bnds) is None):
        return reverse(acc)
    else:
        return xa_tr_binder_syms(tail(bnds), cons(head(head(bnds)), acc))

# Looks up the generated helper of one trait method at a concrete receiver type, named or structured.
def xa_tr_impl_hit(tlow, dty, hn, ctx):
    ident = xa_tr_ty_ident(dty)
    if (ident is None):
        return None
    else:
        return xa_avl_get(("im:" + (tlow + ("|" + (ident + ("|" + hn))))), ctx)

# Resolves a concrete trait-method call directly to its impl helper, with zero runtime dispatch. A receiver
# typed by a type parameter is only legal inside a template's abstract check copy, and only when the trait is
# among that variable's declared bounds; it becomes a typed stub there (`xa-tr-stub-call`). A structured
# receiver with no impl of its own shape goes to the parameterized impl of its constructor.
def xa_tr_rw_method(hn, args, tys, tps, ctx, st):
    tlow = tail(xa_avl_get(("m:" + hn), ctx))
    trec = tail(xa_avl_get(("t:" + tlow), ctx))
    tdisp = nth(0, trec)
    tp = nth(1, trec)
    mrec = xa_tr_find_method(nth(2, trec), hn)
    ps = nth(2, mrec)
    mdisp = nth(1, mrec)
    _ar = (
        True
        if al_equal(xa_list_len(args), xa_list_len(ps))
        else raise_err(("Type error: trait method " + (mdisp + (" expects " + (str(xa_list_len(ps)) + " arguments")))))
    )
    dty = nth(nth(5, mrec), tys)
    dname = xa_tr_tyname(dty)
    _u = (
        raise_err(("Type error: cannot infer the receiver type of trait method " + mdisp))
        if (dty is None)
        else True
    )
    tvar = (xa_sb_has_p(dname, tps) if al_truthy(dname) else None)
    _tv = (
        raise_err(("Type error: type parameter " + (dname + (" lacks required trait constraint " + tdisp))))
        if (al_truthy(tvar) and (xa_tr_tv_bound_p(dname, tlow, tps) is None))
        else True
    )
    rty = xa_tr_subst_tp(nth(3, mrec), tp, dty)
    _ck = xa_tr_chk_args(ps, tys, tp, dty, mdisp, 0)
    impl = (None if al_truthy(tvar) else xa_tr_impl_hit(tlow, dty, hn, ctx))
    if al_truthy(tvar):
        return [xa_tr_stub_call(mrec, tp, dty, args), rty, st]
    elif (not (impl is None)):
        return [cons(string_to_symbol(tail(impl)), args), rty, st]
    else:
        return xa_tr_rw_bmethod(hn, args, tps, ctx, st, tlow, tdisp, tp, mrec, dty, rty)

# Resolves a trait-method call whose receiver is a structured type through the parameterized impl of its
# constructor: the impl's type parameters are bound from the receiver, every element constraint is enforced,
# and the method template is monomorphized once per receiver type under the impl helper name of the shared
# naming contract (`(Ord (list i64))` reaches `__xat_impl_ord_list_i64_cmp`). A recursive call on the same
# receiver type finds that instance already queued, so the specialized body keeps its own tail recursion.
# Inside a template's abstract check copy the call becomes a typed stub instead, once the bounds of the
# template's own type variables are shown to cover the impl's element constraints.
def xa_tr_rw_bmethod(hn, args, tps, ctx, st, tlow, tdisp, tp, mrec, dty, rty):
    head_2 = (xa_tr_ty_head(dty) if (pairp(dty) and al_truthy(xa_proper_list_p(dty))) else None)
    pr = (None if (head_2 is None) else xa_avl_get(("p:" + (tlow + ("|" + head_2))), ctx))
    _im = (
        raise_err(("Type error: type " + (xa_tr_ty_disp_of(dty, ctx) + (" does not implement trait " + tdisp))))
        if (pr is None)
        else True
    )
    rec = tail(pr)
    targs = nth(1, rec)
    tas = tail(dty)
    _ar = (
        True
        if al_equal(xa_list_len(targs), xa_list_len(tas))
        else raise_err(("Type error: type " + (xa_tr_ty_show(dty) + (" does not implement trait " + tdisp))))
    )
    tyenv = xa_tr_zip_env(targs, tas, None)
    itps = nth(0, rec)
    itys = xa_tr_env_tys(itps, tyenv, None)
    if al_truthy(xa_tr_abs_p(tps)):
        _en = xa_tr_chk_entail(itps, itys, tps, ctx, tdisp)
        return [xa_tr_stub_call(mrec, tp, dty, args), rty, st]
    else:
        _el = xa_tr_chk_impls(itps, itys, ctx)
        _sp = xa_tr_chk_conc_supers(xa_tr_all_supers(tlow, ctx), dty, tdisp, ctx)
        comp = xa_tr_ty_comp(dty)
        _c = (
            raise_err(("Type error: type " + (xa_tr_ty_show(dty) + (" cannot instantiate trait " + tdisp))))
            if (comp is None)
            else True
        )
        tmpl = xa_tr_bimpl_name(tlow, xa_tr_zenc(head_2), hn)
        own = xa_avl_get(("io:" + tmpl), ctx)
        spec = xa_tr_impl_name_c(tlow, comp, hn)
        st1 = xa_tr_enqueue(tmpl, spec, [xa_tr_ty_ident(dty)], itys, tyenv, (None if (own is None) else tail(own)), st)
        return [cons(string_to_symbol(spec), args), rty, st1]

# Re-checks every supertrait obligation at the concrete type one parameterized impl is instantiated for. Pass
# A proves the obligation structurally over the whole constructor; this proves it again for the exact element
# types the call supplies, so `(cmp (list (make-NoEq 1)) ...)` is rejected when `NoEq` has no `Eq` impl even
# though `(list a)` does have one for every `a` that is `Eq`.
def xa_tr_chk_conc_supers(ss, dty, tdisp, ctx):
    if (ss is None):
        return True
    elif al_truthy(xa_tr_has_impl_p(head(ss), dty, ctx, 0)):
        return xa_tr_chk_conc_supers(tail(ss), dty, tdisp, ctx)
    else:
        raise RuntimeError(("Type error: type " + (xa_tr_ty_show(dty) + (" must implement supertrait " + (xa_tr_trait_disp(head(ss), ctx) + (" required by " + tdisp))))))

# Requires every trait of a callee constraint among the bounds of the template type variable bound to it.
def xa_tr_chk_tv_traits(traits, nm, tps):
    if (traits is None):
        return True
    elif al_truthy(xa_tr_tv_bound_p(nm, string_downcase(head(traits)), tps)):
        return xa_tr_chk_tv_traits(tail(traits), nm, tps)
    else:
        raise RuntimeError(("Type error: type parameter " + (nm + (" lacks required trait constraint " + head(traits)))))

# Entailment of one constraint by an open type argument inside a template's abstract check copy: the type's
# constructor must carry a parameterized impl of the trait. The impl's own element constraints are enforced
# when an instance is built, at the concrete types the caller supplies there.
def xa_tr_chk_abs_traits(traits, ty, ctx):
    h = (xa_tr_ty_head(ty) if (pairp(ty) and al_truthy(xa_proper_list_p(ty))) else None)
    if (h is None):
        raise RuntimeError(("Type error: type " + (xa_tr_ty_show(ty) + " cannot instantiate a trait-constrained type parameter")))
    else:
        return xa_tr_chk_abs_loop(traits, ty, h, ctx)

# Checks one open type argument against each trait of a bound, by the parameterized impls of its constructor.
def xa_tr_chk_abs_loop(traits, ty, h, ctx):
    if (traits is None):
        return True
    elif al_truthy(xa_sb_has_p(("p:" + (string_downcase(head(traits)) + ("|" + h))), ctx)):
        return xa_tr_chk_abs_loop(tail(traits), ty, h, ctx)
    else:
        raise RuntimeError(("Type error: type " + (xa_tr_ty_show(ty) + (" does not implement trait " + head(traits)))))

# Checks the trait constraints of one constrained generic call made inside a template's abstract check copy: a
# type argument that is one of the template's own type variables must carry every trait the callee requires
# (bounded polymorphism), a concrete one must be a named type implementing each of them, and a structured one
# must have a parameterized impl of each.
def xa_tr_chk_entail(cps, tys, tps, ctx, fname):
    if (cps is None):
        return True
    else:
        ty = head(tys)
        nm = xa_tr_tyname(ty)
        _c = (xa_tr_chk_tv_traits(tail(head(cps)), nm, tps) if (al_truthy(nm) and al_truthy(xa_sb_has_p(nm, tps))) else (xa_tr_chk_one_impl(tail(head(cps)), ty, ctx) if (not (nm is None)) else (xa_tr_chk_abs_traits(tail(head(cps)), ty, ctx) if pairp(ty) else raise_err(("Type error: type " + (xa_tr_ty_show(ty) + (" cannot instantiate type parameter " + (head(head(cps)) + (" of " + fname)))))))))
        return xa_tr_chk_entail(tail(cps), tail(tys), tps, ctx, fname)

# Rewrites a call of a constrained generic to its monomorphized instance, queueing the instance. Inside a
# template's abstract check copy the call goes to the callee's own check copy instead, once the bounds of the
# template's type variables are shown to cover the callee's constraints; no instance is queued from there.
def xa_tr_rw_generic(hn, args, tys, tps, ctx, st):
    g = tail(xa_avl_get(("g:" + hn), ctx))
    ps = nth(2, g)
    cps = nth(8, g)
    tpset = nth(9, g)
    _ar = (
        True
        if al_equal(xa_list_len(args), xa_list_len(ps))
        else raise_err(("Type error: constrained generic " + (hn + (" expects " + (str(xa_list_len(ps)) + " arguments")))))
    )
    tyenv = xa_tr_unify_params(ps, tys, tpset, None)
    tyargs = xa_tr_cp_types(cps, tyenv, hn, None)
    rty = (xa_tr_inst_ty(nth(4, g), tyenv, tpset) if al_truthy(nth(3, g)) else None)
    if al_truthy(xa_tr_abs_p(tps)):
        _en = xa_tr_chk_entail(cps, tyargs, tps, ctx, hn)
        return [cons(string_to_symbol(xa_tr_chk_name(hn)), args), rty, st]
    else:
        idents = xa_tr_cp_idents(tyargs, cps, hn, None)
        _im = xa_tr_chk_impls(cps, tyargs, ctx)
        spec = xa_tr_spec_name(hn, xa_tr_cp_comps(tyargs, cps, hn, None))
        st1 = xa_tr_enqueue(hn, spec, idents, tyargs, None, None, st)
        return [cons(string_to_symbol(spec), args), rty, st1]

# Tests whether a substituted type still mentions an unbound type parameter, making it unusable.
def xa_tr_ty_open_p(ty, tpset):
    return xa_tr_ty_open_loop([ty], tpset)

# Explicit-stack scan for leftover type parameters inside a substituted type expression.
def xa_tr_ty_open_loop(stk, tpset):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if (x is None):
            return xa_tr_ty_open_loop(rem, tpset)
        elif symbolp(x):
            if al_truthy(xa_sb_has_p(string_downcase(str(x)), tpset)):
                return True
            else:
                return xa_tr_ty_open_loop(rem, tpset)
        elif pairp(x):
            return xa_tr_ty_open_loop(cons(head(x), cons(tail(x), rem)), tpset)
        else:
            return xa_tr_ty_open_loop(rem, tpset)

# Rewrites one call form, resolving trait methods and constrained generics by their argument types.
def xa_tr_rw_call(hn, e, env, tps, ctx, st):
    r = xa_tr_rw_args(tail(e), env, tps, ctx, st, None, None)
    if al_truthy(xa_tr_env_has_p(hn, env)):
        return [cons(head(e), nth(0, r)), None, nth(2, r)]
    elif al_truthy(xa_sb_has_p(("f:" + hn), ctx)):
        return [cons(head(e), nth(0, r)), xa_tr_call_ty(hn, nth(1, r), nth(0, r), ctx), nth(2, r)]
    elif al_truthy(xa_sb_has_p(("m:" + hn), ctx)):
        return xa_tr_rw_method(hn, nth(0, r), nth(1, r), tps, ctx, nth(2, r))
    elif al_truthy(xa_sb_has_p(("g:" + hn), ctx)):
        return xa_tr_rw_generic(hn, nth(0, r), nth(1, r), tps, ctx, nth(2, r))
    elif (string_find(hn, "__xat__chk", 0) >= 0):
        raise RuntimeError(("Trait error: forbidden internal compiler name " + (hn + ": a template check copy is never callable")))
    else:
        return [cons(head(e), nth(0, r)), xa_tr_call_ty(hn, nth(1, r), nth(0, r), ctx), nth(2, r)]

# Rewrites a `lambda`, binding its parameters before walking the body. Inside a specialization the parameter and
# return annotations are instantiated at the concrete types.
def xa_tr_rw_lambda(hd, args, env, tps, ctx, st):
    lh = xa_parse_lambda_hdr(args)
    sub = xa_tr_sub_of(tps)
    lps = xa_tr_subst_plist(nth(0, lh), sub)
    lret = (nth(3, lh) if (sub is None) else xa_tr_subst_env(nth(3, lh), sub))
    benv = xa_tr_params_env(lps, env)
    r = xa_tr_rw_body(nth(4, lh), benv, tps, ctx, st, None)
    pfx = ([hd, lps, sym("->"), lret] if al_truthy(nth(2, lh)) else [hd, lps])
    return [xa_append_fast(pfx, nth(0, r)), None, nth(2, r)]

# Rewrites `bind` / `mv-let`: the producer under the enclosing scope, the body with every bare or typed `(x T)`
# binder in scope at its declared type (instantiated inside a specialization); the form takes the body's type.
def xa_tr_rw_bind(hd, args, e, env, tps, ctx, st):
    if ((pairp(args) and pairp(tail(args))) is None):
        return [e, None, st]
    else:
        bnds = xa_tr_subst_plist(head(args), xa_tr_sub_of(tps))
        rp = xa_tr_rw_expr(nth(1, args), env, tps, ctx, st)
        benv = (
            xa_tr_params_env(bnds, env)
            if al_truthy(xa_proper_list_p(bnds))
            else xa_tr_pat_env([bnds], env)
        )
        r = xa_tr_rw_body(tail(tail(args)), benv, tps, ctx, nth(2, rp), None)
        return [cons(hd, cons(bnds, cons(nth(0, rp), nth(0, r)))), nth(1, r), nth(2, r)]

# Rewrites `__xa_uniq`, instantiating its quoted type annotation inside a specialization.
def xa_tr_rw_uniq(hd, args, env, tps, ctx, st):
    r = xa_tr_rw_args(args, env, tps, ctx, st, None, None)
    q0 = xa_nth_safe(2, args)
    qq = (pairp(q0) and (symbolp(head(q0)) and (al_equal(str(head(q0)), "quote") and pairp(tail(q0)))))
    sub = xa_tr_sub_of(tps)
    q = ([sym("quote"), xa_tr_subst_env(nth(1, q0), sub)] if (al_truthy(qq) and al_truthy(sub)) else q0)
    ra = nth(0, r)
    na = (
        cons(head(ra), cons(nth(1, ra), cons(q, tail(tail(tail(ra))))))
        if (al_truthy(qq) and al_truthy(sub))
        else ra
    )
    return [cons(hd, na), (nth(1, q) if al_truthy(qq) else xa_nth_safe(1, nth(1, r))), nth(2, r)]

# Rewrites one compound form, dispatching the binding forms before ordinary calls.
def xa_tr_rw_form(hd, hn, args, e, env, tps, ctx, st):
    if al_truthy(xa_str_in(hn, "quote", "__xa_vec_lit")):
        return [e, (xa_tr_quote_ty(args) if al_equal(hn, "quote") else sym("vec")), st]
    elif al_truthy(xa_str_in(hn, "let", "let*", "par-let")):
        seq = al_equal(hn, "let*")
        rb = xa_tr_rw_bnds(head(args), env, env, seq, tps, ctx, st, None)
        r = xa_tr_rw_body(tail(args), nth(1, rb), tps, ctx, nth(2, rb), None)
        return [cons(hd, cons(nth(0, rb), nth(0, r))), nth(1, r), nth(2, r)]
    elif al_equal(hn, "lambda"):
        return xa_tr_rw_lambda(hd, args, env, tps, ctx, st)
    elif al_truthy(xa_str_in(hn, "mv-let", "bind")):
        return xa_tr_rw_bind(hd, args, e, env, tps, ctx, st)
    elif al_equal(hn, "if"):
        r = xa_tr_rw_args(args, env, tps, ctx, st, None, None)
        return [
            cons(hd, nth(0, r)),
            (
                xa_tr_join_ty(nth(1, nth(1, r)), nth(2, nth(1, r)))
                if al_equal(xa_list_len(args), 3)
                else None
            ),
            nth(2, r)
        ]
    elif al_equal(hn, "cond"):
        r = xa_tr_rw_cls(args, env, tps, ctx, st, None, None, True)
        return [cons(hd, nth(0, r)), nth(1, r), nth(2, r)]
    elif al_equal(hn, "case"):
        rk = xa_tr_rw_expr(head(args), env, tps, ctx, st)
        r = xa_tr_rw_case_cls(tail(args), xa_tr_case_tag_var(head(args)), env, tps, ctx, nth(2, rk), None)
        return [cons(hd, cons(nth(0, rk), nth(0, r))), None, nth(1, r)]
    elif al_equal(hn, "match"):
        rk = xa_tr_rw_expr(head(args), env, tps, ctx, st)
        r = xa_tr_rw_match_cls(tail(args), env, tps, ctx, nth(2, rk), None)
        return [cons(hd, cons(nth(0, rk), nth(0, r))), None, nth(1, r)]
    elif al_equal(hn, "recv-match"):
        r = xa_tr_rw_match_cls(args, env, tps, ctx, st, None)
        return [cons(hd, nth(0, r)), None, nth(1, r)]
    elif al_truthy(xa_str_in(hn, "progn", "with-arena", "catch-return")):
        r = xa_tr_rw_body(args, env, tps, ctx, st, None)
        return [cons(hd, nth(0, r)), nth(1, r), nth(2, r)]
    elif al_equal(hn, "__xa_uniq"):
        return xa_tr_rw_uniq(hd, args, env, tps, ctx, st)
    else:
        return xa_tr_rw_call(hn, e, env, tps, ctx, st)

# Receiver type of an integer literal during trait dispatch, matching `xa-typ-int-lit-type` exactly: a 61-bit
# fixnum is `i64`; a BigInt literal still inside the signed 64-bit window stays unknown, because the
# `allowbig` codegen path legitimately takes one where an `i64` is declared; anything wider is the exact
# `int`, so `(sq 1000000000000000000000000)` dispatches to `(impl (Dbl int) ...)` instead of failing to infer
# a receiver at all.
def xa_tr_lit_ty(e):
    if al_truthy(xa_fixnum_fits(e)):
        return sym("i64")
    elif ((e >= -9223372036854775808) and (e <= 9223372036854775807)):
        return None
    else:
        return sym("int")

# Rewrites one expression, returning `(rewritten-form inferred-type state)`.
def xa_tr_rw_expr(e, env, tps, ctx, st):
    if (e is None):
        return [e, None, st]
    elif stringp(e):
        return [e, sym("str"), st]
    elif f64p(e):
        return [e, sym("f64"), st]
    elif numberp(e):
        return [e, xa_tr_lit_ty(e), st]
    elif symbolp(e):
        s = string_downcase(str(e))
        if (al_truthy(xa_sb_has_p(("m:" + s), ctx)) and (xa_tr_env_has_p(s, env) is None)):
            raise RuntimeError(("Unbound variable: " + s))
        else:
            return [e, (sym("bool") if al_equal(s, "t") else xa_tr_env_ty(s, env)), st]
    elif (pairp(e) is None):
        return [e, None, st]
    elif (symbolp(head(e)) is None):
        r = xa_tr_rw_args(e, env, tps, ctx, st, None, None)
        return [nth(0, r), None, nth(2, r)]
    else:
        return xa_tr_rw_form(head(e), string_downcase(str(head(e))), tail(e), e, env, tps, ctx, st)

# Validates a `(a Trait ...)` constraint list and returns its trait names.
def xa_tr_cnames(xs, fname, nm, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) and symbolp(head(xs)) and (al_bool((head(xs) is None)) is None)):
        return xa_tr_cnames(tail(xs), fname, nm, cons(str(head(xs)), acc))
    else:
        raise RuntimeError(("Type error: invalid trait constraint on type parameter " + (nm + (" of " + fname))))

# Collects the trait-constrained type parameters of one `def` header in declaration order.
def xa_tr_hdr_cparams(ps, fname, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    elif pairp(head(ps)):
        return xa_tr_hdr_cparams(tail(ps), fname, cons(
            cons(
                string_downcase(str(head(head(ps)))),
                xa_tr_cnames(tail(head(ps)), fname, str(head(head(ps))), None)
            ),
            acc
        ))
    else:
        return xa_tr_hdr_cparams(tail(ps), fname, acc)

# Fails closed when a constraint names a trait the program never declared.
def xa_tr_chk_traits(traits, nm, fname, ctx):
    if (traits is None):
        return True
    elif al_truthy(xa_sb_has_p(("t:" + string_downcase(head(traits))), ctx)):
        return xa_tr_chk_traits(tail(traits), nm, fname, ctx)
    else:
        raise RuntimeError(("Type error: unknown trait " + (head(traits) + (" in constraint on type parameter " + (nm + (" of " + fname))))))

# Validates every constraint of one constrained generic header.
def xa_tr_chk_cparams(cps, fname, ctx):
    if (cps is None):
        return True
    else:
        _c = xa_tr_chk_traits(tail(head(cps)), head(head(cps)), fname, ctx)
        return xa_tr_chk_cparams(tail(cps), fname, ctx)

# Bounds of one constrained type parameter with the transitive supertraits of each declared bound appended, so
# a `(a Ord)` parameter of a generic whose trait declares `:super (Eq a)` also carries `Eq`: its body may call
# a supertrait method on `a` directly and pass `a` on to a generic constrained by the supertrait alone.
def xa_tr_close_bounds(traits, ctx):
    return xa_tr_close_bounds_loop(traits, ctx, reverse(traits))

# Appends the supertrait closure of each declared bound onto the reversed bound list.
def xa_tr_close_bounds_loop(todo, ctx, acc):
    if (todo is None):
        return reverse(acc)
    else:
        return xa_tr_close_bounds_loop(tail(todo), ctx, xa_tr_push_supers(xa_tr_all_supers(string_downcase(head(todo)), ctx), ctx, acc))

# Pushes one supertrait closure onto a reversed bound list, skipping the traits it already names.
def xa_tr_push_supers(ss, ctx, acc):
    if (ss is None):
        return acc
    else:
        return xa_tr_push_supers(tail(ss), ctx, (
            acc
            if al_truthy(xa_tr_eff_member_p(head(ss), xa_tr_low_list(acc, None)))
            else cons(xa_tr_trait_disp(head(ss), ctx), acc)
        ))

# Closes the bounds of every constrained type parameter of one generic header under supertraits.
def xa_tr_cps_with_supers(cps, ctx, acc):
    if (cps is None):
        return reverse(acc)
    else:
        return xa_tr_cps_with_supers(tail(cps), ctx, cons(cons(head(head(cps)), xa_tr_close_bounds(tail(head(cps)), ctx)), acc))

# Records one definition as either a constrained generic template or a plain callable signature. Slot 11 keeps
# the header's effect parameters, which `xa-parse-fn-hdr` reports apart from the type parameters of slot 10 and
# which every specialization must re-declare for its own `!e` capability spec to parse. A method template of a
# parameterized impl is always recorded as a template, even when the impl constrains none of its type
# parameters, so one worklist monomorphizes constrained and unconstrained blanket impls alike.
def xa_tr_add_sig(f, ctx):
    hdr = nth(1, f)
    hi = xa_parse_fn_hdr(hdr, "Function error")
    fname = nth(0, hi)
    alltp = nth(2, hi)
    eps = nth(3, hi)
    tpset = xa_str_list_to_avl(alltp, None)
    cps0 = (xa_tr_hdr_cparams(tail(hdr), fname, None) if pairp(hdr) else None)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    ret = (nth(1, sig) if al_truthy(nth(0, sig)) else None)
    if ((cps0 is None) and (xa_tr_bimpl_name_p(fname) is None)):
        return xa_avl_put(
            ("f:" + fname),
            [nth(2, f), (None if al_truthy(xa_tr_ty_open_p(ret, tpset)) else ret), tpset, ret],
            ctx
        )
    else:
        _c = xa_tr_chk_cparams(cps0, fname, ctx)
        return xa_avl_put(
            ("g:" + fname),
            [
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

# Collects every definition signature of the expanded program before monomorphization runs, reading a definition
# left wrapped by module flattening through its `__xa_mod_top` wrapper, and records macro and FFI import names
# (`x:`) so no trait method can take one.
def xa_tr_collect_sigs(forms, ctx):
    if (forms is None):
        return ctx
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and
                al_equal(head(f0), sym("__xa_mod_top")) and
                pairp(tail(f0)) and
                pairp(tail(tail(f0))))
            else f0
        )
        hn = (string_downcase(str(head(f))) if (pairp(f) and symbolp(head(f))) else "")
        if (al_truthy(xa_str_in(hn, "defun", "defun-local", "def", "def-")) and
            pairp(tail(f)) and
            pairp(tail(tail(f)))):
            return xa_tr_collect_sigs(tail(forms), xa_tr_add_sig(f, ctx))
        elif (al_truthy(xa_str_in(hn, "defmacro", "extern-c")) and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            (not (nth(1, f) is None))):
            return xa_tr_collect_sigs(tail(forms), xa_avl_put(("x:" + string_downcase(str(nth(1, f)))), True, ctx))
        else:
            return xa_tr_collect_sigs(tail(forms), ctx)

# Lowercase names of the top-level `defmacro` forms of a program.
def xa_tr_macro_names(forms, acc):
    if (forms is None):
        return acc
    elif (pairp(head(forms)) and
        symbolp(head(head(forms))) and
        pairp(tail(head(forms))) and
        al_equal(string_downcase(str(head(head(forms)))), "defmacro") and
        symbolp(nth(1, head(forms))) and
        (not (nth(1, head(forms)) is None))):
        return xa_tr_macro_names(tail(forms), xa_avl_put(string_downcase(str(nth(1, head(forms)))), True, acc))
    else:
        return xa_tr_macro_names(tail(forms), acc)

# First `(method . trait)` of the top-level `trait` forms (and of the `__xa_trait_meta` records seeded from sibling
# interfaces) whose method name is a user macro, or nil.
def xa_tr_macro_hit(forms, mset):
    if (forms is None):
        return None
    elif (pairp(head(forms)) and symbolp(head(head(forms))) and pairp(tail(head(forms)))):
        f = head(forms)
        hn = string_downcase(str(head(f)))
        hit = (xa_tr_macro_hit_ms(tail(tail(f)), string_downcase(str(head(nth(1, f)))), mset, None) if (al_equal(hn, "trait") and pairp(nth(1, f)) and symbolp(head(nth(1, f)))) else (xa_tr_macro_hit_ms(nth(4, f), nth(1, f), mset, True) if (al_equal(hn, "__xa_trait_meta") and pairp(tail(tail(tail(tail(f))))) and stringp(nth(1, f))) else None))
        if (hit is None):
            return xa_tr_macro_hit(tail(forms), mset)
        else:
            return hit
    else:
        return xa_tr_macro_hit(tail(forms), mset)

# First method of one trait's method list (source signatures, or metadata tuples when `meta`) named like a macro.
def xa_tr_macro_hit_ms(ms, tlow, mset, meta):
    if (pairp(ms) is None):
        return None
    else:
        m = head(ms)
        nm = (string_downcase(head(m)) if (al_truthy(meta) and pairp(m) and stringp(head(m))) else (string_downcase(str(head(m))) if ((meta is None) and pairp(m) and symbolp(head(m)) and (not (head(m) is None))) else None))
        if (al_truthy(nm) and al_truthy(xa_sb_has_p(nm, mset))):
            return cons(nm, tlow)
        else:
            return xa_tr_macro_hit_ms(tail(ms), tlow, mset, meta)

# Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is in `mset`.
def xa_tr_chk_macro_set(forms, ifm, mset):
    if (mset is None):
        return True
    else:
        hit = xa_tr_macro_hit((forms if (ifm is None) else xa_append_fast(forms, ifm)), mset)
        if (hit is None):
            return True
        else:
            raise RuntimeError(("Trait error: method " + (head(hit) + (" of trait " + (tail(hit) + (" collides with the definition of " + (head(hit) + " in this unit")))))))

# Rejects a trait method named like a user macro before user macros are expanded and stripped: the macro would
# silently rewrite every call of the method (and, through a seeded trait, a sibling unit's method) into its
# expansion. Runs on the forms `xa-expand-user-macros-if` receives, with the sibling interface's metadata.
def xa_tr_chk_macro_collide(forms, ifm):
    return xa_tr_chk_macro_set(forms, ifm, xa_tr_macro_names(forms, None))

# Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is bound by an
# unqualified top-level `(import ...)` in `unqual` (`name -> (mod . "mod/name")`).
def xa_tr_chk_unqual_imports(forms, ifm, unqual):
    if (unqual is None):
        return True
    else:
        hit = xa_tr_macro_hit((forms if (ifm is None) else xa_append_fast(forms, ifm)), unqual)
        if (hit is None):
            return True
        else:
            uhit = xa_avl_get(head(hit), unqual)
            qn = (head(hit) if (uhit is None) else tail(tail(uhit)))
            raise RuntimeError(("Trait error: method " + (head(hit) + (" of trait " + (tail(hit) + (" collides with imported " + (qn + " in this unit")))))))

# Fails closed when a trait method takes the name of a definition, macro or FFI import of this unit (generated
# struct and ADT helpers included), or a builtin, module-qualified or reserved name. A trait seeded from a
# sibling unit's interface is checked as well: calls resolve by head name, so such a method would silently
# capture every call of the existing function in this unit, a private `def-` helper or a builtin alike.
def xa_tr_chk_collisions(ks, ctx):
    if (ks is None):
        return True
    elif ((al_len(head(ks)) > 2) and al_equal(al_sub(head(ks), 0, 2), "m:")):
        nm = al_sub(head(ks), 2, al_len(head(ks)))
        tlow = tail(xa_avl_get(head(ks), ctx))
        if ((xa_tr_qual_name_ok_p(nm) is None) or
            al_truthy(xa_tr_reserved_name_p(nm)) or
            al_truthy(xa_tr_builtin_name_p(xa_tr_base_name(nm)))):
            raise RuntimeError(("Trait error: invalid method name " + (nm + (" in trait " + tlow))))
        elif (al_truthy(xa_sb_has_p(("f:" + nm), ctx)) or
            al_truthy(xa_sb_has_p(("g:" + nm), ctx)) or
            al_truthy(xa_sb_has_p(("x:" + nm), ctx))):
            raise RuntimeError(("Trait error: method " + (nm + (" of trait " + (tlow + (" collides with the definition of " + (nm + " in this unit")))))))
        else:
            return xa_tr_chk_collisions(tail(ks), ctx)
    else:
        return xa_tr_chk_collisions(tail(ks), ctx)

# Splits a declared return spec into `(type . refinement-predicate)`: a two-element `(T pred)` whose predicate
# mentions `result` or starts with a comparison or type predicate (the shapes `xa-split-ret-refinement-tp` reads as
# refinements) yields its predicate; any other spec yields `(spec . nil)`.
def xa_tr_split_ret(rawret):
    if (pairp(rawret) and
        al_truthy(xa_proper_list_p(rawret)) and
        pairp(tail(rawret)) and
        (tail(tail(rawret)) is None) and
        pairp(nth(1, rawret)) and
        symbolp(head(rawret)) and
        (not (head(rawret) is None)) and
        (xa_str_in(string_downcase(str(head(rawret))), "values", "fn", "struct", "?", "tuple") is None) and
        (al_truthy(xa_ret_mentions_result_p(nth(1, rawret))) or
            al_truthy(xa_ret_pred_head_p(nth(1, rawret))))):
        return cons(head(rawret), nth(1, rawret))
    else:
        return cons(rawret, None)

# Rewrites the refinement predicate of every `(x T pred)` parameter under the parameter environment, so a trait
# call inside an inline refinement resolves like one in the body.
def xa_tr_rw_prefs(ps, env, tps, ctx, st, acc):
    if (pairp(ps) is None):
        return [reverse(acc), st]
    else:
        p = head(ps)
        if (pairp(p) and al_truthy(xa_proper_list_p(p)) and pairp(tail(p)) and pairp(tail(tail(p)))):
            r = xa_tr_rw_expr(nth(2, p), env, tps, ctx, st)
            return xa_tr_rw_prefs(tail(ps), env, tps, ctx, nth(2, r), cons(cons(head(p), cons(nth(1, p), cons(nth(0, r), tail(tail(tail(p)))))), acc))
        else:
            return xa_tr_rw_prefs(tail(ps), env, tps, ctx, st, cons(p, acc))

# Rewrites the leading `requires` / `ensures` / `decreases` clauses of a definition body, an `ensures` clause seeing
# `result` at the declared return type through `renv`; returns `(clauses remaining-body state)`.
def xa_tr_rw_ctrs(body, env, renv, tps, ctx, st, acc):
    if (pairp(body) and
        pairp(head(body)) and
        symbolp(head(head(body))) and
        (not (head(head(body)) is None)) and
        al_truthy(xa_str_in(string_downcase(str(head(head(body)))), "requires", "ensures", "decreases"))):
        c = head(body)
        r = xa_tr_rw_args(tail(c), (renv if al_equal(string_downcase(str(head(c))), "ensures") else env), tps, ctx, st, None, None)
        return xa_tr_rw_ctrs(tail(body), env, renv, tps, ctx, nth(2, r), cons(cons(head(c), nth(0, r)), acc))
    else:
        return [reverse(acc), body, st]

# Rewrites a definition's signature and body: parameter refinements, the return refinement `rpred` and the leading
# contract clauses (both seeing `result` at the declared return type `rty`), then the body. Returns
# `(params return-predicate body state)`.
def xa_tr_rw_sig_body(ps, body, env, rty, rpred, tps, ctx, st):
    pr = xa_tr_rw_prefs(ps, env, tps, ctx, st, None)
    renv = xa_avl_put("result", rty, env)
    rr = (
        [None, None, nth(1, pr)]
        if (rpred is None)
        else xa_tr_rw_expr(rpred, renv, tps, ctx, nth(1, pr))
    )
    cr = xa_tr_rw_ctrs(body, env, renv, tps, ctx, nth(2, rr), None)
    br = xa_tr_rw_body(nth(1, cr), env, tps, ctx, nth(2, cr), None)
    return [nth(0, pr), nth(0, rr), xa_append_fast(nth(0, cr), nth(0, br)), nth(2, br)]

# Rewrites one ordinary definition under its parameter environment: inline refinements, contracts and body.
def xa_tr_rw_def(f, hi, ctx, st):
    ps = nth(2, f)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    spl = (xa_tr_split_ret(nth(1, sig)) if al_truthy(nth(0, sig)) else cons(None, None))
    r = xa_tr_rw_sig_body(ps, nth(4, sig), xa_tr_params_env(ps, None), head(spl), tail(spl), xa_str_list_to_avl(nth(2, hi), None), ctx, st)
    ret = (nth(1, sig) if (tail(spl) is None) else [head(spl), nth(1, r)])
    tail_2 = (cons(nth(3, sig), nth(2, r)) if al_truthy(nth(2, sig)) else nth(2, r))
    full = (cons(sym("->"), cons(ret, tail_2)) if al_truthy(nth(0, sig)) else tail_2)
    return [cons(head(f), cons(nth(1, f), cons(nth(0, r), full))), nth(3, r)]

# Builds one monomorphized instance of a constrained generic, rewriting its body at the bound types. The
# specialized header keeps the unconstrained type parameters and every effect parameter of the template, so a
# `!e` capability spec carried over from the template still names a declared effect variable. The body is
# walked with the concrete substitution in `tps`, so its local `let`, `lambda`, `bind` and `__xa_uniq`
# annotations are instantiated as well as its header. An instance of a parameterized impl's method template
# carries its own complete substitution, which binds every type parameter of the template and leaves none
# abstract in the generated helper.
def xa_tr_make_spec(it, ctx, st):
    fnlow = nth(0, it)
    g = tail(xa_avl_get(("g:" + fnlow), ctx))
    cps = nth(8, g)
    benv = xa_nth_safe(4, it)
    tyenv = (xa_tr_bind_cps(cps, nth(2, it), None) if (benv is None) else benv)
    rest = (xa_tr_free_tps(nth(10, g), cps, None) if (benv is None) else None)
    hps = xa_append_fast(xa_tr_syms(rest, None), xa_tr_eff_syms(nth(11, g), None))
    nps = xa_tr_subst_params(nth(2, g), tyenv, None)
    nhdr = (string_to_symbol(nth(1, it)) if (hps is None) else cons(string_to_symbol(nth(1, it)), hps))
    spl = (xa_tr_split_ret(nth(4, g)) if al_truthy(nth(3, g)) else cons(None, None))
    rty = xa_tr_subst_env(head(spl), tyenv)
    r = xa_tr_rw_sig_body(nps, nth(7, g), xa_tr_params_env(nps, None), rty, tail(spl), xa_avl_put(" ?sub", tyenv, xa_str_list_to_avl(rest, None)), ctx, [nth(0, st), nth(1, st), nth(3, it)])
    ret = (rty if (tail(spl) is None) else [rty, nth(1, r)])
    tail_2 = (cons(nth(6, g), nth(2, r)) if al_truthy(nth(5, g)) else nth(2, r))
    full = (cons(sym("->"), cons(ret, tail_2)) if al_truthy(nth(3, g)) else tail_2)
    st2 = nth(3, r)
    return cons(cons(nth(0, g), cons(nhdr, cons(nth(0, r), full))), [nth(0, st2), nth(1, st2), nth(2, st)])

# Lowercase trait bounds of one type parameter of a template, or `t` when the template leaves it unconstrained.
def xa_tr_bounds_of(nm, cps):
    if (cps is None):
        return True
    elif al_equal(nm, head(head(cps))):
        return xa_tr_low_list(tail(head(cps)), None)
    else:
        return xa_tr_bounds_of(nm, tail(cps))

# Lowercases every name of a list.
def xa_tr_low_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_tr_low_list(tail(xs), cons(string_downcase(head(xs)), acc))

# Maps every type parameter of a template to its bounds for the abstract-mode rewriter.
def xa_tr_abs_tps(alltp, cps, acc):
    if (alltp is None):
        return acc
    else:
        return xa_tr_abs_tps(tail(alltp), cps, xa_avl_put(head(alltp), xa_tr_bounds_of(head(alltp), cps), acc))

# Builds the abstract check copy `<fn>__xat__chk` of a constrained generic template: the template with its type
# variables kept abstract (constraints dropped) and its body rewritten in abstract mode, where a trait call on a
# type variable must be covered by that variable's bounds and becomes a typed stub, and a constrained generic
# call checks its constraints and calls the callee's own check copy. Emitted as a private definition, the copy
# is typechecked and capability-checked like any dead code, so a template is checked even when nothing calls
# it, while the tree shaker drops the copy from the binary; nothing ever calls it.
def xa_tr_make_chk(fnlow, ctx, st):
    g = tail(xa_avl_get(("g:" + fnlow), ctx))
    alltp = nth(10, g)
    tps = xa_avl_put(" ?abs", True, xa_tr_abs_tps(alltp, nth(8, g), None))
    hps = xa_append_fast(xa_tr_syms(alltp, None), xa_tr_eff_syms(nth(11, g), None))
    nhdr = cons(string_to_symbol(xa_tr_chk_name(fnlow)), hps)
    spl = (xa_tr_split_ret(nth(4, g)) if al_truthy(nth(3, g)) else cons(None, None))
    r = xa_tr_rw_sig_body(nth(2, g), nth(7, g), xa_tr_params_env(nth(2, g), None), head(spl), tail(spl), tps, ctx, st)
    ret = (nth(4, g) if (tail(spl) is None) else [head(spl), nth(1, r)])
    tail_2 = (cons(nth(6, g), nth(2, r)) if al_truthy(nth(5, g)) else nth(2, r))
    full = (cons(sym("->"), cons(ret, tail_2)) if al_truthy(nth(3, g)) else tail_2)
    return [cons(sym("defun-local"), cons(nhdr, cons(nth(0, r), full))), nth(3, r)]

# Drains the specialization worklist, emitting each instance and queueing the ones it reaches.
def xa_tr_drain(st, ctx, acc):
    if (nth(1, st) is None):
        return cons(reverse(acc), st)
    else:
        it = head(nth(1, st))
        r = xa_tr_make_spec(it, ctx, [nth(0, st), tail(nth(1, st)), nth(2, st)])
        return xa_tr_drain(tail(r), ctx, cons(head(r), acc))

# Walks the top level, replacing each constrained generic template by its abstract check copy and rewriting
# every other definition and expression; a form left wrapped by module flattening is rewritten inside its
# `__xa_mod_top` wrapper the same way.
def xa_tr_rw_top(forms, ctx, st, acc):
    if (forms is None):
        return [reverse(acc), st]
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if (al_truthy(xa_str_in(hn, "defun", "defun-local", "def", "def-")) and pairp(tail(tail(f)))):
                hi = xa_parse_fn_hdr(nth(1, f), "Function error")
                r = (
                    xa_tr_make_chk(nth(0, hi), ctx, st)
                    if al_truthy(xa_sb_has_p(("g:" + nth(0, hi)), ctx))
                    else xa_tr_rw_def(f, hi, ctx, st)
                )
                return xa_tr_rw_top(tail(forms), ctx, nth(1, r), cons(nth(0, r), acc))
            elif al_truthy(xa_str_in(
                hn,
                "export",
                "extern-c",
                "export-c",
                "defmacro",
                "__xa_mod_priv_meta",
                "__xa_type_meta",
                "__xa_struct_meta",
                "__xa_data_meta"
            )):
                return xa_tr_rw_top(tail(forms), ctx, st, cons(f, acc))
            elif (al_equal(hn, "__xa_mod_top") and pairp(tail(tail(f)))):
                r = xa_tr_rw_top1([nth(2, f)], ctx, st)
                return xa_tr_rw_top(tail(forms), ctx, nth(1, r), cons([sym("__xa_mod_top"), nth(1, f), head(nth(0, r))], acc))
            else:
                r = xa_tr_rw_expr(f, None, None, ctx, st)
                return xa_tr_rw_top(tail(forms), ctx, nth(2, r), cons(nth(0, r), acc))
        else:
            return xa_tr_rw_top(tail(forms), ctx, st, cons(f, acc))

# Indirection keeping `xa-tr-rw-top` free of non-tail direct self-recursion.
def xa_tr_rw_top1(forms, ctx, st):
    return xa_tr_rw_top(forms, ctx, st, None)

# Start index of the last `__xat_` marker of a generated name: the split point between `<fn>` and its suffix.
def xa_tr_last_xat(s, i, best):
    j = string_find(s, "__xat_", i)
    if (j < 0):
        return best
    else:
        return xa_tr_last_xat(s, (j + 1), j)

# Lowercase names of the module-qualified definitions the trait passes generated (the specializations and check
# copy of a module's constrained generic): exactly the `__xat_` names containing `/`, since user code can bind
# no `__xat_` name and an impl helper name never contains `/`.
def xa_tr_gen_qual_names(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        nm = (
            xa_tr_def_name(f)
            if (pairp(f) and
                symbolp(head(f)) and
                pairp(tail(f)) and
                al_truthy(xa_str_in(string_downcase(str(head(f))), "defun", "defun-local", "def", "def-")))
            else None
        )
        return xa_tr_gen_qual_names(tail(forms), (
            cons(nm, acc)
            if (al_truthy(nm) and al_truthy(xa_tr_reserved_name_p(nm)) and (string_find(nm, "/", 0) >= 0))
            else acc
        ))

# Grants one module authorization slot per generated module-qualified name.
def xa_tr_auth_counts(names, ac):
    if (names is None):
        return ac
    else:
        return xa_tr_auth_counts(tail(names), xa_mod_ac_inc(("fn:" + head(names)), ac))

# Gives each generated module-qualified name the privacy of its template: a specialization or check copy of a
# module-private generic stays private to that module.
def xa_tr_auth_priv(names, pm):
    if (names is None):
        return pm
    else:
        nm = head(names)
        tm = xa_avl_get(al_sub(nm, 0, xa_tr_last_xat(nm, 0, 0)), pm)
        return xa_tr_auth_priv(tail(names), (pm if (tm is None) else xa_avl_put(nm, tail(tm), pm)))

# Carries the owning module of every impl helper Pass A lowered into the module privacy map, under the
# `__xat_own:<helper>` keys the enforcement pass reads. A key of that shape names no symbol a program can
# reference, so it extends the map without changing what it says about any name.
def xa_tr_own_privs(owners, pm):
    if (owners is None):
        return pm
    else:
        return xa_tr_own_privs(tail(owners), xa_avl_put(("__xat_own:" + head(head(owners))), tail(head(owners)), pm))

# Rewrites the first module privacy record with the generated names authorized and every module impl helper's
# owning module recorded.
def xa_tr_auth_mod_loop(forms, names, owners, done, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if ((done is None) and
            pairp(f) and
            al_equal(head(f), sym("__xa_mod_priv_meta")) and
            pairp(tail(f))):
            return xa_tr_auth_mod_loop(tail(forms), names, owners, True, cons(
                [
                    sym("__xa_mod_priv_meta"),
                    xa_tr_auth_priv(names, xa_tr_own_privs(owners, nth(1, f))),
                    xa_tr_auth_counts(names, xa_nth_safe(2, f))
                ],
                acc
            ))
        else:
            return xa_tr_auth_mod_loop(tail(forms), names, owners, done, cons(f, acc))

# Module flattening authorizes every `mod/name` definition it emits, and the enforcement pass rejects any other
# one as forged. A constrained generic declared inside a `(module ...)` is specialized under its qualified
# name, so the generated names are authorized here, keeping each owned by its module for privacy; the impl
# helpers of a module's `(impl ...)` keep that module's privacy through their recorded owner, and `extra`
# carries the same record for the helpers a module's parameterized impl was monomorphized into.
def xa_tr_auth_mod(forms, ctx, extra):
    names = xa_tr_gen_qual_names(forms, None)
    owners = xa_append_fast(xa_tr_own_ks(xa_avl_keys_stk([ctx], None), ctx, None), extra)
    if ((names is None) and (owners is None)):
        return forms
    else:
        return xa_tr_auth_mod_loop(forms, names, owners, None, None)

# The owning module of every specialization Pass B built from a module's parameterized impl, read back from
# the `so:` keys of the worklist state. Such a helper is named only when its instance is queued, so its owner
# is carried through the worklist rather than through the trait table.
def xa_tr_spec_owner_ks(ks, seen, acc):
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        return xa_tr_spec_owner_ks(tail(ks), seen, (
            cons(cons(al_sub(k, 3, al_len(k)), tail(xa_avl_get(k, seen))), acc)
            if ((al_len(k) > 3) and al_equal(al_sub(k, 0, 3), "so:"))
            else acc
        ))

# The impl helpers a module's impl lowered to, each paired with the module that wrote it, read back from the
# `io:` keys of the trait table.
def xa_tr_own_ks(ks, ctx, acc):
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        return xa_tr_own_ks(tail(ks), ctx, (
            cons(cons(al_sub(k, 3, al_len(k)), tail(xa_avl_get(k, ctx))), acc)
            if ((al_len(k) > 3) and al_equal(al_sub(k, 0, 3), "io:"))
            else acc
        ))

# Pass B entry point: rejects trait methods that would capture an existing name, then direct dispatch, one
# abstract check copy per template, and every reachable monomorphized instance, appended in order.
def xa_tr_pass_b(forms, ctx0):
    ctx = xa_tr_collect_sigs(forms, xa_tr_collect_dmetas(forms, ctx0))
    _col = xa_tr_chk_collisions(xa_avl_keys_stk([ctx], None), ctx)
    r = xa_tr_rw_top(forms, ctx, [None, None, 0], None)
    d = xa_tr_drain(nth(1, r), ctx, None)
    seen = nth(0, tail(d))
    return xa_tr_auth_mod(xa_append_fast(nth(0, r), head(d)), ctx, xa_tr_spec_owner_ks(xa_avl_keys_stk([seen], None), seen, None))

# Seeds the macro table with a sibling module's `__xa_struct_meta` declaration for separate `.xao` compilation.
def xa_mac_seed_struct_meta(f, stbl):
    nstr = nth(1, f)
    nf = nth(2, f)
    ftypes = (nth(3, f) if pairp(tail(tail(tail(f)))) else None)
    ntparams = (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0)
    tparams = (nth(6, f) if pairp(tail(tail(tail(tail(tail(tail(f))))))) else None)
    isf64raw = (xa_typ_all_f64_fields_p(ftypes) if al_equal(ntparams, 0) else None)
    isi64raw = (
        None
        if al_truthy(isf64raw)
        else (xa_typ_all_i64_fields_p(ftypes) if al_equal(ntparams, 0) else None)
    )
    rk = (sym("f64") if al_truthy(isf64raw) else (sym("i64") if al_truthy(isi64raw) else None))
    st1 = xa_avl_put(("__typ_decl:" + nstr), [None, ntparams, tparams], stbl)
    st2 = (st1 if (rk is None) else xa_avl_put(("__struct_raw:" + nstr), rk, st1))
    return xa_avl_put(nstr, cons(string_to_symbol(("__struct_" + nstr)), nf), st2)

# Seeds the macro table with a sibling module's `__xa_data_meta` ADT tags and variants for separate `.xao` compilation,
# failing closed when a different type already owns the same tag base (two units must never share a discriminant range).
def xa_mac_seed_data_meta(f, stbl):
    tname = nth(1, f)
    base = nth(2, f)
    owner = xa_avl_get(("__data_base:" + str(base)), stbl)
    _bchk = (
        True
        if ((owner is None) or al_equal(tail(owner), tname))
        else raise_err(("Data error: ADT tag base " + (str(base) + (" is shared by " + (tail(owner) + (" and " + tname))))))
    )
    vmeta = nth(3, f)
    ntparams = (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0)
    tparams = (nth(5, f) if pairp(tail(tail(tail(tail(tail(f)))))) else None)
    rawvars = (nth(6, f) if pairp(tail(tail(tail(tail(tail(tail(f))))))) else None)
    __th_1 = stbl
    __th_2 = xa_avl_put(("__data_base:" + str(base)), tname, __th_1)
    __th_3 = xa_avl_put(("__data_type:" + tname), [tname, base, vmeta, ntparams, tparams, rawvars], __th_2)
    __th_4 = xa_avl_put(("__typ_decl:" + tname), [True, ntparams, tparams], __th_3)
    return xa_mac_data_put_vars(vmeta, tname, base, vmeta, __th_4)

# Extracts the generic type-parameter list from either `__xa_struct_meta` or `__xa_data_meta`.
def xa_mac_meta_tparams(f):
    if al_equal(head(f), sym("__xa_struct_meta")):
        if pairp(tail(tail(tail(tail(tail(tail(f))))))):
            return nth(6, f)
        else:
            return None
    elif pairp(tail(tail(tail(tail(tail(f)))))):
        return nth(5, f)
    else:
        return None

# Checks whether a qualified name `mod/base` belongs to a sibling module in `seed-mods` that does NOT export `base`.
def xa_mac_seed_is_priv_p(nm, seed_mods):
    if (seed_mods is None):
        return None
    else:
        sl = xa_mod_last_slash(nm, 0, -1)
        if (sl <= 0):
            return None
        else:
            mhit = xa_avl_get(al_sub(nm, 0, sl), seed_mods)
            if (mhit is None):
                return None
            else:
                return al_bool((xa_sb_has_p(al_sub(nm, (sl + 1), al_len(nm)), nth(0, tail(mhit))) is None))

# Filters a sibling `__xa_data_meta` variant list to exclude module-private variants before registering `__data_var:` pattern heads.
def xa_mac_seed_pub_vmeta(vmeta, seed_mods, acc):
    if (vmeta is None):
        return reverse(acc)
    else:
        ent = head(vmeta)
        vname = string_downcase(head(ent))
        return xa_mac_seed_pub_vmeta(tail(vmeta), seed_mods, (acc if al_truthy(xa_mac_seed_is_priv_p(vname, seed_mods)) else cons(ent, acc)))

# Registers a sibling `__xa_data_meta` into `stbl` while omitting module-private variants from pattern matching,
# failing closed when a different type already owns the same tag base.
def xa_mac_seed_data_meta_vis(f, seed_mods, stbl):
    tname = string_downcase(nth(1, f))
    base = nth(2, f)
    owner = xa_avl_get(("__data_base:" + str(base)), stbl)
    _bchk = (
        True
        if ((owner is None) or al_equal(tail(owner), tname))
        else raise_err(("Data error: ADT tag base " + (str(base) + (" is shared by " + (tail(owner) + (" and " + tname))))))
    )
    vmeta = nth(3, f)
    ntparams = (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0)
    tparams = (nth(5, f) if pairp(tail(tail(tail(tail(tail(f)))))) else None)
    rawvars = (nth(6, f) if pairp(tail(tail(tail(tail(tail(tail(f))))))) else None)
    pub_vmeta = (vmeta if (seed_mods is None) else xa_mac_seed_pub_vmeta(vmeta, seed_mods, None))
    s0 = xa_avl_put(
        ("__data_base:" + str(base)),
        tname,
        xa_avl_put(
            ("__data_type:" + tname),
            [tname, base, vmeta, ntparams, tparams, rawvars],
            xa_avl_put(("__typ_decl:" + tname), [True, ntparams, tparams], stbl)
        )
    )
    return xa_mac_data_put_vars(pub_vmeta, tname, base, vmeta, s0)

# Tail-recursive worker for `xa-mac-seed-metas` respecting sibling module export privacy from `seed-mods`.
def xa_mac_seed_metas_loop(ms, seed_mods, stbl, alltp):
    if (ms is None):
        return xa_avl_put("__all_tparams", alltp, stbl)
    else:
        f = head(ms)
        if (pairp(f) and al_equal(head(f), sym("__xa_struct_meta"))):
            nm = string_downcase(nth(1, f))
            s1 = (
                xa_avl_put(
                    ("__typ_decl:" + nm),
                    [
                        True,
                        (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0),
                        xa_mac_meta_tparams(f)
                    ],
                    stbl
                )
                if al_truthy(xa_mac_seed_is_priv_p(nm, seed_mods))
                else xa_mac_seed_struct_meta(f, stbl)
            )
            return xa_mac_seed_metas_loop(tail(ms), seed_mods, s1, xa_str_list_to_avl(xa_mac_meta_tparams(f), alltp))
        elif (pairp(f) and al_equal(head(f), sym("__xa_data_meta"))):
            return xa_mac_seed_metas_loop(tail(ms), seed_mods, xa_mac_seed_data_meta_vis(f, seed_mods, stbl), xa_str_list_to_avl(xa_mac_meta_tparams(f), alltp))
        elif (pairp(f) and al_equal(head(f), sym("__xa_data_base"))):
            return xa_mac_seed_metas_loop(tail(ms), seed_mods, xa_avl_put(("__data_base_pin:" + string_downcase(nth(1, f))), nth(2, f), stbl), alltp)
        else:
            return xa_mac_seed_metas_loop(tail(ms), seed_mods, stbl, alltp)

# Populates an initial macro table and `__all_tparams` set from cross-module interface metadata forms. A linker
# `(__xa_data_base "name" base)` pin records the whole-program tag base the unit's own `data name` must take.
def xa_mac_seed_metas(ms, stbl, alltp):
    return xa_mac_seed_metas_loop(ms, xa_mod_ifm_mods(ms, None), stbl, alltp)

# Runs macro expansion seeded with sibling-module `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` interfaces for
# incremental `.xao` builds.
def xa_expand_macros_seeded(forms0, ifm):
    if (ifm is None):
        return xa_expand_macros(forms0)
    elif ((xa_mac_top_needs_p(forms0) is None) and
        (xa_ta_has_alias_p(forms0, ifm) is None) and
        (xa_tr_needs_p(forms0) is None) and
        (xa_tr_ifm_needs_p(ifm) is None)):
        return forms0
    else:
        _pre = xa_mod_chk_privs_pre(forms0)
        need = al_or(xa_tr_needs_p(forms0), lambda: xa_tr_ifm_needs_p(ifm))
        pa = (xa_tr_pass_a(forms0, xa_tr_seed_ctx(ifm, None)) if al_truthy(need) else None)
        forms = xa_expand_type_aliases_if((head(pa) if al_truthy(need) else forms0), ifm)
        seed = xa_mac_seed_metas(ifm, None, None)
        alltp = (lambda h: (None if (h is None) else tail(h)))(xa_avl_get("__all_tparams", seed))
        st1 = xa_mac_collect_hdrs(forms, seed, alltp)
        stbl = xa_mac_collect_bodies(forms, st1)
        res0 = xa_mac_expand_top_loop(forms, stbl, cons(1, xa_mac_used_names(forms, None)), None)
        return xa_mod_enforce_privs_opts((xa_tr_pass_b(res0, tail(pa)) if al_truthy(need) else res0), None)

# Reserved stdlib names: a program may define xa-std-* only when it carries the
# complete genuine stdlib itself (the compiler compiling its own sources).
# Predicate testing whether a symbol name starts with the reserved `xa-std-` embedded-stdlib prefix.
def xa_prep_std_name_p(s):
    low = string_downcase(s)
    return (al_bool((al_len(low) >= 7)) and al_equal(al_sub(low, 0, 7), "xa-std-"))

# Private embedded-stdlib entry points that library code (`lib/result.aln`) calls directly so a user override of the
# public name (`pvec-len`, `pvec-ref`, `try-parse-lisp`) cannot hijack it; any reference embeds the stdlib.
def xa_std_twin_name_p(nm):
    return (
        al_equal(nm, "xa-pvec-ok-p") or
        (
            al_equal(nm, "xa-pvec-len") or
            (al_equal(nm, "xa-pvec-ref") or al_equal(nm, "xa-std-parse-lisp-try"))
        )
    )

# Collects (as an AVL set) the lowercase names the embedded stdlib defines that are neither public API (users may
# override `pvec-len`, `get-or`, ...) nor `xa-std-*` (guarded by the complete-stdlib rule): every private `xa-pvec-*`.
def xa_prep_std_private_names(std, acc):
    if (std is None):
        return acc
    else:
        f = head(std)
        if (pairp(f) and
            symbolp(head(f)) and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            al_truthy(xa_prep_def_head_p(string_downcase(str(head(f)))))):
            nm = string_downcase(str(nth(1, f)))
            return xa_prep_std_private_names(tail(std), (
                acc
                if (al_truthy(xa_pub_std_name_p(nm)) or al_truthy(xa_prep_std_name_p(nm)))
                else xa_avl_put(nm, True, acc)
            ))
        else:
            return xa_prep_std_private_names(tail(std), acc)

# Returns the first user top-level definition whose name is a private embedded-stdlib helper (which would replace
# it for every stdlib caller, e.g. `xa-pvec-empty-node` hijacking `pvec-empty`), or nil.
def xa_prep_first_private_def(forms, priv):
    if (forms is None):
        return None
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and al_equal(head(f0), sym("__xa_mod_top")) and pairp(tail(tail(f0))))
            else f0
        )
        nm = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and symbolp(head(f)) and pairp(tail(f))) else None)
        if ((not (nm is None)) and
            al_truthy(xa_prep_def_head_p(string_downcase(str(head(f))))) and
            (not (xa_sb_has_p(string_downcase(str(nm)), priv) is None))):
            return str(nm)
        else:
            return xa_prep_first_private_def(tail(forms), priv)

# Recognizes top-level value/function definition heads (`defun`, `defun-local`, `def`, `def-`, `defvar`).
def xa_prep_def_head_p(hn):
    return (
        al_equal(hn, "defun") or
        (
            al_equal(hn, "defun-local") or
            (al_equal(hn, "def") or (al_equal(hn, "def-") or al_equal(hn, "defvar")))
        )
    )

# Collects all `xa-std-*` definitions written by user code into an AVL set for complete-stdlib verification.
def xa_prep_user_std_defs(forms, acc):
    if (forms is None):
        return acc
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and al_equal(head(f0), sym("__xa_mod_top")) and pairp(tail(tail(f0))))
            else f0
        )
        if (pairp(f) and symbolp(head(f))):
            if (al_truthy(xa_prep_def_head_p(string_downcase(str(head(f))))) and
                pairp(tail(f)) and
                (not (xa_def_hdr_name(nth(1, f)) is None)) and
                al_truthy(xa_prep_std_name_p(str(xa_def_hdr_name(nth(1, f)))))):
                return xa_prep_user_std_defs(tail(forms), xa_avl_put(string_downcase(str(xa_def_hdr_name(nth(1, f)))), True, acc))
            else:
                return xa_prep_user_std_defs(tail(forms), acc)
        else:
            return xa_prep_user_std_defs(tail(forms), acc)

# Returns the first embedded-stdlib `xa-std-*` function missing from user code, or nil if the full stdlib is present.
def xa_prep_std_missing(std, defs):
    if (std is None):
        return None
    else:
        f = head(std)
        if (pairp(f) and symbolp(nth(1, f)) and al_truthy(xa_prep_std_name_p(str(nth(1, f))))):
            if (xa_sb_has_p(string_downcase(str(nth(1, f))), defs) is None):
                return str(nth(1, f))
            else:
                return xa_prep_std_missing(tail(std), defs)
        else:
            return xa_prep_std_missing(tail(std), defs)

# Finds the first user-defined `xa-std-*` symbol name to report in reserved-name diagnostics.
def xa_prep_first_std_def(forms):
    if (forms is None):
        return "xa-std-"
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and al_equal(head(f0), sym("__xa_mod_top")) and pairp(tail(tail(f0))))
            else f0
        )
        nm = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and symbolp(head(f)) and pairp(tail(f))) else None)
        if ((not (nm is None)) and
            al_truthy(xa_prep_def_head_p(string_downcase(str(head(f))))) and
            al_truthy(xa_prep_std_name_p(str(nm)))):
            return str(nm)
        else:
            return xa_prep_first_std_def(tail(forms))

# User programs may redefine builtin names (reverse, get, str, ...), including via generic headers
# `(def (name tv...) ...)`. The embedded stdlib is compiled in the same namespace, so its calls to such
# builtins are respelled __xa_b_<name> (always the real builtin) before it is parsed.
# Collects builtin names redefined by user code so embedded-stdlib calls to them can be respelled `__xa_b_<name>`.
def xa_prep_shadow_names(forms, acc):
    if (forms is None):
        return acc
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and al_equal(head(f0), sym("__xa_mod_top")) and pairp(tail(tail(f0))))
            else f0
        )
        nm = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and symbolp(head(f)) and pairp(tail(f))) else None)
        if ((not (nm is None)) and
            al_truthy(xa_prep_def_head_p(string_downcase(str(head(f))))) and
            (al_bool((xa_builtin_info(string_downcase(str(nm))) is None)) is None)):
            return xa_prep_shadow_names(tail(forms), cons(string_downcase(str(nm)), acc))
        else:
            return xa_prep_shadow_names(tail(forms), acc)

# Tests whether the byte following a candidate builtin name in stdlib source text is a Lisp token delimiter.
def xa_prep_delim_p(txt, e):
    if (e >= al_len(txt)):
        return True
    else:
        c = al_at(txt, e)
        return (al_equal(c, 32) or (al_equal(c, 10) or (al_equal(c, 41) or al_equal(c, 9))))

# Rewrites all call-position occurrences of `(<builtin>` in embedded-stdlib source text to `(__xa_b_<builtin>`.
def xa_prep_rename_loop(txt, pat, pos, acc):
    p = string_find(txt, pat, pos)
    if (p < 0):
        return xa_join_rev(cons(al_sub(txt, pos, al_len(txt)), acc))
    else:
        e = (p + al_len(pat))
        if al_truthy(xa_prep_delim_p(txt, e)):
            return xa_prep_rename_loop(txt, pat, e, cons(("(__xa_b_" + al_sub(pat, 1, al_len(pat))), cons(al_sub(txt, pos, p), acc)))
        else:
            return xa_prep_rename_loop(txt, pat, e, cons(al_sub(txt, pos, e), acc))

# Applies `__xa_b_` call-site renaming across embedded-stdlib source text for every user-shadowed builtin.
def xa_prep_rename_all(txt, names):
    if (names is None):
        return txt
    else:
        return xa_prep_rename_all(xa_prep_rename_loop(txt, ("(" + head(names)), 0, None), tail(names))

# Embedded-stdlib call sites (and value refs like (apply vec ...)) that a user definition would otherwise
# hijack are spelled __xa_b_<builtin>; they always resolve to the real builtin, never a user def.
def xa_bi_alias_p(hname):
    return (
        al_bool((al_len(hname) > 7)) and
        (
            al_bool(al_num_eq(al_at(hname, 0), 95)) and
            (al_bool(al_num_eq(al_at(hname, 1), 95)) and al_equal(al_sub(hname, 0, 7), "__xa_b_"))
        )
    )

# Strips the internal `__xa_b_` builtin-alias prefix when present to recover the canonical builtin name.
def xa_bi_name(hname):
    if al_truthy(xa_bi_alias_p(hname)):
        return al_sub(hname, 7, al_len(hname))
    else:
        return hname

# True when `nm` is bound by a top-level `(extern-c ...)` of this module (` ?extern_c:<name>` in the struct table
# `st`). Lowering resolves such a name before any builtin of the same name (xa-air-l-plan-call-opts), as a call and
# as a value, so every effect, capability and purity check must read it as a foreign function (`!ffi`), never as the
# builtin it shadows. A `__xa_b_` alias is never an `extern-c` name, so it keeps the builtin, exactly as in lowering.
def xa_extern_c_p(nm, st):
    return (
        (
            xa_sb_has_p((" ?extern_c:" + nm), st)
            if al_truthy(xa_sb_has_p(" ?has_extern_c", st))
            else None
        )
        if (not (st is None))
        else None
    )

# Literal substring replacement loop used to rewrite `(apply vec ` to `(apply __xa_b_vec ` in embedded stdlib text.
def xa_prep_rename_sub_loop(txt, pat, rep, pos, acc):
    p = string_find(txt, pat, pos)
    if (p < 0):
        return xa_join_rev(cons(al_sub(txt, pos, al_len(txt)), acc))
    else:
        e = (p + al_len(pat))
        return xa_prep_rename_sub_loop(txt, pat, rep, e, cons(rep, cons(al_sub(txt, pos, p), acc)))

# Returns parsed embedded-stdlib forms, reparsing with `__xa_b_` aliases only when user code shadows a builtin.
def xa_prep_std_forms(expanded):
    names = xa_prep_shadow_names(expanded, None)
    std0 = (
        xa_std_embedded_forms()
        if (names is None)
        else (
            lambda txt0:
                (
                    lambda txt1:
                        xa_std_parse_lisp(xa_prep_rename_all(txt1, names))
                )((
                        xa_prep_rename_sub_loop(txt0, "(apply vec ", "(apply __xa_b_vec ", 0, None)
                        if al_truthy(xa_str_in_list_p("vec", names))
                        else txt0
                    ))
        )(xa_std_embedded_text())
    )
    return cons([sym("__xa_std_begin")], xa_append_fast(std0, [[sym("__xa_std_end")]]))

# Cheap pre-filter for `xa-prep-check-reserved-std`: does any expanded top-level def name start with `xa-`?
def xa_prep_has_xa_def_p(forms):
    if (forms is None):
        return None
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and al_equal(head(f0), sym("__xa_mod_top")) and pairp(tail(tail(f0))))
            else f0
        )
        nm = (
            xa_def_hdr_name(nth(1, f))
            if (pairp(f) and
                symbolp(head(f)) and
                pairp(tail(f)) and
                al_truthy(xa_prep_def_head_p(string_downcase(str(head(f))))))
            else None
        )
        ns = ("" if (nm is None) else string_downcase(str(nm)))
        if ((al_len(ns) >= 3) and al_equal(al_sub(ns, 0, 3), "xa-") and (not al_equal(ns, "xa-cli-main"))):
            return True
        else:
            return xa_prep_has_xa_def_p(tail(forms))

# Enforces the same private-stdlib and partial-`xa-std-*` reservation as `xa-prep-embed-std` even when
# `embed` is nil (e.g. `air-m4b` / JIT fast paths that skip stdlib prepending).
def xa_prep_check_reserved_std(expanded):
    if (xa_prep_has_xa_def_p(expanded) is None):
        return expanded
    else:
        defs = xa_prep_user_std_defs(expanded, None)
        std = xa_std_embedded_forms()
        if (defs is None):
            pdef = xa_prep_first_private_def(expanded, xa_prep_std_private_names(std, None))
            if (pdef is None):
                return expanded
            else:
                raise RuntimeError(("Reserved internal name: " + (pdef + " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")))
        else:
            miss = xa_prep_std_missing(std, defs)
            if (miss is None):
                return expanded
            else:
                raise RuntimeError(("Reserved internal name: " + (xa_prep_first_std_def(expanded) + (" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing " + (miss + ")")))))

# Prepends the embedded stdlib to expanded user forms (rejecting user redefinitions of its private helpers), or
# validates a complete self-hosted stdlib when user defines `xa-std-*`.
def xa_prep_embed_std(expanded):
    defs = xa_prep_user_std_defs(expanded, None)
    std = xa_prep_std_forms(expanded)
    if (defs is None):
        pdef = xa_prep_first_private_def(expanded, xa_prep_std_private_names(std, None))
        if (pdef is None):
            return xa_append_fast(std, expanded)
        else:
            raise RuntimeError(("Reserved internal name: " + (pdef + " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")))
    else:
        miss = xa_prep_std_missing(std, defs)
        if (miss is None):
            return expanded
        else:
            raise RuntimeError(("Reserved internal name: " + (xa_prep_first_std_def(expanded) + (" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing " + (miss + ")")))))

# Code handed to the compiler as DATA (xa-jit-sandbox / --eval-fast / daemon compile / --jit-aln forms parsed with the
# stdlib parse-lisp) carries `#(...)` literals as real vector objects, whereas the file reader produces
# (__xa_vec_lit ...) forms. Normalise them so a vector literal means the same thing on every path (quoted or not).
# The same pass gives f64 literals (the readers return boxed f64 atoms for 1.5, -0.0, 1e5, ...) their meaning:
# an f64 atom in code position becomes (quote <f64>) -- a boxed constant built once at init and typed "f64" -- an
# f64 atom inside quoted data stays as is, and an f64 case key is a compile error (case keys compare with eq/equal
# semantics that do not exist for floats; use if with f64= instead).
# Visit kinds: 1 = code, 4 = quoted data, 5 = case clause, 6 = case key; frame kinds 2 / 3 rebuild a list / vec literal.
def xa_nvl_has_vec_list(xs, rem):
    if pairp(xs):
        hd = head(xs)
        tl = tail(xs)
        if (vecp(hd) or f64p(hd)):
            return True
        elif pairp(hd):
            return xa_nvl_has_vec_list(tl, cons(hd, rem))
        else:
            return xa_nvl_has_vec_list(tl, rem)
    elif (vecp(xs) or f64p(xs)):
        return True
    else:
        return xa_nvl_has_vec(rem)

# Fast-path scan detecting whether an AST contains any raw vector or f64 literal atoms needing normalization.
def xa_nvl_has_vec(stk):
    if (stk is None):
        return None
    elif (not pairp(stk)):
        return (vecp(stk) or f64p(stk))
    else:
        x = head(stk)
        rem = tail(stk)
        if pairp(x):
            return xa_nvl_has_vec_list(x, rem)
        elif (vecp(x) or f64p(x)):
            return True
        else:
            return xa_nvl_has_vec(rem)

# Pushes raw vector literal elements onto the normalization worklist in index order.
def xa_nvl_push_vec_elems(v, i, mode, acc):
    if (i < 0):
        return acc
    else:
        return xa_nvl_push_vec_elems(v, (i - 1), mode, cons(cons(mode, al_vec_ref(v, i)), acc))

# Collects proper list spine elements in reverse order for `xa-nvl-pk3` worklist pushing.
def xa_nvl_rev_kids(x, acc):
    if pairp(x):
        return xa_nvl_rev_kids(tail(x), cons(head(x), acc))
    else:
        return acc

# push the kids of list x (first kid ends on top); kid 0 gets visit kind ma, kid 1 mb, the rest mc
def xa_nvl_pk3(rev, i, ma, mb, mc, stk):
    if (rev is None):
        return stk
    else:
        m = (ma if al_equal(i, 0) else (mb if al_equal(i, 1) else mc))
        return xa_nvl_pk3(tail(rev), (i - 1), ma, mb, mc, cons(cons(m, head(rev)), stk))

# Counts the proper prefix length of a possibly dotted list during literal normalization.
def xa_nvl_list_len(x, n):
    if pairp(x):
        return xa_nvl_list_len(tail(x), (n + 1))
    else:
        return n

# Returns the terminal cdr (nil or dotted atom) of a list during literal normalization.
def xa_nvl_list_tail(x):
    if pairp(x):
        return xa_nvl_list_tail(tail(x))
    else:
        return x

# Pops `n` normalized values off the value stack and conses them onto `acc` to rebuild a list or vector literal.
def xa_nvl_pop_n(n, vals, acc):
    if al_equal(n, 0):
        return cons(acc, vals)
    else:
        return xa_nvl_pop_n((n - 1), tail(vals), cons(head(vals), acc))

# True when rebuilt spine `a` has every element and its terminal tail `eq` to `b` (for O(n) copy-on-write).
def xa_nvl_same_p(a, b):
    if al_eq(a, b):
        return True
    elif (pairp(a) and pairp(b) and al_eq(head(a), head(b))):
        return xa_nvl_same_p(tail(a), tail(b))
    else:
        return None

# Normalizes an f64 atom: stays bare inside quotes and quasiquote templates, errors as a `case` key,
# and wraps in `(quote <f64>)` in code.
def xa_nvl_f64_atom(kind, x):
    if (al_equal(kind, 4) or (kind >= 10)):
        return x
    elif al_equal(kind, 6):
        raise RuntimeError("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)")
    else:
        return [sym("quote"), x]

# Chooses element visit mode for a raw vector literal (`6` inside `case` keys, same depth inside quasiquote, `4` otherwise).
def xa_nvl_vec_mode(kind):
    if al_equal(kind, 6):
        return kind
    elif (kind >= 10):
        return kind
    else:
        return 4

# visit modes of (kid0 kid1 kid2+) for a list visited with `kind` whose head symbol is hn
def xa_nvl_modes(kind, hn):
    if al_equal(kind, 4):
        return [4, 4, 4]
    elif al_equal(kind, 6):
        return [6, 6, 6]
    elif al_equal(kind, 5):
        return [6, 1, 1]
    elif al_equal(hn, "quote"):
        return [1, 4, 4]
    elif al_equal(hn, "quasiquote"):
        return [1, 10, 10]
    elif al_equal(hn, "case"):
        return [1, 1, 5]
    elif al_equal(hn, "__xa_vec_lit"):
        return [4, 4, 4]
    else:
        return [1, 1, 1]

# Schedules child normalization for a cons pair inside a quasiquote template (kind >= 10), keeping
# `__xa_vec_lit` elements at `kind`, stepping depth on 1-arg `unquote`/`unquote-splicing`/`quasiquote`,
# and walking ordinary pairs cons-by-cons so dotted tails and tail unquotes normalize accurately.
def xa_nvl_visit_qq_pair(kind, x, stk, vals):
    hd = head(x)
    tl = tail(x)
    hn = (string_downcase(str(hd)) if symbolp(hd) else "")
    if al_equal(hn, "__xa_vec_lit"):
        n = xa_nvl_list_len(x, 0)
        dtl = xa_nvl_list_tail(x)
        stk1 = (
            cons(cons(kind, dtl), cons(cons(7, cons(n, x)), stk))
            if (not (dtl is None))
            else cons(cons(2, [n, None, x]), stk)
        )
        return xa_nvl_loop(xa_nvl_pk3(xa_nvl_rev_kids(x, None), (n - 1), kind, kind, kind, stk1), vals)
    elif ((al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")) and
        pairp(tl) and
        (tail(tl) is None)):
        nk = (1 if al_equal(kind, 10) else (kind - 1))
        return xa_nvl_loop(cons(cons(1, hd), cons(cons(nk, head(tl)), cons(cons(2, [2, None, x]), stk))), vals)
    elif (al_equal(hn, "quasiquote") and pairp(tl) and (tail(tl) is None)):
        return xa_nvl_loop(cons(cons(1, hd), cons(cons((kind + 1), head(tl)), cons(cons(2, [2, None, x]), stk))), vals)
    else:
        return xa_nvl_loop(cons(cons(kind, hd), cons(cons(kind, tl), cons(cons(8, x), stk))), vals)

# Schedules child normalization for a cons list according to `xa-nvl-modes` and handles improper dotted tails.
def xa_nvl_visit_pair(kind, x, stk, vals):
    if (kind >= 10):
        return xa_nvl_visit_qq_pair(kind, x, stk, vals)
    else:
        n = xa_nvl_list_len(x, 0)
        tl = xa_nvl_list_tail(x)
        hn = (string_downcase(str(head(x))) if symbolp(head(x)) else "")
        md = xa_nvl_modes(kind, hn)
        stk1 = (
            cons(cons(nth(2, md), tl), cons(cons(7, cons(n, x)), stk))
            if ((not (tl is None)) and (al_equal(kind, 4) or (al_equal(kind, 6) and f64p(tl))))
            else cons(cons(2, [n, tl, x]), stk)
        )
        return xa_nvl_loop(xa_nvl_pk3(xa_nvl_rev_kids(x, None), (n - 1), head(md), nth(1, md), nth(2, md), stk1), vals)

# Dispatches literal normalization on pairs, raw vectors (to `__xa_vec_lit`), f64 atoms, and pass-through atoms.
def xa_nvl_visit(kind, x, stk, vals):
    if pairp(x):
        return xa_nvl_visit_pair(kind, x, stk, vals)
    elif vecp(x):
        n = al_len(x)
        return xa_nvl_loop(xa_nvl_push_vec_elems(x, (n - 1), xa_nvl_vec_mode(kind), cons(cons(3, n), stk)), vals)
    elif f64p(x):
        return xa_nvl_loop(stk, cons(xa_nvl_f64_atom(kind, x), vals))
    else:
        return xa_nvl_loop(stk, cons(x, vals))

# Explicit-stack driver normalizing raw `#(...)` vectors and f64 literals identically across file and
# data-reader paths, reusing unchanged pairs by identity (`eq`) so shared datums never split.
def xa_nvl_loop(stk, vals):
    if (stk is None):
        return head(vals)
    else:
        fr = head(stk)
        kind = head(fr)
        x = tail(fr)
        if al_equal(kind, 2):
            pr = xa_nvl_pop_n(head(x), vals, nth(1, x))
            return xa_nvl_loop(tail(stk), cons((nth(2, x) if al_truthy(xa_nvl_same_p(head(pr), nth(2, x))) else head(pr)), tail(pr)))
        elif al_equal(kind, 3):
            pr = xa_nvl_pop_n(x, vals, None)
            return xa_nvl_loop(tail(stk), cons(cons(sym("__xa_vec_lit"), head(pr)), tail(pr)))
        elif al_equal(kind, 7):
            pr = xa_nvl_pop_n(head(x), tail(vals), head(vals))
            return xa_nvl_loop(tail(stk), cons((tail(x) if al_truthy(xa_nvl_same_p(head(pr), tail(x))) else head(pr)), tail(pr)))
        elif al_equal(kind, 8):
            a = head(tail(vals))
            d = head(vals)
            return xa_nvl_loop(tail(stk), cons((x if (al_eq(a, head(x)) and al_eq(d, tail(x))) else cons(a, d)), tail(tail(vals))))
        else:
            return xa_nvl_visit(kind, x, tail(stk), vals)

# Entry point normalizing raw vector and f64 literals per top-level form only when `xa-nvl-has-vec` detects them.
def xa_norm_vec_lits(forms):
    if al_truthy(xa_nvl_has_vec([forms])):
        return xa_nvl_forms(forms)
    else:
        return forms

# Public embedded-stdlib functions (the only stdlib names user code may call; everything else in the stdlib is
# xa-std-* internals). --jit-aln / xa-jit-call compile only embeds the stdlib when the program mentions one of them,
# so an in-process JIT call stays a sub-millisecond operation.
def xa_pub_std_name_p(nm):
    return (
        al_equal(nm, "pvec-empty") or
        (
            al_equal(nm, "pvecp") or
            (
                al_equal(nm, "pvec-len") or
                (
                    al_equal(nm, "pvec-ref") or
                    (
                        al_equal(nm, "pvec-set") or
                        (
                            al_equal(nm, "pvec-push") or
                            (
                                al_equal(nm, "map-get-or") or
                                (
                                    al_equal(nm, "get-or") or
                                    (
                                        al_equal(nm, "vec-get-or") or
                                        (
                                            al_equal(nm, "pvec-get-or") or
                                            (al_equal(nm, "list-head-or") or al_equal(nm, "try-parse-lisp"))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Fast scan testing whether JIT user forms reference public stdlib (`pvec-*`), its private library entry points
# (`xa-std-twin-name-p`), or `unquote-splicing`, avoiding unneeded stdlib embedding. Raw `#(...)` vectors in
# data-built forms (`xa-jit-call` input, not yet normalized) are searched too, since a quasiquoted vector
# template evaluates its `,`/`,@` elements.
def xa_forms_use_std_p(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        if pairp(x):
            return xa_forms_use_std_p(cons(head(x), cons(tail(x), tail(stk))))
        elif vecp(x):
            return xa_forms_use_std_p(cons(xa_qq_vec_to_list(x, (al_len(x) - 1), None), tail(stk)))
        elif (symbolp(x) and al_truthy(xa_pub_std_name_p(string_downcase(str(x))))):
            return True
        elif (symbolp(x) and al_truthy(xa_std_twin_name_p(string_downcase(str(x))))):
            return True
        elif (symbolp(x) and al_equal(string_downcase(str(x)), "unquote-splicing")):
            return True
        else:
            return xa_forms_use_std_p(tail(stk))

# Fused single-pass frontend scan flags: 1=has_vec/f64, 2=has_mod, 4=needs_mac, 8=has_uniq.
# Sets a feature bit in the fused frontend scan bitmask when `condp` holds.
def xa_fe_flag_set(flags, bit, condp):
    if (al_truthy(condp) and al_equal((flags & bit), 0)):
        return (flags | bit)
    else:
        return flags

# Checks `case` datum key lists for raw vector/f64 literals to set frontend bit 1.
def xa_fe_case_keys_has_vec(cls, flags):
    if (not al_equal((flags & 1), 0)):
        return flags
    elif (pairp(cls) is None):
        return flags
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xa_nvl_has_vec([head(cl)]))):
            return (flags | 1)
        else:
            return xa_fe_case_keys_has_vec(tail(cls), flags)

# Checks `match`/`recv-match` patterns for raw vector/f64 literals to set frontend bit 1.
def xa_fe_match_pats_has_vec(cls, flags):
    if (not al_equal((flags & 1), 0)):
        return flags
    elif (pairp(cls) is None):
        return flags
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xa_nvl_has_vec([head(cl)]))):
            return (flags | 1)
        else:
            return xa_fe_match_pats_has_vec(tail(cls), flags)

# Validates `let`/`let*` binding names and type annotations against forbidden internal ops while pushing
# binding RHS expressions onto the frontend scan stack.
def xa_chk_let_bnds_raw(bnds, acc):
    if (bnds is None):
        return acc
    elif (pairp(bnds) is None):
        return cons(bnds, acc)
    else:
        b = head(bnds)
        if pairp(b):
            v = head(b)
            _ok = ((
                raise_err(("Forbidden internal compiler op in user code: " + str(v)))
                if al_truthy(xa_chk_bad_bind_p(str(v), True))
                else True
            ) if symbolp(v) else ((
                lambda vn:
                    (
                        (
                            lambda _vok:
                                xa_chk_decl_loop(xa_chk_push_list(tail(v), None))
                        )((
                                raise_err(("Forbidden internal compiler op in user code: " + str(vn)))
                                if al_truthy(xa_chk_bad_bind_p(str(vn), True))
                                else True
                            ))
                        if symbolp(vn)
                        else xa_chk_decl_loop([v])
                    )
            )(head(v)) if pairp(v) else True))
            return xa_chk_let_bnds_raw(tail(bnds), xa_chk_push_list(tail(b), acc))
        else:
            _ok = (
                raise_err(("Forbidden internal compiler op in user code: " + str(b)))
                if (symbolp(b) and al_truthy(xa_chk_bad_bind_p(str(b), True)))
                else True
            )
            return xa_chk_let_bnds_raw(tail(bnds), acc)

# Flattens `cond` clause test and body expressions onto the frontend scan stack so `xa-fe-scan-expr` validates every subform.
def xa_chk_cond_cls_raw(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cls, acc)
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_chk_cond_cls_raw(tail(cls), xa_chk_push_list(cl, acc))
        else:
            return xa_chk_cond_cls_raw(tail(cls), cons(cl, acc))

# Pushes `case` clause body expressions (skipping literal key datums) onto the frontend scan stack for `xa-fe-scan-expr`.
def xa_chk_case_cls_raw(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cls, acc)
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_chk_case_cls_raw(tail(cls), xa_chk_push_list(tail(cl), acc))
        else:
            return xa_chk_case_cls_raw(tail(cls), cons(cl, acc))

# Explicit-stack expression validator and feature-flag scanner for non-top-level forms; checks special-form
# shapes/forbidden symbols and tracks literal-normalization (bit 1) and macro-expansion (bit 4) flags.
def xa_fe_scan_expr(stk, flags):
    if (stk is None):
        return flags
    else:
        expr = head(stk)
        rem = tail(stk)
        if symbolp(expr):
            sn = str(expr)
            if al_truthy(xa_chk_bad_val_sym_p(sn)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + sn))
            else:
                return xa_fe_scan_expr(rem, flags)
        elif (pairp(expr) is None):
            return xa_fe_scan_expr(rem, xa_fe_flag_set(flags, 1, (vecp(expr) or f64p(expr))))
        else:
            hd = head(expr)
            args = tail(expr)
            if symbolp(hd):
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("if")):
                    n = xa_chk_plen(args, 0)
                    if ((n < 2) or (n > 3)):
                        if (n < 0):
                            raise RuntimeError("Malformed if: improper argument list")
                        else:
                            raise RuntimeError("Malformed if")
                    else:
                        return xa_fe_scan_expr(xa_chk_push_list(args, rem), flags)
                elif al_equal(__xar_case_k, sym("let")):
                    n = xa_chk_plen(args, 0)
                    if (n < 0):
                        raise RuntimeError("Malformed let: improper argument list")
                    elif (n < 2):
                        raise RuntimeError("Malformed let")
                    else:
                        bnds = head(args)
                        _sh = xa_chk_shape_let_bnds(bnds, "let")
                        _dp = xa_chk_dup_let_bnds(bnds, None, "let")
                        f1 = xa_fe_flag_set(flags, 4, xa_mac_bnds_typed_p(bnds))
                        f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec(bnds) if al_num_eq((f1 & 1), 0) else None))
                        return xa_fe_scan_expr(xa_chk_push_list(tail(args), xa_chk_let_bnds_raw(bnds, rem)), f2)
                elif al_equal(__xar_case_k, sym("let*")):
                    n = xa_chk_plen(args, 0)
                    if (n < 0):
                        raise RuntimeError("Malformed let*: improper argument list")
                    elif (n < 2):
                        raise RuntimeError("Malformed let*")
                    else:
                        bnds = head(args)
                        _sh = xa_chk_shape_let_bnds(bnds, "let*")
                        f1 = xa_fe_flag_set(flags, 4, xa_mac_bnds_typed_p(bnds))
                        f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec(bnds) if al_num_eq((f1 & 1), 0) else None))
                        return xa_fe_scan_expr(xa_chk_push_list(tail(args), xa_chk_let_bnds_raw(bnds, rem)), f2)
                elif al_equal(__xar_case_k, sym("cond")):
                    if (xa_chk_plen(args, 0) < 0):
                        raise RuntimeError("Malformed cond: improper argument list")
                    else:
                        _sh = xa_chk_shape_cond_cls(args)
                        return xa_fe_scan_expr(xa_chk_cond_cls_raw(args, rem), flags)
                elif al_equal(__xar_case_k, sym("case")):
                    n = xa_chk_plen(args, 0)
                    if (n < 0):
                        raise RuntimeError("Malformed case: improper argument list")
                    elif (n < 1):
                        raise RuntimeError("case requires a key expression")
                    else:
                        _sh = xa_chk_shape_case_cls(tail(args), None)
                        _dp = xa_chk_case_dups(tail(args), None)
                        f1 = xa_fe_case_keys_has_vec(tail(args), flags)
                        return xa_fe_scan_expr(cons(head(args), xa_chk_case_cls_raw(tail(args), rem)), f1)
                elif al_equal(__xar_case_k, sym("quote")):
                    n = xa_chk_plen(args, 0)
                    if (n < 0):
                        raise RuntimeError("Malformed quote: improper argument list")
                    elif (not al_num_eq(n, 1)):
                        raise RuntimeError("quote expects 1 arg")
                    else:
                        f1 = xa_fe_flag_set(flags, 1, (xa_nvl_has_vec(args) if al_num_eq((flags & 1), 0) else None))
                        return xa_fe_scan_expr(rem, f1)
                elif al_equal(__xar_case_k, sym("and")) or al_equal(__xar_case_k, sym("or")) or al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("values")) or al_equal(__xar_case_k, sym("catch-return")):
                    if (xa_chk_plen(args, 0) < 0):
                        raise RuntimeError(("Malformed " + (str(hd) + ": improper argument list")))
                    else:
                        return xa_fe_scan_expr(xa_chk_push_list(args, rem), flags)
                elif al_equal(__xar_case_k, sym("->>")):
                    n = xa_chk_plen(args, 0)
                    if (n < 0):
                        raise RuntimeError("Malformed ->>: improper argument list")
                    elif (n < 1):
                        raise RuntimeError("Syntax error: ->> requires at least 1 argument")
                    else:
                        _sh = xa_chk_shape_thread_steps(tail(args))
                        return xa_fe_scan_expr(xa_chk_push_list(args, rem), xa_fe_flag_set(flags, 4, True))
                elif al_equal(__xar_case_k, sym("quasiquote")) or al_equal(__xar_case_k, sym("defmacro")) or al_equal(__xar_case_k, sym("defvar")) or al_equal(__xar_case_k, sym("setq")) or al_equal(__xar_case_k, sym("while")) or al_equal(__xar_case_k, sym("module")) or al_equal(__xar_case_k, sym("import")) or al_equal(__xar_case_k, sym("defstruct")) or al_equal(__xar_case_k, sym("struct")) or al_equal(__xar_case_k, sym("data")) or al_equal(__xar_case_k, sym("type")) or al_equal(__xar_case_k, sym("export")) or al_equal(__xar_case_k, sym("defun")) or al_equal(__xar_case_k, sym("defun-local")) or al_equal(__xar_case_k, sym("def")) or al_equal(__xar_case_k, sym("def-")) or al_equal(__xar_case_k, sym("par-let")) or al_equal(__xar_case_k, sym("match")) or al_equal(__xar_case_k, sym("recv-match")) or al_equal(__xar_case_k, sym("lambda")) or al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")) or al_equal(__xar_case_k, sym("future")) or al_equal(__xar_case_k, sym("unquote")) or al_equal(__xar_case_k, sym("unquote-splicing")) or al_equal(__xar_case_k, sym("map")) or al_equal(__xar_case_k, sym("with-arena")) or al_equal(__xar_case_k, sym("return-val")):
                    return xa_fe_scan_expr(rem, xa_fe_scan_form(hd, str(hd), args, None, None, flags))
                else:
                    raw = str(hd)
                    n = al_len(raw)
                    if al_num_eq(n, 0):
                        return xa_fe_scan_expr(xa_chk_push_proper_list(args, rem), flags)
                    elif al_num_eq(al_at(raw, 0), 95):
                        return xa_fe_scan_expr(rem, xa_fe_scan_form(hd, string_downcase(raw), args, None, None, flags))
                    elif ((n < 2) or (n > 16)):
                        return xa_fe_scan_expr(xa_chk_push_proper_list(args, rem), flags)
                    else:
                        __xar_case_k_2 = al_at(raw, 0)
                        if al_equal(__xar_case_k_2, 65) or al_equal(__xar_case_k_2, 66) or al_equal(__xar_case_k_2, 67) or al_equal(__xar_case_k_2, 68) or al_equal(__xar_case_k_2, 69) or al_equal(__xar_case_k_2, 70) or al_equal(__xar_case_k_2, 73) or al_equal(__xar_case_k_2, 76) or al_equal(__xar_case_k_2, 77) or al_equal(__xar_case_k_2, 79) or al_equal(__xar_case_k_2, 80) or al_equal(__xar_case_k_2, 81) or al_equal(__xar_case_k_2, 82) or al_equal(__xar_case_k_2, 83) or al_equal(__xar_case_k_2, 85) or al_equal(__xar_case_k_2, 86) or al_equal(__xar_case_k_2, 87):
                            return xa_fe_scan_expr(rem, xa_fe_scan_form(hd, string_downcase(raw), args, None, None, flags))
                        elif al_equal(__xar_case_k_2, 97) or al_equal(__xar_case_k_2, 98) or al_equal(__xar_case_k_2, 99) or al_equal(__xar_case_k_2, 100) or al_equal(__xar_case_k_2, 101) or al_equal(__xar_case_k_2, 102) or al_equal(__xar_case_k_2, 105) or al_equal(__xar_case_k_2, 108) or al_equal(__xar_case_k_2, 109) or al_equal(__xar_case_k_2, 111) or al_equal(__xar_case_k_2, 112) or al_equal(__xar_case_k_2, 113) or al_equal(__xar_case_k_2, 114) or al_equal(__xar_case_k_2, 115) or al_equal(__xar_case_k_2, 117) or al_equal(__xar_case_k_2, 118) or al_equal(__xar_case_k_2, 119):
                            if al_truthy(xa_str_has_upper_p(raw, 1, n)):
                                return xa_fe_scan_expr(rem, xa_fe_scan_form(hd, string_downcase(raw), args, None, None, flags))
                            else:
                                return xa_fe_scan_expr(xa_chk_push_proper_list(args, rem), flags)
                        else:
                            return xa_fe_scan_expr(xa_chk_push_proper_list(args, rem), flags)
            else:
                return xa_fe_scan_expr(xa_chk_push_proper_list(expr, rem), flags)

# Fused frontend validator/scanner for top-level `def`/`defun` forms checking internal ops, types, and pass-need flags.
def xa_fe_scan_defun(hn, args, rem, flags):
    isgen = (pairp(args) and pairp(head(args)))
    fn = (xa_def_hdr_name(head(args)) if pairp(args) else None)
    f0 = xa_fe_flag_set(flags, 4, (isgen if al_truthy(isgen) else (al_equal(hn, "def") or al_equal(hn, "def-"))))
    if ((not (fn is None)) and pairp(tail(args)) and al_truthy(xa_chk_param_list_p(nth(1, args)))):
        _fnok = (
            raise_err(("Forbidden internal compiler op in user code: " + str(fn)))
            if al_truthy(xa_chk_bad_bind_p(str(fn), None))
            else True
        )
        _hdok = (xa_chk_decl_loop([head(args)]) if al_truthy(isgen) else True)
        _pok = xa_chk_typed_params(nth(1, args))
        rest = tail(tail(args))
        _rok = (xa_chk_decl_loop([nth(1, rest)]) if al_truthy(xa_defun_has_ret_p(rest)) else True)
        sig = xa_split_defun_sig(rest)
        _cok = (True if (nth(3, sig) is None) else xa_chk_decl_loop([nth(3, sig)]))
        f1 = xa_fe_flag_set(f0, 4, al_or(nth(2, sig), lambda: xa_mac_ret_needs_p(head(sig), nth(1, sig))))
        f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec([nth(1, args), nth(1, sig)]) if al_equal((f1 & 1), 0) else None))
        fntps = (
            xa_str_list_to_avl(nth(2, xa_parse_fn_hdr(head(args), "Function error")), None)
            if al_truthy(isgen)
            else None
        )
        sp = (
            xa_split_ret_refinement_tp(nth(1, sig), None, None, fntps)
            if (al_truthy(head(sig)) and pairp(nth(1, sig)))
            else cons(None, None)
        )
        s1 = xa_chk_push_list(nth(4, sig), None)
        s2 = (s1 if (tail(sp) is None) else cons(tail(sp), s1))
        return xa_fe_scan_loop(rem, xa_fe_scan_expr(s2, f2))
    else:
        f1 = (
            (
                lambda sig:
                    xa_fe_flag_set(f0, 4, al_or(
                        nth(2, sig),
                        lambda: al_or(xa_mac_params_need_p(nth(1, args)), lambda: xa_mac_ret_needs_p(head(sig), nth(1, sig)))
                    ))
            )(xa_split_defun_sig(tail(tail(args))))
            if ((not (fn is None)) and pairp(tail(args)) and pairp(tail(tail(args))))
            else f0
        )
        return xa_fe_scan_loop(rem, xa_fe_scan_expr(xa_chk_push_list(args, None), f1))

# Fused single-pass dispatcher combining internal-op checks, `--pure` bans, module nesting checks, and pass-need flags.
def xa_fe_scan_form_b(hd, hn, args, istop, rem, flags):
    if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
        f1 = xa_fe_flag_set(flags, 1, (xa_nvl_has_vec(args) if al_equal((flags & 1), 0) else None))
        return xa_fe_scan_loop(rem, f1)
    elif al_equal(hn, "quasiquote"):
        f1 = xa_fe_flag_set(flags, 4, True)
        f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec(args) if al_equal((f1 & 1), 0) else None))
        if (pairp(args) and (tail(args) is None)):
            return xa_fe_scan_loop(xa_chk_push_qq_unq([cons(head(args), 0)], rem), f2)
        else:
            return xa_fe_scan_loop(rem, f2)
    elif (al_truthy(istop) and al_equal(hn, "defmacro")):
        if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
            _mok = (
                raise_err(("Forbidden internal compiler op in user code: " + str(head(args))))
                if (symbolp(head(args)) and al_truthy(xa_chk_bad_bind_p(str(head(args)), None)))
                else True
            )
            _pok = xa_chk_defmacro_params_bad(nth(1, args))
            f1 = xa_fe_flag_set(flags, 1, (xa_nvl_has_vec([head(args), nth(1, args)]) if al_equal((flags & 1), 0) else None))
            return xa_fe_scan_loop(xa_chk_push_exprs(tail(tail(args)), None, rem), f1)
        else:
            return xa_fe_scan_loop(rem, flags)
    elif al_truthy(xa_chk_bad_op_head_opts(hn, al_bool((not al_equal((flags & 16), 0))))):
        raise RuntimeError(("Forbidden internal compiler op in user code: " + str(hd)))
    elif al_equal(hn, "defvar"):
        _ok = (
            raise_err(("Forbidden internal compiler op in user code: " + str(head(args))))
            if (pairp(args) and symbolp(head(args)) and al_truthy(xa_chk_bad_bind_p(str(head(args)), None)))
            else True
        )
        raise RuntimeError("Pure error: Alien is strictly pure; defvar is not supported")
    elif al_equal(hn, "setq"):
        _ok = (
            raise_err(("Forbidden internal compiler op in user code: " + str(head(args))))
            if (pairp(args) and symbolp(head(args)) and al_truthy(xa_chk_bad_bind_p(str(head(args)), True)))
            else True
        )
        raise RuntimeError("Pure error: Alien is strictly pure; setq is not supported")
    elif al_equal(hn, "while"):
        raise RuntimeError("Pure error: Alien is strictly pure; while is not supported")
    elif al_equal(hn, "module"):
        if (istop is None):
            raise RuntimeError("Module error: module must be at top level")
        else:
            f1 = xa_fe_flag_set(flags, 2, True)
            if pairp(args):
                return xa_fe_scan_loop(cons(cons(head(args), None), xa_chk_push_exprs(tail(args), True, rem)), f1)
            else:
                return xa_fe_scan_loop(rem, f1)
    elif al_equal(hn, "import"):
        if (istop is None):
            raise RuntimeError("Module error: (import ...) is only allowed at top level or inside (module ...)")
        else:
            _ok = xa_chk_decl_loop(xa_chk_push_list(args, None))
            f1 = xa_fe_flag_set(flags, 2, True)
            f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec(args) if al_equal((f1 & 1), 0) else None))
            return xa_fe_scan_loop(rem, f2)
    elif (al_truthy(istop) and
        (al_equal(hn, "defstruct") or
            al_equal(hn, "struct") or
            al_equal(hn, "data") or
            al_equal(hn, "type"))):
        _dok = xa_chk_decl_loop(xa_chk_push_list(args, None))
        f1 = xa_fe_flag_set(flags, 4, True)
        f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec(args) if al_equal((f1 & 1), 0) else None))
        return xa_fe_scan_loop(rem, f2)
    elif (al_truthy(istop) and al_equal(hn, "trait")):
        f1 = xa_fe_flag_set(flags, 4, True)
        f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec(args) if al_equal((f1 & 1), 0) else None))
        return xa_fe_scan_loop(xa_chk_trait_args(args, rem), f2)
    elif (al_truthy(istop) and al_equal(hn, "impl")):
        if pairp(args):
            _dok = xa_chk_decl_loop([head(args)])
            f1 = xa_fe_flag_set(flags, 4, True)
            f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec(args) if al_equal((f1 & 1), 0) else None))
            return xa_fe_scan_loop(xa_chk_push_exprs(tail(args), True, rem), f2)
        else:
            raise RuntimeError("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
    elif (al_truthy(istop) and al_equal(hn, "export")):
        f1 = xa_fe_flag_set(flags, 1, (xa_nvl_has_vec(args) if al_equal((flags & 1), 0) else None))
        return xa_fe_scan_loop(xa_chk_syms_or_exprs(args, None, rem), f1)
    elif (al_truthy(istop) and (al_equal(hn, "extern-c") or al_equal(hn, "export-c"))):
        _dok = xa_chk_decl_loop(xa_chk_push_list(args, None))
        return xa_fe_scan_loop(rem, flags)
    elif (al_truthy(istop) and
        (al_equal(hn, "defun") or
            al_equal(hn, "defun-local") or
            al_equal(hn, "def") or
            al_equal(hn, "def-"))):
        return xa_fe_scan_defun(hn, args, rem, flags)
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
        if pairp(args):
            f1 = xa_fe_flag_set(flags, 4, (True if al_equal(hn, "par-let") else xa_mac_bnds_typed_p(head(args))))
            f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec(head(args)) if al_equal((f1 & 1), 0) else None))
            return xa_fe_scan_loop(xa_chk_push_exprs(tail(args), None, xa_chk_let_bnds(head(args), rem)), f2)
        else:
            return xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), xa_fe_flag_set(flags, 4, al_equal(hn, "par-let")))
    elif al_equal(hn, "cond"):
        return xa_fe_scan_loop(xa_chk_cond_cls(args, rem), flags)
    elif al_equal(hn, "case"):
        if pairp(args):
            f1 = xa_fe_case_keys_has_vec(tail(args), flags)
            return xa_fe_scan_loop(cons(cons(head(args), None), xa_chk_case_cls(tail(args), rem)), f1)
        else:
            return xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), flags)
    elif al_equal(hn, "match"):
        f1 = xa_fe_flag_set(flags, 4, True)
        if pairp(args):
            f2 = xa_fe_match_pats_has_vec(tail(args), f1)
            return xa_fe_scan_loop(cons(cons(head(args), None), xa_chk_match_cls(tail(args), rem)), f2)
        else:
            return xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), f1)
    elif al_equal(hn, "recv-match"):
        __th_1 = True
        __th_2 = xa_fe_flag_set(flags, 4, __th_1)
        __th_3 = xa_fe_match_pats_has_vec(args, __th_2)
        return xa_fe_scan_loop(xa_chk_recv_cls(args, rem), __th_3)
    elif al_equal(hn, "lambda"):
        if pairp(args):
            _idok = xa_pure_id_chk(head(args))
            _pok = xa_chk_typed_params(head(args))
            lh = xa_parse_lambda_hdr(args)
            _rok = (xa_chk_decl_loop([nth(3, lh)]) if al_truthy(nth(2, lh)) else True)
            f1 = xa_fe_flag_set(flags, 1, (xa_nvl_has_vec([nth(0, lh), nth(3, lh)]) if al_equal((flags & 1), 0) else None))
            return xa_fe_scan_loop(xa_chk_push_exprs(nth(4, lh), None, rem), f1)
        else:
            return xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), flags)
    elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
        f1 = xa_fe_flag_set(flags, 4, al_equal(hn, "bind"))
        if pairp(args):
            _idok = xa_pure_id_chk(head(args))
            _pok = xa_chk_typed_params(head(args))
            f2 = xa_fe_flag_set(f1, 1, (xa_nvl_has_vec([head(args)]) if al_equal((f1 & 1), 0) else None))
            return xa_fe_scan_loop(xa_chk_push_exprs(tail(args), None, rem), f2)
        else:
            return xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), f1)
    elif (al_equal(hn, "future") or
        al_equal(hn, "->>") or
        al_equal(hn, "unquote") or
        al_equal(hn, "unquote-splicing") or
        (al_equal(hn, "map") and al_truthy(xa_mac_even_len_p(args)))):
        return xa_fe_scan_loop(xa_chk_push_proper_exprs(args, None, rem), xa_fe_flag_set(flags, 4, True))
    elif al_equal(hn, "with-arena"):
        return xa_fe_scan_loop(xa_chk_push_proper_exprs(args, None, rem), xa_fe_flag_set(flags, 8, True))
    else:
        return xa_fe_scan_loop(xa_chk_push_proper_exprs(args, None, rem), flags)

# Runs shape, duplicate-binder, and fused frontend checks on one compound form.
def xa_fe_scan_form(hd, hn, args, istop, rem, flags):
    _shape = xa_chk_shape_form(hn, args)
    if al_equal(hn, "quote"):
        f1 = xa_fe_flag_set(flags, 1, (xa_nvl_has_vec(args) if al_equal((flags & 1), 0) else None))
        return xa_fe_scan_loop(rem, f1)
    elif al_equal(hn, "__xa_vec_lit"):
        if (xa_chk_plen(args, 0) < 0):
            raise RuntimeError("Malformed vector literal: improper argument list")
        else:
            f1 = xa_fe_flag_set(flags, 1, (xa_nvl_has_vec(args) if al_equal((flags & 1), 0) else None))
            return xa_fe_scan_loop(rem, f1)
    else:
        _dup = xa_chk_dup_form(hn, args)
        return xa_fe_scan_form_b(hd, hn, args, istop, rem, flags)

# Selectively normalizes vector/f64 literals per top-level form via `xa-nvl-loop`, skipping forms that
# contain none and falling back on improper lists.
def xa_nvl_forms_loop(xs, orig, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        f = head(xs)
        nf = (xa_nvl_loop([cons(1, f)], None) if al_truthy(xa_nvl_has_vec([f])) else f)
        return xa_nvl_forms_loop(tail(xs), orig, cons(nf, acc))
    else:
        return xa_nvl_loop([cons(1, orig)], None)

# Entry point for vector/f64 literal normalization, dispatching single symbol-headed forms directly to
# `xa-nvl-loop` and form lists through `xa-nvl-forms-loop`.
def xa_nvl_forms(forms0):
    if (pairp(forms0) and symbolp(head(forms0))):
        return xa_nvl_loop([cons(1, forms0)], None)
    else:
        return xa_nvl_forms_loop(forms0, forms0, None)

# Explicit-stack single-pass frontend scan validating user forms and computing `(vec|mod|mac|uniq)` feature flags.
def xa_fe_scan_loop(stk, flags):
    if (stk is None):
        return flags
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        istop = tail(top)
        if symbolp(expr):
            sn = str(expr)
            if al_truthy(xa_chk_bad_val_sym_p(sn)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + sn))
            else:
                return xa_fe_scan_loop(rem, flags)
        elif (pairp(expr) is None):
            f1 = xa_fe_flag_set(flags, 1, (vecp(expr) or f64p(expr)))
            return xa_fe_scan_loop(rem, f1)
        else:
            hd = head(expr)
            args = tail(expr)
            if symbolp(hd):
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("if")):
                    n = xa_chk_plen(args, 0)
                    if ((n < 2) or (n > 3)):
                        if (n < 0):
                            raise RuntimeError("Malformed if: improper argument list")
                        else:
                            raise RuntimeError("Malformed if")
                    else:
                        return xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), flags)
                elif al_equal(__xar_case_k, sym("and")) or al_equal(__xar_case_k, sym("or")) or al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("values")) or al_equal(__xar_case_k, sym("catch-return")):
                    if (xa_chk_plen(args, 0) < 0):
                        raise RuntimeError(("Malformed " + (str(hd) + ": improper argument list")))
                    else:
                        return xa_fe_scan_loop(xa_chk_push_exprs(args, None, rem), flags)
                elif al_equal(__xar_case_k, sym("quote")) or al_equal(__xar_case_k, sym("quasiquote")) or al_equal(__xar_case_k, sym("defmacro")) or al_equal(__xar_case_k, sym("defvar")) or al_equal(__xar_case_k, sym("setq")) or al_equal(__xar_case_k, sym("while")) or al_equal(__xar_case_k, sym("module")) or al_equal(__xar_case_k, sym("import")) or al_equal(__xar_case_k, sym("defstruct")) or al_equal(__xar_case_k, sym("struct")) or al_equal(__xar_case_k, sym("data")) or al_equal(__xar_case_k, sym("type")) or al_equal(__xar_case_k, sym("export")) or al_equal(__xar_case_k, sym("defun")) or al_equal(__xar_case_k, sym("defun-local")) or al_equal(__xar_case_k, sym("def")) or al_equal(__xar_case_k, sym("def-")) or al_equal(__xar_case_k, sym("trait")) or al_equal(__xar_case_k, sym("impl")) or al_equal(__xar_case_k, sym("let")) or al_equal(__xar_case_k, sym("par-let")) or al_equal(__xar_case_k, sym("let*")) or al_equal(__xar_case_k, sym("cond")) or al_equal(__xar_case_k, sym("case")) or al_equal(__xar_case_k, sym("match")) or al_equal(__xar_case_k, sym("recv-match")) or al_equal(__xar_case_k, sym("lambda")) or al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")) or al_equal(__xar_case_k, sym("future")) or al_equal(__xar_case_k, sym("->>")) or al_equal(__xar_case_k, sym("unquote")) or al_equal(__xar_case_k, sym("unquote-splicing")) or al_equal(__xar_case_k, sym("map")) or al_equal(__xar_case_k, sym("with-arena")) or al_equal(__xar_case_k, sym("return-val")):
                    return xa_fe_scan_form(hd, str(hd), args, istop, rem, flags)
                else:
                    raw = str(hd)
                    n = al_len(raw)
                    if ((n > 0) and (not al_num_eq(al_at(raw, 0), 95)) and (xa_str_has_upper_p(raw, 0, n) is None)):
                        return xa_fe_scan_loop(xa_chk_push_proper_exprs(args, None, rem), flags)
                    else:
                        return xa_fe_scan_form(hd, string_downcase(raw), args, istop, rem, flags)
            else:
                return xa_fe_scan_loop(xa_chk_push_proper_exprs(expr, None, rem), flags)

# Entry point executing the fused frontend validation and feature-flag scan (flag bit 16 allows host stash ops).
def xa_fe_scan_forms_opts(forms, allow_stash):
    return xa_fe_scan_loop(xa_chk_push_exprs(forms, True, None), (16 if al_truthy(allow_stash) else 0))

# Scans reversed top-level forms one by one in the exact order `xa-chk-push-exprs` pops them, recording which
# individual forms set flag bit 1 (vector/f64 literal) so `xa-nvl-loop` skips all remaining forms.
def xa_fe_scan_rev_forms(rforms, base_flags, all_flags, tagged):
    if (rforms is None):
        return cons(all_flags, tagged)
    else:
        f = head(rforms)
        ff = xa_fe_scan_loop([cons(f, True)], base_flags)
        return xa_fe_scan_rev_forms(tail(rforms), base_flags, (all_flags | ff), cons(cons(f, al_bool((not al_num_eq((ff & 1), 0)))), tagged))

# Rebuilds top-level forms from `(form . has-vec)` tags, normalizing only forms that flagged bit 1.
def xa_nvl_apply_tagged(tagged, acc):
    if (tagged is None):
        return reverse(acc)
    else:
        it = head(tagged)
        f = head(it)
        return xa_nvl_apply_tagged(tail(tagged), cons((xa_nvl_loop([cons(1, f)], None) if al_truthy(tail(it)) else f), acc))

# Frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding stdlib
# and allowing host stash ops in trusted evaluator builds. A program the scan finds nothing to expand in still
# runs the expansion when `xa-tr-needs-p` sees trait syntax or a binder taking the reserved `__xat_` namespace, so
# Pass A's reserved-name check covers a program of plain `defun` / `defun-local` / `extern-c` forms too.
def xa_prep_forms_opts(forms0, embed, allow_stash):
    proper_top = (
        (
            (xa_proper_list_p(forms0) if (not symbolp(head(forms0))) else None)
            if pairp(tail(forms0))
            else None
        )
        if pairp(forms0)
        else None
    )
    sr = (
        xa_fe_scan_rev_forms(reverse(forms0), (16 if al_truthy(allow_stash) else 0), (16 if al_truthy(allow_stash) else 0), None)
        if al_truthy(proper_top)
        else None
    )
    flags = (head(sr) if al_truthy(proper_top) else xa_fe_scan_forms_opts(forms0, allow_stash))
    forms = (forms0 if al_num_eq((flags & 1), 0) else (xa_nvl_apply_tagged(tail(sr), None) if al_truthy(proper_top) else xa_nvl_forms(forms0)))
    hasmod = al_bool((not al_equal((flags & 2), 0)))
    modded = (xa_expand_modules(forms) if al_truthy(hasmod) else forms)
    expanded = (xa_expand_macros(modded) if al_truthy(hasmod) else (xa_expand_macros_body(modded, 0) if (not al_equal((flags & 4), 0)) else (xa_expand_macros_body(modded, 0) if al_truthy(xa_tr_needs_p(modded)) else modded)))
    if al_truthy(embed):
        return xa_prep_embed_std(expanded)
    else:
        return xa_prep_check_reserved_std(expanded)

# Standard frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding the stdlib.
def xa_prep_forms_with(forms0, embed):
    return xa_prep_forms_opts(forms0, embed, None)

# Recognizes an applied packed vector head (`(f64-vec N)`, `(!u8-vec N)`), the only shape in which a packed
# vector carries a compile-time length index and therefore needs its raw signature kept.
def xa_vecn_packed_head_p(hs):
    if ((al_len(hs) > 1) and al_equal(al_at(hs, 0), 33)):
        return xa_vecn_packed_kind_p(al_sub(hs, 1, al_len(hs)))
    else:
        return xa_vecn_packed_kind_p(hs)

# Explicit-stack scan testing whether a raw type expression tree contains any parameterized container
# constructor (`vec`, `list`, `pvec`, `map`, `pair`, `!vec`, `!map`) that requires `xa-gtyp-check-mod-lim`.
def xa_raw_type_has_param_loop(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) and symbolp(head(x))):
            hs = string_downcase(str(head(x)))
            if (al_equal(hs, "vec") or
                al_equal(hs, "list") or
                al_equal(hs, "pvec") or
                al_equal(hs, "map") or
                al_equal(hs, "pair") or
                al_equal(hs, "!vec") or
                al_equal(hs, "!map") or
                al_equal(hs, "fn") or
                al_equal(hs, "values") or
                al_equal(hs, "?") or
                al_equal(hs, "tuple") or
                al_equal(hs, "pid") or
                al_equal(hs, "or") or
                al_truthy(xa_vecn_packed_head_p(hs)) or
                al_equal(hs, "future")):
                return True
            else:
                return xa_raw_type_has_param_loop(xa_rev_prepend_safe(tail(x), rem))
        elif pairp(x):
            return xa_raw_type_has_param_loop(cons(head(x), cons(tail(x), rem)))
        else:
            return xa_raw_type_has_param_loop(rem)

# Predicate checking whether a single raw type expression mentions a parameterized container type.
def xa_raw_type_has_param_p(rawt):
    return xa_raw_type_has_param_loop([rawt])

# Checks whether any ADT variant's raw field type list uses a parameterized container type.
def xa_raw_data_vars_has_param_p(rawvars):
    if (rawvars is None):
        return None
    elif (pairp(head(rawvars)) and al_truthy(xa_raw_type_has_param_loop(tail(head(rawvars))))):
        return True
    else:
        return xa_raw_data_vars_has_param_p(tail(rawvars))

# Checks whether any parameter in a `defun` parameter list carries a parameterized container annotation.
def xa_scan_pre_params_has_param_p(ps):
    if (pairp(ps) is None):
        return None
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and al_truthy(xa_raw_type_has_param_p(nth(1, p)))):
            return True
        else:
            return xa_scan_pre_params_has_param_p(tail(ps))

# Checks whether a `defun`/`defun-local` signature uses function-level type parameters or any parameterized
# container/function type so `" ?has_gen"` can be set before `xa-scan-top-raw` scans any function.
def xa_scan_pre_defun_has_param_p(f, stypes):
    if (not (pairp(tail(f)) and pairp(tail(tail(f))))):
        return None
    elif pairp(nth(1, f)):
        return True
    elif al_truthy(xa_scan_pre_params_has_param_p(nth(2, f))):
        return True
    else:
        sig = xa_split_defun_sig(tail(tail(tail(f))))
        if (al_truthy(head(sig)) and pairp(nth(1, sig))):
            retsp = xa_split_ret_refinement_in(nth(1, sig), stypes, True)
            return xa_raw_type_has_param_p(head(retsp))
        else:
            return None

# Idempotently sets the `" ?has_gen"` flag in `mod`'s `stypes` table to enable `xa-gtyp-check-mod-lim`.
def xa_scan_pre_mark_gen(mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    if ((not (st is None)) and al_truthy(xa_sb_has_p(" ?has_gen", st))):
        return mod
    else:
        return xa_cmod_set_typtbl(mod, [ft, xa_sb_put(" ?has_gen", True, st)])

# Registers a `__xa_struct_meta` form into `xa-cmod`'s `stypes` table, interning its tag symbol and generic metadata.
def xa_scan_pre_struct_meta(f, mod):
    nstr = nth(1, f)
    nf = nth(2, f)
    ftypes = nth(3, f)
    ntparams = (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0)
    rawftypes = (nth(5, f) if pairp(tail(tail(tail(tail(tail(f)))))) else None)
    tparams = (nth(6, f) if pairp(tail(tail(tail(tail(tail(tail(f))))))) else None)
    sname = ("struct:" + nstr)
    sp = xa_cmod_intern_sym(("__struct_" + nstr), mod)
    mod1 = tail(sp)
    tt = xa_cmod_typtbl(mod1)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    st1 = xa_sb_put(sname, cons(nf, ftypes), st)
    _effok = xa_validate_tdecl_effs(rawftypes, xa_hdr_effparams_only(tparams, None))
    hasgen = (True if (ntparams > 0) else xa_raw_type_has_param_loop(rawftypes))
    st2a = xa_sb_put((" ?typmeta:" + nstr), [ntparams, tparams, rawftypes, None], st1)
    st2 = (xa_sb_put(" ?has_gen", True, st2a) if al_truthy(hasgen) else st2a)
    oldall = (lambda ah: (None if (ah is None) else tail(ah)))(xa_sb_get(" ?all_tparams", st2))
    newall = xa_str_list_to_avl(tparams, oldall)
    st3 = xa_sb_put(" ?all_tparams", newall, st2)
    return xa_cmod_set_typtbl(mod1, [ft, st3])

# Flattens an ADT's `(VariantName FieldType ...)` list into one list of raw field type expressions.
def xa_data_vars_raw_types(rawvars, acc):
    if (rawvars is None):
        return acc
    else:
        return xa_data_vars_raw_types(tail(rawvars), (xa_rev_prepend(tail(head(rawvars)), acc) if pairp(head(rawvars)) else acc))

# Registers a `__xa_data_meta` ADT into `stypes` (data record, negative-arity struct entry, variant tags,
# and generic metadata).
def xa_scan_pre_data_meta(f, mod):
    tname = nth(1, f)
    base = nth(2, f)
    vmeta = nth(3, f)
    ntparams = (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0)
    tparams = (nth(5, f) if pairp(tail(tail(tail(tail(tail(f)))))) else None)
    rawvars = (nth(6, f) if pairp(tail(tail(tail(tail(tail(tail(f))))))) else None)
    dkey = ("data:" + tname)
    skey = ("struct:" + tname)
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    rec = [base, vmeta]
    st1 = xa_sb_put(dkey, rec, st)
    st2 = xa_sb_put(skey, cons(-1, rec), st1)
    st3 = xa_scan_data_put_tags(vmeta, skey, st2)
    _effok = xa_validate_tdecl_effs(xa_data_vars_raw_types(rawvars, None), xa_hdr_effparams_only(tparams, None))
    hasgen = (True if (ntparams > 0) else xa_raw_data_vars_has_param_p(rawvars))
    st4a = xa_sb_put((" ?typmeta:" + tname), [ntparams, tparams, rawvars, True], st3)
    st4 = (xa_sb_put(" ?has_gen", True, st4a) if al_truthy(hasgen) else st4a)
    oldall = (lambda ah: (None if (ah is None) else tail(ah)))(xa_sb_get(" ?all_tparams", st4))
    newall = xa_str_list_to_avl(tparams, oldall)
    st5 = xa_sb_put(" ?all_tparams", newall, st4)
    return xa_cmod_set_typtbl(mod, [ft, st5])

# Records that user code defined a function shadowing a public stdlib name so polymorphic stdlib typing
# does not override the user's definition.
def xa_scan_pre_mark_user_std(fname, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    return xa_cmod_set_typtbl(mod, [ft, xa_sb_put((" ?user_std:" + fname), True, st)])

# Explicit-stack scan testing whether any nested expression (e.g. inside `xa-try`) contains a typed
# `lambda` or typed `mv-let` binder without triggering `has_ho` / `has_ho_strong` on untyped `xa-try` thunks.
def xa_scan_pre_has_typed_p(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_scan_pre_has_typed_p(rem)
        else:
            hd = head(e)
            args = tail(e)
            if (symbolp(hd) is None):
                return xa_scan_pre_has_typed_p(xa_rev_prepend(e, rem))
            else:
                hn = xa_bi_name(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_scan_pre_has_typed_p(rem)
                elif (al_equal(hn, "lambda") and pairp(args)):
                    lh = xa_parse_lambda_hdr(args)
                    if (al_truthy(xa_pure_typed_binder_p(nth(0, lh))) or al_truthy(nth(2, lh))):
                        return True
                    else:
                        return xa_scan_pre_has_typed_p(xa_rev_prepend(nth(4, lh), rem))
                elif (al_equal(hn, "mv-let") and pairp(args) and pairp(tail(args))):
                    if al_truthy(xa_pure_typed_binder_p(head(args))):
                        return True
                    else:
                        return xa_scan_pre_has_typed_p(cons(nth(1, args), xa_rev_prepend(tail(tail(args)), rem)))
                else:
                    return xa_scan_pre_has_typed_p(xa_rev_prepend(args, rem))

# Explicit-stack scan classifying user higher-order constructs: `3` for typed lambda/mv-let, `2` for strong HO,
# `1` for soft HO, `0` for none; keeps scanning past `2` so nested typed binders still trigger `" ?has_gen"`.
def xa_scan_pre_ho_loop(stk, best):
    if (stk is None):
        return best
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        lex = tail(it)
        if (pairp(e) is None):
            return xa_scan_pre_ho_loop(rem, best)
        else:
            hd = head(e)
            args = tail(e)
            if (symbolp(hd) is None):
                nb = ((2 if (best < 2) else best) if (pairp(hd) and symbolp(head(hd)) and al_equal(str(head(hd)), "lambda")) else (1 if (best < 1) else best))
                return xa_scan_pre_ho_loop(cons(cons(hd, lex), xa_scan_pre_push_lex(args, lex, rem)), nb)
            else:
                hn = xa_bi_name(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_scan_pre_ho_loop(rem, best)
                elif al_equal(hn, "xa-try"):
                    if al_truthy(xa_scan_pre_has_typed_p(args)):
                        return 3
                    else:
                        return xa_scan_pre_ho_loop(rem, best)
                elif (al_equal(hn, "funcall") or
                    al_equal(hn, "pfold") or
                    al_equal(hn, "pmap") or
                    al_equal(hn, "pmap-vec")):
                    return xa_scan_pre_ho_loop(xa_scan_pre_push_lex(args, lex, rem), (2 if (best < 2) else best))
                elif (not (xa_sb_has_p(str(hd), lex) is None)):
                    return xa_scan_pre_ho_loop(xa_scan_pre_push_lex(args, lex, rem), (2 if (best < 2) else best))
                elif al_equal(hn, "lambda"):
                    if pairp(args):
                        lh = xa_parse_lambda_hdr(args)
                        if (al_truthy(xa_pure_typed_binder_p(nth(0, lh))) or al_truthy(nth(2, lh))):
                            return 3
                        else:
                            nlex = xa_scan_pre_add_syms(nth(1, lh), lex)
                            return xa_scan_pre_ho_loop(xa_scan_pre_push_lex(nth(4, lh), nlex, rem), (1 if (best < 1) else best))
                    else:
                        return xa_scan_pre_ho_loop(rem, (1 if (best < 1) else best))
                elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                    if (pairp(args) is None):
                        return xa_scan_pre_ho_loop(rem, best)
                    else:
                        return xa_scan_pre_ho_let(head(args), al_equal(hn, "let*"), lex, lex, tail(args), rem, best)
                elif al_equal(hn, "mv-let"):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_scan_pre_ho_loop(rem, best)
                    elif al_truthy(xa_pure_typed_binder_p(head(args))):
                        return 3
                    else:
                        nlex = xa_scan_pre_add_syms(head(args), lex)
                        return xa_scan_pre_ho_loop(cons(cons(nth(1, args), lex), xa_scan_pre_push_lex(tail(tail(args)), nlex, rem)), best)
                elif al_equal(hn, "case"):
                    if (pairp(args) is None):
                        return xa_scan_pre_ho_loop(rem, best)
                    else:
                        return xa_scan_pre_ho_loop(cons(cons(head(args), lex), xa_scan_pre_push_case(tail(args), lex, rem)), best)
                elif al_equal(hn, "cond"):
                    return xa_scan_pre_ho_loop(xa_scan_pre_push_cond(args, lex, rem), best)
                elif (al_equal(hn, "if") and pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
                    return xa_scan_pre_ho_loop(xa_scan_pre_push_lex(args, lex, rem), (1 if (best < 1) else best))
                elif al_equal(hn, "__xa_uniq"):
                    if pairp(tail(args)):
                        return xa_scan_pre_ho_loop(cons(cons(nth(1, args), lex), rem), best)
                    else:
                        return xa_scan_pre_ho_loop(rem, best)
                elif al_equal(hn, "__xa_setq"):
                    if pairp(tail(args)):
                        return xa_scan_pre_ho_loop(cons(cons(nth(1, args), lex), rem), best)
                    else:
                        return xa_scan_pre_ho_loop(rem, best)
                else:
                    return xa_scan_pre_ho_loop(xa_scan_pre_push_lex(args, lex, rem), best)

# Adds bare or typed parameter names into an AVL lexical set for `xa-scan-pre-ho-loop`.
def xa_scan_pre_add_syms(ps, lex):
    if (pairp(ps) is None):
        return lex
    else:
        p = head(ps)
        s = (head(p) if pairp(p) else p)
        return xa_scan_pre_add_syms(tail(ps), (xa_avl_put(str(s), True, lex) if symbolp(s) else lex))

# Pushes a list of expressions paired with `lex` onto the higher-order pre-scan stack.
def xa_scan_pre_push_lex(xs, lex, stk):
    if (pairp(xs) is None):
        return stk
    else:
        return xa_scan_pre_push_lex(tail(xs), lex, cons(cons(head(xs), lex), stk))

# Pushes `case` clause bodies (skipping key datums) onto the higher-order pre-scan stack.
def xa_scan_pre_push_case(cls, lex, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        return xa_scan_pre_push_case(tail(cls), lex, (xa_scan_pre_push_lex(tail(cl), lex, stk) if pairp(cl) else stk))

# Pushes `cond` clause tests and bodies onto the higher-order pre-scan stack.
def xa_scan_pre_push_cond(cls, lex, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        return xa_scan_pre_push_cond(tail(cls), lex, (xa_scan_pre_push_lex(cl, lex, stk) if pairp(cl) else stk))

# Pushes `let`/`let*` initializers and body onto the higher-order pre-scan stack with accurate local scoping.
def xa_scan_pre_ho_let(bnds, isstar, olex, clex, body, stk, best):
    if (pairp(bnds) is None):
        return xa_scan_pre_ho_loop(xa_scan_pre_push_lex(body, clex, stk), best)
    else:
        b = head(bnds)
        vn = (xa_mac_bnd_var(b) if pairp(b) else None)
        nlex = (xa_avl_put(str(vn), True, clex) if symbolp(vn) else clex)
        evallex = (clex if al_truthy(isstar) else olex)
        nstk = (cons(cons(nth(1, b), evallex), stk) if (pairp(b) and pairp(tail(b))) else stk)
        return xa_scan_pre_ho_let(tail(bnds), isstar, olex, nlex, body, nstk, best)

# Classifies higher-order constructs inside a `defun`/`defun-local` body (`2` strong, `1` soft, `0` none).
def xa_scan_pre_defun_ho(f):
    if (not (pairp(tail(f)) and pairp(tail(tail(f))) and pairp(tail(tail(tail(f)))))):
        return 0
    else:
        sig = xa_split_defun_sig(tail(tail(tail(f))))
        lex0 = xa_scan_pre_add_syms(nth(2, f), None)
        return xa_scan_pre_ho_loop(xa_scan_pre_push_lex(nth(4, sig), lex0, None), 0)

# Records `" ?has_ho"` in the module's struct table so typed modules with lambdas/non-sym calls run `xa-gtyp-check-mod-lim`.
def xa_scan_pre_mark_ho(mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    if ((not (st is None)) and
        (al_truthy(xa_sb_has_p(" ?has_gen", st)) or al_truthy(xa_sb_has_p(" ?has_ho", st)))):
        return mod
    else:
        return xa_cmod_set_typtbl(mod, [ft, xa_sb_put(" ?has_ho", True, st)])

# Records `" ?has_ho_strong"` (without setting `" ?has_gen"`) for modules using `funcall`, `pmap`, `pfold`, or local-var calls.
def xa_scan_pre_mark_ho_strong(mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    if ((not (st is None)) and
        (al_truthy(xa_sb_has_p(" ?has_gen", st)) or al_truthy(xa_sb_has_p(" ?has_ho_strong", st)))):
        return mod
    else:
        return xa_cmod_set_typtbl(mod, [ft, xa_sb_put(" ?has_ho_strong", True, st)])

# Records `" ?has_gen"` and `" ?has_let_ann"` in `stypes` so typed `lambda`/`bind`/`mv-let` always run generic checking and stripping.
def xa_scan_pre_mark_let_ann(mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    return xa_cmod_set_typtbl(mod, [ft, xa_sb_put(" ?has_let_ann", True, xa_sb_put(" ?has_gen", True, st))])

# Records one key->val metadata flag in `mod`'s `stypes` table during pre-scanning.
def xa_scan_pre_st_put(k, v, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    return xa_cmod_set_typtbl(mod, [ft, xa_sb_put(k, v, st)])

# Appends one entry onto a list-valued metadata key in `mod`'s `stypes` table.
def xa_scan_pre_st_cons(k, item, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    old = (None if (st is None) else xa_sb_get_val(k, st))
    return xa_cmod_set_typtbl(mod, [ft, xa_sb_put(k, cons(item, old), st)])

# Counts the total compiler-generated `defun`s emitted after a `__xa_data_meta` (type predicate plus per-variant ctors/preds/accessors).
def xa_data_genfn_count(vmeta, acc):
    if (vmeta is None):
        return acc
    else:
        return xa_data_genfn_count(tail(vmeta), (acc + (2 + xa_list_len(nth(2, head(vmeta))))))

# Tail-recursive pre-pass registering `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta`, tracking stdlib/generated defs
# under `--strict-types`, and setting `" ?has_gen"` / `" ?has_let_ann"` / `" ?has_ho"` / `" ?has_ho_strong"`.
def xa_scan_pre_metas_loop(forms, mod, instd, genleft, strict_p):
    if (forms is None):
        return mod
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and al_equal(head(f0), sym("__xa_mod_top")) and pairp(tail(tail(f0))))
            else f0
        )
        if (pairp(f) and al_equal(head(f), sym("__xa_std_begin"))):
            return xa_scan_pre_metas_loop(tail(forms), mod, True, 0, strict_p)
        elif (pairp(f) and al_equal(head(f), sym("__xa_std_end"))):
            return xa_scan_pre_metas_loop(tail(forms), mod, None, 0, strict_p)
        elif (pairp(f) and al_equal(head(f), sym("__xa_type_meta"))):
            m1 = (
                xa_scan_pre_st_cons(" ?user_taliases", cons(nth(1, f), nth(4, f)), mod)
                if (al_truthy(strict_p) and (instd is None) and pairp(tail(tail(tail(tail(f))))))
                else mod
            )
            return xa_scan_pre_metas_loop(tail(forms), m1, instd, 0, strict_p)
        elif (pairp(f) and al_equal(head(f), sym("__xa_struct_meta"))):
            m1 = xa_scan_pre_struct_meta(f, mod)
            m2 = (
                xa_scan_pre_st_cons(" ?user_types", nth(1, f), m1)
                if (al_truthy(strict_p) and (instd is None))
                else m1
            )
            nf = (nth(2, f) if (pairp(tail(tail(f))) and numberp(nth(2, f))) else 0)
            return xa_scan_pre_metas_loop(tail(forms), m2, instd, ((2 + (2 * nf)) if al_truthy(strict_p) else 0), strict_p)
        elif (pairp(f) and al_equal(head(f), sym("__xa_data_meta"))):
            m1 = xa_scan_pre_data_meta(f, mod)
            m2 = (
                xa_scan_pre_st_cons(" ?user_types", nth(1, f), m1)
                if (al_truthy(strict_p) and (instd is None))
                else m1
            )
            vm = (nth(3, f) if pairp(tail(tail(tail(f)))) else None)
            return xa_scan_pre_metas_loop(tail(forms), m2, instd, ((1 + xa_data_genfn_count(vm, 0)) if al_truthy(strict_p) else 0), strict_p)
        elif (pairp(f) and (al_equal(head(f), sym("defun")) or al_equal(head(f), sym("defun-local")))):
            fn0 = (xa_def_hdr_name(nth(1, f)) if pairp(tail(f)) else None)
            mod0a = (xa_scan_pre_st_put((" ?std_fn:" + str(fn0)), True, mod) if (al_truthy(strict_p) and al_truthy(instd) and (not (fn0 is None))) else (xa_scan_pre_st_put((" ?std_fn:" + str(fn0)), None, mod) if (al_truthy(strict_p) and (instd is None) and al_equal(genleft, 0) and (not (fn0 is None))) else mod))
            mod0b = (xa_scan_pre_st_put((" ?genfn:" + str(fn0)), True, mod0a) if (al_truthy(strict_p) and (genleft > 0) and (not (fn0 is None))) else (xa_scan_pre_st_put((" ?genfn:" + str(fn0)), None, mod0a) if (al_truthy(strict_p) and (instd is None) and al_equal(genleft, 0) and (not (fn0 is None))) else mod0a))
            ngl = ((genleft - 1) if (genleft > 0) else 0)
            mod1 = (
                xa_scan_pre_mark_user_std(str(fn0), mod0b)
                if ((instd is None) and (not (fn0 is None)) and al_truthy(xa_pub_std_name_p(str(fn0))))
                else mod0b
            )
            tt = xa_cmod_typtbl(mod1)
            st = (None if (tt is None) else head(tail(tt)))
            hasg = (xa_sb_has_p(" ?has_gen", st) if (not (st is None)) else None)
            hasla = (xa_sb_has_p(" ?has_let_ann", st) if (not (st is None)) else None)
            if (al_truthy(hasg) and al_truthy(hasla)):
                return xa_scan_pre_metas_loop(tail(forms), mod1, instd, ngl, strict_p)
            elif ((hasg is None) and al_truthy(xa_scan_pre_defun_has_param_p(f, st))):
                mod2 = xa_scan_pre_mark_gen(mod1)
                mod3 = (
                    xa_scan_pre_mark_let_ann(mod2)
                    if ((instd is None) and (hasla is None) and al_equal(xa_scan_pre_defun_ho(f), 3))
                    else mod2
                )
                return xa_scan_pre_metas_loop(tail(forms), mod3, instd, ngl, strict_p)
            elif (instd is None):
                hk = xa_scan_pre_defun_ho(f)
                if al_equal(hk, 3):
                    return xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_let_ann(mod1), instd, ngl, strict_p)
                elif al_truthy(hasg):
                    return xa_scan_pre_metas_loop(tail(forms), mod1, instd, ngl, strict_p)
                elif al_equal(hk, 2):
                    return xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_ho_strong(mod1), instd, ngl, strict_p)
                elif al_equal(hk, 1):
                    return xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_ho(mod1), instd, ngl, strict_p)
                else:
                    return xa_scan_pre_metas_loop(tail(forms), mod1, instd, ngl, strict_p)
            else:
                return xa_scan_pre_metas_loop(tail(forms), mod1, instd, ngl, strict_p)
        else:
            tt = xa_cmod_typtbl(mod)
            st = (None if (tt is None) else head(tail(tt)))
            hasg = (xa_sb_has_p(" ?has_gen", st) if (not (st is None)) else None)
            hasla = (xa_sb_has_p(" ?has_let_ann", st) if (not (st is None)) else None)
            if ((instd is None) and ((hasg is None) or (hasla is None))):
                hk = xa_scan_pre_ho_loop([cons(f, None)], 0)
                if al_equal(hk, 3):
                    return xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_let_ann(mod), instd, 0, strict_p)
                elif al_truthy(hasg):
                    return xa_scan_pre_metas_loop(tail(forms), mod, instd, 0, strict_p)
                elif al_equal(hk, 2):
                    return xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_ho_strong(mod), instd, 0, strict_p)
                elif al_equal(hk, 1):
                    return xa_scan_pre_metas_loop(tail(forms), xa_scan_pre_mark_ho(mod), instd, 0, strict_p)
                else:
                    return xa_scan_pre_metas_loop(tail(forms), mod, instd, 0, strict_p)
            else:
                return xa_scan_pre_metas_loop(tail(forms), mod, instd, 0, strict_p)

# Pre-pass populating struct/data metas, user-shadowed stdlib names, and `" ?has_gen"` before scanning signatures; the
# defmacro expander's scratch sandbox compile (`xa-macro-scratch-caps`) drops the host's `--strict-types`.
def xa_scan_pre_metas(forms, mod00):
    _chk = xa_check_strict_notc_conflict(mod00)
    cspec = xa_cmod_caps(mod00)
    mod = (
        xa_cmod_set_cflags(mod00, xa_cflags_drop_strict(xa_cmod_cflags(mod00)))
        if (al_truthy(xa_cmod_strict_types_p(mod00)) and
            al_truthy(xa_cmod_sandbox_p(mod00)) and
            pairp(cspec) and
            al_eq(head(cspec), sym("xa-macro-scratch")))
        else mod00
    )
    strict_p = xa_cmod_strict_types_p(mod)
    mod0 = (xa_scan_pre_mark_gen(mod) if al_truthy(strict_p) else mod)
    return xa_scan_pre_metas_loop(forms, mod0, None, 0, strict_p)

# Returns `cflags` with slot 8 (`strict-tc`) cleared, preserving slots 0..7 (`no-tc` and `pend` included).
def xa_cflags_drop_strict(cf):
    return [
        xa_nth_safe(0, cf),
        xa_nth_safe(1, cf),
        xa_nth_safe(2, cf),
        xa_nth_safe(3, cf),
        xa_nth_safe(4, cf),
        xa_nth_safe(5, cf),
        xa_nth_safe(6, cf),
        xa_nth_safe(7, cf)
    ]

# Full compiler scan entry point running pure/module/seeded-macro expansion before collecting functions and metadata.
def xa_scan_top_loop_if(forms, mod, ifm):
    _pchk = xa_check_pure_syntax(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    mforms = (xa_expand_modules_if(forms, ifm) if al_truthy(xa_mod_has_forms_p(forms)) else forms)
    xforms = xa_expand_macros_seeded(mforms, ifm)
    return xa_scan_top_raw(xforms, xa_scan_pre_metas(xforms, mod))

# Whole-program compiler scan entry point expanding modules/macros and building the `xa-cmod` symbol/function tables.
def xa_scan_top_loop(forms, mod):
    return xa_scan_top_loop_if(forms, mod, None)

# Fast entry when FORMS is already the exact output of xa-prep-forms-opts /
# xa-prep-forms-with (pure-syntax, nested-modimp,
# module expansion, and macro expansion have already run).
def xa_scan_top_loop_pre(forms, mod):
    return xa_scan_top_raw(forms, xa_scan_pre_metas(forms, mod))

# Walks already-expanded top-level forms to register functions, exports, FFI declarations, and top-level expressions in `xa-cmod`.
def xa_scan_top_raw(forms, mod):
    if (forms is None):
        v = tail(tail(tail(mod)))
        ffi0 = xa_cmod_ffi(mod)
        mod0 = xa_cmod_with_v(
            mod,
            map_put(map_put(map_put(v, 1, reverse(al_at(v, 1))), 4, reverse(al_at(v, 4))), 16, reverse(al_at(v, 16)))
        )
        mod1 = (xa_cmod_set_ffi(mod0, cons(reverse(head(ffi0)), reverse(tail(ffi0)))) if pairp(ffi0) else mod0)
        return xa_scan_finish_pending_contracts(mod1)
    else:
        rw = xa_scan_cb_rewrite_top(head(forms))
        if (not (tail(rw) is None)):
            return xa_scan_top_raw(cons(head(rw), tail(forms)), xa_scan_cb_note(tail(rw), mod))
        else:
            f = head(forms)
            rem = tail(forms)
            if (pairp(f) and
                (al_equal(head(f), sym("__xa_struct_meta")) or
                    al_equal(head(f), sym("__xa_type_meta")) or
                    al_equal(head(f), sym("__xa_mod_priv_meta")) or
                    al_equal(head(f), sym("__xa_std_begin")) or
                    al_equal(head(f), sym("__xa_std_end")))):
                return xa_scan_top_raw(rem, mod)
            elif (pairp(f) and al_equal(head(f), sym("__xa_data_meta"))):
                return xa_scan_top_raw(rem, mod)
            elif (pairp(f) and al_equal(head(f), sym("__xa_mod_top"))):
                return xa_scan_top_raw(cons(nth(2, f), rem), mod)
            elif (pairp(f) and al_equal(head(f), sym("defun"))):
                return xa_scan_defun(f, None, rem, mod)
            elif (pairp(f) and al_equal(head(f), sym("defun-local"))):
                return xa_scan_defun(f, True, rem, mod)
            elif (pairp(f) and al_equal(head(f), sym("export"))):
                return xa_scan_export(tail(f), rem, mod)
            elif (pairp(f) and al_equal(head(f), sym("extern-c"))):
                return xa_scan_extern_c(f, rem, mod)
            elif (pairp(f) and al_equal(head(f), sym("export-c"))):
                return xa_scan_export_c(f, rem, mod)
            elif (pairp(f) and al_equal(head(f), sym("defvar"))):
                return xa_scan_defvar(f, rem, mod)
            else:
                v = tail(tail(tail(mod)))
                mod2 = xa_cmod_with_v(mod, map_put(v, 4, cons(f, al_at(v, 4))))
                return xa_scan_top_raw(rem, mod2)

# Zero-allocation spine-walking step for `xa-scan-has-ffi-cb-p`, pushing only nested compound subforms.
def xa_scan_ffi_cb_spine(e, stk):
    if pairp(e):
        a = head(e)
        return xa_scan_ffi_cb_spine(tail(e), (cons(a, stk) if pairp(a) else stk))
    else:
        return xa_scan_has_ffi_cb_p(stk)

# Fast explicit-stack predicate testing whether any raw `(ffi-callback ...)` form occurs outside quoted data.
def xa_scan_has_ffi_cb_p(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_scan_has_ffi_cb_p(rem)
        else:
            hd = head(e)
            if symbolp(hd):
                if (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
                    return xa_scan_has_ffi_cb_p(rem)
                elif al_eq(hd, sym("ffi-callback")):
                    return True
                else:
                    s = str(hd)
                    n = al_len(s)
                    if ((n > 0) and al_truthy(xa_str_has_upper_p(s, 0, n))):
                        low = string_downcase(s)
                        if (al_equal(low, "quote") or al_equal(low, "__xa_vec_lit")):
                            return xa_scan_has_ffi_cb_p(rem)
                        elif al_equal(low, "ffi-callback"):
                            return True
                        else:
                            return xa_scan_ffi_cb_spine(tail(e), rem)
                    else:
                        return xa_scan_ffi_cb_spine(tail(e), rem)
            elif pairp(hd):
                return xa_scan_ffi_cb_spine(tail(e), cons(hd, rem))
            else:
                return xa_scan_ffi_cb_spine(tail(e), rem)

# Rewrites raw `(ffi-callback ...)` forms in the code of top-level form `f` into opaque `__xa_ffi_cb` forms,
# returning `(new-form . callback-target-names)` (names nil when nothing was rewritten).
def xa_scan_cb_rewrite_top(f):
    if (pairp(f) is None):
        return cons(f, None)
    elif ((al_eq(head(f), sym("defun")) or al_eq(head(f), sym("defun-local"))) and
        pairp(tail(f)) and
        pairp(tail(tail(f)))):
        bd = tail(tail(tail(f)))
        if (xa_scan_has_ffi_cb_p(bd) is None):
            return cons(f, None)
        else:
            r = xa_ffi_cb_rewrite_body(bd)
            if (tail(r) is None):
                return cons(f, None)
            else:
                return cons(cons(head(f), cons(nth(1, f), cons(nth(2, f), head(r)))), tail(r))
    elif (al_eq(head(f), sym("extern-c")) or
        al_eq(head(f), sym("export-c")) or
        al_eq(head(f), sym("export")) or
        al_eq(head(f), sym("__xa_struct_meta")) or
        al_eq(head(f), sym("__xa_type_meta")) or
        al_eq(head(f), sym("__xa_data_meta")) or
        al_eq(head(f), sym("__xa_mod_priv_meta")) or
        al_eq(head(f), sym("__xa_std_begin")) or
        al_eq(head(f), sym("__xa_std_end"))):
        return cons(f, None)
    elif al_eq(head(f), sym("__xa_mod_top")):
        return cons(f, None)
    else:
        if (xa_scan_has_ffi_cb_p([f]) is None):
            return cons(f, None)
        else:
            r = xa_ffi_cb_rewrite_body([f])
            if (tail(r) is None):
                return cons(f, None)
            else:
                return cons(head(head(r)), tail(r))

# Records callback target functions as export roots (kept by tree shaking, excluded from closed-world rewrites)
# and sets the `" ?ffi_cb_used"` marker in `stypes` so callback collection can skip callback-free modules.
def xa_scan_cb_note(afns, mod):
    v = tail(tail(tail(mod)))
    mod1 = xa_cmod_with_v(mod, map_put(v, 16, xa_rev_prepend(afns, al_at(v, 16))))
    tt = xa_cmod_typtbl(mod1)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    return xa_cmod_set_typtbl(mod1, [ft, xa_sb_put(" ?ffi_cb_used", True, st)])

# Maps FFI parameter descriptors `((name . ffi-ty) ...)` into normalized gradual parameter types for `ftypes`.
def xa_scan_ffi_param_norms(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_scan_ffi_param_norms(tail(ps), cons(xa_ffi_type_to_alien_norm(tail(head(ps))), acc))

# Parses and registers a top-level `(extern-c ...)` declaration in `xa-cmod`'s FFI list, `ftypes`, and `stypes`.
def xa_scan_extern_c(f, rem, mod):
    decl = xa_ffi_parse_extern(f)
    anm = xa_ffi_ext_alien_name(decl)
    ps = xa_ffi_ext_params(decl)
    rty = xa_ffi_ext_ret(decl)
    ffi0 = xa_cmod_ffi(mod)
    exts0 = (head(ffi0) if pairp(ffi0) else None)
    exps0 = (tail(ffi0) if pairp(ffi0) else None)
    mod1 = xa_cmod_set_ffi(mod, cons(cons(decl, exts0), exps0))
    pnorms = xa_scan_ffi_param_norms(ps, None)
    rnorm = xa_ffi_type_to_alien_norm(rty)
    mod2 = xa_scan_record_fntype(anm, pnorms, rnorm, True, mod1)
    tt = xa_cmod_typtbl(mod2)
    ft = (None if (tt is None) else head(tt))
    __th_1 = (None if (tt is None) else head(tail(tt)))
    __th_2 = xa_sb_put(" ?has_extern_c", True, __th_1)
    __th_3 = xa_sb_put((" ?extern_c:" + anm), True, __th_2)
    __th_4 = [ft, __th_3]
    __th_5 = xa_cmod_set_typtbl(mod2, __th_4)
    return xa_scan_top_raw(rem, __th_5)

# Parses and registers a top-level `(export-c ...)` declaration in `xa-cmod`'s FFI list and export roots.
def xa_scan_export_c(f, rem, mod):
    decl = xa_ffi_parse_export(f)
    afn = xa_ffi_exp_alien_fn(decl)
    ffi0 = xa_cmod_ffi(mod)
    exts0 = (head(ffi0) if pairp(ffi0) else None)
    exps0 = (tail(ffi0) if pairp(ffi0) else None)
    mod1 = xa_cmod_set_ffi(mod, cons(exts0, cons(decl, exps0)))
    v = tail(tail(tail(mod1)))
    mod2 = xa_cmod_with_v(mod1, map_put(v, 16, cons(afn, al_at(v, 16))))
    return xa_scan_top_raw(rem, mod2)

# Maps each ADT variant's integer discriminant tag under `"datatag:<tag>"` in `stypes` for type inference.
def xa_scan_data_put_tags(vmeta, tkey, st):
    if (vmeta is None):
        return st
    else:
        tagk = nth(1, head(vmeta))
        return xa_scan_data_put_tags(tail(vmeta), tkey, xa_sb_put(("datatag:" + str(tagk)), tkey, st))

# Appends symbols from an `(export ...)` form into `xa-cmod`'s export list (slot 16).
def xa_scan_export(syms, rem, mod):
    if (syms is None):
        return xa_scan_top_raw(rem, mod)
    else:
        sname = str(head(syms))
        v = tail(tail(tail(mod)))
        mod2 = xa_cmod_with_v(mod, map_put(v, 16, cons(sname, al_at(v, 16))))
        return xa_scan_export(tail(syms), rem, mod2)

# Parses bare, typed `(x T)`, and refined `(x T pred)` `defun` parameters under an optional function `tpset`
# into names, normalized types, preds, and raw types.
def xa_parse_typed_params_tp(ps, stypes, tpset, nacc, tacc, reqacc, rawacc, hastyp):
    if (ps is None):
        return [reverse(nacc), reverse(tacc), hastyp, reverse(reqacc), reverse(rawacc)]
    else:
        p = head(ps)
        if pairp(p):
            if ((xa_proper_list_p(p) is None) or (symbolp(head(p)) is None) or (pairp(tail(p)) is None)):
                raise RuntimeError("Invalid parameter specification")
            else:
                nm = head(p)
                rawt = nth(1, p)
                _vchk = xa_chk_not_values_type(rawt)
                tp = xa_norm_type_val_in(rawt, stypes, True, tpset, True)
                tl2 = tail(tail(p))
                if (tl2 is None):
                    return xa_parse_typed_params_tp(tail(ps), stypes, tpset, cons(nm, nacc), cons(tp, tacc), reqacc, cons(rawt, rawacc), (hastyp if al_truthy(hastyp) else al_bool((not al_equal(tp, 0)))))
                elif (pairp(tl2) and (tail(tl2) is None)):
                    return xa_parse_typed_params_tp(tail(ps), stypes, tpset, cons(nm, nacc), cons(tp, tacc), cons(head(tl2), reqacc), cons(rawt, rawacc), (hastyp if al_truthy(hastyp) else al_bool((not al_equal(tp, 0)))))
                else:
                    raise RuntimeError("Invalid parameter specification")
        elif al_truthy(xa_rest_marker_p(p)):
            _rok = xa_chk_rest_tail_type(tail(ps))
            return xa_parse_typed_params_tp(tail(ps), stypes, tpset, nacc, tacc, reqacc, rawacc, hastyp)
        else:
            return xa_parse_typed_params_tp(tail(ps), stypes, tpset, cons(p, nacc), cons(0, tacc), reqacc, cons(None, rawacc), hastyp)

# Stores or clears a function's normalized `(param-types . ret-type)` signature in `xa-cmod`'s gradual type table.
def xa_scan_record_fntype(fname, ptypes, rtype, hastyp, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    if (al_truthy(hastyp) or (not al_equal(rtype, 0))):
        return xa_cmod_set_typtbl(mod, [xa_sb_put(fname, cons(ptypes, rtype), ft), st])
    elif ((not (ft is None)) and (not (xa_sb_get(fname, ft) is None))):
        return xa_cmod_set_typtbl(mod, [xa_sb_put(fname, cons(ptypes, 0), ft), st])
    else:
        return mod

# Records the 0-based `&rest` marker position of a variadic function under `" ?rest:<name>"` and marks
# `" ?has_gen"` so its raw signature is kept and the precise checker drives its call sites, plus
# `" ?has_rest"` so `xa-rest-any-p` lets every later `&rest` lookup run. A later non-variadic
# redefinition of the same name clears the entry instead of leaving the stale one behind, so the
# redefinition's call sites stop packing a rest list the new parameter list has no slot for.
def xa_scan_record_rest(fname, rawps, mod):
    ridx = xa_rest_marker_idx(rawps, 0)
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    if (ridx >= 0):
        __th_1 = st
        __th_2 = xa_sb_put((" ?rest:" + fname), ridx, __th_1)
        __th_3 = xa_sb_put(" ?has_gen", True, __th_2)
        __th_4 = xa_sb_put(" ?has_rest", True, __th_3)
        __th_5 = [ft, __th_4]
        return xa_cmod_set_typtbl(mod, __th_5)
    elif (al_truthy(xa_rest_any_p(st)) and al_truthy(xa_sb_has_p((" ?rest:" + fname), st))):
        return xa_cmod_set_typtbl(mod, [ft, map_del(st, (" ?rest:" + fname))])
    else:
        return mod

# True when a module's struct table may hold a `" ?rest:<name>"` entry: the scanner recorded a variadic
# definition (`" ?has_rest"`) or an imported variadic sibling was registered (`" ?rest_ext"`). Without either,
# the `&rest` lookups are skipped, so a module without `&rest` builds no `" ?rest:"` key strings at all.
def xa_rest_any_p(st):
    return al_or(xa_sb_has_p(" ?has_rest", st), lambda: xa_sb_has_p(" ?rest_ext", st))

# Records un-erased raw parameter/return types under `" ?gfn:<name>"` when the module defines generic structs, ADTs, or functions.
def xa_scan_record_raw_fntype(fname, rawptypes, rawrtype, hasret, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    if ((st is None) or (xa_sb_get(" ?has_gen", st) is None)):
        return mod
    else:
        nst = xa_sb_put((" ?gfn:" + fname), cons(rawptypes, (rawrtype if al_truthy(hasret) else None)), st)
        return xa_cmod_set_typtbl(mod, [ft, nst])

# Records explicit function-level type parameters under `" ?gfntp:<name>"` and marks `" ?has_gen"` in `stypes`.
def xa_scan_record_fntparams(fname, fntparams, mod):
    if (fntparams is None):
        return mod
    else:
        tt = xa_cmod_typtbl(mod)
        ft = (None if (tt is None) else head(tt))
        __th_1 = (None if (tt is None) else head(tail(tt)))
        __th_2 = xa_sb_put((" ?gfntp:" + fname), fntparams, __th_1)
        __th_3 = xa_sb_put(" ?has_gen", True, __th_2)
        __th_4 = [ft, __th_3]
        return xa_cmod_set_typtbl(mod, __th_4)

# Extracts per-parameter `!T` uniqueness base types from a `defun` parameter list for affine ownership checking.
def xa_parse_param_uniques(ps, uacc, hasu):
    if (ps is None):
        return cons(reverse(uacc), hasu)
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p))):
            rawt = nth(1, p)
            if al_truthy(xa_type_is_unique_p(rawt)):
                return xa_parse_param_uniques(tail(ps), cons(xa_type_unique_base(rawt), uacc), True)
            else:
                return xa_parse_param_uniques(tail(ps), cons(None, uacc), hasu)
        else:
            return xa_parse_param_uniques(tail(ps), cons(None, uacc), hasu)

# Records a function's uniqueness signature in `utbl` (marking `?has_uniq` when used) and its capability
# spec in `fncaps`.
def xa_scan_record_fnmeta(fname, paramu, runiq, cspec, mod):
    haspu = head(paramu)
    hasu = (haspu if al_truthy(haspu) else al_bool((not (runiq is None))))
    uval = (cons(tail(paramu), runiq) if al_truthy(hasu) else None)
    ut0 = xa_sb_put(fname, uval, xa_cmod_utbl(mod))
    low = string_downcase(fname)
    ut1 = (ut0 if al_equal(low, fname) else xa_sb_put(low, uval, ut0))
    ut2 = (ut1 if al_truthy(xa_sb_has_p(" ?saw_fnmeta", ut1)) else xa_sb_put(" ?saw_fnmeta", True, ut1))
    ut3 = (
        xa_sb_put(" ?has_uniq", True, ut2)
        if (al_truthy(hasu) and (xa_sb_has_p(" ?has_uniq", ut2) is None))
        else ut2
    )
    ut4 = (
        xa_sb_put(" ?uq_pfns", cons(fname, xa_sb_get_val(" ?uq_pfns", ut3)), ut3)
        if al_truthy(haspu)
        else ut3
    )
    mod1 = xa_cmod_set_utbl(mod, ut4)
    return xa_cmod_set_fncaps(mod1, xa_sb_put(fname, cspec, xa_cmod_fncaps(mod1)))

# The inferred type describes the primary value independently of its arity.
# Returns the declared multi-value return count for a function from `cflags` slot 5, or nil if single/undeclared.
def xa_cmod_declared_retcnt(fname, mod):
    return xa_sb_get_val(fname, xa_nth_safe(5, xa_cmod_cflags(mod)))

# Explicit-stack validator checking that every `(fn (A ...) R eff)` and effect-list type argument inside `stk`
# only references effect variables declared in `effset`.
def xa_validate_fn_type_effs(stk, effset):
    if (stk is None):
        return True
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) and al_truthy(xa_proper_list_p(x)) and symbolp(head(x))):
            hs = string_downcase(str(head(x)))
            args = tail(x)
            if (al_equal(hs, "fn") and
                al_equal(xa_list_len(args), 3) and
                al_truthy(xa_proper_list_p(head(args)))):
                _eok = xa_parse_fn_type_eff(nth(2, args), effset, True)
                return xa_validate_fn_type_effs(xa_rev_prepend(head(args), cons(nth(1, args), rem)), effset)
            elif (al_equal(hs, "fn") and
                al_equal(xa_list_len(args), 2) and
                al_truthy(xa_proper_list_p(head(args)))):
                return xa_validate_fn_type_effs(xa_rev_prepend(head(args), cons(nth(1, args), rem)), effset)
            elif al_truthy(xa_eff_list_targ_p(x)):
                _eok = xa_parse_fn_type_eff(x, effset, True)
                return xa_validate_fn_type_effs(rem, effset)
            else:
                return xa_validate_fn_type_effs(xa_rev_prepend(args, rem), effset)
        else:
            ev = xa_eff_token_name(x)
            if (stringp(ev) and ((effset is None) or (xa_sb_has_p(ev, effset) is None))):
                raise RuntimeError(("Capability error: undeclared effect variable !" + ev))
            else:
                return xa_validate_fn_type_effs(rem, effset)

# Validates that a `struct`/`data`/`type` body only mentions effect variables its header declares,
# rejecting a stray `!e` in a field, variant, or alias type with the same error a `def` signature raises.
def xa_validate_tdecl_effs(rawts, effparams):
    return xa_validate_fn_type_effs(rawts, (None if (effparams is None) else xa_str_list_to_avl(effparams, None)))

# Records function-level effect parameters (` ?gfneff:`) and declared effect-var caps (` ?fneffdecl:`) in `stypes`.
def xa_scan_record_fneff(fname, fneffparams, fneffdecl, mod):
    if ((fneffparams is None) and (fneffdecl is None)):
        return mod
    else:
        tt = xa_cmod_typtbl(mod)
        ft = (None if (tt is None) else head(tt))
        st0 = (None if (tt is None) else head(tail(tt)))
        st1 = (
            st0
            if (fneffparams is None)
            else xa_sb_put(" ?has_gen", True, xa_sb_put((" ?gfneff:" + fname), fneffparams, st0))
        )
        st2 = (
            st1
            if (fneffdecl is None)
            else xa_sb_put(" ?has_fneffdecl", True, xa_sb_put((" ?fneffdecl:" + fname), fneffdecl, st1))
        )
        return xa_cmod_set_typtbl(mod, [ft, st2])

# Records raw parameter and return type annotations under `" ?ffi_raw:<name>"` in `stypes` for exact `export-c` checking.
def xa_scan_record_ffi_raw_fntype(fname, rawptypes, rawrtype, hasret, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    __th_1 = (None if (tt is None) else head(tail(tt)))
    __th_2 = xa_sb_put(
        (" ?ffi_raw:" + fname),
        cons(rawptypes, (rawrtype if al_truthy(hasret) else None)),
        __th_1
    )
    __th_3 = [ft, __th_2]
    return xa_cmod_set_typtbl(mod, __th_3)

# Records a function's declared `values` return arity in `cflags` slot 5 while preserving slots 6..9 (`no-tc`, `pend`, `strict-tc`, `mt-opts`).
def xa_scan_record_declared_retcnt(fname, hasret, rawret, mod):
    cf = xa_cmod_cflags(mod)
    declared = xa_nth_safe(5, cf)
    pend = xa_nth_safe(7, cf)
    strict = xa_nth_safe(8, cf)
    mt = xa_nth_safe(9, cf)
    if ((hasret is None) and (not al_truthy(xa_sb_has_p(fname, declared)))):
        return mod
    else:
        arity = (xa_air_l_ret_count_from_type(rawret) if al_truthy(hasret) else None)
        updated = xa_sb_put(fname, arity, declared)
        ncf = ([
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
        ] if (not (mt is None)) else ([
            xa_nth_safe(0, cf),
            xa_nth_safe(1, cf),
            xa_nth_safe(2, cf),
            xa_nth_safe(3, cf),
            None,
            updated,
            xa_nth_safe(6, cf),
            pend,
            strict
        ] if (not (strict is None)) else ([
            xa_nth_safe(0, cf),
            xa_nth_safe(1, cf),
            xa_nth_safe(2, cf),
            xa_nth_safe(3, cf),
            None,
            updated,
            xa_nth_safe(6, cf),
            pend
        ] if (not (pend is None)) else [
            xa_nth_safe(0, cf),
            xa_nth_safe(1, cf),
            xa_nth_safe(2, cf),
            xa_nth_safe(3, cf),
            None,
            updated,
            xa_nth_safe(6, cf)
        ])))
        return xa_cmod_set_cflags(mod, ncf)

# Records or clears a deferred multi-value `ensures` contract spec in `cflags` slot 7 while preserving slots 8..9 (`strict-tc`, `mt-opts`).
def xa_scan_record_pending_contract(fname, spec, mod):
    cf = xa_cmod_cflags(mod)
    pend = xa_nth_safe(7, cf)
    strict = xa_nth_safe(8, cf)
    mt = xa_nth_safe(9, cf)
    if ((spec is None) and ((pend is None) or (not al_truthy(xa_sb_has_p(fname, pend))))):
        return mod
    else:
        updated = xa_sb_put(fname, spec, pend)
        return xa_cmod_set_cflags(
            mod,
            ([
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
            ] if (not (mt is None)) else ([
                xa_nth_safe(0, cf),
                xa_nth_safe(1, cf),
                xa_nth_safe(2, cf),
                xa_nth_safe(3, cf),
                xa_nth_safe(4, cf),
                xa_nth_safe(5, cf),
                xa_nth_safe(6, cf),
                updated,
                strict
            ] if (not (strict is None)) else [
                xa_nth_safe(0, cf),
                xa_nth_safe(1, cf),
                xa_nth_safe(2, cf),
                xa_nth_safe(3, cf),
                xa_nth_safe(4, cf),
                xa_nth_safe(5, cf),
                xa_nth_safe(6, cf),
                updated
            ]))
        )

# Builds AIR return-arity definition records from scanned module functions for deferred multi-value contract wrapping.
def xa_contract_retcnt_defs(names, funs, declarations, acc):
    if (names is None):
        return acc
    else:
        name = head(names)
        fn = xa_sb_get_val(name, funs)
        body = nth(3, fn)
        extern_p = al_bool((body is None))
        params = xa_param_names_list(nth(2, fn), None)
        scalar_p = al_equal(xa_sb_get_val(name, declarations), 1)
        arity = (-1 if (al_truthy(extern_p) and (not al_truthy(scalar_p))) else 1)
        item = [
            name,
            None,
            arity,
            0,
            body,
            None,
            None,
            None,
            (extern_p if al_truthy(extern_p) else scalar_p),
            params
        ]
        return xa_contract_retcnt_defs(tail(names), funs, declarations, cons(item, acc))

# Wrap deferred `ensures` after all ownership signatures and return counts are known.
def xa_wrap_pending_contracts_loop(names, pend, counts, declarations, state, funs):
    if (names is None):
        return funs
    else:
        fname = head(names)
        spec = xa_sb_get_val(fname, pend)
        if (spec is None):
            return xa_wrap_pending_contracts_loop(tail(names), pend, counts, declarations, state, funs)
        else:
            frec = xa_sb_get_val(fname, funs)
            params = nth(2, frec)
            real_body = nth(3, frec)
            decl = xa_sb_get_val(fname, declarations)
            inf_rc = xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(real_body, xa_param_names_list(params, None), counts))
            retcnt = (1 if al_equal(decl, 1) else (decl if ((not (decl is None)) and (decl > inf_rc)) else inf_rc))
            enss = nth(1, spec)
            results = xa_contract_result_names((8 if (retcnt > 8) else retcnt), 0, None)
            copies = xa_cc_copy_binds(fname, params, nth(3, spec), enss, real_body, results, state)
            wbody = xa_wrap_contracts_mv_uq(
                fname,
                nth(0, spec),
                enss,
                nth(2, spec),
                real_body,
                retcnt,
                copies,
                nth(4, spec)
            )
            nfrec = [nth(0, frec), nth(1, frec), params, wbody]
            return xa_wrap_pending_contracts_loop(tail(names), pend, counts, declarations, state, xa_sb_put(fname, nfrec, funs))

# Wraps deferred `ensures` contracts once all module functions and return declarations are scanned, clearing slot 7 and preserving slot 8 (`strict-tc`).
def xa_scan_finish_pending_contracts(mod):
    cf = xa_cmod_cflags(mod)
    pend = xa_nth_safe(7, cf)
    strict = xa_nth_safe(8, cf)
    if (pend is None):
        return mod
    else:
        funs = xa_cmod_xcmfuns(mod)
        names = xa_cmod_xcmfunord(mod)
        declarations = xa_nth_safe(5, cf)
        defs = xa_contract_retcnt_defs(names, funs, declarations, None)
        seed = xa_air_l_fnsigs_to_retmap_defs(defs, {})
        counts = xa_air_l_retcnt_fp_loop(defs, seed, al_wrap((xa_list_len(defs) + 2)))
        globs = xa_cmod_xcmglobs(mod)
        utbl = xa_uq_build_tbl(funs, xa_cmod_utbl(mod), globs)
        stypes = nth(1, xa_cmod_typtbl(mod))
        nfuns = xa_wrap_pending_contracts_loop(names, pend, counts, declarations, [funs, utbl, globs, stypes], funs)
        v = tail(tail(tail(mod)))
        mod1 = xa_cmod_with_v(mod, map_put(v, 0, nfuns))
        return xa_cmod_set_cflags(
            mod1,
            (
                [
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
                if (not (strict is None))
                else [
                    xa_nth_safe(0, cf),
                    xa_nth_safe(1, cf),
                    xa_nth_safe(2, cf),
                    xa_nth_safe(3, cf),
                    xa_nth_safe(4, cf),
                    declarations,
                    xa_nth_safe(6, cf)
                ]
            )
        )

# Records pre-`-O2` compiler-generated raw-i64 struct accessors and constructors/updaters in `stypes` so
# downstream `-O2` body rewrites on user wrapper functions never drop 61-bit `i64` runtime guards.
def xa_scan_record_raw_i64_fn(fname, body, rtype, mod):
    isref = xa_typ_body_is_raw_i64_ref_p(body)
    isctor = (
        (
            xa_typ_body_is_raw_i64_ctor_p(body)
            if al_truthy(xa_typ_struct_all_i64_p(rtype, mod))
            else None
        )
        if (not al_truthy(isref))
        else None
    )
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st0 = (None if (tt is None) else head(tail(tt)))
    rk = (" ?ri64ref:" + fname)
    ck = (" ?ri64ctor:" + fname)
    if (al_truthy(isref) or al_truthy(isctor)):
        __th_1 = st0
        __th_2 = xa_sb_put(" ?ri64_tracked", True, __th_1)
        __th_3 = xa_sb_put(rk, (True if al_truthy(isref) else None), __th_2)
        __th_4 = xa_sb_put(ck, (True if al_truthy(isctor) else None), __th_3)
        __th_5 = [ft, __th_4]
        return xa_cmod_set_typtbl(mod, __th_5)
    elif ((not (st0 is None)) and (al_truthy(xa_sb_has_p(rk, st0)) or al_truthy(xa_sb_has_p(ck, st0)))):
        st1 = (xa_sb_put(rk, None, st0) if al_truthy(xa_sb_has_p(rk, st0)) else st0)
        st2 = (xa_sb_put(ck, None, st1) if al_truthy(xa_sb_has_p(ck, st1)) else st1)
        return xa_cmod_set_typtbl(mod, [ft, st2])
    else:
        return mod

# True when list `xs` contains at least one non-nil element (e.g. a raw parameter type normalizing to `any`).
def xa_list_has_nonnil_p(xs):
    if (xs is None):
        return None
    elif (not (head(xs) is None)):
        return True
    else:
        return xa_list_has_nonnil_p(tail(xs))

# Register a function after validating its name, parameters, contracts, and capabilities.
def xa_scan_defun(f, isloc, rem, mod):
    hdr = nth(1, f)
    isgenfn = pairp(hdr)
    hinfo = (xa_parse_fn_hdr(hdr, "Function error") if al_truthy(isgenfn) else None)
    fname = (str(head(hdr)) if al_truthy(isgenfn) else str(hdr))
    _fok = (
        raise_err("Cannot define ffi-callback: it is a reserved form")
        if (al_num_eq(al_len(fname), 12) and al_equal(string_downcase(fname), "ffi-callback"))
        else True
    )
    fntparams = (nth(2, hinfo) if al_truthy(isgenfn) else None)
    fneffparams = (nth(3, hinfo) if al_truthy(isgenfn) else None)
    fntpset = (None if (fntparams is None) else xa_str_list_to_avl(fntparams, None))
    fneffset = (None if (fneffparams is None) else xa_str_list_to_avl(fneffparams, None))
    _sbok = (
        (
            lambda low:
                (raise_err("Sandbox forbids redefining stdlib/internal functions") if ((al_len(low) >= 5) and al_equal(al_sub(low, 0, 5), "__xa_")) else (raise_err("Sandbox forbids redefining stdlib/internal functions") if ((al_len(low) >= 7) and
                    (al_equal(al_sub(low, 0, 7), "xa-std-") or
                        ((al_len(low) >= 8) and al_equal(al_sub(low, 0, 8), "xa-pvec-"))) and
                    (not (xa_sb_get(fname, xa_cmod_xcmfuns(mod)) is None))) else True))
        )(string_downcase(fname))
        if al_truthy(xa_cmod_sandbox_p(mod))
        else True
    )
    tt0 = xa_cmod_typtbl(mod)
    stypes = (None if (tt0 is None) else head(tail(tt0)))
    pr = xa_parse_typed_params_tp(nth(2, f), stypes, fntpset, None, None, None, None, None)
    pu = xa_parse_param_uniques(nth(2, f), None, None)
    params = head(pr)
    ptypes = nth(1, pr)
    hastyp = nth(2, pr)
    preqs = nth(3, pr)
    rawptypes = nth(4, pr)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    retsp = (
        xa_split_ret_refinement_tp(nth(1, sig), stypes, True, fntpset)
        if al_truthy(head(sig))
        else cons(None, None)
    )
    rawret = head(retsp)
    retpred = tail(retsp)
    rtype = (xa_norm_type_val_in(rawret, stypes, True, fntpset, True) if al_truthy(head(sig)) else 0)
    _effok = (
        xa_validate_fn_type_effs((cons(rawret, rawptypes) if al_truthy(head(sig)) else rawptypes), fneffset)
        if (al_truthy(hastyp) or al_truthy(head(sig)) or al_truthy(xa_list_has_nonnil_p(rawptypes)))
        else True
    )
    runiq = (
        xa_type_unique_base(rawret)
        if (al_truthy(head(sig)) and al_truthy(xa_type_is_unique_p(rawret)))
        else None
    )
    cres = (xa_parse_fn_cap_spec_in(nth(3, sig), fneffset) if al_truthy(nth(2, sig)) else None)
    cspec = (None if (cres is None) else nth(0, cres))
    fneffdecl = (None if (cres is None) else nth(1, cres))
    cr = xa_split_defun_contracts(nth(4, sig), None, None, None)
    reqs = xa_append_fast(preqs, head(cr))
    enss = (nth(1, cr) if (retpred is None) else cons(retpred, nth(1, cr)))
    decs = nth(2, cr)
    real_body = nth(3, cr)
    hascon = (
        al_bool((not (reqs is None))) or
        (al_bool((not (enss is None))) or al_bool((not (decs is None))))
    )
    decl_rc = (xa_air_l_ret_count_from_type(rawret) if al_truthy(head(sig)) else None)
    puniq = (head(pu) if al_truthy(tail(pu)) else None)
    defer_ens = (
        (
            (puniq if al_truthy(puniq) else al_bool((not al_equal(decl_rc, 1))))
            if (not (enss is None))
            else None
        )
        if al_truthy(xa_cmod_contracts_p(mod))
        else None
    )
    body = (
        xa_wrap_contracts_mv_uq(fname, reqs, enss, decs, real_body, 1, None, runiq)
        if (al_truthy(xa_cmod_contracts_p(mod)) and al_truthy(hascon) and (defer_ens is None))
        else real_body
    )
    arity = (xa_list_len(params) if (xa_rest_marker_idx(params, 0) < 0) else -1)
    v0 = tail(tail(tail(mod)))
    isnew = al_bool((xa_sb_get(fname, al_at(v0, 0)) is None))
    nlocs = xa_scan_defun_locflag(fname, isloc, al_at(v0, 15))
    mod0a0 = xa_cmod_with_v(mod, map_put(v0, 15, nlocs))
    mod0a = (
        xa_scan_record_fntype(fname, ptypes, rtype, hastyp, mod0a0)
        if ((isnew is None) or al_truthy(hastyp) or (not al_equal(rtype, 0)))
        else mod0a0
    )
    mod0r = (
        mod0a
        if (al_truthy(isnew) and al_equal(rtype, 0))
        else xa_scan_record_raw_i64_fn(fname, real_body, rtype, mod0a)
    )
    mod0gt = (
        mod0r
        if (al_truthy(isnew) and (fntparams is None))
        else xa_scan_record_fntparams(fname, fntparams, mod0r)
    )
    mod0g = (
        mod0gt
        if (al_truthy(isnew) and (fneffparams is None) and (fneffdecl is None))
        else xa_scan_record_fneff(fname, fneffparams, fneffdecl, mod0gt)
    )
    mod0gr = xa_scan_record_rest(fname, nth(2, f), mod0g)
    mod0b = xa_scan_record_raw_fntype(fname, rawptypes, rawret, head(sig), mod0gr)
    mod0f = (
        xa_scan_record_ffi_raw_fntype(fname, rawptypes, rawret, head(sig), mod0b)
        if (al_truthy(hastyp) or al_truthy(head(sig)))
        else mod0b
    )
    mod0t = (
        mod0f
        if (al_truthy(isnew) and (head(sig) is None))
        else xa_scan_record_declared_retcnt(fname, head(sig), rawret, mod0f)
    )
    mod0p = (
        mod0t
        if (al_truthy(isnew) and (defer_ens is None))
        else xa_scan_record_pending_contract(fname, ([reqs, enss, decs, puniq, runiq] if al_truthy(defer_ens) else None), mod0t)
    )
    mod0 = xa_scan_record_fnmeta(fname, cons(tail(pu), head(pu)), runiq, cspec, mod0p)
    hit = xa_sb_get(fname, xa_cmod_xcmfuns(mod0))
    if (al_bool((hit is None)) is None):
        return xa_scan_defun_update(fname, tail(hit), arity, params, body, rem, mod0)
    else:
        pair = xa_cmod_next_id(mod0)
        fid = head(pair)
        mod2 = tail(pair)
        rec = [fid, arity, params, body]
        v2 = tail(tail(tail(mod2)))
        nfuns = xa_sb_put(fname, rec, al_at(v2, 0))
        __th_1 = 1
        __th_2 = al_at(v2, __th_1)
        __th_3 = cons(fname, __th_2)
        __th_4 = map_put(map_put(v2, 0, nfuns), 1, __th_3)
        __th_5 = xa_cmod_with_v(mod2, __th_4)
        return xa_scan_top_raw(rem, __th_5)

# Updates the module's local-function visibility table (`xcmlocals`) for `defun` vs `defun-local`.
def xa_scan_defun_locflag(fname, isloc, locs):
    if al_truthy(isloc):
        return xa_sb_put(fname, True, locs)
    else:
        return xa_sb_put(fname, None, locs)

# Updates an already-registered function's arity, params, and body in place while preserving its assigned function id.
def xa_scan_defun_update(fname, oldrec, arity, params, body, rem, mod):
    fid = head(oldrec)
    rec = [fid, arity, params, body]
    v = tail(tail(tail(mod)))
    __th_1 = 0
    __th_2 = al_at(v, __th_1)
    __th_3 = xa_sb_put(fname, rec, __th_2)
    __th_4 = map_put(v, 0, __th_3)
    __th_5 = xa_cmod_with_v(mod, __th_4)
    return xa_scan_top_raw(rem, __th_5)

# Rejects `defvar` during top-level scanning because Alien enforces strict purity.
def xa_scan_defvar(f, rem, mod):
    raise RuntimeError("Pure error: Alien is strictly pure; defvar is not supported")

# Inserts a list of symbols (by string name) into a lexical-binding AVL set.
def xa_sym_set_add_list(syms, set_2):
    if (syms is None):
        return set_2
    else:
        nm = str(head(syms))
        return xa_sym_set_add_list(tail(syms), xa_avl_put(nm, True, set_2))

# Extracts the ordered list of variable symbols from a `let`/`let*` binding list.
def xa_let_bind_names(bnds, acc):
    if (bnds is None):
        return reverse(acc)
    else:
        b = head(bnds)
        return xa_let_bind_names(tail(bnds), cons(head(b), acc))

# Pushes expressions paired with their active lexical bound-var set onto an explicit analysis stack.
def xa_push_exprs_with(bnd, stk, xs):
    if (xs is None):
        return stk
    else:
        item = cons(head(xs), bnd)
        return xa_push_exprs_with(bnd, cons(item, stk), tail(xs))

# Pushes `let` initializer RHS expressions paired with the outer lexical scope onto an analysis stack.
def xa_push_let_rhss(bnds, bnd, stk):
    if (bnds is None):
        return stk
    else:
        b = head(bnds)
        item = cons(nth(1, b), bnd)
        return xa_push_let_rhss(tail(bnds), bnd, cons(item, stk))

# Pushes `let*` initializer RHSs with incrementally extended lexical scope and returns `(final-bnd . stack)`.
def xa_push_letstar(bnds, bnd, stk):
    if (bnds is None):
        return cons(bnd, stk)
    else:
        b = head(bnds)
        item = cons(nth(1, b), bnd)
        nbnd = xa_avl_put(str(head(b)), True, bnd)
        return xa_push_letstar(tail(bnds), nbnd, cons(item, stk))

# Pushes all test and body expressions of `cond` clauses onto an analysis stack under `bnd`.
def xa_push_cond_clauses(cls, bnd, stk):
    if (cls is None):
        return stk
    else:
        __th_1 = cls
        __th_2 = head(__th_1)
        __th_3 = xa_push_exprs_with(bnd, stk, __th_2)
        return xa_push_cond_clauses(tail(cls), bnd, __th_3)

# Explicit-stack free-variable collector returning `(free-set . ordered-free-names)` for closure capture analysis.
def xa_free_vars_loop(stk, outer, fset, forder):
    if (stk is None):
        return cons(fset, reverse(forder))
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        bnd = tail(top)
        if symbolp(expr):
            return xa_free_var_sym(str(expr), bnd, rem, outer, fset, forder)
        elif (pairp(expr) is None):
            return xa_free_vars_loop(rem, outer, fset, forder)
        else:
            hd = head(expr)
            args = tail(expr)
            if symbolp(hd):
                return xa_free_var_form(str(hd), args, bnd, rem, outer, fset, forder)
            else:
                s1 = xa_push_exprs_with(bnd, rem, expr)
                return xa_free_vars_loop(s1, outer, fset, forder)

# Records a symbol as free if unbound locally (ignoring unshadowed `t`/`nil` constants) and not yet collected.
def xa_free_var_sym(nm, bnd, rem, outer, fset, forder):
    if (al_bool((xa_sb_has_p(nm, bnd) is None)) is None):
        return xa_free_vars_loop(rem, outer, fset, forder)
    elif ((al_equal(nm, "t") or al_equal(nm, "nil")) and (xa_sb_has_p(nm, outer) is None)):
        return xa_free_vars_loop(rem, outer, fset, forder)
    elif (al_bool((xa_sb_has_p(nm, fset) is None)) is None):
        return xa_free_vars_loop(rem, outer, fset, forder)
    else:
        nfset = xa_avl_put(nm, True, fset)
        return xa_free_vars_loop(rem, outer, nfset, cons(nm, forder))

# Pushes `case` clause bodies onto the free-variable analysis stack while skipping literal keys.
def xa_push_case_clauses(cls, bnd, stk):
    if (cls is None):
        return stk
    else:
        __th_1 = cls
        __th_2 = head(__th_1)
        __th_3 = tail(__th_2)
        __th_4 = xa_push_exprs_with(bnd, stk, __th_3)
        return xa_push_case_clauses(tail(cls), bnd, __th_4)

# Special-form dispatcher for explicit-stack free-variable analysis across `let*`, `mv-let`, `lambda`,
# `case`, and calls.
def xa_free_var_form(hname, args, bnd, rem, outer, fset, forder):
    if (al_equal(hname, "quote") or al_equal(hname, "__xa_vec_lit")):
        return xa_free_vars_loop(rem, outer, fset, forder)
    elif al_equal(hname, "let"):
        return xa_free_var_let(args, bnd, rem, outer, fset, forder)
    elif al_equal(hname, "let*"):
        return xa_free_var_letstar(args, bnd, rem, outer, fset, forder)
    elif al_equal(hname, "mv-let"):
        return xa_free_var_mvlet(args, bnd, rem, outer, fset, forder)
    elif al_equal(hname, "lambda"):
        return xa_free_var_lambda(args, bnd, rem, outer, fset, forder)
    elif al_equal(hname, "cond"):
        return xa_free_vars_loop(xa_push_cond_clauses(args, bnd, rem), outer, fset, forder)
    elif al_equal(hname, "case"):
        return xa_free_var_case(args, bnd, rem, outer, fset, forder)
    elif al_equal(hname, "__xa_setq"):
        return xa_free_var_setq(args, bnd, rem, outer, fset, forder)
    elif al_equal(hname, "__xa_uniq"):
        return xa_free_vars_loop(xa_push_exprs_with(bnd, rem, ([nth(1, args)] if pairp(tail(args)) else None)), outer, fset, forder)
    elif (al_equal(hname, "if") or
        al_equal(hname, "and") or
        al_equal(hname, "or") or
        al_equal(hname, "progn") or
        al_equal(hname, "__xa_while") or
        al_equal(hname, "catch-return") or
        al_equal(hname, "return-val") or
        al_equal(hname, "values") or
        al_equal(hname, "with-arena")):
        return xa_free_vars_loop(xa_push_exprs_with(bnd, rem, args), outer, fset, forder)
    else:
        s1 = xa_push_exprs_with(bnd, rem, args)
        hsym = string_to_symbol(hname)
        hpair = cons(hsym, bnd)
        s2 = cons(hpair, s1)
        return xa_free_vars_loop(s2, outer, fset, forder)

# Free-variable step for `mv-let`: analyzes producer in outer scope and body with bound multi-value vars added.
def xa_free_var_mvlet(args, bnd, rem, outer, fset, forder):
    vars = xa_pure_param_names(head(args), None)
    prod = nth(1, args)
    body = tail(tail(args))
    s1 = cons(cons(prod, bnd), rem)
    nbnd = xa_sym_set_add_list(vars, bnd)
    s2 = xa_push_exprs_with(nbnd, s1, body)
    return xa_free_vars_loop(s2, outer, fset, forder)

# Free-variable step for `case`: queues scrutinee and all clause bodies under `bnd`.
def xa_free_var_case(args, bnd, rem, outer, fset, forder):
    keye = head(args)
    cls = tail(args)
    s1 = cons(cons(keye, bnd), rem)
    s2 = xa_push_case_clauses(cls, bnd, s1)
    return xa_free_vars_loop(s2, outer, fset, forder)

# Free-variable step for `let`: analyzes initializers in outer scope and body with all bound names added.
def xa_free_var_let(args, bnd, rem, outer, fset, forder):
    bnds = head(args)
    body = tail(args)
    s1 = xa_push_let_rhss(bnds, bnd, rem)
    bnames = xa_let_bind_names(bnds, None)
    nbnd = xa_sym_set_add_list(bnames, bnd)
    s2 = xa_push_exprs_with(nbnd, s1, body)
    return xa_free_vars_loop(s2, outer, fset, forder)

# Free-variable step for `let*`: analyzes initializers sequentially and body in the final extended scope.
def xa_free_var_letstar(args, bnd, rem, outer, fset, forder):
    bnds = head(args)
    body = tail(args)
    res = xa_push_letstar(bnds, bnd, rem)
    nbnd = head(res)
    s1 = tail(res)
    s2 = xa_push_exprs_with(nbnd, s1, body)
    return xa_free_vars_loop(s2, outer, fset, forder)

# Free-variable step for nested `lambda`: extends `bnd` with its parameters before queueing its body.
def xa_free_var_lambda(args, bnd, rem, outer, fset, forder):
    lh = xa_parse_lambda_hdr(args)
    ps = nth(1, lh)
    body = nth(4, lh)
    nbnd = xa_sym_set_add_list(ps, bnd)
    s1 = xa_push_exprs_with(nbnd, rem, body)
    return xa_free_vars_loop(s1, outer, fset, forder)

# Free-variable step for `__xa_setq`: treats both target variable and RHS expression as variable references.
def xa_free_var_setq(args, bnd, rem, outer, fset, forder):
    v = head(args)
    rhs = nth(1, args)
    s1 = cons(cons(rhs, bnd), rem)
    s2 = cons(cons(v, bnd), s1)
    return xa_free_vars_loop(s2, outer, fset, forder)

# Explicit-stack scan collecting mutated (`__xa_setq`) and closure-captured variable sets within a function body.
def xa_scan_mutcap_loop(stk, mset, cset):
    if (stk is None):
        return cons(mset, cset)
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        outer = tail(top)
        if (pairp(expr) is None):
            return xa_scan_mutcap_loop(rem, mset, cset)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_scan_mutcap_loop(xa_push_exprs_with(outer, rem, expr), mset, cset)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_scan_mutcap_loop(rem, mset, cset)
                elif al_equal(__xar_case_k, sym("lambda")):
                    return xa_scan_mc_lam(args, outer, rem, mset, cset)
                elif al_equal(__xar_case_k, sym("let")):
                    return xa_scan_mc_let(args, outer, rem, mset, cset)
                elif al_equal(__xar_case_k, sym("let*")):
                    return xa_scan_mc_letstar(args, outer, rem, mset, cset)
                elif al_equal(__xar_case_k, sym("mv-let")):
                    nouter = xa_sym_set_add_list(xa_pure_param_names(head(args), None), outer)
                    s1 = xa_push_exprs_with(nouter, rem, tail(tail(args)))
                    return xa_scan_mutcap_loop(cons(cons(nth(1, args), outer), s1), mset, cset)
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_scan_mc_cond(args, outer, rem, mset, cset)
                elif al_equal(__xar_case_k, sym("case")):
                    return xa_scan_mc_case(args, outer, rem, mset, cset)
                else:
                    hname = str(hd)
                    if ((al_len(hname) > 0) and al_num_eq(al_at(hname, 0), 95)):
                        if al_equal(hname, "__xa_vec_lit"):
                            return xa_scan_mutcap_loop(rem, mset, cset)
                        elif al_equal(hname, "__xa_setq"):
                            return xa_scan_mc_setq(args, outer, rem, mset, cset)
                        else:
                            return xa_scan_mutcap_loop(xa_push_exprs_with(outer, rem, args), mset, cset)
                    else:
                        return xa_scan_mutcap_loop(xa_push_exprs_with(outer, rem, args), mset, cset)

# Mutated/captured scan step for `case`, queueing scrutinee and clause bodies.
def xa_scan_mc_case(args, outer, rem, mset, cset):
    s1 = cons(cons(head(args), outer), rem)
    return xa_scan_mc_case_cls(tail(args), outer, s1, mset, cset)

# Queues every `case` clause body onto the mutated/captured scan worklist.
def xa_scan_mc_case_cls(cls, outer, rem, mset, cset):
    if (cls is None):
        return xa_scan_mutcap_loop(rem, mset, cset)
    else:
        cl = head(cls)
        s1 = xa_push_exprs_with(outer, rem, tail(cl))
        return xa_scan_mc_case_cls(tail(cls), outer, s1, mset, cset)

# Records an `__xa_setq` target variable in the mutated-variables set and queues its RHS.
def xa_scan_mc_setq(args, outer, rem, mset, cset):
    vname = str(head(args))
    nmset = xa_avl_put(vname, True, mset)
    return xa_scan_mutcap_loop(cons(cons(nth(1, args), outer), rem), nmset, cset)

# Records a nested `lambda`'s outer free variables in the captured set and continues scanning its body.
def xa_scan_mc_lam(args, outer, rem, mset, cset):
    lh = xa_parse_lambda_hdr(args)
    ps = nth(1, lh)
    body = nth(4, lh)
    bnd = xa_sym_set_add_list(ps, None)
    fstk = xa_push_exprs_with(bnd, None, body)
    fres = xa_free_vars_loop(fstk, outer, None, None)
    ncset = xa_add_names_to_set(tail(fres), cset)
    nouter = xa_sym_set_add_list(ps, outer)
    return xa_scan_mutcap_loop(xa_push_exprs_with(nouter, rem, body), mset, ncset)

# Inserts a list of variable-name strings into an AVL set.
def xa_add_names_to_set(names, set_2):
    if (names is None):
        return set_2
    else:
        return xa_add_names_to_set(tail(names), xa_avl_put(head(names), True, set_2))

# Mutated/captured scan step for `let` tracking outer lexical scope across RHSs and body.
def xa_scan_mc_let(args, outer, rem, mset, cset):
    bnds = head(args)
    body = tail(args)
    s1 = xa_push_let_rhss(bnds, outer, rem)
    nouter = xa_sym_set_add_list(xa_let_bind_names(bnds, None), outer)
    return xa_scan_mutcap_loop(xa_push_exprs_with(nouter, s1, body), mset, cset)

# Mutated/captured scan step for `let*` extending outer scope sequentially across bindings.
def xa_scan_mc_letstar(args, outer, rem, mset, cset):
    bnds = head(args)
    body = tail(args)
    res = xa_push_letstar(bnds, outer, rem)
    return xa_scan_mutcap_loop(xa_push_exprs_with(head(res), tail(res), body), mset, cset)

# Pushes all binding RHS expressions of a well-formed `let` onto a flat analysis stack.
def xa_push_mc_rhss(bnds, stk):
    if (bnds is None):
        return stk
    else:
        b = head(bnds)
        return xa_push_mc_rhss(tail(bnds), cons(nth(1, b), stk))

# Malformed-tolerant helper pushing binding RHSs of `(var init)` pairs onto a flat analysis stack.
def xa_push_mc_rhss_safe(bnds, stk):
    if (pairp(bnds) is None):
        return stk
    else:
        b = head(bnds)
        ns = (cons(nth(1, b), stk) if (pairp(b) and pairp(tail(b))) else stk)
        return xa_push_mc_rhss_safe(tail(bnds), ns)

# Queues all expressions in `cond` clauses onto the mutated/captured scan stack.
def xa_scan_mc_cond(cls, outer, rem, mset, cset):
    if (cls is None):
        return xa_scan_mutcap_loop(rem, mset, cset)
    else:
        cl = head(cls)
        s1 = xa_push_exprs_with(outer, rem, cl)
        return xa_scan_mc_cond(tail(cls), outer, s1, mset, cset)

# Computes the AVL intersection of a key list against a second AVL set (used to detect mutated captures).
def xa_intersect_sets(names, s2, acc):
    if (names is None):
        return acc
    else:
        nm = head(names)
        if (al_bool((xa_sb_has_p(nm, s2) is None)) is None):
            return xa_intersect_sets(tail(names), s2, xa_avl_put(nm, True, acc))
        else:
            return xa_intersect_sets(tail(names), s2, acc)

# Explicit-stack traversal collecting all keys from an AVL tree without recursion depth risk.
def xa_avl_keys_stk(stk, acc):
    if (stk is None):
        return acc
    else:
        tr = head(stk)
        rem = tail(stk)
        if (tr is None):
            return xa_avl_keys_stk(rem, acc)
        else:
            return xa_avl_keys_stk(rem, xa_rev_prepend(map_keys(tr), acc))

# Analyzes a function body for mutations and captures, rejecting any mutated-and-captured variable
# (`TAG_CELL` forbidden).
def xa_analyze_fn_body_with(params, body):
    outer0 = xa_sym_set_add_list(params, None)
    res = xa_scan_mutcap_loop(xa_push_exprs_with(outer0, None, body), None, None)
    mset = head(res)
    cset = tail(res)
    if ((mset is None) or (cset is None)):
        return [None, cset, mset]
    else:
        ckeys = map_keys(cset)
        boxed = xa_intersect_sets(ckeys, mset, None)
        if (boxed is None):
            return [None, cset, mset]
        else:
            raise RuntimeError("Pure error: TAG_CELL mutable closure box is not supported")

# Converts a list of formal parameter symbols into an ordered list of parameter name strings.
def xa_param_names_list(params, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_param_names_list(tail(params), cons(str(head(params)), acc))

# Linear string membership test used by capability allowlists and stdlib shadow detection.
def xa_str_in_list_p(s: str, xs: XaCompAnaStrList) -> bool:
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_str_in_list_p(s, tail(xs))

# Maps a builtin (or `__xa_b_` alias) to its required static capability (`io`, `fs-ro`, `fs-rw`, `net`,
# `exec`, `actors`, `jit`, `try`).
def xa_op_required_cap(hname0):
    nm = xa_bi_name(hname0)
    n = al_len(nm)
    if (n < 4):
        return None
    else:
        __xar_case_k = al_at(nm, 0)
        if al_equal(__xar_case_k, 95):
            if (al_equal(nm, "__xa_recv_stash_take") or
                al_equal(nm, "__xa_recv_stash_put") or
                al_equal(nm, "__xa_recv_deadline") or
                al_equal(nm, "__xa_recv_mbox_raw")):
                return "actors"
            elif al_equal(nm, "__xa_ffi_cb"):
                return "ffi"
            else:
                return None
        elif al_equal(__xar_case_k, 97):
            if al_equal(nm, "append-file"):
                return "fs-rw"
            else:
                return None
        elif al_equal(__xar_case_k, 98):
            if al_equal(nm, "bytes-write-file"):
                return "fs-rw"
            else:
                return None
        elif al_equal(__xar_case_k, 99):
            if al_equal(nm, "cli-args"):
                return "io"
            else:
                return None
        elif al_equal(__xar_case_k, 102):
            if (al_equal(nm, "ffi-ptr-add") or
                al_equal(nm, "ffi-read-bytes") or
                al_equal(nm, "ffi-write-bytes") or
                al_equal(nm, "ffi-read-str") or
                al_equal(nm, "ffi-read-cstr") or
                al_equal(nm, "ffi-read-i64") or
                al_equal(nm, "ffi-write-i64") or
                al_equal(nm, "ffi-read-f64") or
                al_equal(nm, "ffi-write-f64") or
                al_equal(nm, "ffi-alloc-buf") or
                al_equal(nm, "ffi-free-buf") or
                al_equal(nm, "ffi-read-u8") or
                al_equal(nm, "ffi-write-u8") or
                al_equal(nm, "ffi-memcpy") or
                al_equal(nm, "ffi-copy-at") or
                al_equal(nm, "ffi-memset") or
                al_equal(nm, "ffi-find-json-special") or
                al_equal(nm, "ffi-skip-json-ws") or
                al_equal(nm, "ffi-span-eq") or
                al_equal(nm, "ffi-scan-copy-json-str") or
                al_equal(nm, "ffi-parse-i64-to") or
                al_equal(nm, "ffi-parse-f64-to") or
                al_equal(nm, "ffi-read-f64-vec") or
                al_equal(nm, "ffi-read-f64-vec-into!") or
                al_equal(nm, "ffi-write-f64-vec") or
                al_equal(nm, "ffi-read-i64-vec") or
                al_equal(nm, "ffi-write-i64-vec") or
                al_equal(nm, "ffi-f64-dot-ptr") or
                al_equal(nm, "ffi-f64-dot-norm-ptr")):
                return "ffi"
            elif (al_equal(nm, "fd-pread") or
                al_equal(nm, "fd-pread-u8") or
                al_equal(nm, "fd-size") or
                al_equal(nm, "fd-mmap-ro") or
                al_equal(nm, "fd-munmap") or
                al_equal(nm, "fd-mmap-len") or
                al_equal(nm, "fd-mmap-read-u8") or
                al_equal(nm, "fd-mmap-read-i64") or
                al_equal(nm, "fd-mmap-read-i64-vec") or
                al_equal(nm, "fd-mmap-read-f64-vec")):
                return "fs-ro"
            elif (al_equal(nm, "fd-open") or
                al_equal(nm, "fd-close") or
                al_equal(nm, "fd-pwrite") or
                al_equal(nm, "fd-write-append") or
                al_equal(nm, "fd-pwrite-u8") or
                al_equal(nm, "fd-fdatasync") or
                al_equal(nm, "fd-ftruncate") or
                al_equal(nm, "fd-fsync-dir") or
                al_equal(nm, "fd-flock")):
                return "fs-rw"
            else:
                return None
        elif al_equal(__xar_case_k, 109):
            if al_equal(nm, "mmap-file"):
                return "fs-ro"
            elif al_equal(nm, "make-pid"):
                return "net"
            elif al_equal(nm, "monitor"):
                return "actors"
            else:
                return None
        elif al_equal(__xar_case_k, 110):
            if (al_equal(nm, "node-listen") or al_equal(nm, "node-connect")):
                return "net"
            else:
                return None
        elif al_equal(__xar_case_k, 112):
            if (al_equal(nm, "print") or al_equal(nm, "print-err")):
                return "io"
            elif al_equal(nm, "pmap"):
                return "actors"
            elif (al_equal(nm, "proc-spawn") or
                al_equal(nm, "proc-write") or
                al_equal(nm, "proc-read-line") or
                al_equal(nm, "proc-wait")):
                return "exec"
            else:
                return None
        elif al_equal(__xar_case_k, 114):
            if al_equal(nm, "read-line"):
                return "io"
            elif al_equal(nm, "read-file"):
                return "fs-ro"
            elif (al_equal(nm, "recv") or al_equal(nm, "recv-timeout")):
                return "actors"
            else:
                return None
        elif al_equal(__xar_case_k, 115):
            if (al_equal(nm, "sys-argv") or al_equal(nm, "sys-time-ns")):
                return "io"
            elif al_equal(nm, "sys-fd-read-bytes"):
                return "io+fs-ro"
            elif al_equal(nm, "sys-fd-write-bytes"):
                return "io+fs-rw"
            elif (al_equal(nm, "sys-fd-read-ptr") or
                al_equal(nm, "sys-fd-read-exact-ptr") or
                al_equal(nm, "sys-fd-write-ptr")):
                return "io+ffi"
            elif (al_equal(nm, "sys-stat") or
                al_equal(nm, "sys-readdir") or
                al_equal(nm, "sys-lstat") or
                al_equal(nm, "sys-readlink") or
                al_equal(nm, "sys-getcwd") or
                al_equal(nm, "sys-random-bytes")):
                return "fs-ro"
            elif (al_equal(nm, "sys-mkdir") or al_equal(nm, "sys-rename") or al_equal(nm, "sys-unlink")):
                return "fs-rw"
            elif al_equal(nm, "sys-exec"):
                return "exec"
            elif (al_equal(nm, "spawn") or al_equal(nm, "self") or al_equal(nm, "send")):
                return "actors"
            elif (al_equal(nm, "shm-ring-attach") or
                al_equal(nm, "shm-ring-call") or
                al_equal(nm, "shm-ring-close")):
                return "net"
            else:
                return None
        elif al_equal(__xar_case_k, 117):
            if (al_equal(nm, "unix-listen") or
                al_equal(nm, "unix-accept") or
                al_equal(nm, "unix-connect") or
                al_equal(nm, "unix-read-line") or
                al_equal(nm, "unix-read-line-bounded") or
                al_equal(nm, "unix-write") or
                al_equal(nm, "unix-write-bounded") or
                al_equal(nm, "unix-close")):
                return "net"
            elif (al_equal(nm, "uring-probe") or al_equal(nm, "uring-batch-pread-u8")):
                return "fs-ro"
            elif al_equal(nm, "uring-batch-pwrite-sync"):
                return "fs-rw"
            else:
                return None
        elif al_equal(__xar_case_k, 119):
            if al_equal(nm, "write-file"):
                return "fs-rw"
            elif al_equal(nm, "write-stdout"):
                return "io"
            else:
                return None
        elif al_equal(__xar_case_k, 120):
            if al_equal(nm, "xa-try"):
                return "try"
            elif al_equal(nm, "xa-write-elf-raw"):
                return "fs-rw"
            elif (al_equal(nm, "xa-jit-call") or
                al_equal(nm, "xa-jit-sandbox") or
                al_equal(nm, "xa-jit-sandbox-stats") or
                al_equal(nm, "xa-jit-sandbox-isolated")):
                return "jit"
            else:
                return None
        else:
            return None

# Literal stdio fd test for a raw-fd byte builtin call: the first argument is the fixnum 0, 1 or 2.
def xa_op_stdio_fd_lit_p(args):
    return (
        (
            lambda a:
                (
                    numberp(a) and
                    (al_bool((not f64p(a))) and (al_equal(a, 0) or (al_equal(a, 1) or al_equal(a, 2))))
                )
        )(head(args))
        if pairp(args)
        else None
    )

# Whether `(nm . args)` is a `sys-fd-read-bytes` / `sys-fd-write-bytes` call on a literal stdin, stdout or stderr fd.
def xa_op_stdio_fd_call_p(nm, args):
    return (
        xa_op_stdio_fd_lit_p(args)
        if (al_equal(nm, "sys-fd-read-bytes") or al_equal(nm, "sys-fd-write-bytes"))
        else None
    )

# Call-site capability of builtin `hname0` on `args`: a raw-fd byte call on a literal stdio fd needs only `io`; any other
# call or first-class reference keeps `xa-op-required-cap` (`io+fs-ro` / `io+fs-rw` contain `io`, so -O2 only weakens it).
def xa_op_call_required_cap(hname0, args):
    if al_truthy(xa_op_stdio_fd_call_p(xa_bi_name(hname0), args)):
        return "io"
    else:
        return xa_op_required_cap(hname0)

# A sandbox can never be granted "jit" or "ffi" (both escape sandbox containment), nor an unknown or internal composite
# token (`io+ffi`): only the single capability names the Tier-1 runtime parser (rt_sb_parse_cap_tok) grants survive.
def xa_caps_drop_jit(xs: XaCompAnaStrList, acc: XaCompAnaStrList) -> XaCompAnaStrList:
    if (xs is None):
        return reverse(acc)
    elif (al_equal(head(xs), "jit") or
        al_equal(head(xs), "ffi") or
        (not al_truthy(xa_cap_name_valid_p(head(xs))))):
        return xa_caps_drop_jit(tail(xs), acc)
    else:
        return xa_caps_drop_jit(tail(xs), cons(head(xs), acc))

# Checks whether a required capability is granted by an allowlist, including hierarchy rules (`fs` implies
# `fs-ro`/`fs-rw`). A composite requirement (`io+ffi`, `io+fs-ro`, `io+fs-rw`) is always split into its parts first, so a
# literal composite token in a caller-supplied allowlist (an `xa-jit-sandbox` caps string) never grants it.
def xa_cap_allowed_p(reqcap: str, allowed_list: XaCompAnaStrList) -> bool:
    if al_equal(reqcap, "io+ffi"):
        return (
            xa_str_in_list_p("ffi", allowed_list)
            if al_truthy(xa_str_in_list_p("io", allowed_list))
            else None
        )
    elif al_equal(reqcap, "io+fs-ro"):
        return (
            al_or(
                xa_str_in_list_p("fs-ro", allowed_list),
                lambda: al_or(xa_str_in_list_p("fs", allowed_list), lambda: xa_str_in_list_p("fs-rw", allowed_list))
            )
            if al_truthy(xa_str_in_list_p("io", allowed_list))
            else None
        )
    elif al_equal(reqcap, "io+fs-rw"):
        return (
            al_or(xa_str_in_list_p("fs-rw", allowed_list), lambda: xa_str_in_list_p("fs", allowed_list))
            if al_truthy(xa_str_in_list_p("io", allowed_list))
            else None
        )
    elif al_truthy(xa_str_in_list_p(reqcap, allowed_list)):
        return True
    elif al_equal(reqcap, "fs-ro"):
        return al_or(xa_str_in_list_p("fs", allowed_list), lambda: xa_str_in_list_p("fs-rw", allowed_list))
    elif al_equal(reqcap, "fs-rw"):
        return xa_str_in_list_p("fs", allowed_list)
    else:
        return (
            (
                xa_str_in_list_p("fs-rw", allowed_list)
                if al_truthy(xa_str_in_list_p("fs-ro", allowed_list))
                else None
            )
            if al_equal(reqcap, "fs")
            else None
        )

# Tail-recursive splitter breaking a comma-delimited `--caps` string into non-empty capability tokens.
def xa_split_comma_loop(s: str, n: int, start: int, i: int, acc: XaCompAnaStrList) -> XaCompAnaStrList:
    if (i >= n):
        part = al_sub(s, start, n)
        if (al_len(part) > 0):
            return reverse(cons(part, acc))
        else:
            return reverse(acc)
    elif al_num_eq(al_at(s, i), 44):
        part = al_sub(s, start, i)
        nacc = (cons(part, acc) if (al_len(part) > 0) else acc)
        return xa_split_comma_loop(s, n, (i + 1), (i + 1), nacc)
    else:
        return xa_split_comma_loop(s, n, start, (i + 1), acc)

# Splits a comma-separated capability specification string into a list of capability names.
def xa_split_comma(s: str) -> XaCompAnaStrList:
    return xa_split_comma_loop(s, al_len(s), 0, 0, None)

# Converts a list of capability symbols or strings into plain strings.
def xa_caps_to_strs(xs, acc: XaCompAnaStrList) -> XaCompAnaStrList:
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        s = (x if stringp(x) else str(x))
        return xa_caps_to_strs(tail(xs), cons(s, acc))

# Parses a `--caps` flag (`all`/`*` -> nil unchecked, `none`/`""` -> `(t)`, or allowlist `(t . caps)`).
def xa_parse_caps_spec(caps):
    if (caps is None):
        return cons(True, None)
    elif (stringp(caps) or symbolp(caps)):
        s = (caps if stringp(caps) else str(caps))
        if (al_equal(s, "all") or al_equal(s, "*")):
            return None
        elif (al_equal(s, "") or al_equal(s, "none")):
            return cons(True, None)
        else:
            return cons(True, xa_split_comma(s))
    elif pairp(caps):
        lst = xa_caps_to_strs(caps, None)
        if (pairp(lst) and (tail(lst) is None)):
            s0 = head(lst)
            if (al_equal(s0, "all") or al_equal(s0, "*")):
                return None
            elif (al_equal(s0, "") or al_equal(s0, "none")):
                return cons(True, None)
            else:
                return cons(True, lst)
        else:
            return cons(True, lst)
    else:
        return cons(True, None)

# "all" / "*" parse to nil (= no static checks); for a sandbox they become an explicit allow-list that
# still omits "jit", so the static check rejects xa-jit-call / xa-jit-sandbox(-stats) under every caps value.
# The defmacro expander's `xa-macro-scratch-caps` also grants nothing but tags the spec (car `'xa-macro-scratch`).
def xa_sandbox_caps_spec(caps):
    if al_truthy(xa_macro_scratch_caps_p(caps)):
        return [sym("xa-macro-scratch")]
    else:
        cspec = xa_parse_caps_spec(caps)
        if (cspec is None):
            return cons(True, ["io", "fs-ro", "fs", "net", "exec", "actors", "try"])
        else:
            return cons(True, xa_caps_drop_jit(tail(cspec), None))

# Unforgeable compiler-private sentinel closure for defmacro scratch sandbox compiles (never exported).
# local
def xa_macro_scratch_sentinel():
    return None

# Returns the unforgeable compiler-private sentinel closure for defmacro scratch sandboxes: the runtime treats
# non-string/non-list caps as "none" (zero capabilities), and untrusted callers cannot forge `eq` identity with it.
def xa_macro_scratch_caps():
    return xa_macro_scratch_sentinel

# Recognizes `xa-macro-scratch-caps` by exact static closure pointer identity (`eq`).
def xa_macro_scratch_caps_p(caps):
    return al_eq(caps, xa_macro_scratch_sentinel)

# Extracts bound variable symbols from `let` bindings for lexical shadowing during static capability checking.
def xa_cap_let_names(bnds, acc):
    if (bnds is None):
        return reverse(acc)
    else:
        return xa_cap_let_names(tail(bnds), cons(xa_mac_bnd_var(head(bnds)), acc))

# Queues `let*` initializer RHSs with incrementally shadowed lexical scope for static capability checking.
def xa_cap_push_letstar(bnds, bnd, stk):
    if (bnds is None):
        return cons(bnd, stk)
    else:
        b = head(bnds)
        item = cons(nth(1, b), bnd)
        nbnd = xa_avl_put(str(xa_mac_bnd_var(b)), True, bnd)
        return xa_cap_push_letstar(tail(bnds), nbnd, cons(item, stk))

# Static `--caps` checker step for `let`: checks RHSs in outer scope and body with bound names shadowing builtins.
def xa_cap_check_let(args, bnd, rem, allowed, exts, fnname):
    if (pairp(args) is None):
        return xa_cap_check_loop(rem, allowed, exts, fnname)
    else:
        bnds = head(args)
        body = tail(args)
        s1 = xa_push_let_rhss(bnds, bnd, rem)
        bnames = xa_cap_let_names(bnds, None)
        nbnd = xa_sym_set_add_list(bnames, bnd)
        s2 = xa_push_exprs_with(nbnd, s1, body)
        return xa_cap_check_loop(s2, allowed, exts, fnname)

# Static `--caps` checker step for `let*` propagating lexical shadowing across sequential bindings.
def xa_cap_check_letstar(args, bnd, rem, allowed, exts, fnname):
    if (pairp(args) is None):
        return xa_cap_check_loop(rem, allowed, exts, fnname)
    else:
        bnds = head(args)
        body = tail(args)
        res = xa_cap_push_letstar(bnds, bnd, rem)
        nbnd = head(res)
        s1 = tail(res)
        s2 = xa_push_exprs_with(nbnd, s1, body)
        return xa_cap_check_loop(s2, allowed, exts, fnname)

# Static `--caps` checker step for `mv-let`, shadowing bound variables inside the body.
def xa_cap_check_mvlet(args, bnd, rem, allowed, exts, fnname):
    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
        return xa_cap_check_loop(rem, allowed, exts, fnname)
    else:
        vars = xa_pure_param_names(head(args), None)
        prod = nth(1, args)
        body = tail(tail(args))
        s1 = cons(cons(prod, bnd), rem)
        nbnd = xa_sym_set_add_list(vars, bnd)
        s2 = xa_push_exprs_with(nbnd, s1, body)
        return xa_cap_check_loop(s2, allowed, exts, fnname)

# Static `--caps` checker step for `lambda`, shadowing parameter names inside the body.
def xa_cap_check_lambda(args, bnd, rem, allowed, exts, fnname):
    if (pairp(args) is None):
        return xa_cap_check_loop(rem, allowed, exts, fnname)
    else:
        lh = xa_parse_lambda_hdr(args)
        ps = nth(1, lh)
        body = nth(4, lh)
        nbnd = xa_sym_set_add_list(ps, bnd)
        s1 = xa_push_exprs_with(nbnd, rem, body)
        return xa_cap_check_loop(s1, allowed, exts, fnname)

# Per-special-form dispatcher for static `--caps` verification; checks call heads as value/op references.
def xa_cap_check_form(hd, hname, args, bnd, rem, allowed, exts, fnname):
    if (al_equal(hname, "quote") or al_equal(hname, "__xa_vec_lit")):
        return xa_cap_check_loop(rem, allowed, exts, fnname)
    elif al_equal(hname, "let"):
        return xa_cap_check_let(args, bnd, rem, allowed, exts, fnname)
    elif al_equal(hname, "let*"):
        return xa_cap_check_letstar(args, bnd, rem, allowed, exts, fnname)
    elif al_equal(hname, "mv-let"):
        return xa_cap_check_mvlet(args, bnd, rem, allowed, exts, fnname)
    elif al_equal(hname, "lambda"):
        return xa_cap_check_lambda(args, bnd, rem, allowed, exts, fnname)
    elif al_equal(hname, "cond"):
        return xa_cap_check_loop(xa_push_cond_clauses(args, bnd, rem), allowed, exts, fnname)
    elif al_equal(hname, "case"):
        if (pairp(args) is None):
            return xa_cap_check_loop(rem, allowed, exts, fnname)
        else:
            s1 = cons(cons(head(args), bnd), rem)
            return xa_cap_check_loop(xa_push_case_clauses(tail(args), bnd, s1), allowed, exts, fnname)
    elif al_equal(hname, "__xa_setq"):
        if pairp(tail(args)):
            return xa_cap_check_loop(cons(cons(nth(1, args), bnd), rem), allowed, exts, fnname)
        else:
            return xa_cap_check_loop(rem, allowed, exts, fnname)
    elif al_equal(hname, "__xa_uniq"):
        return xa_cap_check_loop(xa_push_exprs_with(bnd, rem, ([nth(1, args)] if pairp(tail(args)) else None)), allowed, exts, fnname)
    elif (al_equal(hname, "if") or
        al_equal(hname, "and") or
        al_equal(hname, "or") or
        al_equal(hname, "progn") or
        al_equal(hname, "__xa_while") or
        al_equal(hname, "catch-return") or
        al_equal(hname, "return-val") or
        al_equal(hname, "values") or
        al_equal(hname, "with-arena")):
        return xa_cap_check_loop(xa_push_exprs_with(bnd, rem, args), allowed, exts, fnname)
    elif (al_truthy(xa_op_stdio_fd_call_p(xa_bi_name(hname), args)) and
        (al_truthy(xa_bi_alias_p(hname)) or
            ((xa_sb_has_p(hname, bnd) is None) and (xa_extern_c_p(hname, exts) is None)))):
        if al_truthy(xa_cap_allowed_p("io", allowed)):
            return xa_cap_check_loop(xa_push_exprs_with(bnd, rem, args), allowed, exts, fnname)
        else:
            raise RuntimeError(("Capability error in " + (fnname + (": " + (hname + " requires capability io")))))
    else:
        s1 = xa_push_exprs_with(bnd, rem, args)
        return xa_cap_check_loop(cons(cons(hd, bnd), s1), allowed, exts, fnname)

# Explicit-stack static `--caps` verifier rejecting any unshadowed reference to a builtin lacking its capability.
# A name bound by an `(extern-c ...)` of this module (`exts`) is a foreign function, not the builtin it shadows, so
# it carries no builtin capability here: `xa-check-caps-mod` already gates every `extern-c` module on `ffi`.
def xa_cap_check_loop(stk, allowed, exts, fnname):
    if (stk is None):
        return True
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        bnd = tail(top)
        if symbolp(expr):
            nm = str(expr)
            if ((xa_sb_has_p(nm, bnd) is None) and (xa_extern_c_p(nm, exts) is None)):
                rc = xa_op_required_cap(nm)
                if ((not (rc is None)) and (xa_cap_allowed_p(rc, allowed) is None)):
                    raise RuntimeError(("Capability error in " + (fnname + (": " + (nm + (" requires capability " + rc))))))
                else:
                    return xa_cap_check_loop(rem, allowed, exts, fnname)
            else:
                return xa_cap_check_loop(rem, allowed, exts, fnname)
        elif (pairp(expr) is None):
            return xa_cap_check_loop(rem, allowed, exts, fnname)
        else:
            hd = head(expr)
            args = tail(expr)
            if symbolp(hd):
                return xa_cap_check_form(hd, str(hd), args, bnd, rem, allowed, exts, fnname)
            else:
                return xa_cap_check_loop(xa_push_exprs_with(bnd, rem, expr), allowed, exts, fnname)

# Runs static `--caps` verification across every compiled function body in the module.
def xa_cap_check_funs(names, funs, allowed, exts):
    if (names is None):
        return True
    else:
        fname = head(names)
        hit = xa_sb_get(fname, funs)
        if (hit is None):
            return xa_cap_check_funs(tail(names), funs, allowed, exts)
        else:
            frec = tail(hit)
            params = nth(2, frec)
            body = nth(3, frec)
            bnd0 = xa_sym_set_add_list(params, None)
            stk0 = xa_push_exprs_with(bnd0, None, body)
            ok = xa_cap_check_loop(stk0, allowed, exts, fname)
            if al_truthy(ok):
                return xa_cap_check_funs(tail(names), funs, allowed, exts)
            else:
                return None

# Compute an allowlist of all non-denied capabilities from a target `deny-mask` (10-bit mask 0..1023).
def xa_caps_from_deny_mask(deny_mask):
    return xa_mask_to_caps((1023 & (1023 ^ deny_mask)))

# Return the target-level capability deny mask enforced on mod. Static zero-libc ELF builds allow PAL-backed
# `!ffi` raw-buffer/FD builtins (while `extern-c` / `export-c` remain strictly gated on `--out-obj` / `--lib`).
def xa_caps_eff_deny_mask(mod):
    return xa_tgt_caps_deny(xa_cmod_target_desc(mod))

# Module-level static `--caps`, target-denied capability, and FFI validation gate. Target denial walks every function
# body and the top-level forms for builtin references the target denies: declared capabilities alone are not enough,
# since a denied builtin passed as a value to a callee that never invokes it (an effect-polymorphic `!e` or typed
# `!ffi` callback parameter) adds no capability to the caller yet still links its runtime closure.
def xa_check_caps_mod(mod):
    _fok = xa_ffi_validate_mod(mod)
    eff_deny = xa_caps_eff_deny_mask(mod)
    tt0 = xa_cmod_typtbl(mod)
    exts = (None if (tt0 is None) else head(tail(tt0)))
    _tok = (
        True
        if al_num_eq(eff_deny, 0)
        else (
            lambda tallow:
                (
                    lambda _t1:
                        (
                            lambda _t2:
                                True
                        )(xa_cap_check_loop(xa_push_exprs_with(None, None, xa_cmod_xcmtops(mod)), tallow, exts, "<top-level>"))
                )(xa_cap_check_funs(xa_cmod_xcmfunord(mod), xa_cmod_xcmfuns(mod), tallow, exts))
        )(xa_caps_from_deny_mask(eff_deny))
    )
    cspec = xa_cmod_caps(mod)
    if (cspec is None):
        return mod
    else:
        allowed = tail(cspec)
        tfn = xa_cmod_trace_fn(mod)
        ffi = xa_cmod_ffi(mod)
        has_exts = (pairp(ffi) and al_bool((not (head(ffi) is None))))
        if ((not (tfn is None)) and (xa_cap_allowed_p("io", allowed) is None)):
            raise RuntimeError("Capability error: --trace requires capability io")
        elif (al_truthy(has_exts) and (xa_cap_allowed_p("ffi", allowed) is None)):
            raise RuntimeError("Capability error: extern-c requires capability ffi")
        else:
            ok1 = xa_cap_check_funs(xa_cmod_xcmfunord(mod), xa_cmod_xcmfuns(mod), allowed, exts)
            ok2 = xa_cap_check_loop(xa_push_exprs_with(None, None, xa_cmod_xcmtops(mod)), allowed, exts, "<top-level>")
            if (al_truthy(ok1) and al_truthy(ok2)):
                return mod
            else:
                return mod

# Pushes all test and body forms of `cond` clauses onto a flat analysis stack.
def xa_leaf_cond_push(cls, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        return xa_leaf_cond_push(tail(cls), xa_rev_prepend(cl, stk))

# Detects quoted pairs/vectors/maps whose static construction disqualifies a function from simple AST inlining.
def xa_inline_compound_quote_p(args):
    return (pairp(args) and (pairp(head(args)) or (vecp(head(args)) or mapp(head(args)))))

# Pushes `case` clause bodies onto the reachability/reference scan stack while skipping datum keys.
def xa_ref_scan_push_case(cls, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        return xa_ref_scan_push_case(tail(cls), xa_rev_prepend(tail(cl), stk))

# Explicit-stack reachability scanner finding all defined functions referenced by an expression or function body.
def xa_ref_scan_loop(stk, funs, vis, work):
    if (stk is None):
        return cons(vis, work)
    else:
        expr = head(stk)
        rem = tail(stk)
        if symbolp(expr):
            return xa_ref_scan_sym(str(expr), rem, funs, vis, work)
        elif (pairp(expr) is None):
            return xa_ref_scan_loop(rem, funs, vis, work)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_ref_scan_loop(xa_rev_prepend(expr, rem), funs, vis, work)
            else:
                hname = str(hd)
                if (al_equal(hname, "quote") or al_equal(hname, "__xa_vec_lit")):
                    return xa_ref_scan_loop(rem, funs, vis, work)
                elif (al_equal(hname, "__xa_ffi_cb") and pairp(args) and stringp(head(args))):
                    return xa_ref_scan_sym(head(args), rem, funs, vis, work)
                elif al_equal(hname, "__xa_uniq"):
                    return xa_ref_scan_loop((cons(nth(1, args), rem) if pairp(tail(args)) else rem), funs, vis, work)
                elif al_equal(hname, "case"):
                    return xa_ref_scan_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), funs, vis, work)
                elif (al_equal(hname, "let") or al_equal(hname, "let*")):
                    return xa_ref_scan_let(args, rem, funs, vis, work)
                elif al_equal(hname, "mv-let"):
                    return xa_ref_scan_loop(xa_rev_prepend(tail(args), rem), funs, vis, work)
                elif al_equal(hname, "lambda"):
                    return xa_ref_scan_loop(xa_rev_prepend(nth(4, xa_parse_lambda_hdr(args)), rem), funs, vis, work)
                elif al_equal(hname, "cond"):
                    return xa_ref_scan_loop(xa_leaf_cond_push(args, rem), funs, vis, work)
                else:
                    s1 = xa_rev_prepend(args, rem)
                    return xa_ref_scan_sym(hname, s1, funs, vis, work)

# Queues `let`/`let*` RHSs and body forms during tree-shaking reference scanning.
def xa_ref_scan_let(args, rem, funs, vis, work):
    bnds = head(args)
    body = tail(args)
    s1 = xa_push_mc_rhss(bnds, rem)
    return xa_ref_scan_loop(xa_rev_prepend(body, s1), funs, vis, work)

# Marks a referenced defined function visited and enqueues it onto the tree-shaking BFS worklist.
def xa_ref_scan_sym(nm, rem, funs, vis, work):
    if (xa_sb_has_p(nm, funs) is None):
        return xa_ref_scan_loop(rem, funs, vis, work)
    elif al_truthy(xa_sb_has_p(nm, vis)):
        return xa_ref_scan_loop(rem, funs, vis, work)
    else:
        nvis = xa_sb_put(nm, True, vis)
        return xa_ref_scan_loop(rem, funs, nvis, cons(nm, work))

# BFS reachability closure over the module call graph for dead-function elimination (tree shaking).
def xa_shake_bfs_loop(work, funs, vis):
    if (work is None):
        return vis
    else:
        fname = head(work)
        rem = tail(work)
        frec = xa_sb_get_val(fname, funs)
        if (frec is None):
            return xa_shake_bfs_loop(rem, funs, vis)
        else:
            body = nth(3, frec)
            res = xa_ref_scan_loop(body, funs, vis, rem)
            return xa_shake_bfs_loop(tail(res), funs, head(res))

# Seeds the tree-shaking visited set and BFS queue with root function names present in `funs`.
def xa_shake_seed_names(names, funs, vis, work):
    if (names is None):
        return cons(vis, work)
    else:
        nm = head(names)
        if (xa_sb_has_p(nm, funs) is None):
            return xa_shake_seed_names(tail(names), funs, vis, work)
        elif al_truthy(xa_sb_has_p(nm, vis)):
            return xa_shake_seed_names(tail(names), funs, vis, work)
        else:
            nvis = xa_sb_put(nm, True, vis)
            return xa_shake_seed_names(tail(names), funs, nvis, cons(nm, work))

# Collects all non-`defun-local` functions as default roots when no explicit `(export ...)` list is given.
def xa_shake_collect_pub(names, locs, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        hit = xa_sb_get(nm, locs)
        if ((al_bool((hit is None)) is None) and al_truthy(tail(hit))):
            return xa_shake_collect_pub(tail(names), locs, acc)
        else:
            return xa_shake_collect_pub(tail(names), locs, cons(nm, acc))

# Filters `xcmfunord` down to reachable functions while preserving original deterministic emission order.
def xa_shake_filter_ord(names, vis, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        if al_truthy(xa_sb_has_p(nm, vis)):
            return xa_shake_filter_ord(tail(names), vis, cons(nm, acc))
        else:
            return xa_shake_filter_ord(tail(names), vis, acc)

# Tree-shaking pass pruning unreachable functions from `xcmfunord` while keeping exports, top-levels, and
# runtime/trace stdlib hooks.
def xa_shake_mod_opts(mod, force_2, include_std_roots):
    exps = xa_cmod_xcmexports(mod)
    if ((exps is None) and (force_2 is None)):
        return mod
    else:
        funs = xa_cmod_xcmfuns(mod)
        stds0 = (
            [
                "xa-std-parse-lisp",
                "xa-std-format-sexp",
                "xa-std-format-program",
                "xa-std-sort-keys",
                "xa-std-f64-parse"
            ]
            if al_truthy(include_std_roots)
            else None
        )
        tfn = xa_cmod_trace_fn(mod)
        stds = (cons("xa-std-json-str", stds0) if ((not (tfn is None)) and (al_len(tfn) > 0)) else stds0)
        r0 = xa_shake_seed_names(stds, funs, None, None)
        roots = exps
        if (roots is None):
            return xa_shake_mod_pub(mod, r0)
        else:
            return xa_shake_mod_finish(mod, roots, r0)

# Default tree-shaking entry point including mandatory stdlib runtime hooks (`parse-lisp`, `format-*`,
# `sort-keys`, `f64-parse`).
def xa_shake_mod(mod, force_2):
    return xa_shake_mod_opts(mod, force_2, True)

# Finishes tree shaking using all public (non-local) functions as roots when no explicit exports exist.
def xa_shake_mod_pub(mod, r0):
    pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)
    return xa_shake_mod_finish(mod, pubs, r0)

# Runs BFS reachability from root names plus top-level forms and installs the pruned `xcmfunord` in `xa-cmod`.
def xa_shake_mod_finish(mod, roots, r0):
    funs = xa_cmod_xcmfuns(mod)
    r1 = xa_shake_seed_names(roots, funs, head(r0), tail(r0))
    r2 = xa_ref_scan_loop(xa_cmod_xcmtops(mod), funs, head(r1), tail(r1))
    vis = xa_shake_bfs_loop(tail(r2), funs, head(r2))
    kept = xa_shake_filter_ord(xa_cmod_xcmfunord(mod), vis, None)
    v = tail(tail(tail(mod)))
    return xa_cmod_with_v(mod, map_put(v, 1, kept))

# Identifies expressions statically guaranteed to evaluate to a 61-bit tagged fixnum (literals and
# unshadowed fixnum builtins).
def xa_static_fix_expr_p(expr, pfix, funs):
    if numberp(expr):
        return xa_fixnum_fits(expr)
    elif (pairp(expr) is None):
        return None
    else:
        hd = head(expr)
        if (symbolp(hd) is None):
            return None
        else:
            hn = str(hd)
            if ((not (xa_sb_has_p(hn, pfix) is None)) or al_truthy(xa_sb_has_p(hn, funs))):
                return None
            else:
                return xa_str_in(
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

# Identifies runtime-invoked stdlib hook functions excluded from internal fixnum-parameter specialization.
def xa_fp_std_hook_p(fn):
    return (
        al_equal(fn, "xa-std-parse-lisp") or
        (
            al_equal(fn, "xa-std-format-sexp") or
            (
                al_equal(fn, "xa-std-sort-keys") or
                (al_equal(fn, "xa-std-format-program") or al_equal(fn, "xa-std-f64-parse"))
            )
        )
    )

# Builds an AVL set of exported function names whose calling conventions must stay polymorphic.
def xa_fp_build_exp_set(exps, set_2):
    if (exps is None):
        return set_2
    else:
        return xa_fp_build_exp_set(tail(exps), xa_avl_put(head(exps), True, set_2))

# Decides whether a function has closed call sites (local or unexported in whole-program build) eligible
# for fixparam inference.
def xa_fp_can_seed_p(fn, mod, hasexps, expset):
    if (al_truthy(hasexps) and (al_bool((xa_sb_has_p(fn, expset) is None)) is None)):
        return None
    else:
        lhit = xa_sb_get(fn, xa_cmod_xcmlocals(mod))
        if ((al_bool((lhit is None)) is None) and al_truthy(tail(lhit))):
            return True
        elif (al_truthy(hasexps) and al_equal(al_len(xa_cmod_xcmobjpfx(mod)), 0)):
            if al_truthy(xa_fp_std_hook_p(fn)):
                return None
            else:
                return True
        else:
            return None

# Seeds candidate internal functions into the fixparam table with initial per-parameter flags (1 if
# unmutated, 0 if mutated).
def xa_fp_seed_locals(names, mod, hasexps, expset, tbl):
    if (names is None):
        return tbl
    else:
        fn = head(names)
        if (xa_fp_can_seed_p(fn, mod, hasexps, expset) is None):
            return xa_fp_seed_locals(tail(names), mod, hasexps, expset, tbl)
        else:
            frec = xa_sb_get_val(fn, xa_cmod_xcmfuns(mod))
            arity = nth(1, frec)
            if al_equal(arity, 0):
                return xa_fp_seed_locals(tail(names), mod, hasexps, expset, tbl)
            else:
                body = nth(3, frec)
                mres = xa_analyze_fn_body_with(nth(2, frec), body)
                mset = nth(2, mres)
                flags = xa_fp_init_flags(nth(2, frec), mset, None)
                ent = [0, 0, flags]
                return xa_fp_seed_locals(tail(names), mod, hasexps, expset, xa_sb_put(fn, ent, tbl))

# Initializes per-parameter fixnum candidate flags to `1` for unmutated parameters and `0` for mutated ones.
def xa_fp_init_flags(params, mset, acc):
    if (params is None):
        return reverse(acc)
    else:
        pn = str(head(params))
        if (xa_sb_has_p(pn, mset) is None):
            return xa_fp_init_flags(tail(params), mset, cons(1, acc))
        else:
            return xa_fp_init_flags(tail(params), mset, cons(0, acc))

# Checks whether a variable name is currently proven fixnum in the local `pfix` AVL map.
def xa_fp_pfix_has_p(nm, pfix):
    hit = xa_avl_get(nm, pfix)
    return (tail(hit) if (al_bool((hit is None)) is None) else None)

# Tests whether a call argument is statically a fixnum expression or a known fixnum local variable.
def xa_fp_arg_fix_p(expr, pfix, funs):
    if al_truthy(xa_static_fix_expr_p(expr, pfix, funs)):
        return True
    elif symbolp(expr):
        return xa_fp_pfix_has_p(str(expr), pfix)
    else:
        return None

# Intersects a call site's argument fixnum-ness with the callee's parameter flags (preserving self-passing
# params in self-recursion).
def xa_fp_merge_args(args, pnames, flags, isself, pfix, funs, acc):
    if (flags is None):
        return reverse(acc)
    else:
        flg = head(flags)
        if al_equal(flg, 0):
            return xa_fp_merge_args(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(0, acc))
        else:
            a0 = head(args)
            pn = head(pnames)
            if (al_truthy(isself) and symbolp(a0) and al_equal(str(a0), pn)):
                return xa_fp_merge_args(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(1, acc))
            elif al_truthy(xa_fp_arg_fix_p(a0, pfix, funs)):
                return xa_fp_merge_args(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(1, acc))
            else:
                return xa_fp_merge_args(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(0, acc))

# Marks a function as escaped (first-class value or arity mismatch) so none of its parameters are assumed fixnum.
def xa_fp_mark_escape(nm, tbl):
    ent = xa_sb_get_val(nm, tbl)
    if (ent is None):
        return tbl
    else:
        nent = [head(ent), 1, nth(2, ent)]
        return xa_sb_put(nm, nent, tbl)

# Records a direct call site against the fixparam table, intersecting argument fixnum proofs or marking
# escape on arity mismatch.
def xa_fp_record_call(hname, args, curfn, pfix, mod, tbl):
    ent = xa_sb_get_val(hname, tbl)
    if (ent is None):
        return tbl
    elif al_equal(nth(1, ent), 1):
        return tbl
    else:
        funs = xa_cmod_xcmfuns(mod)
        frec = xa_sb_get_val(hname, funs)
        if (not al_equal(xa_list_len(args), nth(1, frec))):
            return xa_fp_mark_escape(hname, tbl)
        else:
            pnames = xa_param_names_list(nth(2, frec), None)
            isself = al_equal(hname, curfn)
            nflags = xa_fp_merge_args(args, pnames, nth(2, ent), isself, pfix, funs, None)
            if (al_equal(head(ent), 1) and al_equal(nflags, nth(2, ent))):
                return tbl
            else:
                return xa_sb_put(hname, [1, 0, nflags], tbl)

# Clears fixnum knowledge for newly bound local variables (`mv-let`/`lambda`) that shadow outer bindings.
def xa_fp_shadow_syms(syms, pfix):
    if (syms is None):
        return pfix
    else:
        return xa_fp_shadow_syms(tail(syms), xa_avl_put(str(head(syms)), None, pfix))

# Seeds a function's local `pfix` map from the previous pass's proven fixnum-parameter flags.
def xa_fp_seed_pfix(params, flags, acc):
    if (params is None):
        return acc
    else:
        pn = str(head(params))
        is1 = (pairp(flags) and al_equal(head(flags), 1))
        rflags = (tail(flags) if pairp(flags) else None)
        return xa_fp_seed_pfix(tail(params), rflags, xa_avl_put(pn, is1, acc))

# Extends `pfix` for a `let` body with unmutated bindings whose RHS expressions are proven fixnums.
def xa_fp_let_body_pfix(bnds, outerpfix, mset, funs, npfix):
    if (bnds is None):
        return npfix
    else:
        b = head(bnds)
        vn = str(head(b))
        rhs = nth(1, b)
        if ((xa_sb_has_p(vn, mset) is None) and al_truthy(xa_fp_arg_fix_p(rhs, outerpfix, funs))):
            return xa_fp_let_body_pfix(tail(bnds), outerpfix, mset, funs, xa_avl_put(vn, True, npfix))
        else:
            return xa_fp_let_body_pfix(tail(bnds), outerpfix, mset, funs, xa_avl_put(vn, None, npfix))

# Queues `let*` RHSs and incrementally propagates proven fixnum bindings into `pfix`.
def xa_fp_push_letstar(bnds, curpfix, mset, funs, stk):
    if (bnds is None):
        return cons(curpfix, stk)
    else:
        b = head(bnds)
        vn = str(head(b))
        rhs = nth(1, b)
        s1 = cons(cons(rhs, curpfix), stk)
        npfix = (
            xa_avl_put(vn, True, curpfix)
            if ((xa_sb_has_p(vn, mset) is None) and al_truthy(xa_fp_arg_fix_p(rhs, curpfix, funs)))
            else xa_avl_put(vn, None, curpfix)
        )
        return xa_fp_push_letstar(tail(bnds), npfix, mset, funs, s1)

# Pushes only compound forms and symbols present in `tbl` paired with `pfix` onto the fixparam scan stack.
def xa_fp_push_exprs_tbl(pfix, tbl, acc, xs):
    if (xs is None):
        return acc
    else:
        x = head(xs)
        return xa_fp_push_exprs_tbl(pfix, tbl, (
            cons(cons(x, pfix), acc)
            if (pairp(x) or (symbolp(x) and al_truthy(xa_sb_has_p(str(x), tbl))))
            else acc
        ), tail(xs))

# Explicit-stack call-site and escape scanner driving inter-procedural fixnum-parameter inference.
def xa_fp_scan_loop(stk, curfn, mset, mod, tbl):
    if (stk is None):
        return tbl
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        pfix = tail(top)
        if symbolp(expr):
            nm = str(expr)
            return xa_fp_scan_loop(rem, curfn, mset, mod, (xa_fp_mark_escape(nm, tbl) if al_truthy(xa_sb_has_p(nm, tbl)) else tbl))
        elif (pairp(expr) is None):
            return xa_fp_scan_loop(rem, curfn, mset, mod, tbl)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_fp_scan_loop(xa_fp_push_exprs_tbl(pfix, tbl, rem, expr), curfn, mset, mod, tbl)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_fp_scan_loop(rem, curfn, mset, mod, tbl)
                elif al_equal(__xar_case_k, sym("case")):
                    return xa_fp_scan_loop(cons(cons(head(args), pfix), xa_push_case_clauses(tail(args), pfix, rem)), curfn, mset, mod, tbl)
                elif al_equal(__xar_case_k, sym("let")):
                    return xa_fp_scan_let(args, pfix, rem, curfn, mset, mod, tbl)
                elif al_equal(__xar_case_k, sym("let*")):
                    return xa_fp_scan_letstar(args, pfix, rem, curfn, mset, mod, tbl)
                elif al_equal(__xar_case_k, sym("mv-let")):
                    return xa_fp_scan_mvlet(args, pfix, rem, curfn, mset, mod, tbl)
                elif al_equal(__xar_case_k, sym("lambda")):
                    return xa_fp_scan_lam(args, pfix, rem, curfn, mset, mod, tbl)
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_fp_scan_loop(xa_push_cond_clauses(args, pfix, rem), curfn, mset, mod, tbl)
                else:
                    hname = str(hd)
                    if ((al_len(hname) > 0) and al_num_eq(al_at(hname, 0), 95)):
                        if al_equal(hname, "__xa_vec_lit"):
                            return xa_fp_scan_loop(rem, curfn, mset, mod, tbl)
                        elif al_equal(hname, "__xa_uniq"):
                            return xa_fp_scan_loop((cons(cons(nth(1, args), pfix), rem) if pairp(tail(args)) else rem), curfn, mset, mod, tbl)
                        else:
                            tbl2 = (
                                xa_fp_record_call(hname, args, curfn, pfix, mod, tbl)
                                if (al_truthy(xa_sb_has_p(hname, tbl)) and (xa_sb_has_p(hname, pfix) is None))
                                else tbl
                            )
                            return xa_fp_scan_loop(xa_fp_push_exprs_tbl(pfix, tbl2, rem, args), curfn, mset, mod, tbl2)
                    else:
                        tbl2 = (
                            xa_fp_record_call(hname, args, curfn, pfix, mod, tbl)
                            if (al_truthy(xa_sb_has_p(hname, tbl)) and (xa_sb_has_p(hname, pfix) is None))
                            else tbl
                        )
                        return xa_fp_scan_loop(xa_fp_push_exprs_tbl(pfix, tbl2, rem, args), curfn, mset, mod, tbl2)

# Fixparam scan step for `let`: scans RHSs in outer `pfix` and body with inferred fixnum bindings.
def xa_fp_scan_let(args, pfix, rem, curfn, mset, mod, tbl):
    bnds = head(args)
    body = tail(args)
    s1 = xa_push_let_rhss(bnds, pfix, rem)
    bpfix = xa_fp_let_body_pfix(bnds, pfix, mset, xa_cmod_xcmfuns(mod), pfix)
    return xa_fp_scan_loop(xa_push_exprs_with(bpfix, s1, body), curfn, mset, mod, tbl)

# Fixparam scan step for `let*` threading sequential fixnum binding facts through RHSs and body.
def xa_fp_scan_letstar(args, pfix, rem, curfn, mset, mod, tbl):
    bnds = head(args)
    body = tail(args)
    res = xa_fp_push_letstar(bnds, pfix, mset, xa_cmod_xcmfuns(mod), rem)
    return xa_fp_scan_loop(xa_push_exprs_with(head(res), tail(res), body), curfn, mset, mod, tbl)

# Fixparam scan step for `mv-let`, shadowing multi-value bound names to unknown in the body.
def xa_fp_scan_mvlet(args, pfix, rem, curfn, mset, mod, tbl):
    vars = xa_pure_param_names(head(args), None)
    prod = nth(1, args)
    body = tail(tail(args))
    s1 = cons(cons(prod, pfix), rem)
    npfix = xa_fp_shadow_syms(vars, pfix)
    return xa_fp_scan_loop(xa_push_exprs_with(npfix, s1, body), curfn, mset, mod, tbl)

# Fixparam scan step for `lambda`, shadowing parameter names to unknown in the body.
def xa_fp_scan_lam(args, pfix, rem, curfn, mset, mod, tbl):
    lh = xa_parse_lambda_hdr(args)
    ps = nth(1, lh)
    body = nth(4, lh)
    npfix = xa_fp_shadow_syms(ps, pfix)
    return xa_fp_scan_loop(xa_push_exprs_with(npfix, rem, body), curfn, mset, mod, tbl)

# Precomputes `(fn params body mset)` records for functions mentioning any candidate in `raw0`, reusing `mres-tbl`.
def xa_fp_prepare_defuns_with(names, funs, raw0, mres_tbl, acc):
    if (names is None):
        return reverse(acc)
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        body = nth(3, frec)
        if ((body is None) or (xa_o2_body_mentions_tbl_loop(body, raw0) is None)):
            return xa_fp_prepare_defuns_with(tail(names), funs, raw0, mres_tbl, acc)
        else:
            params = nth(2, frec)
            mhit = xa_sb_get_val(fn, mres_tbl)
            mset = (nth(2, mhit) if (not (mhit is None)) else nth(2, xa_analyze_fn_body_with(params, body)))
            return xa_fp_prepare_defuns_with(tail(names), funs, raw0, mres_tbl, cons([fn, params, body, mset], acc))

# Scans all prepared function bodies using the current known fixparam table to refine callee parameter flags.
def xa_fp_scan_defuns(defs, known, mod, tbl):
    if (defs is None):
        return tbl
    else:
        rec = head(defs)
        fn = head(rec)
        params = nth(1, rec)
        body = nth(2, rec)
        mset = nth(3, rec)
        pfix0 = xa_fp_seed_pfix(params, xa_sb_get_val(fn, known), None)
        stk0 = xa_push_exprs_with(pfix0, None, body)
        return xa_fp_scan_defuns(tail(defs), known, mod, xa_fp_scan_loop(stk0, fn, mset, mod, tbl))

# Extracts proven fixparam flag lists for non-escaped functions that were called at least once.
def xa_fp_finalize(names, rawtbl, out):
    if (names is None):
        return out
    else:
        fn = head(names)
        ent = xa_sb_get_val(fn, rawtbl)
        if (ent is None):
            return xa_fp_finalize(tail(names), rawtbl, out)
        elif (al_equal(head(ent), 1) and al_equal(nth(1, ent), 0)):
            return xa_fp_finalize(tail(names), rawtbl, xa_sb_put(fn, nth(2, ent), out))
        else:
            return xa_fp_finalize(tail(names), rawtbl, out)

# Executes one full fixparam analysis sweep over all functions and top-level forms and finalizes proven flags.
def xa_fp_run_pass(names, defs, tops, known, mod, raw0):
    r1 = xa_fp_scan_defuns(defs, known, mod, raw0)
    r2 = (
        r1
        if ((tops is None) or (xa_o2_body_mentions_tbl_loop(tops, r1) is None))
        else xa_fp_scan_loop(xa_push_exprs_with(None, None, tops), "", None, mod, r1)
    )
    return xa_fp_finalize(names, r2, None)

# Up-to-3-pass inter-procedural fixnum-parameter inference reusing precomputed `mres-tbl` entries.
def xa_infer_fixparams_with(mod, mres_tbl):
    exps = xa_cmod_xcmexports(mod)
    hasexps = al_bool((al_bool((exps is None)) is None))
    expset = xa_fp_build_exp_set(exps, None)
    names = xa_cmod_xcmfunord(mod)
    raw0 = xa_fp_seed_locals(names, mod, hasexps, expset, None)
    if (raw0 is None):
        return mod
    else:
        tops = xa_cmod_xcmtops(mod)
        defs = xa_fp_prepare_defuns_with(names, xa_cmod_xcmfuns(mod), raw0, mres_tbl, None)
        fix1 = xa_fp_run_pass(names, defs, tops, None, mod, raw0)
        fix2 = (None if (fix1 is None) else xa_fp_run_pass(names, defs, tops, fix1, mod, raw0))
        fix3 = (fix2 if al_equal(fix1, fix2) else xa_fp_run_pass(names, defs, tops, fix2, mod, raw0))
        v = tail(tail(tail(mod)))
        return xa_cmod_with_v(mod, map_put(v, 17, fix3))

# Up-to-3-pass inter-procedural fixnum-parameter inference populating `xcmfixparams` (slot 17) to skip
# fixnum tag checks.
def xa_infer_fixparams(mod):
    return xa_infer_fixparams_with(mod, None)

