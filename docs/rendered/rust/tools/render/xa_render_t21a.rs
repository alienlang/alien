// [Alien pure view (rust) | 30 fns, 0 structs | 0 effectful]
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

/// True when `f` is a well-formed `(newtype Hdr Base [field])` declaration.
pub fn xar_t21a_newtype_form_p(f: Val) -> bool {
    if pairp(f) {
        if symbolp(head(f)) {
            if (head(f).to_string() == "newtype") {
                (if (xar_proper_list_len(f) >= 3) { xar_core_m_type_hdr_p(head(tail(f))) } else { None })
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

/// Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`).
pub fn xar_t21a_field_name(f: Val) -> String {
    if ((xar_proper_list_len(f) >= 4) && symbolp(nth(3, f)) && (!((nth(3, f)).is_none()))) {
        string_downcase((nth(3, f)).to_string())
    } else {
        "val"
    }
}

/// Unwrap a refinement `(Base x pred ...)` and detect `!`-prefixed affine bases, returning `(values base-clean is-affine)`.
pub fn xar_t21a_unwrap_base(base: Val, stbl: Val, mod_ctx: Val) -> Val {
    let b1 = if al_truthy(&(xar_t12_refine_p(base, stbl, mod_ctx))) {
        xar_t12_refine_base(base)
    } else {
        base
    };
    let is_aff = (if (symbolp(b1) && (!b1.is_none())) { {
        let s = b1.to_string();
        ((s.len() > 1) && (al_at(s, 0) == 33))
    } } else { (if (pairp(b1) && symbolp(head(b1)) && (!head(b1).is_none())) { {
        let s = head(b1).to_string();
        ((s.len() > 1) && (al_at(s, 0) == 33))
    } } else { None }) });
    (b1, is_aff)
}

/// Prescan a `(newtype Hdr Base [field])` declaration into `stbl` with its type header and generated helper keys.
pub fn xar_t21a_prescan_newtype(f: Val, stbl: Val, cases: Val, mod_pfx: Val) -> Val {
    let (_nsym, nraw, tps) = xar_split_type_hdr(head(tail(f)));
    let nlow = string_downcase(nraw);
    let pbase = xar_pascal_base_for(nraw, cases);
    let field = xar_t21a_field_name(f);
    let base = nth(2, f);
    let key = (if mod_pfx.is_none() { nlow } else { concat(mod_pfx, "/", nlow) });
    let mk_key = (if mod_pfx.is_none() { concat("make-", nlow) } else { concat(mod_pfx, "/make-", nlow) });
    let acc_key = concat(key, "-", field);
    let upd_key = concat(key, "-with-", field);
    let pred_key = concat(key, "-p");
    let rec = vec![nraw, tps, base, field];
    let st00 = map_put(map_put(map_put(map_put(stbl, "__has_newtype", true), concat("__type_", key), true), concat("__is_newtype_", key), rec), concat("__pascal_", key), pbase);
    let st0 = map_put(map_put(map_put(map_put(map_put(st00, concat((if mod_pfx.is_none() { "__top_type_" } else { "__mod_type_" }), key), true), concat("__nt_make_", mk_key), key), concat("__nt_acc_", acc_key), key), concat("__nt_with_", upd_key), key), concat("__nt_pred_", pred_key), key);
    let st1 = if tps.is_none() {
        st0
    } else {
        xar_add_tparams_map(tps, map_put(st0, concat("__type_tparams_", key), tps))
    };
    let st2 = xar_mod_put_def(
        xar_mod_put_def(
            xar_mod_put_def(
                xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, nlow), mod_pfx, concat("make-", nlow)),
                mod_pfx,
                concat(nlow, "-p")
            ),
            mod_pfx,
            concat(nlow, "-", field)
        ),
        mod_pfx,
        concat(nlow, "-with-", field)
    );
    st2
}

/// Register newtype helper names in the compact-mode top-level shadow set so they are never renamed.
pub fn xar_t21a_compact_add_topfns(f: Val, acc: Val) -> Val {
    let (_nsym, nraw, _tps) = xar_split_type_hdr(head(tail(f)));
    if (nraw.len() == 0) {
        acc
    } else {
        let sn = string_downcase(nraw);
        let fn_ = xar_t21a_field_name(f);
        map_put(map_put(map_put(map_put(acc, concat("make-", sn), true), concat(sn, "-p"), true), concat(sn, "-", fn_), true), concat(sn, "-with-", fn_), true)
    }
}

/// Look up canonical key `k` across `__nt_make_`, `__nt_acc_`, `__nt_with_`, `__nt_pred_` in `stbl`.
// local
fn xar_t21a_lookup_helper_key(k: String, stbl: Val) -> Val {
    if stbl.contains_key(concat("__nt_make_", k)) {
        let nk = stbl.get(concat("__nt_make_", k));
        vec![sym("make"), nk, stbl.get(concat("__is_newtype_", nk))]
    } else if stbl.contains_key(concat("__nt_acc_", k)) {
        let nk = stbl.get(concat("__nt_acc_", k));
        vec![sym("acc"), nk, stbl.get(concat("__is_newtype_", nk))]
    } else if stbl.contains_key(concat("__nt_with_", k)) {
        let nk = stbl.get(concat("__nt_with_", k));
        vec![sym("with"), nk, stbl.get(concat("__is_newtype_", nk))]
    } else if stbl.contains_key(concat("__nt_pred_", k)) {
        let nk = stbl.get(concat("__nt_pred_", k));
        vec![sym("pred"), nk, stbl.get(concat("__is_newtype_", nk))]
    } else {
        None
    }
}

/// Resolve a call head `hn` (qualified, module-local, unqualified import, or top-level) to `#(kind nt-key nt-rec)` or nil.
pub fn xar_t21a_resolve_call(hn: String, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || (!stbl.contains_key("__has_newtype")) || (!stringp(hn))) {
        None
    } else {
        let n = hn.len();
        let sl = if ((hn == "/") || (hn == "fx/") || (hn == "f64/")) {
            -1
        } else {
            xar_last_slash_loop(hn, 0, n, -1)
        };
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&hn[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let meml = string_downcase((&hn[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let al = (if env.is_none() { None } else { xar_env_aliases(env) });
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            xar_t21a_lookup_helper_key(concat(tm, "/", meml), stbl)
        } else {
            let low = string_downcase(hn);
            let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
            let h1 = (if cm.is_none() { None } else { xar_t21a_lookup_helper_key(concat(cm, "/", low), stbl) });
            if (!h1.is_none()) {
                h1
            } else {
                let uq = (if env.is_none() { None } else { xar_env_unqual(env) });
                let tm = (if uq.is_none() { None } else { uq.get(low) });
                let h2 = (if tm.is_none() { None } else { xar_t21a_lookup_helper_key(concat(tm, "/", low), stbl) });
                if (!h2.is_none()) {
                    h2
                } else {
                    xar_t21a_lookup_helper_key(low, stbl)
                }
            }
        }
    }
}

/// True when `hn` is an unshadowed call to a declared newtype helper (`make-<n>`, `<n>-<f>`, `<n>-with-<f>`, `<n>-p`).
pub fn xar_t21a_call_p(hn: String, env: Val, stbl: Val) -> bool {
    (
        (!stbl.is_none()) &&
        (
            stbl.contains_key("__has_newtype") &&
            (xar_env_rmap(env).get(hn).is_none() && (!((xar_t21a_resolve_call(hn, env, stbl)).is_none())))
        )
    )
}

/// True when `hn` is an unshadowed Erlang call to a declared newtype helper.
pub fn xar_t21a_erl_call_p(hn: String, env: Val, stbl: Val) -> bool {
    (
        (!stbl.is_none()) &&
        (
            stbl.contains_key("__has_newtype") &&
            (
                xar_erl_env_rmap(env).get(hn).is_none() &&
                (!((xar_t21a_resolve_erl_call(hn, env, stbl)).is_none()))
            )
        )
    )
}

/// Resolve an Erlang call head `hn` against Erlang's `env` aliases/curmod/unqual to `#(kind nt-key nt-rec)` or nil.
pub fn xar_t21a_resolve_erl_call(hn: String, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || (!stbl.contains_key("__has_newtype")) || (!stringp(hn))) {
        None
    } else {
        let n = hn.len();
        let sl = if ((hn == "/") || (hn == "fx/") || (hn == "f64/")) {
            -1
        } else {
            xar_last_slash_loop(hn, 0, n, -1)
        };
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&hn[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let meml = string_downcase((&hn[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let al = xar_erl_env_aliases(env);
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            xar_t21a_lookup_helper_key(concat(tm, "/", meml), stbl)
        } else {
            let low = string_downcase(hn);
            let cm = xar_erl_env_curmod(env);
            let h1 = (if cm.is_none() { None } else { xar_t21a_lookup_helper_key(concat(cm, "/", low), stbl) });
            if (!h1.is_none()) {
                h1
            } else {
                let uq = xar_erl_env_unqual(env);
                let tm = (if uq.is_none() { None } else { uq.get(low) });
                let h2 = (if tm.is_none() { None } else { xar_t21a_lookup_helper_key(concat(tm, "/", low), stbl) });
                if (!h2.is_none()) {
                    h2
                } else {
                    xar_t21a_lookup_helper_key(low, stbl)
                }
            }
        }
    }
}

/// Classify a clean newtype base type into `'int`, `'bool`, `'float`, `'str`, `'fn`, `'tparam`, or `'heap`.
// local
fn xar_t21a_base_kind(base: Val, tpset: Val, stbl: Val, depth: i64) -> Symbol {
    if (depth > 16) {
        sym("heap")
    } else if (symbolp(base) && (!base.is_none())) {
        let raw = string_downcase(base.to_string());
        let s = if ((raw.len() > 1) && (al_at(raw, 0) == 33)) {
            (&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            raw
        };
        if ((!tpset.is_none()) && tpset.contains_key(s)) {
            sym("tparam")
        } else if ((s == "i64") || (s == "int") || (s == "fixnum")) {
            sym("int")
        } else if ((s == "bool") || (s == "boolean")) {
            sym("bool")
        } else if ((s == "f64") || (s == "float") || (s == "f32") || (s == "num") || (s == "number")) {
            sym("float")
        } else if ((s == "str") || (s == "string") || (s == "sym") || (s == "symbol")) {
            sym("str")
        } else if ((!stbl.is_none()) && stbl.contains_key(concat("__is_newtype_", s))) {
            let nr = stbl.get(concat("__is_newtype_", s));
            xar_t21a_base_kind(al_at(nr, 2), HashMap::new(), stbl, al_wrap((depth + 1)))
        } else if ((!stbl.is_none()) && stbl.contains_key(concat("__type_target_", s))) {
            xar_t21a_base_kind(stbl.get(concat("__type_target_", s)), HashMap::new(), stbl, al_wrap((depth + 1)))
        } else {
            sym("heap")
        }
    } else if (pairp(base) && symbolp(head(base)) && (!head(base).is_none())) {
        let raw = string_downcase(head(base).to_string());
        let s = if ((raw.len() > 1) && (al_at(raw, 0) == 33)) {
            (&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            raw
        };
        if ((s == "fn") || (s == "function")) {
            sym("fn")
        } else if ((!stbl.is_none()) && stbl.contains_key(concat("__is_newtype_", s))) {
            let nr = stbl.get(concat("__is_newtype_", s));
            xar_t21a_base_kind(al_at(nr, 2), HashMap::new(), stbl, al_wrap((depth + 1)))
        } else {
            sym("heap")
        }
    } else {
        sym("heap")
    }
}

/// True when `tvlow` occurs as a free type symbol inside `expr`.
// local
fn xar_t21a_sym_occurs_p(tvlow: String, expr: Val) -> bool {
    if (symbolp(expr) && (!expr.is_none())) {
        (string_downcase(expr.to_string()) == tvlow)
    } else if pairp(expr) {
        al_or(xar_t21a_sym_occurs_p(tvlow, head(expr)), || xar_t21a_sym_occurs_p(tvlow, tail(expr)))
    } else {
        None
    }
}

/// Return the rendered PascalCase type vars of `tparams` that do not appear in `base` (Rust PhantomData slots).
// local
fn xar_t21a_phantom_tvars(vtps: Val, tvars: Val, base: Val, acc: Val) -> Val {
    if (vtps.is_none() || tvars.is_none()) {
        reverse(acc)
    } else {
        xar_t21a_phantom_tvars(tail(vtps), tail(tvars), base, if al_truthy(&(xar_t21a_sym_occurs_p(string_downcase(head(vtps)), base))) {
            acc
        } else {
            cons(head(tvars), acc)
        })
    }
}

/// Build the Rust `#[derive(...)]` attribute line gated by Section 8.2 rules for `base-clean` and `is-affine`.
// local
fn xar_t21a_rust_derive_line(base_clean: Val, is_affine: bool, tpset: Val, stbl: Val) -> String {
    let bk = xar_t21a_base_kind(base_clean, tpset, stbl, 0);
    if al_eq(bk, sym("fn")) {
        ""
    } else if al_truthy(&(is_affine)) {
        "#[derive(Debug)]\n"
    } else if (al_eq(bk, sym("int")) || al_eq(bk, sym("bool"))) {
        "#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]\n"
    } else if al_eq(bk, sym("float")) {
        "#[derive(Clone, Copy, Debug, PartialEq)]\n"
    } else if al_eq(bk, sym("str")) {
        "#[derive(Clone, Debug, PartialEq, Eq, Hash)]\n"
    } else {
        "#[derive(Clone, Debug, PartialEq)]\n"
    }
}

/// Format a Rust `PhantomData<...>` tuple field suffix for unused generic type parameters, or `""` when none.
// local
fn xar_t21a_rust_phantom_field(ptvs: Val) -> String {
    if ptvs.is_none() {
        ""
    } else if tail(ptvs).is_none() {
        concat(", pub std::marker::PhantomData<", head(ptvs), ">")
    } else {
        concat(", pub std::marker::PhantomData<(", string_join(ptvs, ", "), ")>")
    }
}

/// True when a declared newtype has any phantom value type parameters (for Rust constructor calls).
// local
fn xar_t21a_has_phantom_p(nt_rec: Val, stbl: Val, mod_ctx: Val) -> bool {
    let vtps = xar_value_tparams(al_at(nt_rec, 1));
    if vtps.is_none() {
        None
    } else {
        let (bclean, _aff) = xar_t21a_unwrap_base(al_at(nt_rec, 2), stbl, mod_ctx);
        (!((xar_t21a_phantom_tvars(vtps, vtps, bclean, None)).is_none()))
    }
}

/// Render `(newtype Hdr Base [field])` in Python, JavaScript, TypeScript, or Rust.
pub fn xar_t21a_render_pjtr_decl(form: Val, env: Val, stbl: Val, lang: Val) -> String {
    let (_nsym, nraw, tparams) = xar_split_type_hdr(head(tail(form)));
    let (bclean, is_aff) = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env));
    let kw = xar_env_kw(env);
    let cname = xar_lookup_pascal_in(nraw, env, stbl, kw, lang);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang);
    let rhs0 = xar_render_type_in(bclean, lang, kw, env, stbl_tp);
    let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    if (lang == "py") {
        let py_rhs = (if al_eq(xar_t21a_base_kind(bclean, tpset, stbl, 0), sym("tparam")) { "Any" } else { rhs0 });
        concat(cname, " = NewType(\"", cname, "\", ", py_rhs, ")\n\n")
    } else if (lang == "js") {
        let tmpl = (if tvars.is_none() { "" } else { concat("@template ", string_join(tvars, ", "), " ") });
        concat("/** ", tmpl, "@typedef {", xar_sanitize_comment(rhs0, true), "} ", xar_sanitize_comment(cname, true), " */\n\n")
    } else if (lang == "ts") {
        concat("export type ", cname, tgen, " = ", rhs0, " & { readonly __brand: \"", cname, "\" };\n\n")
    } else {
        let drv = xar_t21a_rust_derive_line(bclean, is_aff, tpset, stbl);
        let ptvs = xar_t21a_phantom_tvars(xar_value_tparams(tparams), tvars, bclean, None);
        let ph = xar_t21a_rust_phantom_field(ptvs);
        concat("#[repr(transparent)]\n", drv, "pub struct ", cname, tgen, "(pub ", rhs0, ph, ");\n\n")
    }
}

/// Render `(newtype Hdr Base [field])` in Go (`type UserId int64`, or generic `type Tagged[A any] struct{ Val A }` + constructor).
pub fn xar_t21a_render_go_decl(form: Val, env: Val, stbl: Val) -> String {
    let (_nsym, nraw, tparams) = xar_split_type_hdr(head(tail(form)));
    let (bclean, _aff) = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env));
    let kw = xar_env_kw(env);
    let cname = xar_go_lookup_pascal(nraw, env, stbl, kw);
    let fraw = xar_t21a_field_name(form);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
    let rhs = xar_strip_blk_cmts(xar_go_render_type_tp(bclean, kw, env, stbl_tp, tpset));
    if tvars.is_none() {
        concat("type ", cname, " ", rhs, "\n\n")
    } else {
        let fnm = xar_pascal_ident(fraw, kw);
        let tdecl = concat("[", string_join(
            xar_map_list(
                tvars,
                (|tv| {
                    concat(tv, " any")
                })
            ),
            ", "
        ), "]");
        let targs = concat("[", string_join(tvars, ", "), "]");
        let mk_name = xar_go_sanitize_ident(concat("make-", nraw), kw);
        concat("type ", cname, tdecl, " struct{ ", fnm, " ", rhs, " }\n\n", "func ", mk_name, tdecl, "(v ", rhs, ") ", cname, targs, " {\n", "\treturn ", cname, targs, "{", fnm, ": v}\n}\n\n")
    }
}

/// Render `(newtype Hdr Base [field])` in C++20 (`struct UserId { int64_t val; bool operator==(...) const = default; };`).
pub fn xar_t21a_render_cpp_decl(form: Val, env: Val, stbl: Val) -> String {
    let (_nsym, nraw, tparams) = xar_split_type_hdr(head(tail(form)));
    let (bclean, _aff) = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env));
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let cname = xar_cpp_decl_pascal(nraw, cm, stbl, kw);
    let fraw = xar_t21a_field_name(form);
    let fnm = xar_cpp_sanitize_ident(fraw, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
    let rhs = xar_strip_blk_cmts(xar_cpp_render_type_tp(bclean, kw, env, stbl_tp, tpset));
    let tdecl = if tvars.is_none() {
        ""
    } else {
        concat("template <", string_join(
            xar_map_list(
                tvars,
                (|tv| {
                    concat("typename ", tv)
                })
            ),
            ", "
        ), ">\n")
    };
    let eq_op = if al_eq(xar_t21a_base_kind(bclean, tpset, stbl, 0), sym("fn")) {
        ""
    } else {
        concat(" bool operator==(const ", cname, "&) const = default;")
    };
    concat(tdecl, "struct ", cname, " { ", rhs, " ", fnm, ";", eq_op, " };\n\n")
}

/// Render `(newtype Hdr Base [field])` in Swift (`struct UserId: Hashable { var val: Int64 }`, `Equatable` for floats).
pub fn xar_t21a_render_sw_decl(form: Val, lvl: i64, env: Val, stbl: Val) -> String {
    let (_nsym, nraw, tparams) = xar_split_type_hdr(head(tail(form)));
    let (bclean, _aff) = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env));
    let kw = xar_env_kw(env);
    let pad = xar_sw_indent(lvl);
    let cname = xar_sw_lookup_pascal(nraw, env, stbl, kw);
    let fraw = xar_t21a_field_name(form);
    let fnm = xar_sw_sanitize_ident(fraw, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
    let rhs = xar_strip_blk_cmts(xar_sw_render_type_tp(bclean, kw, env, stbl_tp, tpset));
    let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    let bk = xar_t21a_base_kind(bclean, tpset, stbl, 0);
    let proto = (if (al_eq(bk, sym("fn")) || al_eq(bk, sym("tparam"))) { "" } else { (if al_eq(bk, sym("float")) { ": Equatable" } else { ": Hashable" }) });
    concat(pad, "struct ", cname, tgen, proto, " { var ", fnm, ": ", rhs, " }\n\n")
}

/// Format a Kotlin newtype property name, backtick-quoting `val` (and other Kotlin keywords) per Section 8.2.
// local
fn xar_t21a_kt_field_ident(fraw: String, kw: Val) -> String {
    if ((fraw == "val") || kw.contains_key(fraw)) {
        concat("`", fraw, "`")
    } else {
        xar_kt_sanitize_ident(fraw, kw)
    }
}

/// Render `(newtype Hdr Base [field])` in Kotlin (`@JvmInline value class UserId(val \`val\`: Long)`).
pub fn xar_t21a_render_kt_decl(form: Val, lvl: i64, env: Val, stbl: Val) -> String {
    let (_nsym, nraw, tparams) = xar_split_type_hdr(head(tail(form)));
    let (bclean, _aff) = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env));
    let kw = xar_env_kw(env);
    let pad = xar_kt_indent(lvl);
    let cname = xar_kt_lookup_pascal(nraw, env, stbl, kw);
    let fraw = xar_t21a_field_name(form);
    let fnm = xar_t21a_kt_field_ident(fraw, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
    let rhs = xar_strip_blk_cmts(xar_kt_render_type_tp(bclean, kw, env, stbl_tp, tpset));
    let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    concat(pad, "@JvmInline value class ", cname, tgen, "(val ", fnm, ": ", rhs, ")\n\n")
}

/// Render `(newtype Hdr Base [field])` in Erlang (`-opaque userid() :: integer().`).
pub fn xar_t21a_render_erl_decl(form: Val, env: Val, stbl: Val, doc: Val, annotate: Val, pos_key: Val) -> String {
    let (_nsym, nraw, tparams0) = xar_split_type_hdr(head(tail(form)));
    let (tparams, _evs) = xar_partition_tparams(tparams0);
    let (bclean, _aff) = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env));
    let kw = xar_erl_env_kw(env);
    let cm = xar_erl_env_curmod(env);
    let tatom = xar_erl_flat_fn_name(nraw, cm, kw, stbl);
    let tpset = (if tparams.is_none() { None } else { xar_tparam_strs_to_set(tparams, HashMap::new()) });
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams0);
    let tvars = xar_erl_alias_tparams_vars(tparams, bclean, None);
    let rhs = xar_erl_render_type(bclean, env, stbl_tp, tpset);
    let ann = (if al_truthy(&(annotate)) { xar_erl_annotate_line(form) } else { "" });
    let spos = (if stbl.is_none() { None } else { stbl.get("__erl_safe_pos") });
    let pfx = (if ((!spos.is_none()) && spos.contains_key(pos_key)) { "-opaque " } else { "%% -opaque " });
    concat(ann, doc, pfx, tatom, "(", string_join(tvars, ", "), ") :: ", rhs, ".\n\n")
}

/// Render a base representation predicate check in Python/JS/TS for `(<n>-p v)`.
// local
fn xar_t21a_pjtr_pred(v: String, base_clean: Val, tpset: Val, stbl: Val, lang: String) -> String {
    let bk = xar_t21a_base_kind(base_clean, tpset, stbl, 0);
    if (lang == "py") {
        if al_eq(bk, sym("int")) {
            concat("(isinstance(", v, ", int) and not isinstance(", v, ", bool))")
        } else if al_eq(bk, sym("float")) {
            concat("isinstance(", v, ", float)")
        } else if al_eq(bk, sym("bool")) {
            concat("isinstance(", v, ", bool)")
        } else if al_eq(bk, sym("str")) {
            concat("isinstance(", v, ", str)")
        } else if al_eq(bk, sym("tparam")) {
            "True"
        } else {
            "True"
        }
    } else if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) {
        if al_eq(bk, sym("int")) {
            concat("(typeof ", v, " === \"bigint\")")
        } else if al_eq(bk, sym("float")) {
            concat("(typeof ", v, " === \"number\")")
        } else if al_eq(bk, sym("bool")) {
            concat("(typeof ", v, " === \"boolean\")")
        } else if al_eq(bk, sym("str")) {
            concat("(typeof ", v, " === \"string\")")
        } else {
            "true"
        }
    } else {
        "true"
    }
}

/// Render a newtype helper call (`make-<n>`, `<n>-<field>`, `<n>-with-<field>`, `<n>-p`) in Python, JS, TS, or Rust.
pub fn xar_t21a_pjtr_call(hn: String, args: Val, env: Val, stbl: Val, lang: String) -> String {
    let hit = xar_t21a_resolve_call(hn, env, stbl);
    let kind = al_at(hit, 0);
    let nkey = al_at(hit, 1);
    let rec = al_at(hit, 2);
    let kw = xar_env_kw(env);
    let cname = xar_lookup_pascal_in(nkey, env, stbl, kw, lang);
    let tparams = al_at(rec, 1);
    let tpset = xar_tparam_strs_to_set(xar_value_tparams(tparams), HashMap::new());
    let vals = xar_render_expr_list(args, env, stbl, lang, None);
    let a0 = (if pairp(vals) { head(vals) } else { "" });
    let a1 = (if (pairp(vals) && pairp(tail(vals))) { head(tail(vals)) } else { a0 });
    let (bclean, _aff) = xar_t21a_unwrap_base(al_at(rec, 2), stbl, xar_env_to_mod_ctx(env));
    if (al_eq(kind, sym("make")) || al_eq(kind, sym("with"))) {
        let v = (if al_eq(kind, sym("make")) { a0 } else { a1 });
        if (lang == "py") {
            concat(cname, "(", v, ")")
        } else if (lang == "js") {
            v
        } else if (lang == "ts") {
            let vtps = xar_value_tparams(tparams);
            let targs = if vtps.is_none() {
                ""
            } else {
                concat("<", string_join(
                    xar_map_list(
                        vtps,
                        (|_t| {
                            "any"
                        })
                    ),
                    ", "
                ), ">")
            };
            concat("(", v, " as ", cname, targs, ")")
        } else {
            if al_truthy(&(xar_t21a_has_phantom_p(rec, stbl, xar_env_to_mod_ctx(env)))) {
                concat(cname, "(", v, ", std::marker::PhantomData)")
            } else {
                concat(cname, "(", v, ")")
            }
        }
    } else if al_eq(kind, sym("acc")) {
        if ((lang == "py") || (lang == "js")) {
            a0
        } else if (lang == "ts") {
            let bstr = if al_eq(xar_t21a_base_kind(bclean, tpset, stbl, 0), sym("tparam")) {
                "any"
            } else {
                xar_render_type_in(bclean, "ts", kw, env, stbl)
            };
            concat("(", a0, " as ", bstr, ")")
        } else {
            concat(xar_wrap_recv(a0), ".0")
        }
    } else {
        xar_t21a_pjtr_pred(a0, bclean, tpset, stbl, lang)
    }
}

/// Render a newtype helper call in Go (`UserId(x)` / `int64(u)` for non-generic; `makeTagged(x)` / `u.Val` for generic).
pub fn xar_t21a_go_call(hn: String, args: Val, env: Val, stbl: Val) -> String {
    let hit = xar_t21a_resolve_call(hn, env, stbl);
    let kind = al_at(hit, 0);
    let nkey = al_at(hit, 1);
    let rec = al_at(hit, 2);
    let kw = xar_env_kw(env);
    let cname = xar_go_lookup_pascal(nkey, env, stbl, kw);
    let vtps = xar_value_tparams(al_at(rec, 1));
    let is_gen = (!vtps.is_none());
    let fnm = xar_pascal_ident(al_at(rec, 3), kw);
    let vals = xar_go_render_expr_list(args, env, stbl, None);
    let a0 = (if pairp(vals) { head(vals) } else { "" });
    let a1 = (if (pairp(vals) && pairp(tail(vals))) { head(tail(vals)) } else { a0 });
    let (bclean, _aff) = xar_t21a_unwrap_base(al_at(rec, 2), stbl, xar_env_to_mod_ctx(env));
    if (al_eq(kind, sym("make")) || al_eq(kind, sym("with"))) {
        let raw_a = (if al_eq(kind, sym("make")) { (if pairp(args) { head(args) } else { None }) } else { (if (pairp(args) && pairp(tail(args))) { head(tail(args)) } else { None }) });
        let v0 = (if al_eq(kind, sym("make")) { a0 } else { a1 });
        let v = (if (al_truthy(&(is_gen)) && numberp(raw_a)) { concat("int64(", v0, ")") } else { v0 });
        if al_truthy(&(is_gen)) {
            concat(xar_go_sanitize_ident(concat("make-", al_at(rec, 0)), kw), "(", v, ")")
        } else {
            concat(cname, "(", v, ")")
        }
    } else if al_eq(kind, sym("acc")) {
        if al_truthy(&(is_gen)) {
            concat(xar_go_wrap_recv(a0), ".", fnm)
        } else {
            let bstr = xar_strip_blk_cmts(xar_go_render_type(bclean, kw, env, stbl));
            concat(bstr, "(", a0, ")")
        }
    } else {
        "true"
    }
}

/// Render a newtype helper call in C++20 (`UserId{x}` / `u.val`).
pub fn xar_t21a_cpp_call(hn: String, args: Val, env: Val, stbl: Val) -> String {
    let hit = xar_t21a_resolve_call(hn, env, stbl);
    let kind = al_at(hit, 0);
    let nkey = al_at(hit, 1);
    let rec = al_at(hit, 2);
    let kw = xar_env_kw(env);
    let cname = xar_cpp_lookup_pascal(nkey, env, stbl, kw);
    let fnm = xar_cpp_sanitize_ident(al_at(rec, 3), kw);
    let vals = xar_cpp_render_expr_list(args, env, stbl, None);
    let a0 = (if pairp(vals) { head(vals) } else { "" });
    let a1 = (if (pairp(vals) && pairp(tail(vals))) { head(tail(vals)) } else { a0 });
    if (al_eq(kind, sym("make")) || al_eq(kind, sym("with"))) {
        let v = (if al_eq(kind, sym("make")) { a0 } else { a1 });
        let has_ph = xar_t21a_has_phantom_p(rec, stbl, xar_env_to_mod_ctx(env));
        let targs = if al_truthy(&(has_ph)) {
            concat("<", string_join(
                xar_map_list(
                    xar_value_tparams(al_at(rec, 1)),
                    (|_t| {
                        "AlVal"
                    })
                ),
                ", "
            ), ">")
        } else {
            ""
        };
        concat(cname, targs, "{", v, "}")
    } else if al_eq(kind, sym("acc")) {
        concat(xar_cpp_wrap_recv(a0), ".", fnm)
    } else {
        "true"
    }
}

/// Render a newtype helper call in Swift (`UserId(val: x)` / `u.val`).
pub fn xar_t21a_sw_call(hn: String, args: Val, env: Val, stbl: Val) -> String {
    let hit = xar_t21a_resolve_call(hn, env, stbl);
    let kind = al_at(hit, 0);
    let nkey = al_at(hit, 1);
    let rec = al_at(hit, 2);
    let kw = xar_env_kw(env);
    let cname = xar_sw_lookup_pascal(nkey, env, stbl, kw);
    let fnm = xar_sw_sanitize_ident(al_at(rec, 3), kw);
    let vals = xar_sw_render_expr_list(args, env, stbl, None);
    let a0 = (if pairp(vals) { head(vals) } else { "" });
    let a1 = (if (pairp(vals) && pairp(tail(vals))) { head(tail(vals)) } else { a0 });
    if (al_eq(kind, sym("make")) || al_eq(kind, sym("with"))) {
        let v = (if al_eq(kind, sym("make")) { a0 } else { a1 });
        concat(cname, "(", fnm, ": ", v, ")")
    } else if al_eq(kind, sym("acc")) {
        concat(xar_sw_wrap_recv(a0), ".", fnm)
    } else {
        "true"
    }
}

/// Render a newtype helper call in Kotlin (`UserId(x)` / ``u.`val` ``).
pub fn xar_t21a_kt_call(hn: String, args: Val, env: Val, stbl: Val) -> String {
    let hit = xar_t21a_resolve_call(hn, env, stbl);
    let kind = al_at(hit, 0);
    let nkey = al_at(hit, 1);
    let rec = al_at(hit, 2);
    let kw = xar_env_kw(env);
    let cname = xar_kt_lookup_pascal(nkey, env, stbl, kw);
    let fnm = xar_t21a_kt_field_ident(al_at(rec, 3), kw);
    let vals = xar_kt_render_expr_list(args, env, stbl, None);
    let a0 = (if pairp(vals) { head(vals) } else { "" });
    let a1 = (if (pairp(vals) && pairp(tail(vals))) { head(tail(vals)) } else { a0 });
    if (al_eq(kind, sym("make")) || al_eq(kind, sym("with"))) {
        let v = (if al_eq(kind, sym("make")) { a0 } else { a1 });
        concat(cname, "(", v, ")")
    } else if al_eq(kind, sym("acc")) {
        concat(xar_kt_wrap_recv(a0), ".", fnm)
    } else {
        "true"
    }
}

/// Render a newtype helper call in Erlang (`make`/`acc`/`with` erase to identity, `pred` to base guard).
pub fn xar_t21a_erl_call(hn: String, args: Val, env: Val, stbl: Val) -> Val {
    let hit = xar_t21a_resolve_erl_call(hn, env, stbl);
    let kind = al_at(hit, 0);
    let rec = al_at(hit, 2);
    let tpset = xar_tparam_strs_to_set(xar_value_tparams(al_at(rec, 1)), HashMap::new());
    let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
    let a0 = (if pairp(avals) { head(avals) } else { "nil" });
    let a1 = (if (pairp(avals) && pairp(tail(avals))) { head(tail(avals)) } else { "nil" });
    let (bclean, _aff) = xar_t21a_unwrap_base(al_at(rec, 2), stbl, xar_env_to_mod_ctx(env));
    if (al_eq(kind, sym("make")) || al_eq(kind, sym("acc"))) {
        (a0, u1)
    } else if al_eq(kind, sym("with")) {
        (a1, u1)
    } else {
        let bk = xar_t21a_base_kind(bclean, tpset, stbl, 0);
        ((if al_eq(bk, sym("int")) { concat("is_integer(", a0, ")") } else { (if al_eq(bk, sym("float")) { concat("is_float(", a0, ")") } else { (if al_eq(bk, sym("bool")) { concat("is_boolean(", a0, ")") } else { (if al_eq(bk, sym("str")) { concat("is_list(", a0, ")") } else { "true" }) }) }) }), u1)
    }
}

