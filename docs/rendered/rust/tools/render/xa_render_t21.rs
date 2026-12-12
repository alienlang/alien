// [Alien pure view (rust) | 31 fns, 0 structs | 0 effectful]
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

/// True for any `&`-prefixed borrow head (built-in or user type), excluding `&rest` and `&open`.
pub fn xar_t21_bor_head_p(s: String) -> bool {
    (
        stringp(s) &&
        ((s.len() > 1) && ((al_at(s, 0) == 38) && ((!(s == "&rest")) && (!(s == "&open")))))
    )
}

/// True when a raw Alien type expression is a read-only borrow type (`&i64-vec`, `(&vec T)`, `&Buf`, ...).
pub fn xar_t21_bor_type_p(ty: Val) -> bool {
    if (symbolp(ty) && (!ty.is_none())) {
        xar_t21_bor_head_p(string_downcase(ty.to_string()))
    } else if (pairp(ty) && symbolp(head(ty)) && (!head(ty).is_none())) {
        xar_t21_bor_head_p(string_downcase(head(ty).to_string()))
    } else {
        None
    }
}

/// Lowercased base head name of a borrow type with its leading `&` removed (`(&vec i64)` -> `"vec"`).
pub fn xar_t21_bor_base_head(ty: Val) -> String {
    let s = string_downcase((if pairp(ty) { head(ty) } else { ty }).to_string());
    if al_truthy(&(xar_t21_bor_head_p(s))) {
        (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        s
    }
}

/// Strip the leading `&` from a borrow type while preserving original symbol casing (`&Buf` -> `Buf`).
pub fn xar_t21_bor_erase(ty: Val) -> Val {
    if (symbolp(ty) &&
        (!ty.is_none()) &&
        al_truthy(&(xar_t21_bor_head_p(string_downcase(ty.to_string()))))) {
        let s = ty.to_string();
        string_to_symbol((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (pairp(ty) &&
        symbolp(head(ty)) &&
        (!head(ty).is_none()) &&
        al_truthy(&(xar_t21_bor_head_p(string_downcase(head(ty).to_string()))))) {
        let s = head(ty).to_string();
        cons(
            string_to_symbol((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
            tail(ty)
        )
    } else {
        ty
    }
}

/// Wrap a Python borrowed sequence type with `Annotated[..., N]` when a vector length annotation is present.
// local
fn xar_t21_py_sized(base: String, vlen: i64, slen: String) -> String {
    if (slen.len() > 0) {
        xar_t12_sym_len_str(base, "", "", slen, "py", true)
    } else if (vlen >= 0) {
        concat("Annotated[", base, ", ", vlen.to_string(), "]")
    } else {
        base
    }
}

/// Render a borrowed parameter type in Python (`Sequence[T]`, `Mapping[K, V]`, `Strbuf`, record/newtype).
// local
fn xar_t21_bor_view_py(ety: Val, head_2: String, kw: Val, env: Val, stbl: Val) -> String {
    let stbl_sub = xar_stbl_rust_dyn(stbl, "py");
    if (head_2 == "vec") {
        if pairp(ety) {
            let args = xar_strip_eff_type_args(tail(ety), "vec", stbl, xar_env_to_mod_ctx(env));
            let elem = (if pairp(args) { xar_render_type_in(head(args), "py", kw, env, stbl_sub) } else { "Any" });
            let vlen = xar_vec_tail_len(args);
            let slen = xar_t12_len_ident(xar_t12_vec_tail_len_sym(args, stbl, xar_eff_tpset(None, stbl)), kw);
            xar_t21_py_sized(concat("Sequence[", elem, "]"), vlen, slen)
        } else {
            "Sequence[Any]"
        }
    } else if (head_2 == "map") {
        if pairp(ety) {
            let args = xar_strip_eff_type_args(tail(ety), "map", stbl, xar_env_to_mod_ctx(env));
            let kt = (if pairp(args) { xar_render_type_in(head(args), "py", kw, env, stbl_sub) } else { "Any" });
            let vt = if (pairp(args) && pairp(tail(args))) {
                xar_render_type_in(head(tail(args)), "py", kw, env, stbl_sub)
            } else {
                "Any"
            };
            concat("Mapping[", kt, ", ", vt, "]")
        } else {
            "Mapping[Any, Any]"
        }
    } else if ((head_2 == "i64-vec") ||
        (head_2 == "i32-vec") ||
        (head_2 == "u8-vec") ||
        (head_2 == "f64-vec") ||
        (head_2 == "f32-vec")) {
        let base = if ((head_2 == "f64-vec") || (head_2 == "f32-vec")) {
            "Sequence[float]"
        } else {
            "Sequence[int]"
        };
        let args = (if pairp(ety) { tail(ety) } else { None });
        let vlen = (if pairp(ety) { xar_prim_vec_len(args) } else { -1 });
        let slen = if pairp(ety) {
            xar_t12_len_ident(xar_t12_prim_vec_len_sym(args, stbl, xar_eff_tpset(None, stbl)), kw)
        } else {
            ""
        };
        xar_t21_py_sized(base, vlen, slen)
    } else {
        xar_render_type_in(ety, "py", kw, env, stbl)
    }
}

/// Append an optional length comment to a TypeScript borrowed packed-vector view.
// local
fn xar_t21_ts_sized(base: String, ety: Val, kw: Val, stbl: Val) -> String {
    if (!pairp(ety)) {
        base
    } else {
        let args = tail(ety);
        let vlen = xar_prim_vec_len(args);
        let slen = xar_t12_len_ident(xar_t12_prim_vec_len_sym(args, stbl, xar_eff_tpset(None, stbl)), kw);
        if (slen.len() > 0) {
            xar_t12_sym_len_str(base, "", "", slen, "ts", true)
        } else if (vlen >= 0) {
            concat(base, xar_len_cmt(vlen))
        } else {
            base
        }
    }
}

/// Render a borrowed parameter type in TypeScript (`readonly T[]`, `ReadonlyMap<K, V>`, `Readonly<...>`).
// local
fn xar_t21_bor_view_ts(ety: Val, head_2: String, kw: Val, env: Val, stbl: Val) -> String {
    if ((head_2 == "vec") || (head_2 == "map")) {
        xar_render_type_in(ety, "ts", kw, env, stbl)
    } else if (head_2 == "i64-vec") {
        xar_t21_ts_sized("readonly bigint[]", ety, kw, stbl)
    } else if (head_2 == "u8-vec") {
        xar_t21_ts_sized("Readonly<Uint8Array>", ety, kw, stbl)
    } else if (head_2 == "i32-vec") {
        xar_t21_ts_sized("Readonly<Int32Array>", ety, kw, stbl)
    } else if (head_2 == "f64-vec") {
        xar_t21_ts_sized("Readonly<Float64Array>", ety, kw, stbl)
    } else if (head_2 == "f32-vec") {
        xar_t21_ts_sized("Readonly<Float32Array>", ety, kw, stbl)
    } else if (head_2 == "record") {
        let r = xar_render_type_in(ety, "ts", kw, env, stbl);
        if ((r.len() >= 12) &&
            ((&r[0..12] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "ReadonlyMap<")) {
            r
        } else {
            concat("Readonly<", r, ">")
        }
    } else {
        concat("Readonly<", xar_render_type_in(ety, "ts", kw, env, stbl), ">")
    }
}

/// Render a borrowed parameter type in Rust (`&[T]`, `&HashMap<K, V>`, `&HashMap<Val, Val>`, `&Strbuf`, `&Buf`).
// local
fn xar_t21_bor_view_rust(ety: Val, head_2: String, kw: Val, env: Val, stbl: Val) -> String {
    let stbl_sub = xar_stbl_rust_dyn(stbl, "rust");
    if (head_2 == "vec") {
        if pairp(ety) {
            let args = xar_strip_eff_type_args(tail(ety), "vec", stbl, xar_env_to_mod_ctx(env));
            let elem = (if pairp(args) { xar_render_type_in(head(args), "rust", kw, env, stbl_sub) } else { "Val" });
            concat("&[", elem, "]")
        } else {
            "&[Val]"
        }
    } else if (head_2 == "i64-vec") {
        "&[i64]"
    } else if (head_2 == "u8-vec") {
        "&[u8]"
    } else if (head_2 == "i32-vec") {
        "&[i32]"
    } else if (head_2 == "f64-vec") {
        "&[f64]"
    } else if (head_2 == "f32-vec") {
        "&[f32]"
    } else {
        concat("&", xar_render_type_in(ety, "rust", kw, env, stbl))
    }
}

/// Render a parameter type for shared targets (`py`, `js`, `ts`, `rust`), applying idiomatic borrow views for `&T`.
pub fn xar_t21_bor_view(ty: Val, lang: String, kw: Val, env: Val, stbl: Val) -> String {
    if (!al_truthy(&(xar_t21_bor_type_p(ty)))) {
        xar_render_type_in(ty, lang, kw, env, stbl)
    } else {
        let ety = xar_t21_bor_erase(ty);
        let head_2 = xar_t21_bor_base_head(ty);
        if (lang == "py") {
            xar_t21_bor_view_py(ety, head_2, kw, env, stbl)
        } else if (lang == "ts") {
            xar_t21_bor_view_ts(ety, head_2, kw, env, stbl)
        } else if (lang == "rust") {
            xar_t21_bor_view_rust(ety, head_2, kw, env, stbl)
        } else {
            xar_render_type_in(ety, lang, kw, env, stbl)
        }
    }
}

/// Index of the first ` /* ` comment outside every `<...>` and `(...)` of rendered C++ type `b` (the trailing record
/// or length note that must follow the `&`), or -1. Element comments such as `std::vector<AlMap /* record */>` stay put.
// local
fn xar_t21_cpp_top_cmt(b: String, i: i64, depth: i64) -> i64 {
    if (al_wrap((i + 1)) >= b.len()) {
        -1
    } else if ((al_at(b, i) == 47) && (al_at(b, al_wrap((i + 1))) == 42)) {
        if (depth == 0) {
            if ((i > 0) && (al_at(b, al_wrap((i - 1))) == 32)) {
                al_wrap((i - 1))
            } else {
                i
            }
        } else {
            let e = string_find(b, "*/", al_wrap((i + 2)));
            if (e < 0) {
                -1
            } else {
                xar_t21_cpp_top_cmt(b, al_wrap((e + 2)), depth)
            }
        }
    } else if ((al_at(b, i) == 60) || (al_at(b, i) == 40)) {
        xar_t21_cpp_top_cmt(b, al_wrap((i + 1)), al_wrap((depth + 1)))
    } else if (((al_at(b, i) == 62) && (!((i > 0) && (al_at(b, al_wrap((i - 1))) == 45)))) ||
        (al_at(b, i) == 41)) {
        xar_t21_cpp_top_cmt(b, al_wrap((i + 1)), al_wrap((depth - 1)))
    } else {
        xar_t21_cpp_top_cmt(b, al_wrap((i + 1)), depth)
    }
}

/// Render a borrowed C++20 parameter type as `const T&`, keeping a trailing top-level block comment outside `&`.
pub fn xar_t21_bor_view_cpp(ty: Val, kw: Val, env: Val, stbl: Val) -> String {
    let b = xar_cpp_render_type(xar_t21_bor_erase(ty), kw, env, stbl);
    let cpos = xar_t21_cpp_top_cmt(b, 0, 0);
    if (cpos >= 0) {
        concat("const ", (&b[0..cpos] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "&", (&b[cpos..b.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        concat("const ", b, "&")
    }
}

/// Emit Python `from collections.abc import ...` line when rendered output uses `Sequence[` or `Mapping[`.
pub fn xar_t21_py_bor_imports(body: String) -> String {
    let has_seq = xar_str_contains_p(body, "Sequence[");
    let has_map = xar_str_contains_p(body, "Mapping[");
    if (al_truthy(&(has_seq)) && al_truthy(&(has_map))) {
        "from collections.abc import Mapping, Sequence\n"
    } else if al_truthy(&(has_seq)) {
        "from collections.abc import Sequence\n"
    } else if al_truthy(&(has_map)) {
        "from collections.abc import Mapping\n"
    } else {
        ""
    }
}

/// Collect `"name: &type"` labels for every borrowed parameter of a `def` parameter list.
// local
fn xar_t21_bor_param_notes(params: Val, pnames: Val, acc: Val) -> Val {
    if ((!pairp(params)) || (!pairp(pnames))) {
        reverse(acc)
    } else if (symbolp(head(params)) && (string_downcase(head(params).to_string()) == "&rest")) {
        xar_t21_bor_param_notes(tail(params), pnames, acc)
    } else {
        let (_sym, has_ty, ty, _hp, _pr) = xar_split_typed_param(head(params));
        xar_t21_bor_param_notes(tail(params), tail(pnames), if (al_truthy(&(has_ty)) && al_truthy(&(xar_t21_bor_type_p(ty)))) {
            cons(concat(head(pnames), ": ", format_sexp(ty)), acc)
        } else {
            acc
        })
    }
}

/// Build one comment line naming borrowed parameters for Go (`// &borrow: ...`) or Erlang (`% &borrow: ...`), or `""`.
pub fn xar_t21_bor_comment(params: Val, pnames: Val, pfx: String) -> String {
    let notes = xar_t21_bor_param_notes(params, pnames, None);
    if notes.is_none() {
        ""
    } else {
        concat(pfx, xar_sanitize_comment(string_join(notes, ", "), None), "\n")
    }
}

/// Build the per-parameter boolean list indicating which parameter positions of a `def` are `&` borrows.
// local
fn xar_t21_param_bor_flags(ps: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        reverse(acc)
    } else if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        xar_t21_param_bor_flags(tail(ps), acc)
    } else {
        let (_sym, has_ty, ty, _hp, _pr) = xar_split_typed_param(head(ps));
        xar_t21_param_bor_flags(tail(ps), cons((if al_truthy(&(has_ty)) { xar_t21_bor_type_p(ty) } else { None }), acc))
    }
}

/// True when any entry in boolean list `xs` is non-nil.
// local
fn xar_t21_any_true_p(xs: Val) -> bool {
    if xs.is_none() {
        None
    } else if al_truthy(&(head(xs))) {
        true
    } else {
        xar_t21_any_true_p(tail(xs))
    }
}

/// Prescan all top-level and module definitions to record `__borfn_<key>` borrow-slot flags in `stbl`.
pub fn xar_t21_prescan_borfns(forms: Val, stbl: Val, mod_pfx: Val) -> Val {
    if (!pairp(forms)) {
        stbl
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_t21_prescan_borfns(rem, stbl, mod_pfx)
        } else {
            let hn = string_downcase(head(f).to_string());
            let flen = xar_proper_list_len(f);
            if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                xar_t21_prescan_borfns(rem, xar_t21_prescan_borfns(tail(tail(f)), stbl, string_downcase(head(tail(f)).to_string())), mod_pfx)
            } else if ((flen >= 3) &&
                ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                al_truthy(&(xar_fn_hdr_p(head(tail(f))))) &&
                pairp(head(tail(tail(f))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let flags = xar_t21_param_bor_flags(head(tail(tail(f))), None);
                let low = string_downcase(fraw);
                let key = (if mod_pfx.is_none() { low } else { concat(mod_pfx, "/", low) });
                xar_t21_prescan_borfns(rem, if al_truthy(&(xar_t21_any_true_p(flags))) {
                    map_put(stbl, concat("__borfn_", key), flags)
                } else {
                    stbl
                }, mod_pfx)
            } else {
                xar_t21_prescan_borfns(rem, stbl, mod_pfx)
            }
        }
    }
}

/// Resolve the `__borfn_<key>` borrow-slot list for callee `raw` in `env`/`stbl`, or `nil` if none or locally shadowed.
pub fn xar_t21_rust_bor_slots(raw: String, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() ||
        (!stringp(raw)) ||
        ((!env.is_none()) &&
            al_truthy(&({
                let u = xar_env_used(env);
                ((!u.is_none()) && u.contains_key(concat("__xar_loc_", raw)))
            })))) {
        None
    } else {
        let low = string_downcase(raw);
        let sl = xar_last_slash_loop(low, 0, low.len(), -1);
        if (sl > 0) {
            let pfx = (&low[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&low[al_wrap((sl + 1))..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let al = (if env.is_none() { None } else { xar_env_aliases(env) });
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            al_or(stbl.get(concat("__borfn_", tm, "/", mem)), || stbl.get(concat("__borfn_", low)))
        } else {
            let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
            let hcm = (if cm.is_none() { None } else { stbl.get(concat("__borfn_", cm, "/", low)) });
            if (!hcm.is_none()) {
                hcm
            } else {
                let uq = (if env.is_none() { None } else { xar_env_unqual(env) });
                let tm = (if uq.is_none() { None } else { uq.get(low) });
                let huq = (if tm.is_none() { None } else { stbl.get(concat("__borfn_", tm, "/", low)) });
                if (!huq.is_none()) {
                    huq
                } else {
                    stbl.get(concat("__borfn_", low))
                }
            }
        }
    }
}

/// Build the initial `__cur_bor_vars` map (`low-name -> base-head`) from a Rust function's parameters.
// local
fn xar_t21_bor_vars_loop(ps: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        acc
    } else if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        xar_t21_bor_vars_loop(tail(ps), acc)
    } else {
        let (sym_2, has_ty, ty, _hp, _pr) = xar_split_typed_param(head(ps));
        let nm = string_downcase(sym_2.to_string());
        xar_t21_bor_vars_loop(tail(ps), if (al_truthy(&(has_ty)) && al_truthy(&(xar_t21_bor_type_p(ty)))) {
            map_put(acc, nm, xar_t21_bor_base_head(ty))
        } else {
            acc
        })
    }
}

/// Attach `__cur_bor_vars` to `stbl` for a Rust function body (clearing any enclosing borrow-var map).
pub fn xar_t21_rust_bor_vars(params: Val, stbl: Val) -> Val {
    let bm = xar_t21_bor_vars_loop(params, HashMap::new());
    map_put((if stbl.is_none() { HashMap::new() } else { stbl }), "__cur_bor_vars", bm)
}

/// Update `__cur_bor_vars` across a Rust `let` or `par-let` binding list (propagating borrow aliases, clearing shadows).
// local
fn xar_t21_bor_let_loop(bnds: Val, outer_bm: Val, acc: Val) -> Val {
    if (!pairp(bnds)) {
        acc
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
        let nm = string_downcase(sym_2.to_string());
        let rtag = if (symbolp(rhs) && (!rhs.is_none())) {
            outer_bm.get(string_downcase(rhs.to_string()))
        } else {
            None
        };
        xar_t21_bor_let_loop(tail(bnds), outer_bm, (if stringp(rtag) { map_put(acc, nm, rtag) } else { map_del(acc, nm) }))
    }
}

/// Update `__cur_bor_vars` sequentially across a Rust `let*` binding list.
// local
fn xar_t21_bor_letstar_loop(bnds: Val, bm: Val) -> Val {
    if (!pairp(bnds)) {
        bm
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
        let nm = string_downcase(sym_2.to_string());
        let rtag = if (symbolp(rhs) && (!rhs.is_none())) {
            bm.get(string_downcase(rhs.to_string()))
        } else {
            None
        };
        xar_t21_bor_letstar_loop(tail(bnds), (if stringp(rtag) { map_put(bm, nm, rtag) } else { map_del(bm, nm) }))
    }
}

/// Propagate or shadow `__cur_bor_vars` in `stbl` for Rust `let` / `par-let` / `let*` scopes.
pub fn xar_t21_rust_bor_let_vars(stbl: Val, bnds: Val, is_star: bool) -> Val {
    if (stbl.is_none() || (!stbl.contains_key("__cur_bor_vars"))) {
        stbl
    } else {
        let bm = stbl.get("__cur_bor_vars");
        if (bm.is_none() || (bm.len() == 0)) {
            stbl
        } else {
            map_put(stbl, "__cur_bor_vars", if al_truthy(&(is_star)) {
                xar_t21_bor_letstar_loop(bnds, bm)
            } else {
                xar_t21_bor_let_loop(bnds, bm, bm)
            })
        }
    }
}

/// Clear shadowed parameter names from `__cur_bor_vars` inside a Rust `lambda` or `mv-let`.
// local
fn xar_t21_bor_del_params(ps: Val, bm: Val) -> Val {
    if (!pairp(ps)) {
        bm
    } else if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        xar_t21_bor_del_params(tail(ps), bm)
    } else {
        let (sym_2, _ht, _ty) = xar_split_typed_item(head(ps));
        xar_t21_bor_del_params(tail(ps), map_del(bm, string_downcase(sym_2.to_string())))
    }
}

/// Remove shadowed binder names from `__cur_bor_vars` in `stbl`.
pub fn xar_t21_rust_bor_shadow(stbl: Val, ps: Val) -> Val {
    if (stbl.is_none() || (!stbl.contains_key("__cur_bor_vars"))) {
        stbl
    } else {
        let bm = stbl.get("__cur_bor_vars");
        if (bm.is_none() || (bm.len() == 0)) {
            stbl
        } else {
            map_put(stbl, "__cur_bor_vars", xar_t21_bor_del_params(ps, bm))
        }
    }
}

/// Collect binder variable symbols from a list of match sub-patterns.
// local
fn xar_t21_pat_binders_list(ps: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        acc
    } else {
        xar_t21_pat_binders_list(tail(ps), xar_t21_pat_binders(head(ps), acc))
    }
}

/// Collect binder variable symbols from `(record ...)` pattern fields (supporting `:k`, `(:k)`, `(:k pat)`, and `:opt`).
// local
fn xar_t21_pat_rec_binders(fs: Val, acc: Val) -> Val {
    if (!pairp(fs)) {
        acc
    } else {
        let f = head(fs);
        xar_t21_pat_rec_binders(tail(fs), (if al_eq(f, sym("&open")) { acc } else { (if (symbolp(f) && (f.to_string().len() > 1) && (al_at(f.to_string(), 0) == 58)) { cons(
            string_to_symbol((&f.to_string()[1..f.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
            acc
        ) } else { (if pairp(f) { {
            let n = xar_proper_list_len(f);
            let k = head(f);
            let ks = (if symbolp(k) { k.to_string() } else { "" });
            let opt = (pairp(tail(f)) && al_eq(head(tail(f)), sym(":opt")));
            if ((n == 1) && (ks.len() > 1) && (al_at(ks, 0) == 58)) {
                cons(
                    string_to_symbol((&ks[1..ks.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                    acc
                )
            } else if (al_truthy(&(opt)) && pairp(tail(tail(f)))) {
                xar_t21_pat_binders(nth(2, f), acc)
            } else if ((!al_truthy(&(opt))) && pairp(tail(f))) {
                xar_t21_pat_binders(head(tail(f)), acc)
            } else {
                acc
            }
        } } else { acc }) }) }))
    }
}

/// Collect all binder variable symbols introduced by a `match`/`recv-match` pattern so shadowed Rust borrows are cleared.
pub fn xar_t21_pat_binders(pat: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        let s = pat.to_string();
        if ((s == "_") ||
            (s == "else") ||
            (s == "nil") ||
            (s == "t") ||
            ((s.len() > 0) && (al_at(s, 0) == 58))) {
            acc
        } else {
            cons(pat, acc)
        }
    } else if (pairp(pat) && symbolp(head(pat))) {
        let hn = string_downcase(head(pat).to_string());
        let args = tail(pat);
        if ((hn == "quote") || (hn == "quasiquote")) {
            acc
        } else if (hn == ":") {
            if pairp(args) {
                xar_t21_pat_binders(head(args), acc)
            } else {
                acc
            }
        } else if (hn == "record") {
            xar_t21_pat_rec_binders(args, acc)
        } else {
            xar_t21_pat_binders_list(args, acc)
        }
    } else if pairp(pat) {
        xar_t21_pat_binders_list(pat, acc)
    } else {
        acc
    }
}

/// True when raw expression `arg` is a borrowed variable in the current Rust function (`__cur_bor_vars`).
pub fn xar_t21_rust_is_bor_var_p(arg: Val, stbl: Val) -> bool {
    if symbolp(arg) {
        if (!arg.is_none()) {
            if (!stbl.is_none()) {
                {
                    let bm = stbl.get("__cur_bor_vars");
                    ((!bm.is_none()) && stringp(bm.get(string_downcase(arg.to_string()))))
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

/// Wrap Rust call arguments in `&arg` for `&` borrow slots, leaving re-lent borrowed variables bare.
pub fn xar_t21_rust_bor_call_args(raw_args: Val, vals: Val, slots: Val, stbl: Val, acc: Val) -> Val {
    if vals.is_none() {
        reverse(acc)
    } else {
        let raw = (if pairp(raw_args) { head(raw_args) } else { None });
        let v = head(vals);
        let is_bor = (if pairp(slots) { head(slots) } else { None });
        let nv = if (al_truthy(&(is_bor)) && (!(al_truthy(&(xar_t21_rust_is_bor_var_p(raw, stbl)))))) {
            concat("&", xar_wrap_recv(v))
        } else {
            v
        };
        xar_t21_rust_bor_call_args((if pairp(raw_args) { tail(raw_args) } else { None }), tail(vals), (if pairp(slots) { tail(slots) } else { None }), stbl, cons(nv, acc))
    }
}

