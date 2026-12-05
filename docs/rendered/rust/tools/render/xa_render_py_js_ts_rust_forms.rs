// [Alien pure view (rust) | 219 fns, 0 structs | 0 effectful]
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

/// Format paired `(name, optional-type)` lists as `<pfx><name>: <ty|dflt><sfx>` joined by `jsep`.
// local
fn xar_pjtr_m_fmt_fields(fs: Val, ts: Val, dflt: String, pfx: String, sfx: String, jsep: String, acc: XarStrlist) -> String {
    if fs.is_none() {
        if (jsep.len() == 0) {
            bytes_concat(reverse(acc))
        } else {
            string_join(reverse(acc), jsep)
        }
    } else {
        let ty = (if head(ts).is_none() { dflt } else { head(ts) });
        xar_pjtr_m_fmt_fields(tail(fs), tail(ts), dflt, pfx, sfx, jsep, cons(concat(pfx, head(fs), ": ", ty, sfx), acc))
    }
}

/// Emit rendered trait method signatures for Python, JS, TS, or Rust.
// local
fn xar_pjtr_m_trait_methods(ms: Val, tyvar: String, env: Val, stbl_tp: Val, lang: String, kw: Val, acc: XarStrlist) -> String {
    if ms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let d = head(ms);
        let (nm, ps, rt) = xar_trait_method_sig(d, env, stbl_tp, lang, kw);
        let line = (if (al_truthy(&(xar_str_eq2(lang, "py", "rust"))) && al_truthy(&(xar_trait_dflt_of(d, stbl_tp)))) { xar_trait_default_method_code(d, xar_trait_dflt_of(d, stbl_tp), nm, ps, rt, env, stbl_tp, lang, kw) } else { (if (lang == "py") { concat("    def ", nm, "(self", (if (ps.len() == 0) { "" } else { concat(", ", ps) }), ")", (if rt.is_none() { "" } else { concat(" -> ", rt) }), ": ...\n") } else { (if (lang == "js") { concat(" * @property {(", ps, ") => ", (if rt.is_none() { "any" } else { rt }), "} ", nm, "\n") } else { (if (lang == "ts") { concat("  ", nm, "(", ps, "): ", (if rt.is_none() { "unknown" } else { rt }), ";\n") } else { {
            let sized = (if al_truthy(&(xar_trait_method_needs_sized_p(d, tyvar))) { " where Self: Sized" } else { "" });
            concat("    fn ", nm, "(", ps, ") -> ", (if rt.is_none() { "Val" } else { rt }), sized, ";\n")
        } }) }) }) });
        xar_pjtr_m_trait_methods(tail(ms), tyvar, env, stbl_tp, lang, kw, cons(line, acc))
    }
}

/// Emit a rendered expression as a void statement, a `result = ...` contract binding, or a function
/// return expression.
pub fn xar_emit_ret_str(s: Val, mode: Val, lvl: Val, lang: Val) -> Val {
    let pad = xar_lang_indent(lang, lvl);
    let s2 = xar_indent_cont(s, pad);
    if (mode == "void") {
        if (lang == "py") {
            concat(pad, s2, "\n")
        } else {
            concat(pad, s2, ";\n")
        }
    } else if (mode == "result") {
        if (lang == "py") {
            concat(pad, "result = ", s2, "\n")
        } else {
            concat(pad, "let result = ", s2, ";\n")
        }
    } else if (lang == "py") {
        concat(pad, "return ", s2, "\n")
    } else if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) {
        concat(pad, "return ", s2, ";\n")
    } else {
        concat(pad, s2, "\n")
    }
}

/// Emit an empty-body fallback (`return nil` in value modes, `pass` in Python void mode, or empty
/// string in brace languages).
pub fn xar_emit_pass(mode: Val, lvl: Val, lang: Val) -> Val {
    let pad = xar_lang_indent(lang, lvl);
    if (!(mode == "void")) {
        xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
    } else if (lang == "py") {
        concat(pad, "pass\n")
    } else {
        ""
    }
}

/// Unwrap an Alien function type `(fn (P...) R [eff])` (ignoring `!` or `(struct ...)` wrappers) into
/// `(values t param-types ret-type)`, or `(values nil nil nil)` for non-function types.
pub fn xar_unwrap_fn_type(ty: Val) -> Val {
    if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        if ((hn == "struct") && pairp(args) && tail(args).is_none()) {
            xar_unwrap_fn_type(head(args))
        } else if (al_truthy(&(xar_str_eq2(hn, "fn", "function"))) &&
            pairp(args) &&
            al_truthy(&(xar_proper_list_p(head(args)))) &&
            pairp(tail(args)) &&
            (tail(tail(args)).is_none() ||
                (tail(tail(tail(args))).is_none() && al_truthy(&(xar_eff_spec_valid_p(head(tail(tail(args))))))))) {
            (true, head(args), head(tail(args)))
        } else {
            (None, None, None)
        }
    } else {
        (None, None, None)
    }
}

/// Format Rust closure parameters with explicit `: Type` annotations (`p0: T0, p1: T1`).
pub fn xar_fmt_rust_closure_params(ps: Val, ptys: Val, acc: Val) -> Val {
    if ps.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_fmt_rust_closure_params(tail(ps), tail(ptys), cons(concat(head(ps), ": ", head(ptys)), acc))
    }
}

/// Render a Rust `(lambda ...)` bound to a local `(fn (P...) R)` type with explicit closure parameter
/// and concrete return types so omitting `: impl Fn(...)` on `let` still guides `rustc` inference.
pub fn xar_render_rust_typed_lambda(params: Val, rest: Val, fn_ptys: Val, fn_rty: Val, env: Val, stbl: Val) -> Val {
    let (_has_ret, _raw_ret, body) = xar_split_defun_body(rest);
    let (ps, has_rest, env2) = xar_bind_params(params, env, stbl, "rust");
    let kw = xar_env_kw(env);
    let stbl_dyn = xar_stbl_rust_dyn(stbl, "rust");
    let rptys = xar_render_type_list_in(fn_ptys, "rust", kw, env, stbl_dyn, None);
    if ((!al_truthy(&(has_rest))) && (xar_proper_list_len(ps) == xar_proper_list_len(rptys))) {
        let (r_is_fn, _rp, _rr) = xar_unwrap_fn_type(fn_rty);
        let pstr = xar_fmt_rust_closure_params(ps, rptys, None);
        let rstr = if al_truthy(&(r_is_fn)) {
            ""
        } else {
            concat(" -> ", xar_render_type_in(fn_rty, "rust", kw, env, stbl_dyn))
        };
        let b1 = (if body.is_none() { vec![None] } else { body });
        let stbl_b = xar_stbl_lambda_tys(stbl, params, "rust");
        let bstr = xar_render_stmts(b1, "ret", 1, env2, stbl_b, "rust", None);
        concat("(|", pstr, "|", rstr, " {\n", bstr, "})")
    } else {
        xar_render_lambda_expr(params, rest, env, stbl, "rust")
    }
}

/// True when rendered type-parameter name `tv` appears in any trait's bounded-parameter list in `bm`.
pub fn xar_bounds_has_tv_loop(ks: Vec<String>, bm: Val, tv: String) -> bool {
    if ks.is_none() {
        None
    } else if al_truthy(&(xar_str_in_list_p(tv, bm.get(head(ks))))) {
        true
    } else {
        xar_bounds_has_tv_loop(tail(ks), bm, tv)
    }
}

/// True when `rhs` is a bare symbol bound to an enclosing Rust type parameter carrying a trait
/// bound (and therefore `+ Clone`), so aliasing it in `let` clones instead of moving.
pub fn xar_rust_rhs_bounded_var_p(rhs: Val, stbl: Val) -> bool {
    if ((!stbl.is_none()) &&
        stbl.contains_key("__cur_bounds") &&
        symbolp(rhs) &&
        (!rhs.is_none()) &&
        (!(al_eq(rhs, true)))) {
        let aty = xar_infer_arg_ty(rhs, stbl);
        let tpset = xar_eff_tpset(None, stbl);
        let bm = stbl.get("__cur_bounds");
        if symbolp(aty) {
            if (!tpset.is_none()) {
                if (!bm.is_none()) {
                    {
                        let (_isb, nm) = xar_strip_bang(string_downcase(aty.to_string()));
                        let tv = tpset.get(nm);
                        (if (!tv.is_none()) { xar_bounds_has_tv_loop(map_keys(bm), bm, tv) } else { None })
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

/// Render a `let`/`let*`/`par-let` RHS expression, propagating Rust `(fn ...)` binding types onto
/// direct `(lambda ...)` initializers when the local `: impl Fn(...)` annotation is elided, and
/// cloning bare bounded-type-parameter aliases in Rust so the source variable stays usable.
pub fn xar_render_let_rhs(rhs: Val, has_ty: Val, ty: Val, env: Val, stbl: Val, lang: Val) -> Val {
    if (al_truthy(&(has_ty)) &&
        (lang == "rust") &&
        pairp(rhs) &&
        symbolp(head(rhs)) &&
        (head(rhs).to_string() == "lambda") &&
        pairp(tail(rhs))) {
        let (is_fn, ptys, rty) = xar_unwrap_fn_type(ty);
        if al_truthy(&(is_fn)) {
            xar_render_rust_typed_lambda(head(tail(rhs)), tail(tail(rhs)), ptys, rty, env, stbl)
        } else {
            xar_render_expr(rhs, env, stbl, lang)
        }
    } else if ((lang == "rust") && al_truthy(&(xar_rust_rhs_bounded_var_p(rhs, stbl)))) {
        concat(xar_render_expr(rhs, env, stbl, lang), ".clone()")
    } else {
        xar_render_expr(rhs, env, stbl, lang)
    }
}

/// Render a local `let`/`let*`/`par-let` type annotation, omitting top-level Rust `impl Fn(...)`
/// types that `rustc` rejects with E0562 while preserving concrete and container types.
pub fn xar_render_let_type(ty: Val, lang: Val, kw: Val, env: Val, stbl: Val) -> Val {
    let ts = xar_render_type_in(ty, lang, kw, env, stbl);
    if ((lang == "rust") &&
        (ts.len() >= 5) &&
        ((&ts[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "impl ")) {
        None
    } else {
        ts
    }
}

/// Flatten `let` bindings into statements (parallel evaluation on outer-env!)
pub fn xar_let_prep_loop(bnds: Val, outer_env: Val, env: Val, stbl: Val, lang: Val, dedup: Val, acc_bnds: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc_bnds), env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let rstr = xar_render_let_rhs(rhs, has_ty, ty, outer_env, stbl, lang);
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, dedup);
        let ty_s = if al_truthy(&(has_ty)) {
            xar_render_let_type(ty, lang, xar_env_kw(env), outer_env, stbl)
        } else {
            None
        };
        let is_u = (if al_truthy(&(has_ty)) { xar_ty_is_unique_p(ty) } else { None });
        xar_let_prep_loop(tail(bnds), outer_env, env2, stbl, lang, dedup, cons(vec![nm, rstr, ty_s, is_u], acc_bnds))
    }
}

/// Format a single local binding line with optional gradual type annotation and `!unique` trailing
/// comment.
pub fn xar_emit_let_line(nm: Val, rstr: Val, ty_s: Val, is_u: Val, pad: Val, lang: Val) -> Val {
    let r2 = xar_indent_cont(rstr, pad);
    let tann = (if ty_s.is_none() { "" } else { concat(": ", ty_s) });
    let ucmt = if al_truthy(&(is_u)) {
        (if (lang == "py") { "  # !unique" } else { " // !unique" })
    } else {
        ""
    };
    if (lang == "py") {
        concat(pad, nm, tann, " = ", r2, ucmt, "\n")
    } else if (lang == "js") {
        concat(pad, "const ", nm, " = ", r2, ";", ucmt, "\n")
    } else if (lang == "ts") {
        concat(pad, "const ", nm, tann, " = ", r2, ";", ucmt, "\n")
    } else {
        concat(pad, "let ", nm, tann, " = ", r2, ";", ucmt, "\n")
    }
}

/// Render a prepared list of parallel `let` bindings into indented target-language declaration
/// statements.
pub fn xar_emit_let_bnds(pbnds: Val, lvl: Val, lang: Val, acc: Val) -> Val {
    if pbnds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let b = head(pbnds);
        let nm = al_at(b, 0);
        let rstr = al_at(b, 1);
        let ty_s = al_at(b, 2);
        let is_u = al_vec_get_or(b, 3, None);
        let pad = xar_lang_indent(lang, lvl);
        let line = xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang);
        xar_emit_let_bnds(tail(pbnds), lvl, lang, cons(line, acc))
    }
}

/// Flatten `let*` bindings sequentially (tail-recursive!)
pub fn xar_letstar_emit_loop(bnds: Val, lvl: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, bytes_concat(reverse(acc)))
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let rstr = xar_render_let_rhs(rhs, has_ty, ty, env, stbl, lang);
        let ty_s = if al_truthy(&(has_ty)) {
            xar_render_let_type(ty, lang, xar_env_kw(env), env, stbl)
        } else {
            None
        };
        let is_u = (if al_truthy(&(has_ty)) { xar_ty_is_unique_p(ty) } else { None });
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
        let pad = xar_lang_indent(lang, lvl);
        let line = xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang);
        let stbl2 = xar_stbl_let_tys(stbl, vec![b], None, lang);
        xar_letstar_emit_loop(tail(bnds), lvl, env2, stbl2, lang, cons(line, acc))
    }
}

/// Replace nil entries in a list of optional type strings with a target fallback (e.g. `unknown` in TS, `_` in Rust).
pub fn xar_fill_default_tys(tys: Val, dflt: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xar_fill_default_tys(tail(tys), dflt, cons((if head(tys).is_none() { dflt } else { head(tys) }), acc))
    }
}

/// Allocate fresh lexical binder names and optional rendered types for each target variable of an `mv-let`/`bind` destructuring.
pub fn xar_mvlet_bind_loop(vars: Val, env: Val, stbl: Val, lang: Val, acc_n: Val, acc_t: Val) -> Val {
    if vars.is_none() {
        (reverse(acc_n), reverse(acc_t), env)
    } else {
        let (sym_2, has_ty, ty) = xar_split_let_lhs(head(vars));
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
        let ty_s = if al_truthy(&(has_ty)) {
            xar_render_let_type(ty, lang, xar_env_kw(env), env, stbl)
        } else {
            None
        };
        xar_mvlet_bind_loop(tail(vars), env2, stbl, lang, cons(nm, acc_n), cons(ty_s, acc_t))
    }
}

/// Render a multiple-value `mv-let`/`bind` statement as Python tuple unpacking, JS/TS array
/// destructuring, or Rust tuple destructuring, preserving optional gradual types where supported.
pub fn xar_emit_mvlet(vars: Val, prod: Val, lvl: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let pstr = xar_render_expr(prod, env, stbl, lang);
    let pad = xar_lang_indent(lang, lvl);
    if (vars.is_none() || (!al_truthy(&(xar_proper_list_p(vars))))) {
        (env, xar_emit_ret_str(pstr, "void", lvl, lang))
    } else {
        let (nms, tys, env2) = xar_mvlet_bind_loop(vars, env, stbl, lang, None, None);
        let has_ty = xar_any_nonnull_p(tys);
        let line = (if (lang == "py") { if tail(nms).is_none() {
            if (!head(tys).is_none()) {
                concat(pad, head(nms), ": ", head(tys), " = ", pstr, "\n")
            } else {
                concat(pad, head(nms), " = ", pstr, "\n")
            }
        } else {
            concat(pad, string_join(nms, ", "), " = ", pstr, "\n")
        } } else { (if (lang == "js") { if tail(nms).is_none() {
            concat(pad, "const ", head(nms), " = ", pstr, ";\n")
        } else {
            concat(pad, "const [", string_join(nms, ", "), "] = ", pstr, ";\n")
        } } else { (if (lang == "ts") { (if tail(nms).is_none() { if (!head(tys).is_none()) {
            concat(pad, "const ", head(nms), ": ", head(tys), " = ", pstr, ";\n")
        } else {
            concat(pad, "const ", head(nms), " = ", pstr, ";\n")
        } } else { (if al_truthy(&(has_ty)) { concat(pad, "const [", string_join(nms, ", "), "]: [", string_join(xar_fill_default_tys(tys, "unknown", None), ", "), "] = ", pstr, ";\n") } else { concat(pad, "const [", string_join(nms, ", "), "] = ", pstr, ";\n") }) }) } else { if al_truthy(&(has_ty)) {
            if tail(nms).is_none() {
                concat(pad, "let ", head(nms), ": ", head(tys), " = ", pstr, ";\n")
            } else {
                concat(pad, "let (", string_join(nms, ", "), "): (", string_join(xar_fill_default_tys(tys, "_", None), ", "), ") = ", pstr, ";\n")
            }
        } else {
            concat(pad, "let (", string_join(nms, ", "), ") = ", pstr, ";\n")
        } }) }) });
        (env2, line)
    }
}

/// If / Cond statement renderer (with elif / else if flattening!)
/// Render nested `(if c a (if c2 b d))` statements as flat `if`/`elif`/`else` (or `if`/`else
/// if`/`else`) chains.
pub fn xar_render_if_chain(tst: Val, thn: Val, els: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, is_first: Val, acc: Val) -> Val {
    let pad = xar_lang_indent(lang, lvl);
    let cstr = xar_render_cond(tst, env, stbl, lang);
    let hdr = xar_fmt_if_hdr(
        pad,
        (if al_truthy(&(is_first)) { "if" } else { (if (lang == "py") { "elif" } else { "} else if" }) }),
        cstr,
        lang
    );
    let thn_s = xar_render_stmts(vec![thn], mode, al_wrap((lvl + 1)), env, stbl, lang, None);
    let acc1 = cons(thn_s, cons(hdr, acc));
    if (pairp(els) &&
        symbolp(head(els)) &&
        al_eq(head(els), sym("if")) &&
        (xar_proper_list_len(tail(els)) >= 2)) {
        let ea = tail(els);
        let et = head(ea);
        let eth = head(tail(ea));
        let eel = (if pairp(tail(tail(ea))) { head(tail(tail(ea))) } else { None });
        xar_render_if_chain(et, eth, eel, mode, lvl, env, stbl, lang, None, acc1)
    } else if (els.is_none() && (mode == "void")) {
        if (lang == "py") {
            bytes_concat(reverse(acc1))
        } else {
            bytes_concat(reverse(cons(concat(pad, "}\n"), acc1)))
        }
    } else {
        let ehdr = (if (lang == "py") { concat(pad, "else:\n") } else { concat(pad, "} else {\n") });
        let els_s = xar_render_stmts(vec![els], mode, al_wrap((lvl + 1)), env, stbl, lang, None);
        let acc2 = cons(els_s, cons(ehdr, acc1));
        if (lang == "py") {
            bytes_concat(reverse(acc2))
        } else {
            bytes_concat(reverse(cons(concat(pad, "}\n"), acc2)))
        }
    }
}

/// Lower a statement-position `(cond ...)` into a flat `if`/`elif`/`else` chain, treating `(t ...)` as
/// the final `else` branch.
pub fn xar_render_cond_chain(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, is_first: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_lang_indent(lang, lvl);
            let ret_s = xar_emit_ret_str(xar_lit_nil(lang), mode, al_wrap((lvl + 1)), lang);
            let tail_2 = (if (lang == "py") { if al_truthy(&(is_first)) {
                xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
            } else {
                concat(pad, "else:\n", ret_s)
            } } else { if al_truthy(&(is_first)) {
                xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
            } else {
                concat(pad, "} else {\n", ret_s, pad, "}\n")
            } });
            bytes_concat(reverse(cons(tail_2, acc)))
        } else if (al_truthy(&(is_first)) || (lang == "py")) {
            bytes_concat(reverse(acc))
        } else {
            bytes_concat(reverse(cons(concat(xar_lang_indent(lang, lvl), "}\n"), acc)))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_cond_chain(rem, mode, lvl, env, stbl, lang, is_first, acc)
        } else {
            let tst = head(cl);
            let body = (if tail(cl).is_none() { vec![tst] } else { tail(cl) });
            let is_else = (
                (al_eq(tst, true) && xar_env_rmap(env).get("t").is_none()) ||
                (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true)))
            );
            let pad = xar_lang_indent(lang, lvl);
            if al_truthy(&(is_else)) {
                if al_truthy(&(is_first)) {
                    let b0 = xar_render_stmts(body, mode, lvl, env, stbl, lang, None);
                    bytes_concat(reverse(cons(b0, acc)))
                } else {
                    let hdr = (if (lang == "py") { concat(pad, "else:\n") } else { concat(pad, "} else {\n") });
                    let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                    let acc2 = cons(bstr, cons(hdr, acc));
                    if (lang == "py") {
                        bytes_concat(reverse(acc2))
                    } else {
                        bytes_concat(reverse(cons(concat(pad, "}\n"), acc2)))
                    }
                }
            } else {
                let cstr = xar_render_cond(tst, env, stbl, lang);
                let hdr = xar_fmt_if_hdr(
                    pad,
                    (if al_truthy(&(is_first)) { "if" } else { (if (lang == "py") { "elif" } else { "} else if" }) }),
                    cstr,
                    lang
                );
                let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                xar_render_cond_chain(rem, mode, lvl, env, stbl, lang, None, cons(bstr, cons(hdr, acc)))
            }
        }
    }
}

/// `case` statement helpers
/// Check whether a `case` key is a literal (`nil`, `t`, integer, finite f64, or string) directly
/// expressible in Python/Rust native `match`.
pub fn xar_py_lit_key_p(k: Val) -> Val {
    if k.is_none() {
        true
    } else {
        if al_eq(k, true) {
            true
        } else {
            (if numberp(k) { true } else { al_or(xar_finite_f64_p(k), || stringp(k)) })
        }
    }
}

/// Check whether every key in a multi-key `case` clause is a native-matchable literal.
pub fn xar_py_lit_keys_p(ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (pairp(ks) && al_truthy(&(xar_py_lit_key_p(head(ks))))) {
        xar_py_lit_keys_p(tail(ks))
    } else {
        None
    }
}

/// Verify that a `case` form can emit native Python/Rust `match` (all literal keys, non-empty key
/// lists, default only in last position).
pub fn xar_py_case_match_ok_p(clauses: Val) -> Val {
    if clauses.is_none() {
        true
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            None
        } else {
            let kpat = head(cl);
            if al_truthy(&(xar_case_default_p(kpat))) {
                tail(clauses).is_none()
            } else if kpat.is_none() {
                None
            } else if pairp(kpat) {
                if (!kpat.is_none()) {
                    if al_truthy(&(xar_py_lit_keys_p(kpat))) {
                        xar_py_case_match_ok_p(tail(clauses))
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                if al_truthy(&(xar_py_lit_key_p(kpat))) {
                    xar_py_case_match_ok_p(tail(clauses))
                } else {
                    None
                }
            }
        }
    }
}

/// Render a single literal `case` key into a Python `match` pattern token.
pub fn xar_py_lit_pat_str(k: Val) -> Val {
    if k.is_none() {
        "None"
    } else if al_eq(k, true) {
        "True"
    } else if (numberp(k) || f64p(k)) {
        xar_num_lit(k, "py")
    } else if stringp(k) {
        xar_escape_str(k)
    } else {
        "_"
    }
}

/// Join multiple literal `case` keys into a Python `k1 | k2` OR-pattern.
pub fn xar_py_lit_pat_list(ks: Val, acc: Val) -> Val {
    if (!pairp(ks)) {
        string_join(reverse(acc), " | ")
    } else {
        xar_py_lit_pat_list(tail(ks), cons(xar_py_lit_pat_str(head(ks)), acc))
    }
}

/// Emit Python 3.10+ `case` clauses for a literal-key `(case ...)`, adding a `case _: return None`
/// default in value modes.
pub fn xar_render_py_case_match(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, has_else: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = if ((!al_truthy(&(has_else))) && (!(mode == "void"))) {
            cons(
                concat(xar_indent(lvl), "case _:\n", xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), "py")),
                acc
            )
        } else {
            acc
        };
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_py_case_match(rem, mode, lvl, env, stbl, has_else, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pstr = (if al_truthy(&(is_else)) { "_" } else { xar_py_lit_pat_list(xar_case_keys(kpat), None) });
            let hdr = concat(xar_indent(lvl), "case ", pstr, ":\n");
            let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, "py", None);
            xar_render_py_case_match(rem, mode, lvl, env, stbl, (if al_truthy(&(has_else)) { has_else } else { is_else }), cons(bstr, cons(hdr, acc)))
        }
    }
}

/// Lower `(case ...)` into an `if`/`elif`/`else` chain when keys include symbols, empty key lists, or
/// a non-final default clause.
pub fn xar_render_case_if(kvar: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, first: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_lang_indent(lang, lvl);
            if (lang == "py") {
                let tail_2 = if al_truthy(&(first)) {
                    xar_emit_ret_str("None", mode, lvl, lang)
                } else {
                    concat(pad, "else:\n", xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), lang))
                };
                bytes_concat(reverse(cons(tail_2, acc)))
            } else {
                let tail_2 = if al_truthy(&(first)) {
                    xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
                } else {
                    concat(pad, "} else {\n", xar_emit_ret_str(xar_lit_nil(lang), mode, al_wrap((lvl + 1)), lang), pad, "}\n")
                };
                bytes_concat(reverse(cons(tail_2, acc)))
            }
        } else if (al_truthy(&(first)) || (lang == "py")) {
            bytes_concat(reverse(acc))
        } else {
            bytes_concat(reverse(cons(concat(xar_lang_indent(lang, lvl), "}\n"), acc)))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_case_if(kvar, rem, mode, lvl, env, stbl, lang, first, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pad = xar_lang_indent(lang, lvl);
            if al_truthy(&(is_else)) {
                if al_truthy(&(first)) {
                    let b0 = xar_render_stmts(body, mode, lvl, env, stbl, lang, None);
                    bytes_concat(reverse(cons(b0, acc)))
                } else {
                    let hdr = (if (lang == "py") { concat(pad, "else:\n") } else { concat(pad, "} else {\n") });
                    let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                    let acc2 = cons(bstr, cons(hdr, acc));
                    if (lang == "py") {
                        bytes_concat(reverse(acc2))
                    } else {
                        bytes_concat(reverse(cons(concat(pad, "}\n"), acc2)))
                    }
                }
            } else {
                let keys = xar_case_keys(kpat);
                let eq_op = (if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) { " === " } else { " == " });
                let or_op = (if (lang == "py") { " or " } else { " || " });
                let cond_s = if keys.is_none() {
                    xar_lit_false(lang)
                } else {
                    xar_case_if_cond(kvar, keys, eq_op, or_op, lang, None)
                };
                let hdr = (if (lang == "py") { concat(pad, (if al_truthy(&(first)) { "if " } else { "elif " }), cond_s, ":\n") } else { (if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) { concat(pad, (if al_truthy(&(first)) { "if (" } else { "} else if (" }), cond_s, ") {\n") } else { concat(pad, (if al_truthy(&(first)) { "if " } else { "} else if " }), cond_s, " {\n") }) });
                let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                xar_render_case_if(kvar, rem, mode, lvl, env, stbl, lang, None, cons(bstr, cons(hdr, acc)))
            }
        }
    }
}

/// Build a disjunction of equality checks (`k == key1 or k == key2`) for a `case`-as-`if` clause.
pub fn xar_case_if_cond(kvar: Val, keys: Val, eq_op: Val, or_op: Val, lang: Val, acc: Val) -> Val {
    if (!pairp(keys)) {
        string_join(reverse(acc), or_op)
    } else {
        let chk = if (lang == "py") {
            concat("al_equal(", kvar, ", ", xar_render_quote(head(keys), lang), ")")
        } else {
            concat(kvar, eq_op, xar_render_quote(head(keys), lang))
        };
        xar_case_if_cond(kvar, tail(keys), eq_op, or_op, lang, cons(chk, acc))
    }
}

/// Emit stacked JS/TS `case <quoted-key>:` labels for a multi-key `case` branch.
pub fn xar_js_switch_labels(keys: Val, pad: Val, lang: Val, acc: Val) -> Val {
    if (!pairp(keys)) {
        bytes_concat(reverse(acc))
    } else {
        xar_js_switch_labels(tail(keys), pad, lang, cons(concat(pad, "case ", xar_render_quote(head(keys), lang), ":\n"), acc))
    }
}

/// Emit JS/TS `switch` cases, dropping unreachable clauses after `else`/`t` so JS `default:` semantics
/// match Alien's ordered dispatch.
pub fn xar_render_js_switch(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, has_def: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = if ((!al_truthy(&(has_def))) && (mode == "ret")) {
            cons(
                concat(xar_lang_indent(lang, lvl), "default: {\n", xar_lang_indent(lang, al_wrap((lvl + 1))), "return null;\n", xar_lang_indent(lang, lvl), "}\n"),
                acc
            )
        } else {
            acc
        };
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_js_switch(rem, mode, lvl, env, stbl, lang, has_def, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pad = xar_lang_indent(lang, lvl);
            let keys = (if al_truthy(&(is_else)) { None } else { xar_case_keys(kpat) });
            if ((!al_truthy(&(is_else))) && keys.is_none()) {
                xar_render_js_switch(rem, mode, lvl, env, stbl, lang, has_def, acc)
            } else if (al_truthy(&(is_else)) && al_truthy(&(has_def))) {
                xar_render_js_switch(None, mode, lvl, env, stbl, lang, has_def, acc)
            } else {
                let lbls = if al_truthy(&(is_else)) {
                    concat(pad, "default:\n")
                } else {
                    xar_js_switch_labels(keys, pad, lang, None)
                };
                let open = concat(pad, "{\n");
                let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                let brk = if ((mode == "void") && (!al_truthy(&(is_else)))) {
                    concat(xar_lang_indent(lang, al_wrap((lvl + 1))), "break;\n")
                } else {
                    ""
                };
                let cls = concat(pad, "}\n");
                xar_render_js_switch((if al_truthy(&(is_else)) { None } else { rem }), mode, lvl, env, stbl, lang, (if al_truthy(&(has_def)) { has_def } else { is_else }), cons(cls, cons(brk, cons(bstr, cons(open, cons(lbls, acc))))))
            }
        }
    }
}

/// Python PEP 634 `case 0:` / `case 1:` matches bool (`False`/`True`) and floats (`0.0`/`1.0`),
/// so only use Python `match` for `case` when no numeric literal keys are present; otherwise use al_equal if-chain.
pub fn xar_py_case_no_num_key_p(k: Val) -> Val {
    (k.is_none() || (al_eq(k, true) || stringp(k)))
}

pub fn xar_py_case_no_num_keys_p(ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (pairp(ks) && al_truthy(&(xar_py_case_no_num_key_p(head(ks))))) {
        xar_py_case_no_num_keys_p(tail(ks))
    } else {
        None
    }
}

pub fn xar_py_case_match_safe_p(clauses: Val) -> Val {
    if clauses.is_none() {
        true
    } else {
        let cl = head(clauses);
        if (!pairp(cl)) {
            None
        } else {
            let kpat = head(cl);
            if al_truthy(&(xar_case_default_p(kpat))) {
                tail(clauses).is_none()
            } else if kpat.is_none() {
                None
            } else if pairp(kpat) {
                if al_truthy(&(xar_py_case_no_num_keys_p(kpat))) {
                    xar_py_case_match_safe_p(tail(clauses))
                } else {
                    None
                }
            } else {
                if al_truthy(&(xar_py_case_no_num_key_p(kpat))) {
                    xar_py_case_match_safe_p(tail(clauses))
                } else {
                    None
                }
            }
        }
    }
}

/// Dispatch statement-position `(case ...)` to native Python/Rust `match`, JS/TS `switch`, or an
/// `if`/`elif` fallback.
pub fn xar_render_case_stmt(key: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let kstr = xar_render_expr(key, env, stbl, lang);
    let pad = xar_lang_indent(lang, lvl);
    if (lang == "py") {
        if al_truthy(&(xar_py_case_match_safe_p(clauses))) {
            concat(pad, "match ", kstr, ":\n", xar_render_py_case_match(clauses, mode, al_wrap((lvl + 1)), env, stbl, None, None))
        } else {
            let (kv, env2) = xar_env_alloc(sym("__xar_case_k"), env, "py", true);
            concat(pad, kv, " = ", kstr, "\n", xar_render_case_if(kv, clauses, mode, lvl, env2, stbl, "py", true, None))
        }
    } else if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) {
        concat(pad, "switch (", kstr, ") {\n", xar_render_js_switch(clauses, mode, al_wrap((lvl + 1)), env, stbl, lang, None, None), pad, "}\n")
    } else {
        if al_truthy(&(xar_py_case_match_ok_p(clauses))) {
            concat(pad, "match ", kstr, " {\n", xar_render_rust_case_match(clauses, mode, al_wrap((lvl + 1)), env, stbl, None, None), pad, "}\n")
        } else {
            let (kv, env2) = xar_env_alloc(sym("__xar_case_k"), env, "rust", true);
            concat(pad, "let ", kv, " = ", kstr, ";\n", xar_render_case_if(kv, clauses, mode, lvl, env2, stbl, "rust", true, None))
        }
    }
}

/// Render a single literal `case` key into a Rust `match` pattern token.
pub fn xar_rust_lit_pat_str(k: Val) -> Val {
    if k.is_none() {
        "None"
    } else if al_eq(k, true) {
        "true"
    } else if (numberp(k) || f64p(k)) {
        xar_num_lit(k, "rust")
    } else if stringp(k) {
        xar_escape_str(k)
    } else {
        "_"
    }
}

/// Join multiple literal `case` keys into a Rust `k1 | k2` pattern.
pub fn xar_rust_lit_pat_list(ks: Val, acc: Val) -> Val {
    if (!pairp(ks)) {
        string_join(reverse(acc), " | ")
    } else {
        xar_rust_lit_pat_list(tail(ks), cons(xar_rust_lit_pat_str(head(ks)), acc))
    }
}

/// Emit Rust `match` arms for a literal-key `(case ...)`, appending an exhaustive `_ =>` arm when no
/// default clause exists.
pub fn xar_render_rust_case_match(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, has_else: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = if (!al_truthy(&(has_else))) {
            cons(concat(xar_indent(lvl), "_ => ", (if (mode == "ret") { "None,\n" } else { "{},\n" })), acc)
        } else {
            acc
        };
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_render_rust_case_match(rem, mode, lvl, env, stbl, has_else, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pstr = (if al_truthy(&(is_else)) { "_" } else { xar_rust_lit_pat_list(xar_case_keys(kpat), None) });
            let pad = xar_indent(lvl);
            let hdr = concat(pad, pstr, " => {\n");
            let bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, "rust", None);
            let cls = concat(pad, "}\n");
            xar_render_rust_case_match(rem, mode, lvl, env, stbl, (if al_truthy(&(has_else)) { has_else } else { is_else }), cons(cls, cons(bstr, cons(hdr, acc))))
        }
    }
}

/// Render `match` clauses against an already-bound scrutinee variable, choosing native `match` or
/// `if`-chain per target.
pub fn xar_render_match_clauses_on_var(mv: Val, clauses: Val, mode: Val, lvl: Val, env2: Val, stbl: Val, lang: Val, is_adt: Val) -> Val {
    if (lang == "py") {
        if al_truthy(&(xar_py_match_all_ok_in_p(clauses, env2, stbl))) {
            concat(xar_lang_indent(lang, lvl), "match ", mv, ":\n", xar_render_py_match_clauses(clauses, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, None))
        } else {
            xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "py", true, is_adt, None)
        }
    } else if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) {
        xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, lang, true, is_adt, None)
    } else if al_truthy(&(xar_rust_match_all_ok_in_p(clauses, env2, stbl))) {
        concat(xar_lang_indent(lang, lvl), "match ", mv, " {\n", xar_render_rust_match_clauses(clauses, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, None, None), xar_lang_indent(lang, lvl), "}\n")
    } else {
        xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "rust", true, is_adt, None)
    }
}

/// Evaluate a `match` scrutinee once and dispatch its clauses to Python `match`, Rust `match`, or a
/// JS/TS/fallback `if`-chain.
pub fn xar_render_match_stmt(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let sstr = xar_render_expr(scrut, env, stbl, lang);
    let pad = xar_lang_indent(lang, lvl);
    let is_adt = xar_match_adt_in_p(clauses, env, stbl);
    if (lang == "py") {
        if al_truthy(&(xar_py_match_all_ok_in_p(clauses, env, stbl))) {
            concat(pad, "match ", sstr, ":\n", xar_render_py_match_clauses(clauses, mode, al_wrap((lvl + 1)), env, stbl, is_adt, None))
        } else {
            let (mv, env2) = xar_env_alloc(sym("__xar_m"), env, "py", true);
            concat(pad, mv, " = ", sstr, "\n", xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "py", true, is_adt, None))
        }
    } else if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) {
        let (mv, env2) = xar_env_alloc(sym("__xar_m"), env, lang, true);
        concat(pad, "const ", mv, " = ", sstr, ";\n", xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, lang, true, is_adt, None))
    } else if al_truthy(&(xar_rust_match_all_ok_in_p(clauses, env, stbl))) {
        let stbl_m = if ((!stbl.is_none()) && (stbl.contains_key("__cur_bounds") || stbl.contains_key("__has_traits"))) {
            map_put(stbl, "__cur_match_scrut_ty", xar_infer_arg_ty(scrut, stbl))
        } else {
            stbl
        };
        concat(pad, "match ", sstr, " {\n", xar_render_rust_match_clauses(clauses, mode, al_wrap((lvl + 1)), env, stbl_m, is_adt, None, None), pad, "}\n")
    } else {
        let (mv, env2) = xar_env_alloc(sym("__xar_m"), env, "rust", true);
        let stbl_m = if ((!stbl.is_none()) && (stbl.contains_key("__cur_bounds") || stbl.contains_key("__has_traits"))) {
            map_put(stbl, "__cur_match_scrut_ty", xar_infer_arg_ty(scrut, stbl))
        } else {
            stbl
        };
        concat(pad, "let ", mv, " = ", sstr, ";\n", xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl_m, "rust", true, is_adt, None))
    }
}

/// Render an actor `(recv-match ...)` statement using `recv()` or `recv_timeout(...)` with optional
/// `:after` timeout handling.
pub fn xar_render_recv_match_stmt(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (pcls, has_after, to_e, abody) = xar_split_recv_clauses(clauses, None);
    let pad = xar_lang_indent(lang, lvl);
    let is_adt = xar_match_adt_in_p(pcls, env, stbl);
    let stbl_r = (if (lang == "rust") { xar_stbl_clear_match_scrut(stbl) } else { stbl });
    if (!al_truthy(&(has_after))) {
        let (mv, env2) = xar_env_alloc(sym("__xar_msg"), env, lang, true);
        if (lang == "py") {
            concat(pad, mv, " = recv()  # recv-match\n", if pcls.is_none() {
                xar_emit_pass(mode, lvl, lang)
            } else {
                xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt)
            })
        } else if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) {
            concat(pad, "const ", mv, " = recv(); // recv-match\n", if pcls.is_none() {
                xar_emit_pass(mode, lvl, lang)
            } else {
                xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt)
            })
        } else {
            concat(pad, "let ", mv, " = recv(); // recv-match\n", if pcls.is_none() {
                xar_emit_pass(mode, lvl, lang)
            } else {
                xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl_r, lang, is_adt)
            })
        }
    } else {
        let (msgv, env1) = xar_env_alloc(sym("__xar_msg"), env, lang, true);
        let (mv, env2) = xar_env_alloc(sym("__xar_m"), env1, lang, true);
        let tstr = xar_render_expr(to_e, env, stbl, lang);
        let pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)));
        let astr = xar_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, lang, None);
        let mstr = if pcls.is_none() {
            xar_emit_pass(mode, al_wrap((lvl + 1)), lang)
        } else {
            xar_render_match_clauses_on_var(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl_r, lang, is_adt)
        };
        if (lang == "py") {
            concat(pad, msgv, " = recv_timeout(", tstr, ")  # recv-match\n", pad, "if ", msgv, " is None:\n", astr, pad, "else:\n", (if pcls.is_none() { "" } else { concat(pad1, mv, " = ", msgv, "[1]\n") }), mstr)
        } else if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) {
            concat(pad, "const ", msgv, " = recvTimeout(", tstr, "); // recv-match\n", pad, "if (", msgv, " === null) {\n", astr, pad, "} else {\n", (if pcls.is_none() { "" } else { concat(pad1, "const ", mv, " = ", msgv, "[1];\n") }), mstr, pad, "}\n")
        } else {
            let astr2 = xar_render_stmts(abody, mode, al_wrap((lvl + 2)), env1, stbl, "rust", None);
            let mstr2 = if pcls.is_none() {
                xar_emit_pass(mode, al_wrap((lvl + 2)), lang)
            } else {
                xar_render_match_clauses_on_var(mv, pcls, mode, al_wrap((lvl + 2)), env2, stbl_r, "rust", is_adt)
            };
            let pad2 = xar_lang_indent(lang, al_wrap((lvl + 2)));
            concat(pad, "let ", msgv, " = recv_timeout(", tstr, "); // recv-match\n", pad, "match ", msgv, " {\n", pad1, "None => {\n", astr2, pad1, "}\n", pad1, "Some(", mv, ") => {\n", (if pcls.is_none() { pad2 } else { "" }), mstr2, pad1, "}\n", pad, "}\n")
        }
    }
}

/// Return true if any statement in a sequence emits block-level local declarations.
pub fn xar_stmts_any_need_block_p(xs: Val, wrap_arena: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xar_stmt_needs_block_p(head(xs), wrap_arena))) {
        true
    } else {
        xar_stmts_any_need_block_p(tail(xs), wrap_arena)
    }
}

/// Return true when a non-tail statement emits block-level local declarations that need `{ ... }`
/// scoping in brace-delimited targets (JS/TS/Rust/Go) to avoid duplicate bindings across siblings.
pub fn xar_stmt_needs_block_p(expr: Val, wrap_arena: Val) -> Val {
    if (pairp(expr) && symbolp(head(expr))) {
        let hn = head(expr).to_string();
        if ((hn == "let") ||
            (hn == "par-let") ||
            (hn == "let*") ||
            (hn == "mv-let") ||
            (hn == "bind") ||
            (hn == "->>") ||
            (hn == "match") ||
            (hn == "case") ||
            (hn == "recv-match")) {
            true
        } else if (hn == "progn") {
            xar_stmts_any_need_block_p(tail(expr), wrap_arena)
        } else if (al_truthy(&(wrap_arena)) && (hn == "with-arena")) {
            xar_stmts_any_need_block_p(tail(expr), wrap_arena)
        } else {
            None
        }
    } else {
        None
    }
}

/// Tail-recursive statement sequence renderer!
/// Flattens tail-position `let`, `let*`, `mv-let`, `progn` in O(1) stack!
pub fn xar_render_stmts(stmts: Val, mode: Val, lvl: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if stmts.is_none() {
        bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
    } else {
        let cur = head(stmts);
        let rem = tail(stmts);
        if pairp(rem) {
            let s1 = if ((!(lang == "py")) && al_truthy(&(xar_stmt_needs_block_p(cur, None)))) {
                {
                    let pad = xar_lang_indent(lang, lvl);
                    concat(pad, "{\n", xar_render_stmts(vec![cur], "void", al_wrap((lvl + 1)), env, stbl, lang, None), pad, "}\n")
                }
            } else {
                xar_render_stmts(vec![cur], "void", lvl, env, stbl, lang, None)
            };
            xar_render_stmts(rem, mode, lvl, env, stbl, lang, cons(s1, acc))
        } else if (pairp(cur) && symbolp(head(cur))) {
            let hn = head(cur).to_string();
            let args = tail(cur);
            if (hn == "progn") {
                if args.is_none() {
                    bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
                } else {
                    xar_render_stmts(args, mode, lvl, env, stbl, lang, acc)
                }
            } else if (hn == "with-arena") {
                let pad = xar_lang_indent(lang, lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                if (lang == "py") {
                    bytes_concat(reverse(cons(concat(pad, "# with-arena\n", xar_render_stmts(cbody, mode, lvl, env, stbl, "py", None)), acc)))
                } else if (al_truthy(&(xar_str_eq2(lang, "js", "ts"))) && (!(mode == "result"))) {
                    let pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)));
                    let bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                    bytes_concat(reverse(cons(concat(pad, "{\n", pad1, "// with-arena\n", bstr, pad, "}\n"), acc)))
                } else if (lang == "rust") {
                    let pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)));
                    let bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, "rust", None);
                    bytes_concat(reverse(cons(concat(pad, "{\n", pad1, "// with-arena\n", bstr, pad, "}\n"), acc)))
                } else {
                    bytes_concat(reverse(cons(concat(pad, "// with-arena\n", xar_render_stmts(cbody, mode, lvl, env, stbl, lang, None)), acc)))
                }
            } else if (al_truthy(&(xar_str_eq2(hn, "let", "par-let"))) && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                let is_par = (hn == "par-let");
                let pad = xar_lang_indent(lang, lvl);
                if (!al_truthy(&(xar_proper_list_p(bnds)))) {
                    xar_render_stmts(body, mode, lvl, env, stbl, lang, acc)
                } else {
                    let dedup = true;
                    let (pbnds, env2) = xar_let_prep_loop(bnds, env, env, stbl, lang, dedup, None);
                    let cmt = if al_truthy(&(is_par)) {
                        concat(pad, (if (lang == "py") { "# par-let\n" } else { "// par-let\n" }))
                    } else {
                        ""
                    };
                    let bstr = concat(cmt, xar_emit_let_bnds(pbnds, lvl, lang, None));
                    let stbl2 = xar_stbl_let_tys(stbl, bnds, None, lang);
                    xar_render_stmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc))
                }
            } else if ((hn == "let*") && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                if (!al_truthy(&(xar_proper_list_p(bnds)))) {
                    xar_render_stmts(body, mode, lvl, env, stbl, lang, acc)
                } else {
                    let (env2, bstr) = xar_letstar_emit_loop(bnds, lvl, env, stbl, lang, None);
                    let stbl2 = xar_stbl_let_tys(stbl, bnds, true, lang);
                    xar_render_stmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc))
                }
            } else if (al_truthy(&(xar_str_eq2(hn, "mv-let", "bind"))) && pairp(args) && pairp(tail(args))) {
                let vars = head(args);
                let prod = head(tail(args));
                let body = (if tail(tail(args)).is_none() { vec![None] } else { tail(tail(args)) });
                let (env2, bstr) = xar_emit_mvlet(vars, prod, lvl, env, stbl, lang);
                let stbl2 = xar_stbl_mvlet_tys(stbl, vars, prod, lang);
                xar_render_stmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc))
            } else if (hn == "if") {
                let n = xar_proper_list_len(args);
                if (n < 2) {
                    bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
                } else {
                    let tst = head(args);
                    let thn = head(tail(args));
                    let els = (if (n >= 3) { head(tail(tail(args))) } else { None });
                    let s = xar_render_if_chain(tst, thn, els, mode, lvl, env, stbl, lang, true, None);
                    bytes_concat(reverse(cons(s, acc)))
                }
            } else if (hn == "cond") {
                let s = xar_render_cond_chain(args, mode, lvl, env, stbl, lang, true, None);
                bytes_concat(reverse(cons(s, acc)))
            } else if (hn == "->>") {
                xar_render_stmts(vec![xar_desugar_thread(args, env)], mode, lvl, env, stbl, lang, acc)
            } else if ((hn == "case") && pairp(args)) {
                let s = xar_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, lang);
                bytes_concat(reverse(cons(s, acc)))
            } else if ((hn == "match") && pairp(args)) {
                let s = xar_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, lang);
                bytes_concat(reverse(cons(s, acc)))
            } else if ((hn == "recv-match") && pairp(args)) {
                let s = xar_render_recv_match_stmt(args, mode, lvl, env, stbl, lang);
                bytes_concat(reverse(cons(s, acc)))
            } else if (hn == "error") {
                let pad = xar_lang_indent(lang, lvl);
                let vals = xar_render_expr_list(args, env, stbl, lang, None);
                let arg_s = (if vals.is_none() { "\"error\"" } else { string_join(vals, ", ") });
                let line = (if (lang == "py") { concat(pad, "raise RuntimeError(", arg_s, ")\n") } else { (if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) { concat(pad, "throw new Error(", arg_s, ");\n") } else { concat(pad, "panic!(\"{}\", ", al_list_head_or(vals, "\"error\""), ");\n") }) });
                bytes_concat(reverse(cons(line, acc)))
            } else if (hn == "catch-return") {
                let pad = xar_lang_indent(lang, lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                let bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, lang, None);
                let s = (if (lang == "py") { concat(pad, "try:\n", bstr, pad, "except ReturnVal as _rv:\n", xar_indent(al_wrap((lvl + 1))), (if (mode == "ret") { "return _rv.value\n" } else { (if (mode == "result") { "result = _rv.value\n" } else { "_rv.value\n" }) })) } else { (if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) { concat(pad, "try {\n", bstr, pad, "} catch (_rv) {\n", xar_indent2(al_wrap((lvl + 1))), (if (mode == "ret") { "return _rv;\n" } else { "void _rv;\n" }), pad, "}\n") } else { concat(pad, "catch_return(|| {\n", bstr, pad, "})\n") }) });
                bytes_concat(reverse(cons(s, acc)))
            } else if (hn == "return-val") {
                let pad = xar_lang_indent(lang, lvl);
                let vstr = (if args.is_none() { xar_lit_nil(lang) } else { xar_render_expr(head(args), env, stbl, lang) });
                let line = (if (lang == "py") { concat(pad, "raise ReturnVal(", vstr, ")\n") } else { (if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) { concat(pad, "throw ", vstr, ";\n") } else { concat(pad, "return ", vstr, ";\n") }) });
                bytes_concat(reverse(cons(line, acc)))
            } else if (hn == "values") {
                let vals = xar_render_expr_list(args, env, stbl, lang, None);
                let vstr = (if (xar_proper_list_len(vals) == 1) { head(vals) } else { (if al_truthy(&(xar_str_eq2(lang, "js", "ts"))) { concat("[", string_join(vals, ", "), "]") } else { (if (xar_proper_list_len(vals) == 0) { "()" } else { concat("(", string_join(vals, ", "), ")") }) }) });
                bytes_concat(reverse(cons(xar_emit_ret_str(vstr, mode, lvl, lang), acc)))
            } else {
                let estr = xar_render_expr(cur, env, stbl, lang);
                bytes_concat(reverse(cons(xar_emit_ret_str(estr, mode, lvl, lang), acc)))
            }
        } else {
            let estr = xar_render_expr(cur, env, stbl, lang);
            bytes_concat(reverse(cons(xar_emit_ret_str(estr, mode, lvl, lang), acc)))
        }
    }
}

/// Unwrap a typed `&rest` annotation to the per-element type every target's variadic syntax expects:
/// a bare type alias is expanded first (so `(type Ids (list i64))` yields `i64`, never `Vec<Ids>`),
/// `(list T)`, `(vec T)`, and `(pvec T)` yield `T`, and a bare or empty sequence annotation yields
/// `any` so the element type is never wrapped in a sequence twice.
pub fn xar_rest_elem_ty(ty: Val, env: Val, stbl: Val) -> Val {
    let ety = xar_expand_ty_alias(ty, env, stbl, 8);
    if (symbolp(ety) &&
        al_truthy(&({
            let nm = string_downcase(ety.to_string());
            ((nm == "list") || ((nm == "vec") || ((nm == "vector") || (nm == "pvec"))))
        }))) {
        sym("any")
    } else if (pairp(ety) &&
        symbolp(head(ety)) &&
        al_truthy(&(xar_proper_list_p(ety))) &&
        al_truthy(&({
            let hn = string_downcase(head(ety).to_string());
            ((hn == "list") || ((hn == "vec") || (hn == "pvec")))
        }))) {
        if pairp(tail(ety)) {
            head(tail(ety))
        } else {
            sym("any")
        }
    } else {
        ty
    }
}

/// Bind function parameters in lexical scope while collecting rendered types, `&rest`/dotted
/// variadic flags, parameter refinement predicates, and `!unique` notes.
pub fn xar_bind_typed_params_rest(ps: Val, is_macro: Val, env: Val, stbl: Val, lang: Val, acc_n: Val, acc_t: Val, acc_p: Val, acc_u: Val) -> Val {
    let kw = xar_env_kw(env);
    if ps.is_none() {
        (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    } else if (pairp(ps) && symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        if pairp(tail(ps)) {
            let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(tail(ps)));
            let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
            let stbl_r = (if (lang == "rust") { xar_stbl_rust_dyn(stbl, lang) } else { stbl });
            let tys = if al_truthy(&(has_ty)) {
                xar_render_type_in(xar_rest_elem_ty(ty, env, stbl), lang, kw, env, stbl_r)
            } else {
                None
            };
            let nacc_p = (if al_truthy(&(has_pred)) { cons(pred, acc_p) } else { acc_p });
            let nacc_u = if (al_truthy(&(has_ty)) && al_truthy(&(xar_ty_is_unique_p(ty)))) {
                cons(concat(nm, ": ", ty.to_string()), acc_u)
            } else {
                acc_u
            };
            (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), true, reverse(nacc_p), reverse(nacc_u), env2)
        } else {
            (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
        }
    } else if pairp(ps) {
        let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(ps));
        let (nm, env2) = xar_env_alloc_wild(sym_2, env, lang, true);
        let tys = (if al_truthy(&(has_ty)) { xar_render_type_in(ty, lang, kw, env, stbl) } else { None });
        let nacc_p = (if al_truthy(&(has_pred)) { cons(pred, acc_p) } else { acc_p });
        let nacc_u = if (al_truthy(&(has_ty)) && al_truthy(&(xar_ty_is_unique_p(ty)))) {
            cons(concat(nm, ": ", ty.to_string()), acc_u)
        } else {
            acc_u
        };
        xar_bind_typed_params_rest(tail(ps), is_macro, env2, stbl, lang, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    } else if symbolp(ps) {
        let (nm, env2) = xar_env_alloc_wild(ps, env, lang, true);
        (reverse(cons(nm, acc_n)), reverse(cons(None, acc_t)), is_macro, reverse(acc_p), reverse(acc_u), env2)
    } else {
        (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    }
}

/// Bind function parameters and return `(values param-names param-types has-rest new-env)` without
/// refinement or uniqueness lists (non-macro).
pub fn xar_bind_typed_params_loop(ps: Val, env: Val, stbl: Val, lang: Val, acc_n: Val, acc_t: Val) -> Val {
    let (nms, tys, has_rest, _ps, _us, env2) = xar_bind_typed_params_rest(ps, None, env, stbl, lang, acc_n, acc_t, None, None);
    (nms, tys, has_rest, env2)
}

/// Bind parameter names and variadic rest flag in lexical scope, discarding type annotations (used for
/// untyped lambdas).
pub fn xar_bind_params(ps: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (nms, _tys, has_rest, env2) = xar_bind_typed_params_loop(ps, env, stbl, lang, None, None);
    (nms, has_rest, env2)
}

/// Format Python function parameters, emitting `*name` for trailing `&rest` params and `: Type` where
/// annotated.
pub fn xar_fmt_py_params_ex(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let pfx = (if (al_truthy(&(has_rest)) && tail(pnames).is_none()) { "*" } else { "" });
        let entry = (if ty.is_none() { concat(pfx, nm) } else { concat(pfx, nm, ": ", ty) });
        xar_fmt_py_params_ex(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))
    }
}

/// Format JavaScript function parameters, emitting `...name` for a trailing `&rest` parameter.
pub fn xar_fmt_js_params(pnames: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let entry = (if (al_truthy(&(has_rest)) && tail(pnames).is_none()) { concat("...", nm) } else { nm });
        xar_fmt_js_params(tail(pnames), has_rest, cons(entry, acc))
    }
}

/// Format TypeScript function parameters, emitting `...name: readonly T[]` for trailing `&rest` params
/// and defaulting untyped params to `unknown`.
pub fn xar_fmt_ts_params_ex(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let et = (if ty.is_none() { "unknown" } else { ty });
        let is_rest = (if al_truthy(&(has_rest)) { tail(pnames).is_none() } else { None });
        let entry = if al_truthy(&(is_rest)) {
            {
                let arr = if (al_truthy(&(xar_str_contains_p(et, "=>"))) ||
                        al_truthy(&(xar_str_contains_p(et, " | "))) ||
                        ((et.len() >= 9) &&
                            ((&et[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "readonly "))) {
                    concat("readonly (", et, ")[]")
                } else {
                    concat("readonly ", et, "[]")
                };
                concat("...", nm, ": ", arr)
            }
        } else {
            concat(nm, ": ", et)
        };
        xar_fmt_ts_params_ex(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))
    }
}

/// Format TypeScript function parameters, defaulting untyped parameters to `unknown`.
pub fn xar_fmt_ts_params(pnames: Val, ptypes: Val, acc: Val) -> Val {
    xar_fmt_ts_params_ex(pnames, ptypes, None, acc)
}

/// Format Rust function parameters, wrapping typed `&rest` params in `Vec<T>` and defaulting untyped
/// parameters to `Val`.
pub fn xar_fmt_rust_params_ex(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let is_rest = (if al_truthy(&(has_rest)) { tail(pnames).is_none() } else { None });
        let rt = (if ty.is_none() { "Val" } else { (if al_truthy(&(is_rest)) { concat("Vec<", ty, ">") } else { ty }) });
        xar_fmt_rust_params_ex(tail(pnames), tail(ptypes), has_rest, cons(concat(nm, ": ", rt), acc))
    }
}

/// Extend a function's lexical scope with `result -> result` so `(ensures ...)` postconditions
/// reference the captured return value.
pub fn xar_make_ens_env(env: Val, lang: Val) -> Val {
    let rmap = xar_env_rmap(env);
    let used = xar_env_used(env);
    let kw = xar_env_kw(env);
    vec![
        map_put(rmap, "result", "result"),
        map_put(used, "result", true),
        kw,
        xar_env_curmod(env),
        xar_env_aliases(env),
        xar_env_unqual(env)
    ]
}

/// Copy key/value entries from a map into a module-context map under a given key prefix (`__al_` or
/// `__uq_`).
pub fn xar_ctx_add_kv_loop(m: Val, pfx: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xar_ctx_add_kv_loop(m, pfx, tail(ks), map_put(acc, concat(pfx, head(ks)), m.get(head(ks))))
    }
}

/// Project the module, alias, and unqualified-import fields of a render environment into the flat map
/// format expected by type-context lookups.
pub fn xar_env_to_mod_ctx(env: Val) -> Val {
    if env.is_none() {
        HashMap::new()
    } else {
        let cm = xar_env_curmod(env);
        let al = xar_env_aliases(env);
        let uq = xar_env_unqual(env);
        let c0 = (if cm.is_none() { HashMap::new() } else { map_put(HashMap::new(), "__curmod", cm) });
        let c1 = (if al.is_none() { c0 } else { xar_ctx_add_kv_loop(al, "__al_", map_keys(al), c0) });
        if uq.is_none() {
            c1
        } else {
            xar_ctx_add_kv_loop(uq, "__uq_", map_keys(uq), c1)
        }
    }
}

/// Register explicitly listed `:only` symbols from an `(import ...)` in the unqualified-import lookup
/// map.
pub fn xar_env_add_only(uq: Val, tm: Val, xs: Val) -> Val {
    if xs.is_none() {
        uq
    } else if pairp(xs) {
        xar_env_add_only((if symbolp(head(xs)) { map_put(uq, string_downcase(head(xs).to_string()), tm) } else { uq }), tm, tail(xs))
    } else {
        uq
    }
}

/// Tail-recursively map a list of lowercased member names to their defining inline module.
pub fn xar_env_add_keys(uq: Val, tm: Val, ks: Val) -> Val {
    if ks.is_none() {
        uq
    } else {
        xar_env_add_keys(map_put(uq, head(ks), tm), tm, tail(ks))
    }
}

/// Reserve sanitized imported identifier names in the `used` set so local variables do not collide
/// with imported symbols.
pub fn xar_add_used_idents(ks: Val, lang: Val, kw: Val, used: Val) -> Val {
    if ks.is_none() {
        used
    } else {
        xar_add_used_idents(tail(ks), lang, kw, map_put(used, xar_sanitize_ident(head(ks), lang, kw), true))
    }
}

/// Bind disambiguated TypeScript external `:only` imported symbols in `rmap` when hoisted aliases
/// needed a `_2` suffix to avoid colliding with another external import or inline module root.
pub fn xar_ts_bind_only_rmap(onlys: Val, tm: Val, kw: Val, stbl: Val, rmap: Val) -> Val {
    if (!pairp(onlys)) {
        rmap
    } else {
        let s = head(onlys);
        if symbolp(s) {
            let raw = s.to_string();
            let san = xar_sanitize_ident(raw, "ts", kw);
            let chosen = if stbl.is_none() {
                san
            } else {
                al_map_get_or(stbl, concat("__ts_ext_only_", tm, ":", san), san)
            };
            let rm1 = (if (chosen == san) { rmap } else { map_put(rmap, raw, chosen) });
            xar_ts_bind_only_rmap(tail(onlys), tm, kw, stbl, rm1)
        } else {
            xar_ts_bind_only_rmap(tail(onlys), tm, kw, stbl, rmap)
        }
    }
}

/// Apply an `(import ...)` form to the lexical scope environment, updating aliases, unqualified
/// imports, disambiguated TypeScript external import bindings, and reserved `used` names.
pub fn xar_env_apply_import(env: Val, f: Val, stbl: Val, lang: Val) -> Val {
    if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
        env
    } else {
        let tm = string_downcase(head(tail(f)).to_string());
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
        let apfx = (if al_truthy(&(has_al)) { string_downcase(alias.to_string()) } else { tm });
        let kw = xar_env_kw(env);
        let al0 = xar_env_aliases(env);
        let al1a = map_put((if al0.is_none() { HashMap::new() } else { al0 }), apfx, tm);
        let is_ts_ext = ((lang == "ts") && (!(al_truthy(&(xar_inline_mod_p(tm, stbl))))));
        let has_only_l = if al_truthy(&(has_on)) {
            (if al_truthy(&(xar_proper_list_p(onlys))) { (!onlys.is_none()) } else { None })
        } else {
            None
        };
        let al1 = if (al_truthy(&(is_ts_ext)) && (!al_truthy(&(has_only_l)))) {
            {
                let want_id = if al_truthy(&(has_al)) {
                    xar_sanitize_ident(alias.to_string(), "ts", kw)
                } else {
                    xar_sanitize_ident(head(tail(f)).to_string(), "ts", kw)
                };
                let chosen = if stbl.is_none() {
                    want_id
                } else {
                    al_map_get_or(stbl, concat("__ts_ext_id_", tm, ":", want_id), want_id)
                };
                map_put(al1a, concat("__ts_alias_", apfx), chosen)
            }
        } else {
            al1a
        };
        let rm1 = if (al_truthy(&(is_ts_ext)) && al_truthy(&(has_only_l))) {
            xar_ts_bind_only_rmap(onlys, tm, kw, stbl, xar_env_rmap(env))
        } else {
            xar_env_rmap(env)
        };
        let uq0 = {
            let m = xar_env_unqual(env);
            if m.is_none() {
                HashMap::new()
            } else {
                m
            }
        };
        let uq1 = (if (al_truthy(&(has_on)) && al_truthy(&(xar_proper_list_p(onlys)))) { xar_env_add_only(uq0, tm, onlys) } else { (if al_truthy(&(has_al)) { uq0 } else { {
            let exp_all = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exp_all_", tm)) });
            let exps = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exps_", tm)) });
            if ((!al_truthy(&(exp_all))) && (!exps.is_none())) {
                xar_env_add_keys(uq0, tm, map_keys(exps))
            } else {
                let defs = (if stbl.is_none() { None } else { stbl.get(concat("__mod_defs_", tm)) });
                if defs.is_none() {
                    uq0
                } else {
                    xar_env_add_keys(uq0, tm, map_keys(defs))
                }
            }
        } }) });
        let u1 = xar_add_used_idents(map_keys(uq1), lang, kw, xar_env_used(env));
        let u2 = map_put(u1, xar_sanitize_ident(apfx, lang, kw), true);
        vec![rm1, u2, kw, xar_env_curmod(env), al1, uq1]
    }
}

/// Render `(requires ...)` or `(ensures ...)` contract clauses as Python `assert` or Rust
/// `debug_assert!` statements.
pub fn xar_render_contract_asserts(exprs: Val, kind: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if exprs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let es = xar_render_cond(head(exprs), env, stbl, lang);
        let line = if (lang == "py") {
            concat("    assert ", es, ", \"", kind, "\"\n")
        } else {
            concat("    debug_assert!(", es, ");\n")
        };
        xar_render_contract_asserts(tail(exprs), kind, env, stbl, lang, cons(line, acc))
    }
}

/// Format contract predicates as sanitized JSDoc `@requires` / `@ensures` tags for JS and TS.
pub fn xar_jsdoc_contract_tags(exprs: Val, tag: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if exprs.is_none() {
        reverse(acc)
    } else {
        let es = xar_sanitize_comment(xar_render_cond(head(exprs), env, stbl, lang), true);
        xar_jsdoc_contract_tags(tail(exprs), tag, env, stbl, lang, cons(concat("@", tag, " ", es), acc))
    }
}

/// Assemble a single-line JSDoc `/** ... */` block combining `@param` (with a `...` rest marker on a
/// variadic tail), `@returns`, `@caps`, `@unique`, and contract tags.
pub fn xar_js_jsdoc_tags(pnames: Val, ptypes: Val, has_ret: Val, ret_ty: Val, has_rest: Val, extra_tags: Val, acc: Val) -> Val {
    if pnames.is_none() {
        let acc1 = xar_rev_append(extra_tags, acc);
        let acc2 = (if al_truthy(&(has_ret)) { cons(concat("@returns {", ret_ty, "}"), acc1) } else { acc1 });
        if acc2.is_none() {
            ""
        } else {
            concat("/** ", xar_sanitize_comment(string_join(reverse(acc2), " "), true), " */\n")
        }
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let dots = (if (al_truthy(&(has_rest)) && tail(pnames).is_none()) { "..." } else { "" });
        xar_js_jsdoc_tags(tail(pnames), tail(ptypes), has_ret, ret_ty, has_rest, extra_tags, (if ty.is_none() { acc } else { cons(concat("@param {", dots, ty, "} ", nm), acc) }))
    }
}

/// Render `(decreases ...)` termination measures as indented comments at the top of a function body.
pub fn xar_render_decreases_comments(decs: Val, env: Val, stbl: Val, lang: Val, acc: Val) -> Val {
    if decs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let es = xar_sanitize_comment(xar_render_expr(head(decs), env, stbl, lang), None);
        let pad = xar_lang_indent(lang, 1);
        let cmt = (if (lang == "py") { "# decreases: " } else { "// decreases: " });
        let line = concat(pad, cmt, es, "\n");
        xar_render_decreases_comments(tail(decs), env, stbl, lang, cons(line, acc))
    }
}

/// Render a function's static capability annotation (`!caps: ...`) as a preceding header comment for
/// Python and Rust.
pub fn xar_render_cap_comment(cap_s: Val, lang: Val) -> Val {
    if (cap_s.is_none() || (cap_s.len() == 0)) {
        ""
    } else {
        let cmt = (if (lang == "py") { "# " } else { "// " });
        let clean = xar_sanitize_comment(cap_s, None);
        concat(cmt, "!caps: ", clean, "\n")
    }
}

/// Render `!unique` ownership annotations on parameters and return types as a preceding header comment
/// for Python and Rust.
pub fn xar_render_uniq_comment(uniq_notes: Val, lang: Val) -> Val {
    if uniq_notes.is_none() {
        ""
    } else {
        let cmt = (if (lang == "py") { "# " } else { "// " });
        concat(cmt, "!unique: ", xar_sanitize_comment(string_join(uniq_notes, ", "), None), "\n")
    }
}

/// Allocate function parameters cleanly without colliding with top-level `used` names, then merge
/// top-level `used` back for the body, keeping the parameter env's own entries (including the
/// `__xar_loc_*` shadow markers) so a parameter always masks a same-named global.
pub fn xar_bind_defun_params_keep_used(params: Val, is_macro: Val, env0: Val, stbl: Val, lang: Val) -> Val {
    let top_used = xar_env_used(env0);
    let param_env0 = xar_env_with_used(env0, HashMap::new());
    let (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1_raw) = xar_bind_typed_params_rest(params, is_macro, param_env0, stbl, lang, None, None, None, None);
    let env1 = xar_env_with_used(
        env1_raw,
        xar_merge_used_loop(
            pnames,
            xar_merge_used_loop(xar_env_loc_marks(xar_env_used(env1_raw)), top_used)
        )
    );
    (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1)
}

/// Render a `def`/`defun`/`def-`/`defun-local`/`defmacro` form with optional generic type parameters,
/// effect parameters, gradual types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
/// Extend a declaration's own type-parameter map with the enclosing scope's parameters (a
/// parameterized impl's `A`, or a trait's type variable spelled `Self`), own parameters winning.
pub fn xar_outer_tpset(otps: Val, onames: Val, kw: Val, tpset: Val) -> Val {
    if otps.is_none() {
        tpset
    } else {
        let nm = head(otps);
        let base = (if tpset.is_none() { HashMap::new() } else { tpset });
        xar_outer_tpset(tail(otps), onames, kw, if base.contains_key(nm) {
            base
        } else {
            map_put(base, nm, al_map_get_or((if onames.is_none() { HashMap::new() } else { onames }), nm, xar_pascal_ident(nm, kw)))
        })
    }
}

/// Render one definition. A symbol table carrying `__outer_tparams` (and optional `__outer_tp_names`)
/// scopes and bounds those enclosing type parameters without declaring them on this definition.
pub fn xar_render_defun_env_ex(form: Val, is_local: Val, is_macro: Val, env0: Val, stbl: Val, lang: Val) -> Val {
    let (_fn_sym, fn_raw, tparams0) = xar_split_fn_hdr(head(tail(form)));
    let (tparams, evars) = xar_partition_tparams(tparams0);
    let params = head(tail(tail(form)));
    let rest = tail(tail(tail(form)));
    let kw = xar_env_kw(env0);
    let cm = xar_env_curmod(env0);
    let cmap = xar_hdr_constraints(head(tail(form)));
    let in_trait_impl = ((!stbl.is_none()) && stbl.contains_key("__in_trait_impl"));
    let base_fn0 = xar_sanitize_ident(fn_raw, lang, kw);
    let base_fn = (if ((lang == "rust") && (base_fn0 == "_")) { "_wild" } else { base_fn0 });
    let fn_name = if ((!cm.is_none()) && al_truthy(&(xar_str_eq2(lang, "py", "js")))) {
        xar_fix_ident_head(concat(xar_mod_flat_pfx(cm, lang, kw), "__", base_fn), kw)
    } else {
        base_fn
    };
    let mod_ctx = xar_env_to_mod_ctx(env0);
    let (tvars, tpset0) = xar_disambig_tparams(tparams, kw, None);
    let outer = (if stbl.is_none() { None } else { stbl.get("__outer_tparams") });
    let otps = xar_tparam_strs(outer, None);
    let onames = (if stbl.is_none() { None } else { stbl.get("__outer_tp_names") });
    let tpset = xar_outer_tpset(otps, onames, kw, tpset0);
    let stbl_in = if outer.is_none() {
        stbl
    } else {
        map_del(map_del(stbl, "__outer_tparams"), "__outer_tp_names")
    };
    let evset = (if evars.is_none() { None } else { xar_tparam_strs_to_set(evars, HashMap::new()) });
    let bounds = xar_tparam_bounds(tparams, cmap, None);
    let has_bounds = xar_any_bounds_p(bounds);
    let all_tps = xar_append_fast(otps, tparams);
    let all_bounds = xar_tparam_bounds(all_tps, xar_hdr_constraints_loop(outer, cmap), None);
    let has_all_bounds = xar_any_bounds_p(all_bounds);
    let bnote = if al_truthy(&(has_bounds)) {
        xar_bounds_note_in(tvars, bounds, env0, stbl, kw, lang, None)
    } else {
        ""
    };
    let stbl_tp0 = xar_stbl_with_evset(xar_stbl_with_tpset(stbl_in, tpset), evset);
    let stbl_tp1 = if al_truthy(&(has_all_bounds)) {
        xar_stbl_with_bounds_in(stbl_tp0, env0, all_tps, all_bounds, tpset)
    } else {
        stbl_tp0
    };
    let stbl_tp = if ((lang == "rust") && al_truthy(&(has_all_bounds))) {
        xar_stbl_with_param_tys(stbl_tp1, params)
    } else {
        stbl_tp1
    };
    let tgen_py = xar_py_tgen(tvars, bounds, env0, stbl, kw, None);
    let tgen_ts = xar_br_tgen(tvars, bounds, env0, stbl, kw, "ts", None);
    let tgen_rs = xar_br_tgen(tvars, bounds, env0, stbl, kw, "rust", None);
    let tgen_br = (if (lang == "rust") { tgen_rs } else { tgen_ts });
    let req_cmt = if (al_truthy(&(has_bounds)) && (lang == "py") && al_truthy(&(xar_multi_bound_p(bounds)))) {
        concat("# requires: ", xar_sanitize_comment(bnote, true), "\n")
    } else {
        ""
    };
    let tmpl_acc = if tvars.is_none() {
        None
    } else {
        {
            let base = vec![concat("@template ", string_join(tvars, ", "))];
            if (bnote.len() > 0) {
                xar_append_fast(base, vec![concat("@requires ", xar_sanitize_comment(bnote, true))])
            } else {
                base
            }
        }
    };
    let (has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body) = xar_split_defun_parts_ev(rest, evset);
    let (ret_ty_expr, has_rpred, rpred) = if al_truthy(&(has_ret)) {
    xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx)
} else {
    (None, None, None)
};
    let (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1) = xar_bind_defun_params_keep_used(params, is_macro, env0, stbl_tp, lang);
    let reqs = xar_append_fast(param_reqs, reqs0);
    let ens = (if al_truthy(&(has_rpred)) { cons(rpred, ens0) } else { ens0 });
    let ret_ty = if al_truthy(&(has_ret)) {
        xar_render_type_in(ret_ty_expr, lang, kw, env1, stbl_tp)
    } else {
        None
    };
    let uniq_all = if (al_truthy(&(has_ret)) && al_truthy(&(xar_ty_is_unique_p(ret_ty_expr)))) {
        xar_append_fast(uniq_ps, vec![concat("-> ", ret_ty_expr.to_string())])
    } else {
        uniq_ps
    };
    let cap_s = (if al_truthy(&(has_cap)) { xar_fmt_cap_spec(cap_spec) } else { (if (!evars.is_none()) { string_join(evars, " ") } else { None }) });
    let cap_tag = (if cap_s.is_none() { None } else { vec![concat("@caps ", xar_sanitize_comment(cap_s, true))] });
    let uniq_tag = if uniq_all.is_none() {
        None
    } else {
        vec![concat("@unique ", xar_sanitize_comment(string_join(uniq_all, ", "), true))]
    };
    let ens_env = xar_make_ens_env(env1, lang);
    let dec_s = xar_render_decreases_comments(decs, env1, stbl_tp, lang, None);
    let pstr = (if (lang == "py") { xar_fmt_py_params_ex(pnames, ptypes, has_rest, None) } else { (if (lang == "ts") { xar_fmt_ts_params_ex(pnames, ptypes, has_rest, None) } else { (if (lang == "rust") { xar_fmt_rust_params_ex(pnames, ptypes, has_rest, None) } else { xar_fmt_js_params(pnames, has_rest, None) }) }) });
    let loc_cmt = (if al_truthy(&(in_trait_impl)) { "" } else { (if al_truthy(&(is_macro)) { (if (lang == "py") { "# macro\n" } else { "// macro\n" }) } else { (if al_truthy(&(is_local)) { (if (lang == "py") { "# local\n" } else { "// local\n" }) } else { "" }) }) });
    if (lang == "py") {
        let cap_cmt = xar_render_cap_comment(cap_s, "py");
        let uniq_cmt = xar_render_uniq_comment(uniq_all, "py");
        let ret_ann = (if al_truthy(&(has_ret)) { concat(" -> ", ret_ty) } else { "" });
        let req_s = xar_render_contract_asserts(reqs, "requires", env1, stbl_tp, "py", None);
        let bstr = if ens.is_none() {
            xar_render_stmts(body, "ret", 1, env1, stbl_tp, "py", None)
        } else {
            concat(xar_render_stmts(body, "result", 1, env1, stbl_tp, "py", None), xar_render_contract_asserts(ens, "ensures", ens_env, stbl_tp, "py", None), "    return result\n")
        };
        concat(loc_cmt, req_cmt, cap_cmt, uniq_cmt, "def ", fn_name, tgen_py, "(", pstr, ")", ret_ann, ":\n", dec_s, req_s, bstr, "\n")
    } else if (lang == "js") {
        let ctags = xar_append_fast(
            cap_tag,
            xar_append_fast(
                uniq_tag,
                xar_append_fast(
                    xar_jsdoc_contract_tags(reqs, "requires", env1, stbl_tp, "js", None),
                    xar_jsdoc_contract_tags(ens, "ensures", ens_env, stbl_tp, "js", None)
                )
            )
        );
        let jsdoc = xar_js_jsdoc_tags(pnames, ptypes, has_ret, ret_ty, has_rest, ctags, tmpl_acc);
        let bstr = xar_render_stmts(body, "ret", 1, env1, stbl_tp, lang, None);
        concat(loc_cmt, jsdoc, "function ", fn_name, "(", pstr, ") {\n", dec_s, bstr, "}\n\n")
    } else if (lang == "ts") {
        let exp2 = (if (al_truthy(&(is_local)) || al_truthy(&(in_trait_impl))) { "" } else { "export " });
        let ret_ann = (if al_truthy(&(has_ret)) { ret_ty } else { "unknown" });
        let ctags = xar_append_fast(
            cap_tag,
            xar_append_fast(
                uniq_tag,
                xar_append_fast(
                    xar_jsdoc_contract_tags(reqs, "requires", env1, stbl_tp, "ts", None),
                    xar_jsdoc_contract_tags(ens, "ensures", ens_env, stbl_tp, "ts", None)
                )
            )
        );
        let jsdoc = if ctags.is_none() {
            ""
        } else {
            concat("/** ", xar_sanitize_comment(string_join(ctags, " "), true), " */\n")
        };
        let bstr = xar_render_stmts(body, "ret", 1, env1, stbl_tp, lang, None);
        concat(loc_cmt, jsdoc, exp2, "function ", fn_name, tgen_br, "(", pstr, "): ", ret_ann, " {\n", dec_s, bstr, "}\n\n")
    } else {
        let cap_cmt = xar_render_cap_comment(cap_s, "rust");
        let uniq_cmt = xar_render_uniq_comment(uniq_all, "rust");
        let pub_ = (if (al_truthy(&(is_local)) || al_truthy(&(in_trait_impl))) { "" } else { "pub " });
        let ret_ann = (if al_truthy(&(has_ret)) { ret_ty } else { "Val" });
        let req_s = xar_render_contract_asserts(reqs, "requires", env1, stbl_tp, "rust", None);
        let bstr = if ens.is_none() {
            xar_render_stmts(body, "ret", 1, env1, stbl_tp, "rust", None)
        } else {
            {
                let res_bind = if tail(body).is_none() {
                    concat("    let result = ", xar_indent_cont(xar_render_expr(head(body), env1, stbl_tp, "rust"), "    "), ";\n")
                } else {
                    concat("    let result = {\n", xar_render_stmts(body, "ret", 2, env1, stbl_tp, "rust", None), "    };\n")
                };
                concat(res_bind, xar_render_contract_asserts(ens, "ensures", ens_env, stbl_tp, "rust", None), "    result\n")
            }
        };
        concat(loc_cmt, req_cmt, cap_cmt, uniq_cmt, pub_, "fn ", fn_name, tgen_br, "(", pstr, ") -> ", ret_ann, " {\n", dec_s, req_s, bstr, "}\n\n")
    }
}

/// Render a `def`/`defun`/`def-`/`defun-local` form with optional generic type parameters, gradual
/// types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
pub fn xar_render_defun_env(form: Val, is_local: Val, env0: Val, stbl: Val, lang: Val) -> Val {
    xar_render_defun_env_ex(form, is_local, None, env0, stbl, lang)
}

/// Sanitize struct/variant field names and render their optional gradual types within the active
/// scope.
pub fn xar_prep_struct_fields_in(fields: Val, env: Val, stbl: Val, lang: Val, kw: Val, acc_n: Val, acc_t: Val) -> Val {
    if fields.is_none() {
        (reverse(acc_n), reverse(acc_t))
    } else {
        let (fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let fnm = xar_sanitize_ident(fsym.to_string(), lang, kw);
        let fty = (if al_truthy(&(has_ty)) { xar_render_type_in(ty, lang, kw, env, stbl) } else { None });
        xar_prep_struct_fields_in(tail(fields), env, stbl, lang, kw, cons(fnm, acc_n), cons(fty, acc_t))
    }
}

/// Convert generic type-parameter names into keyword-safe PascalCase identifiers (e.g. `a` -> `A`).
pub fn xar_pascal_tparams(tparams: Val, kw: Val, acc: Val) -> Val {
    if tparams.is_none() {
        reverse(acc)
    } else {
        xar_pascal_tparams(tail(tparams), kw, cons(xar_pascal_ident(head(tparams), kw), acc))
    }
}

/// Render a `struct`/`defstruct` declaration as a frozen Python dataclass, frozen JS class, TS
/// interface, or Rust struct plus its `make_*` constructor.
pub fn xar_render_defstruct_env(form: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (_ssym, sname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cname = xar_lookup_pascal_in(sname_raw, env, stbl, kw, lang);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang);
    let tgen_py = (if tvars.is_none() { "" } else { concat("(Generic[", string_join(tvars, ", "), "])") });
    let tgen_br = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    let fields = xar_struct_fields_ctx(
        form,
        stbl_tp,
        (if tpset.is_none() { HashMap::new() } else { tpset }),
        xar_env_to_mod_ctx(env)
    );
    let (fnames, ftypes) = xar_prep_struct_fields_in(fields, env, stbl_tp, lang, kw, None, None);
    if (lang == "py") {
        let flines = if fnames.is_none() {
            "    pass\n"
        } else {
            xar_pjtr_m_fmt_fields(fnames, ftypes, "object", "    ", "\n", "", None)
        };
        concat("@dataclass(frozen=True)\nclass ", cname, tgen_py, ":\n", flines, "\n")
    } else if (lang == "js") {
        let tmpl = (if tvars.is_none() { "" } else { concat("/** @template ", string_join(tvars, ", "), " */\n") });
        let args = string_join(fnames, ", ");
        let assigns = xar_js_struct_assigns(fnames, None);
        concat(tmpl, "class ", cname, " {\n  constructor(", args, ") {\n", assigns, "    Object.freeze(this);\n  }\n}\n\n")
    } else if (lang == "ts") {
        let flines = xar_pjtr_m_fmt_fields(fnames, ftypes, "unknown", "  readonly ", ";\n", "", None);
        concat("export interface ", cname, tgen_br, " {\n", flines, "}\n\n")
    } else {
        let flines = xar_pjtr_m_fmt_fields(fnames, ftypes, "Val", "    pub ", ",\n", "", None);
        concat("pub struct ", cname, tgen_br, " {\n", flines, "}\n\n", xar_rust_struct_ctor(sname_raw, cname, tgen_br, fnames, ftypes, env, kw))
    }
}

/// Emit the Rust `make_*` struct constructor (the counterpart of the Go and Erlang ones) so rendered
/// `(make-X ...)` calls resolve, skipping it when the program defines that function itself.
pub fn xar_rust_struct_ctor(sname_raw: Val, cname: Val, tgen: Val, fnames: Val, ftypes: Val, env: Val, kw: Val) -> Val {
    let make_raw = concat("make-", sname_raw);
    if (!xar_env_rmap(env).get(make_raw).is_none()) {
        ""
    } else {
        concat("pub fn ", xar_sanitize_ident(make_raw, "rust", kw), tgen, "(", xar_pjtr_m_fmt_fields(fnames, ftypes, "Val", "", "", ", ", None), ") -> ", cname, tgen, " {\n", "    ", cname, " {", (if fnames.is_none() { "" } else { concat(" ", string_join(fnames, ", "), " ") }), "}\n}\n\n")
    }
}

/// Scoped symbol table and rendered spelling of a trait's type variable: inside a Rust trait it is
/// `Self`, every other target binds it to a PascalCase type parameter. Keep top-level `(fn ...)`
/// parameters as `impl Fn(...)` in Rust so trait declarations match their `impl` blocks.
pub fn xar_trait_tp_stbl(tyvar: Val, lang: Val, kw: Val, stbl: Val) -> Val {
    if (tyvar == "") {
        (stbl, "")
    } else {
        let tv = (if (lang == "rust") { "Self" } else { xar_pascal_ident(tyvar, kw) });
        (xar_stbl_with_tpset(stbl, map_put(HashMap::new(), tyvar, tv)), tv)
    }
}

/// Parameter type each target falls back to when a trait method header leaves a parameter untyped.
pub fn xar_trait_dflt_ty(lang: String) -> String {
    if (lang == "py") {
        "object"
    } else if (lang == "rust") {
        "Val"
    } else if (lang == "ts") {
        "unknown"
    } else {
        "any"
    }
}

/// Render one trait method header into `(values name params-str ret-str)` under the trait's scoped
/// type variable, so every target formats the same resolved signature.
pub fn xar_trait_method_sig(d: Val, env: Val, stbl_tp: Val, lang: Val, kw: Val) -> Val {
    let (mraw, params, has_ret, ret) = xar_trait_method_parts(d);
    let (pn, pt) = xar_prep_struct_fields_in(params, env, stbl_tp, lang, kw, None, None);
    (xar_sanitize_ident(mraw, lang, kw), xar_pjtr_m_fmt_fields(pn, pt, xar_trait_dflt_ty(lang), "", "", ", ", None), (if al_truthy(&(has_ret)) { xar_render_type_in(ret, lang, kw, env, stbl_tp) } else { None }))
}

/// Check whether any expression in a proper list mentions `tyvar` inside a compound type.
pub fn xar_ty_list_mentions_sym_p(xs: Val, tyvar: String) -> bool {
    if (!pairp(xs)) {
        None
    } else if al_truthy(&(xar_ty_mentions_sym_nested_p(head(xs), tyvar, None))) {
        true
    } else {
        xar_ty_list_mentions_sym_p(tail(xs), tyvar)
    }
}

/// Check whether a raw type expression mentions `tyvar` inside a compound type (not bare at top
/// level), the case where Rust requires `where Self: Sized` on a trait method item.
pub fn xar_ty_mentions_sym_nested_p(ty: Val, tyvar: String, top: bool) -> bool {
    if (tyvar == "") {
        None
    } else if symbolp(ty) {
        if al_truthy(&(top)) {
            None
        } else {
            let (_isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
            (nm == tyvar)
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        if al_truthy(&(xar_str_eq2(hn, "fn", "function"))) {
            let args = tail(ty);
            al_or(
                (if pairp(args) { xar_ty_list_mentions_sym_p(head(args), tyvar) } else { None }),
                || if pairp(args) {
                    if pairp(tail(args)) {
                        xar_ty_mentions_sym_nested_p(head(tail(args)), tyvar, None)
                    } else {
                        None
                    }
                } else {
                    None
                }
            )
        } else {
            xar_ty_list_mentions_sym_p(tail(ty), tyvar)
        }
    } else if pairp(ty) {
        xar_ty_list_mentions_sym_p(ty, tyvar)
    } else {
        None
    }
}

/// Check whether any parameter of a trait method header mentions `tyvar` inside a compound type.
pub fn xar_params_mention_sym_nested_p(params: Val, tyvar: String) -> bool {
    if (!pairp(params)) {
        None
    } else {
        let (_ps, has_ty, ty) = xar_split_typed_item(head(params));
        if (al_truthy(&(has_ty)) && al_truthy(&(xar_ty_mentions_sym_nested_p(ty, tyvar, true)))) {
            true
        } else {
            xar_params_mention_sym_nested_p(tail(params), tyvar)
        }
    }
}

/// True when a Rust trait method needs `where Self: Sized` because `Self` appears inside a compound
/// type such as `[Self; N]` or `impl Fn(Self, ...) -> R`.
pub fn xar_trait_method_needs_sized_p(d: Val, tyvar: String) -> bool {
    if (tyvar == "") {
        None
    } else {
        let (_m, params, has_ret, ret) = xar_trait_method_parts(d);
        al_or(
            xar_params_mention_sym_nested_p(params, tyvar),
            || (if al_truthy(&(has_ret)) { xar_ty_mentions_sym_nested_p(ret, tyvar, true) } else { None })
        )
    }
}

/// One-line note repeated on every rendered trait so a reviewer sees that dispatch is resolved at
/// compile time and costs nothing at run time.
pub fn xar_trait_note(tname: String) -> String {
    concat("Alien trait ", tname, ": statically monomorphized, zero runtime dispatch.")
}

/// Join one parameter's Wave-T9C constraints with a target separator, rendering each trait name in `env`
/// the way that target spells the trait itself.
pub fn xar_bounds_join(cs: Val, env: Val, stbl: Val, kw: Val, lang: String, sep: String, acc: XarStrlist) -> String {
    if cs.is_none() {
        string_join(reverse(acc), sep)
    } else {
        xar_bounds_join(tail(cs), env, stbl, kw, lang, sep, cons(xar_trait_pascal_in(head(cs), env, stbl, kw, lang), acc))
    }
}

/// Render a Python PEP 695 type-parameter list, carrying a single constraint as the parameter's bound
/// (Python has no intersection bound, so several constraints stay in the `requires` comment).
pub fn xar_py_tgen(tvars: Val, bounds: Val, env: Val, stbl: Val, kw: Val, acc: XarStrlist) -> String {
    if tvars.is_none() {
        if acc.is_none() {
            ""
        } else {
            concat("[", string_join(reverse(acc), ", "), "]")
        }
    } else {
        let cs = (if bounds.is_none() { None } else { head(bounds) });
        xar_py_tgen(tail(tvars), (if bounds.is_none() { None } else { tail(bounds) }), env, stbl, kw, cons(
            if ((!cs.is_none()) && tail(cs).is_none()) {
                concat(head(tvars), ": ", xar_trait_pascal_in(head(cs), env, stbl, kw, "py"))
            } else {
                head(tvars)
            },
            acc
        ))
    }
}

/// Render a TypeScript (`A extends Ord & Eq`) or Rust (`A: Ord + Eq`) angle-bracket type-parameter
/// list from the declaration's constraints.
pub fn xar_br_tgen(tvars: Val, bounds: Val, env: Val, stbl: Val, kw: Val, lang: String, acc: XarStrlist) -> String {
    if tvars.is_none() {
        if acc.is_none() {
            ""
        } else {
            concat("<", string_join(reverse(acc), ", "), ">")
        }
    } else {
        let cs = (if bounds.is_none() { None } else { head(bounds) });
        let is_ts = (lang == "ts");
        let txt = if cs.is_none() {
            head(tvars)
        } else {
            concat(head(tvars), (if al_truthy(&(is_ts)) { " extends " } else { ": " }), xar_bounds_join(cs, env, stbl, kw, lang, (if al_truthy(&(is_ts)) { " & " } else { " + " }), None), (if al_truthy(&(is_ts)) { "" } else { " + Clone" }))
        };
        xar_br_tgen(tail(tvars), (if bounds.is_none() { None } else { tail(bounds) }), env, stbl, kw, lang, cons(txt, acc))
    }
}

/// Spell a declaration's constraints as `A: Ord, B: Show` in `env` for comment and JSDoc tags.
pub fn xar_bounds_note_in(tvars: Val, bounds: Val, env: Val, stbl: Val, kw: Val, lang: String, acc: XarStrlist) -> String {
    if tvars.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let cs = (if bounds.is_none() { None } else { head(bounds) });
        xar_bounds_note_in(tail(tvars), (if bounds.is_none() { None } else { tail(bounds) }), env, stbl, kw, lang, if cs.is_none() {
            acc
        } else {
            cons(concat(head(tvars), ": ", xar_bounds_join(cs, env, stbl, kw, lang, " + ", None)), acc)
        })
    }
}

/// Spell a declaration's constraints as `A: Ord, B: Show` without module scope.
pub fn xar_bounds_note(tvars: Val, bounds: Val, stbl: Val, kw: Val, acc: XarStrlist) -> String {
    xar_bounds_note_in(tvars, bounds, None, stbl, kw, "py", acc)
}

/// True when some parameter carries more than one constraint, the case Python and TypeScript explain
/// in a comment instead of a single bound.
pub fn xar_multi_bound_p(bounds: Val) -> bool {
    if bounds.is_none() {
        None
    } else if ((!head(bounds).is_none()) && (!tail(head(bounds)).is_none())) {
        true
    } else {
        xar_multi_bound_p(tail(bounds))
    }
}

/// Emit `export let <m>: any;` stubs inside a TS trait's namespace when its forwarder will be
/// assigned from another module's namespace (`(a as any).show = ...`), ensuring the namespace is
/// instantiated at runtime and `<m>` is a declared member.
pub fn xar_ts_ext_fwd_decls(mlows: Val, tkey: String, stbl: Val, kw: Val, acc: XarStrlist) -> String {
    if mlows.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let mlow = head(mlows);
        xar_ts_ext_fwd_decls(tail(mlows), tkey, stbl, kw, if al_truthy(&(xar_trait_owns_method_p(tkey, mlow, stbl))) {
            cons(concat("export let ", xar_sanitize_ident(mlow, "ts", kw), ": any;\n"), acc)
        } else {
            acc
        })
    }
}

/// Render a Wave-T9C `(trait (Ord a) ...)` declaration as a Python `Protocol`, a JSDoc typedef, a
/// TypeScript interface or a Rust trait, carrying Wave-T11 `:super` supertraits and default methods.
pub fn xar_render_trait_env(f: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (traw, tyvar) = xar_trait_hdr(f);
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let tkey = xar_resolve_trait_key_env(traw, env, stbl);
    let tname = xar_trait_pascal_in(traw, env, stbl, kw, lang);
    let ms = xar_trait_methods(f);
    let note = xar_sanitize_comment(xar_trait_note(tname), true);
    let sups = xar_map_list(
        xar_trait_super_raws(f),
        (|r| {
            xar_trait_pascal_in(r, env, stbl, kw, lang)
        })
    );
    let (stbl_tp0, tv) = xar_trait_tp_stbl(tyvar, lang, kw, stbl);
    let stbl_tp = map_put((if stbl_tp0.is_none() { HashMap::new() } else { stbl_tp0 }), "__cur_trait_form", f);
    let body = xar_pjtr_m_trait_methods(ms, tyvar, env, stbl_tp, lang, kw, None);
    let sup_app = (|s| {
        if (tv == "") {
            s
        } else {
            concat(s, (if (lang == "py") { "[" } else { "<" }), tv, (if (lang == "py") { "]" } else { ">" }))
        }
    });
    let dcomp = xar_trait_defaults_companion(f, tname, env, stbl, lang, kw);
    if (lang == "py") {
        concat("# ", note, "\n", "class ", tname, (if (tv == "") { "" } else { concat("[", tv, "]") }), "(", (if sups.is_none() { "" } else { concat(string_join(xar_map_list(sups, sup_app), ", "), ", ") }), "Protocol):\n", (if (body.len() == 0) { "    pass\n" } else { body }), "\n")
    } else if (lang == "js") {
        concat("/**\n * ", note, "\n", (if (tv == "") { "" } else { concat(" * @template ", tv, "\n") }), " * @typedef {Object} ", tname, "\n", bytes_concat(
            xar_map_list(
                sups,
                (|s| {
                    concat(" * @see ", s, " supertrait: every ", tname, " impl also implements ", sup_app(s), "\n")
                })
            )
        ), body, " */\n\n", dcomp)
    } else if (lang == "ts") {
        let recs = xar_trait_impl_recs(tkey, stbl);
        let lmod = (if recs.is_none() { None } else { xar_impl_rec_mod(xar_list_last(recs)) });
        let ext_decls = if ((!cm.is_none()) && (!lmod.is_none()) && (!(lmod == cm))) {
            xar_ts_ext_fwd_decls(xar_trait_method_lows(f, xar_trait_impls(tkey, stbl)), tkey, stbl, kw, None)
        } else {
            ""
        };
        concat("/** ", note, " */\n", "export interface ", tname, (if (tv == "") { "" } else { concat("<", tv, " = unknown>") }), if sups.is_none() {
            ""
        } else {
            concat(" extends ", string_join(xar_map_list(sups, sup_app), ", "))
        }, " {\n", body, "}\n\n", dcomp, (if (ext_decls.len() == 0) { "" } else { concat(ext_decls, "\n") }))
    } else {
        let recs = xar_trait_impl_recs(tkey, stbl);
        let fwd = if ((!recs.is_none()) && (!(al_truthy(&(xar_trait_has_impl_in_mod_p(cm, recs)))))) {
            xar_rust_trait_forwarders(tkey, env, stbl)
        } else {
            ""
        };
        concat("// ", note, "\n", "pub trait ", tname, (if sups.is_none() { "" } else { concat(": ", string_join(sups, " + ")) }), " {\n", body, "}\n\n", fwd)
    }
}

/// Identifier-safe label of an impl's concrete type resolved in `env`/`stbl` (`i64`, `m_pt`, `n_pt`),
/// keeping impl-record labels distinct across modules that implement one trait for same-named types.
pub fn xar_impl_ty_label_in(ty: Val, env: Val, stbl: Val) -> String {
    xar_label_ident(xar_ty_expr_label_in(ty, env, stbl))
}

/// Default method definition of trait method header `d` in the trait being rendered, or `nil`.
pub fn xar_trait_dflt_of(d: Val, stbl: Val) -> Val {
    let tf = (if stbl.is_none() { None } else { stbl.get("__cur_trait_form") });
    if tf.is_none() {
        None
    } else {
        let mlow = string_downcase(head(d).to_string());
        head(xar_filter(
            xar_trait_defaults(tf),
            (|x| {
                (string_downcase(head(tail(x)).to_string()) == mlow)
            })
        ))
    }
}

/// Render a default method inside its trait: a Rust default trait method carrying the real body, or a
/// concrete Python `Protocol` method delegating to the shared default function.
pub fn xar_trait_default_method_code(d: Val, dd: Val, nm: String, ps: String, rt: Val, env: Val, stbl: Val, lang: String, kw: Val) -> String {
    let tf = stbl.get("__cur_trait_form");
    let params = head(tail(d));
    let args = string_join(
        xar_map_list(
            xar_param_syms(xar_strip_rest_marker(params, None), None),
            (|p| {
                xar_sanitize_ident(p.to_string(), lang, kw)
            })
        ),
        ", "
    );
    let (traw, _tv) = xar_trait_hdr(tf);
    if (lang == "py") {
        concat("    def ", nm, "(self", (if (ps.len() == 0) { "" } else { concat(", ", ps) }), ")", (if rt.is_none() { "" } else { concat(" -> ", rt) }), ":\n", "        return ", xar_render_expr(
            xar_trait_default_ref(tf, string_downcase(head(tail(dd)).to_string())),
            env,
            stbl,
            lang
        ), "(", args, ")\n")
    } else {
        concat("    fn ", nm, "(", ps, ") -> ", (if rt.is_none() { "Val" } else { rt }), " where Self: Sized + Clone {\n", xar_rust_default_body(tf, dd, env, stbl), "    }\n")
    }
}

/// Real body of a Rust default trait method: render the default itself with the trait's type
/// variable scoped as `Self`, bounded by the trait and its transitive supertraits, so every trait call
/// resolves through `Self::`; only the generated header line is dropped, the body is kept verbatim.
pub fn xar_rust_default_body(tf: Val, dd: Val, env: Val, stbl: Val) -> String {
    let (_traw, tyvar) = xar_trait_hdr(tf);
    let lookup = (|tl| {
        xar_trait_form_of(tl, stbl)
    });
    let st0 = map_del(map_del(stbl, "__cur_trait_form"), "__cur_tpset");
    let st1 = if (tyvar == "") {
        map_put(st0, "__in_trait_impl", true)
    } else {
        map_put(map_put(map_put(st0, "__outer_tparams", vec![xar_trait_self_bound(tf, head(tail(head(tail(tf)))), lookup)]), "__outer_tp_names", map_put(HashMap::new(), tyvar, "Self")), "__in_trait_impl", true)
    };
    let code = xar_render_defun_env(cons(sym("def"), tail(dd)), None, env, st1, "rust");
    let open = string_find(code, " {\n", 0);
    let inner = if (open < 0) {
        ""
    } else {
        xar_trim_trailing_blank((&code[al_wrap((open + 3))..code.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    };
    let n = inner.len();
    let inner2 = if ((n >= 2) &&
            ((&inner[al_wrap((n - 2))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "}\n")) {
        (&inner[0..al_wrap((n - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        inner
    };
    xar_indent_block(inner2, "    ")
}

/// Companion object listing a trait's default methods in JavaScript and TypeScript, the base an impl
/// that omits a method reaches through its stub (TypeScript lists only defaults homed in the trait's own
/// namespace, since a module-private function in another namespace is not visible there).
pub fn xar_trait_defaults_companion(f: Val, tname: String, env: Val, stbl: Val, lang: String, kw: Val) -> String {
    let ds = xar_filter(
        xar_trait_defaults(f),
        (|d| {
            (!((lang == "ts") &&
                (string_find(
                    (xar_trait_default_ref(f, string_downcase(head(tail(d)).to_string()))).to_string(),
                    "/",
                    0
                ) >= 0)))
        })
    );
    if ds.is_none() {
        ""
    } else {
        let (traw, _tv) = xar_trait_hdr(f);
        let tlow = string_downcase(traw);
        let ents = string_join(
            xar_map_list(
                ds,
                (|d| {
                    let ml = string_downcase(head(tail(d)).to_string());
                    concat(xar_sanitize_ident(ml, lang, kw), ": ", xar_render_expr(xar_trait_default_ref(f, ml), env, stbl, lang))
                })
            ),
            ", "
        );
        if (lang == "ts") {
            concat("/** Default methods of ", tname, ": an impl omitting one forwards here. */\n", "export const ", xar_t11_fresh(concat(tname, "Defaults"), stbl), " = { ", ents, " } as const;\n\n")
        } else {
            concat("/** Default methods of ", tname, ": an impl omitting one forwards here. */\n", "const ", xar_t11_fresh(concat(tname, "Defaults"), stbl), " = Object.freeze({ ", ents, " });\n\n")
        }
    }
}

/// Identifier-safe label of an impl's concrete type (`i64`, `point`, `list_i64`), the stem that keeps
/// several impls of one trait distinct in every target namespace.
pub fn xar_impl_ty_label(ty: Val) -> String {
    xar_label_ident(xar_ty_expr_label(ty))
}

/// Name of the object, class or dictionary one impl renders to (`Ord_i64`, `M__Ord_i64`, `A__Show_m_pt`).
pub fn xar_impl_label_in(tkey: String, tname: String, ty: Val, env: Val, stbl: Val, kw: Val, lang: String) -> String {
    let tmod = xar_key_mod(tkey);
    let tbase = xar_key_base(tkey);
    let stem = if ((lang == "ts") && (!tmod.is_none()) && (!(xar_env_curmod(env) == tmod))) {
        {
            let hit = (if stbl.is_none() { None } else { stbl.get(concat("__trait_pascal_", tkey)) });
            let pbase = xar_fix_ident_head(
                (if hit.is_none() { xar_pascal_loop(tbase, 0, tbase.len(), true, None) } else { hit }),
                kw
            );
            xar_fix_ident_head(concat(xar_mod_pascal_pfx(tmod, kw), "__", pbase), kw)
        }
    } else {
        tname
    };
    xar_t11_fresh(concat(stem, "_", xar_impl_ty_label_in(ty, env, stbl)), stbl)
}

/// TypeScript getters exposing the supertrait methods an impl object owes its declared `extends`
/// interface: each reads the same type's supertrait impl object (or factory call) lazily, so the object
/// type-checks against `Sub<T>` regardless of declaration order.
pub fn xar_ts_super_getters(f: Val, tf: Val, ty: Val, tpset: Val, env: Val, stbl: Val, kw: Val) -> XarStrlist {
    let lab = xar_ty_expr_label(ty);
    let lookup = (|tl| {
        xar_trait_form_of(tl, stbl)
    });
    xar_ts_super_getters_loop(xar_trait_super_closure(tf, lookup), lab, tpset, env, stbl, kw, None)
}

/// Accumulate getters per supertrait of `xar-ts-super-getters`, resolving each supertrait and its
/// impl through `env` so a module-scoped supertrait is found under its canonical key.
// local
fn xar_ts_super_getters_loop(raws: Val, lab: String, tpset: Val, env: Val, stbl: Val, kw: Val, acc: Val) -> Val {
    if raws.is_none() {
        reverse(acc)
    } else {
        let r = head(raws);
        let skey = xar_resolve_trait_key_env(r, env, stbl);
        let sf = xar_trait_form_of(skey, stbl);
        let hit = head(xar_filter(
            xar_trait_impls(skey, stbl),
            (|i| {
                let (_t, ity) = xar_impl_hdr(i);
                (xar_ty_expr_label(ity) == lab)
            })
        ));
        if (sf.is_none() || hit.is_none()) {
            xar_ts_super_getters_loop(tail(raws), lab, tpset, env, stbl, kw, acc)
        } else {
            let (_t, ity) = xar_impl_hdr(hit);
            let cs = xar_impl_cons(hit);
            let obj0 = xar_impl_label_in(skey, xar_trait_pascal_in(r, env, stbl, kw, "ts"), ity, env, stbl, kw, "ts");
            let obj = if cs.is_none() {
                obj0
            } else {
                concat(obj0, "<", string_join(
                    xar_map_list(
                        cs,
                        (|c| {
                            let v = string_downcase(head(c).to_string());
                            al_map_get_or(tpset, v, xar_pascal_ident(v, kw))
                        })
                    ),
                    ", "
                ), ">()")
            };
            let gets = xar_map_list(
                xar_trait_methods(sf),
                (|d| {
                    let m = xar_sanitize_ident(string_downcase(head(d).to_string()), "ts", kw);
                    concat("get ", m, "() { return ", obj, ".", m, "; }")
                })
            );
            xar_ts_super_getters_loop(tail(raws), lab, tpset, env, stbl, kw, xar_rev_append(gets, acc))
        }
    }
}

/// Render the member definitions of an impl as ordinary top-level functions under their per-impl
/// names, which every target without overloading calls through.
pub fn xar_render_impl_bodies(ds: Val, env: Val, stbl: Val, lang: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_render_impl_bodies(tail(ds), env, stbl, lang, cons(xar_render_defun_env(head(ds), None, env, stbl, lang), acc))
    }
}

/// Render the Rust `impl Trait for Type` items by emitting each member inside the block with its
/// source name, so calls through the trait bound resolve to these associated functions.
pub fn xar_render_impl_rust_items(ds: Val, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let code = xar_render_defun_env(head(ds), None, env, map_put(stbl, "__in_trait_impl", true), "rust");
        xar_render_impl_rust_items(tail(ds), env, stbl, cons(xar_indent_block(code, "    "), acc))
    }
}

/// Rendered name of one per-impl function defined in `imod`, as referenced from `emit-mod`.
pub fn xar_impl_fn_name_for(raw: String, imod: Val, emit_mod: Val, lang: String, kw: Val) -> String {
    let base = xar_sanitize_ident(raw, lang, kw);
    if (al_truthy(&(xar_str_eq2(lang, "py", "js"))) && (!imod.is_none())) {
        xar_fix_ident_head(concat(xar_mod_flat_pfx(imod, lang, kw), "__", base), kw)
    } else if ((lang == "ts") && (!imod.is_none()) && (!(imod == emit_mod))) {
        concat(xar_fmt_mod_path(imod, "ts", kw), ".", base)
    } else {
        base
    }
}

/// Rust items of one impl: user members only (an inherited default is reached through the trait's
/// own default method); a parameterized impl's type parameters are scoped and bounded around each
/// member without being redeclared on it, since the `impl<...>` line declares them.
pub fn xar_render_impl_rust_items_of(f: Val, env: Val, stbl: Val) -> String {
    let cs = xar_impl_cons(f);
    let ds = xar_filter(
        xar_impl_members(f),
        (|d| {
            (!(al_truthy(&(xar_impl_member_stub_p(f, d)))))
        })
    );
    let st = if cs.is_none() {
        stbl
    } else {
        map_put((if stbl.is_none() { HashMap::new() } else { stbl }), "__outer_tparams", cs)
    };
    xar_render_impl_rust_items(ds, env, st, None)
}

/// Entries of a TypeScript impl object: lazy supertrait getters, then the impl's own members.
pub fn xar_ts_impl_entries(f: Val, ty: Val, tbl: Val, tpset: Val, env: Val, stbl: Val, kw: Val) -> String {
    let (traw, _ty) = xar_impl_hdr(f);
    let tf = xar_trait_form_of(xar_resolve_trait_key_env(traw, env, stbl), stbl);
    let gets = (if tf.is_none() { None } else { xar_ts_super_getters(f, tf, ty, tpset, env, stbl, kw) });
    let own = (if tbl.is_none() { None } else { vec![xar_impl_obj_entries(tbl, None)] });
    string_join(xar_append_fast(gets, own), ", ")
}

/// Lowercased type-parameter names of a parameterized impl mapped to their rendered names.
pub fn xar_impl_tpset_of(tvars: Val, f: Val) -> Val {
    xar_impl_tpset_loop(xar_impl_cons(f), tvars, HashMap::new())
}

/// Rendered type-parameter names and constraint lists of a parameterized impl, plus the symbol table
/// that resolves those parameters while its type and members render.
pub fn xar_impl_tparams(f: Val, stbl: Val, lang: String, kw: Val) -> Val {
    let cs = xar_impl_cons(f);
    let tvars = xar_map_list(
        cs,
        (|c| {
            xar_pascal_ident(string_downcase(head(c).to_string()), kw)
        })
    );
    let bounds = xar_map_list(
        cs,
        (|c| {
            xar_map_list(
                tail(c),
                (|b| {
                    string_downcase(b.to_string())
                })
            )
        })
    );
    let tpset = xar_impl_tpset_loop(cs, tvars, HashMap::new());
    (tvars, bounds, (if cs.is_none() { stbl } else { xar_stbl_with_tpset(stbl, tpset) }))
}

/// Map each lowercased impl type parameter to its rendered name.
// local
fn xar_impl_tpset_loop(cs: Val, tvars: Val, m: Val) -> Val {
    if (cs.is_none() || tvars.is_none()) {
        m
    } else {
        xar_impl_tpset_loop(tail(cs), tail(tvars), map_put(m, string_downcase(head(head(cs)).to_string()), head(tvars)))
    }
}

/// Rendered name of one per-impl function in a target, resolved through the active scope so a trait
/// inside an inline module gets the same flattened module prefix its definitions carry.
pub fn xar_impl_fn_name(raw: String, env: Val, stbl: Val, lang: Val, kw: Val) -> String {
    let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
    xar_impl_fn_name_for(raw, cm, cm, lang, kw)
}

/// Pair every impl member with its canonical per-impl function name in `env` for the impl dictionary.
pub fn xar_impl_member_names_in(f: Val, tkey: String, env: Val, lang: Val, kw: Val) -> XarStrlist {
    let (_traw, ty) = xar_impl_hdr(f);
    let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
    let base = xar_impl_base_raw_in(tkey, cm, ty);
    xar_map_list(
        xar_impl_members(f),
        (|d| {
            xar_impl_fn_name_for(concat(base, "-", string_downcase(xar_impl_member_name(d))), cm, cm, lang, kw)
        })
    )
}

/// Format the `cmp: ord_i64_cmp` style member table one impl exposes, the shared body of the Python
/// class, the frozen JavaScript object and the TypeScript dictionary.
pub fn xar_impl_member_table(ds: Val, nms: Val, lang: Val, kw: Val, acc: Val) -> Val {
    if ds.is_none() {
        reverse(acc)
    } else {
        let mn = xar_sanitize_ident(string_downcase(xar_impl_member_name(head(ds))), lang, kw);
        xar_impl_member_table(tail(ds), tail(nms), lang, kw, cons(cons(mn, head(nms)), acc))
    }
}

/// Emit Python `name = staticmethod(fn)` bindings for one impl.
pub fn xar_impl_py_binds(tbl: Val, acc: XarStrlist) -> String {
    if tbl.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_impl_py_binds(tail(tbl), cons(concat("    ", head(head(tbl)), " = staticmethod(", tail(head(tbl)), ")\n"), acc))
    }
}

/// Emit `name: fn` object entries for one impl (JavaScript and TypeScript).
pub fn xar_impl_obj_entries(tbl: Val, acc: XarStrlist) -> String {
    if tbl.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_impl_obj_entries(tail(tbl), cons(concat(head(head(tbl)), ": ", tail(head(tbl))), acc))
    }
}

/// True when `f` is the last registered impl of its trait, the point at which the monomorphic
/// forwarders covering every impl can be emitted.
pub fn xar_impl_is_last_p(f: Val, impls: Val) -> bool {
    if impls.is_none() {
        true
    } else if tail(impls).is_none() {
        (f == head(impls))
    } else {
        xar_impl_is_last_p(f, tail(impls))
    }
}

/// True when every byte of a rendered type name is identifier-safe, the condition for using it in a
/// generated `isinstance` or `instanceof` test.
pub fn xar_ident_like_p(s: String) -> bool {
    (
        (s.len() > 0) &&
        ((s == xar_label_ident(s)) && (!((al_at(s, 0) >= 48) && (al_at(s, 0) <= 57))))
    )
}

/// Clone the identifier arguments of a Rust call that goes through a trait bound: an Alien value
/// stays usable after it is passed, while Rust would move it out of the caller.
pub fn xar_rust_clone_bound_args(vals: Val, acc: XarStrlist) -> XarStrlist {
    if vals.is_none() {
        reverse(acc)
    } else {
        xar_rust_clone_bound_args(tail(vals), cons(
            if al_truthy(&(xar_ident_like_p(head(vals)))) {
                concat(head(vals), ".clone()")
            } else {
                head(vals)
            },
            acc
        ))
    }
}

/// Head label of a concrete impl type (`i64`, `list`, `point`), the part a runtime test keys on.
pub fn xar_ty_head_label(ty: Val) -> String {
    if symbolp(ty) {
        string_downcase(ty.to_string())
    } else if (pairp(ty) && symbolp(head(ty))) {
        string_downcase(head(ty).to_string())
    } else {
        ""
    }
}

/// Extract the lowercased element type head of a parameterized container (`(vec i64 3)` -> `"i64"`),
/// or `""` when untyped or not a sequence container.
pub fn xar_ty_elem_head(ty: Val) -> String {
    if (pairp(ty) && symbolp(head(ty)) && pairp(tail(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        if ((hn == "vec") || (hn == "pvec") || (hn == "list")) {
            xar_ty_head_label(head(tail(ty)))
        } else {
            ""
        }
    } else {
        ""
    }
}

/// Append a Python first-element type check for typed sequence containers so `(vec i64 4)` and
/// `(f64-vec 4)` stay disjoint regardless of impl declaration order.
pub fn xar_py_elem_guard(base: String, vn: String, elem: String) -> String {
    if (elem == "f64") {
        concat(base, " and (len(", vn, ") == 0 or isinstance(", vn, "[0], float))")
    } else if (elem == "i64") {
        concat(base, " and (len(", vn, ") == 0 or (isinstance(", vn, "[0], int) and not isinstance(", vn, "[0], bool)))")
    } else if (elem == "str") {
        concat(base, " and (len(", vn, ") == 0 or isinstance(", vn, "[0], str))")
    } else if (elem == "bool") {
        concat(base, " and (len(", vn, ") == 0 or ", vn, "[0] is None or isinstance(", vn, "[0], bool))")
    } else if (elem == "sym") {
        concat(base, " and (len(", vn, ") == 0 or isinstance(", vn, "[0], _AlSym))")
    } else {
        base
    }
}

/// Append an optional length guard for sized vector types in Python, JS, and TS dispatchers.
pub fn xar_impl_len_guard(base: String, vn: String, vlen: i64, lang: String) -> String {
    if (vlen < 0) {
        base
    } else if (lang == "py") {
        concat(base, " and len(", vn, ") == ", vlen.to_string())
    } else {
        concat(base, " && ", vn, ".length === ", vlen.to_string())
    }
}

/// Resolve a concrete impl type head label (`point`, `color`, `m/color`) to its canonical struct or
/// ADT key in `stbl` (handling current module, import aliases, and unqualified imports), or `nil`.
pub fn xar_impl_resolve_tkey(tlab: String, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || (tlab.len() == 0)) {
        None
    } else {
        let n = tlab.len();
        let sl = xar_last_slash_loop(tlab, 0, n, -1);
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&tlab[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let meml = string_downcase((&tlab[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let al = (if env.is_none() { None } else { xar_env_aliases(env) });
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            let qk = concat(tm, "/", meml);
            if (stbl.contains_key(concat("__is_struct_", qk)) || stbl.contains_key(concat("__adt_vraws_", qk))) {
                qk
            } else {
                None
            }
        } else {
            let cm = (if env.is_none() { None } else { xar_env_curmod(env) });
            let uq = (if env.is_none() { None } else { xar_env_unqual(env) });
            let tm = (if uq.is_none() { None } else { uq.get(tlab) });
            let ck = (if cm.is_none() { None } else { concat(cm, "/", tlab) });
            let uk = (if tm.is_none() { None } else { concat(tm, "/", tlab) });
            if ((!ck.is_none()) &&
                (stbl.contains_key(concat("__is_struct_", ck)) || stbl.contains_key(concat("__adt_vraws_", ck)))) {
                ck
            } else if ((!uk.is_none()) &&
                (stbl.contains_key(concat("__is_struct_", uk)) || stbl.contains_key(concat("__adt_vraws_", uk)))) {
                uk
            } else if (stbl.contains_key(concat("__is_struct_", tlab)) ||
                stbl.contains_key(concat("__adt_vraws_", tlab))) {
                tlab
            } else {
                None
            }
        }
    }
}

/// Recognize primitive JS/TS type keywords that are never valid right-hand operands of `instanceof`.
pub fn xar_js_prim_tyname_p(s: String) -> bool {
    (
        (s == "string") ||
        (
            (s == "number") ||
            (
                (s == "boolean") ||
                (
                    (s == "bigint") ||
                    (
                        (s == "symbol") ||
                        (
                            (s == "object") ||
                            (
                                (s == "unknown") ||
                                ((s == "any") || ((s == "void") || ((s == "never") || ((s == "null") || (s == "undefined")))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Extract the declaring module prefix of a resolved struct/ADT key (`geo/color` -> `"geo"`),
/// returning `nil` for top-level types (including bar-escaped slash names like `|V/a|`).
pub fn xar_tkey_mod(tkey: String, stbl: Val) -> Val {
    let sl = xar_last_slash_loop(tkey, 0, tkey.len(), -1);
    if ((sl > 0) &&
        (al_wrap((sl + 1)) < tkey.len()) &&
        al_truthy(&(xar_mod_has_type_p(
            (&tkey[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            (&tkey[al_wrap((sl + 1))..tkey.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            stbl
        )))) {
        (&tkey[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        None
    }
}

/// Render the Python class names of one ADT's variants for an `isinstance(x, (...))` guard.
pub fn xar_py_adt_variant_names(vraws: Val, tmod: Val, env: Val, stbl: Val, kw: Val, acc: Val) -> Val {
    if (!pairp(vraws)) {
        reverse(acc)
    } else {
        let vraw = head(vraws);
        let qname = (if tmod.is_none() { vraw } else { concat(tmod, "/", vraw) });
        let nm = xar_lookup_pascal_in(qname, env, stbl, kw, "py");
        xar_py_adt_variant_names(tail(vraws), tmod, env, stbl, kw, cons(nm, acc))
    }
}

/// Build a JS/TS tag-discriminant test checking `vn.<dtag> === "<Variant>"` across every variant
/// of a declared ADT, honoring flattened module tags in JS and namespace-local tags in TS.
pub fn xar_js_adt_tag_checks(vraws: Val, tmod: Val, vn: String, dtag: String, lang: String, env: Val, stbl: Val, kw: Val, acc: Val) -> Val {
    if (!pairp(vraws)) {
        reverse(acc)
    } else {
        let vraw = head(vraws);
        let cname = if (lang == "ts") {
            {
                let qlow = (if tmod.is_none() { string_downcase(vraw) } else { concat(tmod, "/", string_downcase(vraw)) });
                let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", qlow)) });
                let base = (if hit.is_none() { xar_pascal_loop(vraw, 0, vraw.len(), true, None) } else { hit });
                xar_fix_ident_head(base, kw)
            }
        } else {
            xar_lookup_pascal_in(
                (if tmod.is_none() { vraw } else { concat(tmod, "/", vraw) }),
                env,
                stbl,
                kw,
                lang
            )
        };
        xar_js_adt_tag_checks(tail(vraws), tmod, vn, dtag, lang, env, stbl, kw, cons(concat(vn, ".", dtag, " === \"", cname, "\""), acc))
    }
}

/// Lexicographical byte-order less-than comparison on strings, used to canonicalize TS struct field sets.
pub fn xar_str_lt_loop(a: String, b: String, i: i64) -> bool {
    if (i >= b.len()) {
        None
    } else if (i >= a.len()) {
        true
    } else if (al_at(a, i) < al_at(b, i)) {
        true
    } else if (al_at(a, i) > al_at(b, i)) {
        None
    } else {
        xar_str_lt_loop(a, b, al_wrap((i + 1)))
    }
}

/// Insert a string into an ascending-sorted list without duplicates.
pub fn xar_str_insert_sorted(s: String, xs: Val) -> Val {
    if xs.is_none() {
        vec![s]
    } else if (s == head(xs)) {
        xs
    } else if al_truthy(&(xar_str_lt_loop(s, head(xs), 0))) {
        cons(s, xs)
    } else {
        cons(head(xs), xar_str_insert_sorted(s, tail(xs)))
    }
}

/// Sort and deduplicate the sanitized TypeScript field names of a declared struct.
pub fn xar_ts_sort_field_names(fnames: Val, kw: Val, acc: Val) -> Val {
    if (!pairp(fnames)) {
        acc
    } else {
        let raw = (if symbolp(head(fnames)) { head(fnames).to_string() } else { head(fnames) });
        let fnm = xar_sanitize_ident(raw, "ts", kw);
        xar_ts_sort_field_names(tail(fnames), kw, xar_str_insert_sorted(fnm, acc))
    }
}

/// Canonical sorted field-name set signature for a TypeScript struct entry (or `nil` for non-structs),
/// used to detect indistinguishable structural interfaces across multi-impl trait dispatchers.
pub fn xar_ts_entry_struct_sig(e: Val, env: Val, stbl: Val) -> Val {
    let eenv = al_vec_get_or(e, 5, env);
    let tlab = al_at(e, 1);
    let tkey = xar_impl_resolve_tkey(tlab, eenv, stbl);
    if ((!tkey.is_none()) && stbl.contains_key(concat("__is_struct_", tkey))) {
        let kw = (if eenv.is_none() { None } else { xar_env_kw(eenv) });
        let fnames = stbl.get(tkey);
        let sorted = xar_ts_sort_field_names(fnames, kw, None);
        concat("S:", string_join(sorted, ","))
    } else {
        None
    }
}

/// Map each TypeScript struct field-set signature across `entries` to the list of struct type names
/// sharing that exact structural shape.
pub fn xar_ts_collect_struct_sigs(entries: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (!pairp(entries)) {
        acc
    } else {
        let e = head(entries);
        let sig = xar_ts_entry_struct_sig(e, env, stbl);
        xar_ts_collect_struct_sigs(tail(entries), env, stbl, if sig.is_none() {
            acc
        } else {
            map_put(acc, sig, cons(al_at(e, 2), al_map_get_or(acc, sig, None)))
        })
    }
}

/// Partition TypeScript forwarder entries into unambiguous entries and deduplicated ambiguous struct
/// field-set groups `(vec representative-entry type-names)` so colliding structs never dispatch silently.
pub fn xar_ts_split_ambig_structs(entries: Val, sigmap: Val, env: Val, stbl: Val, seen: Val, acc_ok: Val, acc_amb: Val) -> Val {
    if (!pairp(entries)) {
        (reverse(acc_ok), reverse(acc_amb))
    } else {
        let e = head(entries);
        let sig = xar_ts_entry_struct_sig(e, env, stbl);
        let hit = (if sig.is_none() { None } else { sigmap.get(sig) });
        let is_amb = (pairp(hit) && pairp(tail(hit)));
        if (!al_truthy(&(is_amb))) {
            xar_ts_split_ambig_structs(tail(entries), sigmap, env, stbl, seen, cons(e, acc_ok), acc_amb)
        } else if seen.contains_key(sig) {
            xar_ts_split_ambig_structs(tail(entries), sigmap, env, stbl, seen, acc_ok, acc_amb)
        } else {
            xar_ts_split_ambig_structs(tail(entries), sigmap, env, stbl, map_put(seen, sig, true), acc_ok, cons(vec![e, reverse(hit)], acc_amb))
        }
    }
}

/// Emit fail-closed TypeScript guards for struct impls sharing identical erased field-name sets.
pub fn xar_ts_ambig_clauses(nm: String, ambigs: Val, vn: String, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if (!pairp(ambigs)) {
        bytes_concat(reverse(acc))
    } else {
        let g = head(ambigs);
        let e = al_at(g, 0);
        let eenv = al_vec_get_or(e, 5, env);
        let names = string_join(al_at(g, 1), ", ");
        let test = xar_impl_type_test_ex(al_at(e, 1), al_at(e, 3), al_at(e, 4), vn, "ts", al_at(e, 2), eenv, stbl);
        let msg = xar_escape_str(concat("ambiguous TypeScript struct dispatch for ", nm, ": ", names, " share identical fields (Alien resolves this statically)"));
        xar_ts_ambig_clauses(nm, tail(ambigs), vn, env, stbl, cons(concat("  if (", test, ") {\n    throw new Error(", msg, ");\n  }\n"), acc))
    }
}

/// Build TypeScript `"field" in x` property checks for every field of a declared struct interface.
pub fn xar_ts_struct_in_checks(fnames: Val, vn: String, kw: Val, acc: Val) -> Val {
    if (!pairp(fnames)) {
        reverse(acc)
    } else {
        let raw = (if symbolp(head(fnames)) { head(fnames).to_string() } else { head(fnames) });
        let fnm = xar_sanitize_ident(raw, "ts", kw);
        xar_ts_struct_in_checks(tail(fnames), vn, kw, cons(concat("\"", fnm, "\" in ", vn), acc))
    }
}

/// Runtime test a dispatching forwarder uses for one impl's concrete type (including primitives,
/// symbols, nil-inclusive booleans, structs, ADTs, primitive vectors, maps, and length-indexed
/// vectors), or `""` when the type has no cheap test and becomes the fallback clause.
pub fn xar_impl_type_test_ex(tlab: String, vlen: i64, elem: String, vn: String, lang: String, tystr: String, env: Val, stbl: Val) -> String {
    let kw = (if env.is_none() { None } else { xar_env_kw(env) });
    let tkey = xar_impl_resolve_tkey(tlab, env, stbl);
    let vraws = (if tkey.is_none() { None } else { stbl.get(concat("__adt_vraws_", tkey)) });
    let is_struct = ((!tkey.is_none()) && stbl.contains_key(concat("__is_struct_", tkey)));
    if (lang == "py") {
        if al_truthy(&(xar_pjtr_m_str_in(tlab, "int", "num", "number"))) {
            if al_truthy(&(xar_str_eq2(tlab, "num", "number"))) {
                concat("isinstance(", vn, ", (int, float)) and not isinstance(", vn, ", bool)")
            } else {
                concat("isinstance(", vn, ", int) and not isinstance(", vn, ", bool)")
            }
        } else if al_truthy(&(xar_pjtr_m_str_in(tlab, "bool", "i64", "f64", "str", "sym", "map"))) {
            xar_pjtr_m_str_case(
                tlab,
                "bool"(concat("(", vn, " is None or isinstance(", vn, ", bool))")),
                "i64"(concat("isinstance(", vn, ", int) and not isinstance(", vn, ", bool)")),
                "f64"(concat("isinstance(", vn, ", float)")),
                "str"(concat("isinstance(", vn, ", str)")),
                "sym"(concat("isinstance(", vn, ", _AlSym)")),
                else_(concat("isinstance(", vn, ", dict)"))
            )
        } else if al_truthy(&(xar_pjtr_m_str_in(tlab, "f64-vec", "f32-vec"))) {
            xar_py_elem_guard(xar_impl_len_guard(concat("isinstance(", vn, ", list)"), vn, vlen, "py"), vn, "f64")
        } else if al_truthy(&(xar_pjtr_m_str_in(tlab, "i64-vec", "i32-vec", "u8-vec"))) {
            xar_py_elem_guard(xar_impl_len_guard(concat("isinstance(", vn, ", list)"), vn, vlen, "py"), vn, "i64")
        } else if al_truthy(&(xar_pjtr_m_str_in(tlab, "list", "vec", "pvec"))) {
            xar_py_elem_guard(xar_impl_len_guard(concat("isinstance(", vn, ", list)"), vn, vlen, "py"), vn, elem)
        } else if (!vraws.is_none()) {
            let tmod = xar_tkey_mod(tkey, stbl);
            let cls = xar_py_adt_variant_names(vraws, tmod, env, stbl, kw, None);
            if cls.is_none() {
                ""
            } else if tail(cls).is_none() {
                concat("isinstance(", vn, ", ", head(cls), ")")
            } else {
                concat("isinstance(", vn, ", (", string_join(cls, ", "), "))")
            }
        } else if al_truthy(&(xar_ident_like_p(tystr))) {
            concat("isinstance(", vn, ", ", tystr, ")")
        } else {
            ""
        }
    } else if al_truthy(&(xar_pjtr_m_str_in(tlab, "int", "num", "number"))) {
        if al_truthy(&(xar_str_eq2(tlab, "num", "number"))) {
            concat("(typeof ", vn, " === \"bigint\" || typeof ", vn, " === \"number\")")
        } else {
            concat("typeof ", vn, " === \"bigint\"")
        }
    } else if al_truthy(&(xar_pjtr_m_str_in(tlab, "bool", "i64", "f64", "str", "sym", "map"))) {
        xar_pjtr_m_str_case(
            tlab,
            "bool"(concat("(", vn, " === null || typeof ", vn, " === \"boolean\")")),
            "i64"(concat("typeof ", vn, " === \"bigint\"")),
            "f64"(concat("typeof ", vn, " === \"number\"")),
            "str"(concat("typeof ", vn, " === \"string\"")),
            "sym"(concat("typeof ", vn, " === \"symbol\"")),
            else_(concat(vn, " instanceof Map"))
        )
    } else if al_truthy(&(xar_pjtr_m_str_in(tlab, "f64-vec", "f32-vec", "i32-vec", "u8-vec"))) {
        let ct = xar_pjtr_m_str_case(
            tlab,
            "f64-vec"("Float64Array"),
            "f32-vec"("Float32Array"),
            "i32-vec"("Int32Array"),
            else_("Uint8Array")
        );
        xar_impl_len_guard(concat(vn, " instanceof ", ct), vn, vlen, lang)
    } else if al_truthy(&(xar_pjtr_m_str_in(tlab, "i64-vec", "list", "vec", "pvec"))) {
        xar_impl_len_guard(concat("Array.isArray(", vn, ")"), vn, vlen, lang)
    } else if (!vraws.is_none()) {
        let tmod = xar_tkey_mod(tkey, stbl);
        let dtag = al_map_get_or(stbl, concat("__adt_dtag_", tkey), "tag");
        let chks = xar_js_adt_tag_checks(vraws, tmod, vn, dtag, lang, env, stbl, kw, None);
        if chks.is_none() {
            ""
        } else if tail(chks).is_none() {
            concat("(", vn, " !== null && typeof ", vn, " === \"object\" && ", head(chks), ")")
        } else {
            concat("(", vn, " !== null && typeof ", vn, " === \"object\" && (", string_join(chks, " || "), "))")
        }
    } else if ((lang == "ts") && al_truthy(&(is_struct))) {
        let fnames = stbl.get(tkey);
        let inchks = xar_ts_struct_in_checks(fnames, vn, kw, None);
        let nf = xar_proper_list_len(fnames);
        if inchks.is_none() {
            concat("(", vn, " !== null && typeof ", vn, " === \"object\" && !Array.isArray(", vn, ") && !(", vn, " instanceof Map) && Object.keys(", vn, ").length === 0)")
        } else {
            concat("(", vn, " !== null && typeof ", vn, " === \"object\" && !Array.isArray(", vn, ") && ", string_join(inchks, " && "), " && Object.keys(", vn, ").length === ", nf.to_string(), ")")
        }
    } else if ((lang == "js") &&
        al_truthy(&(xar_ident_like_p(tystr))) &&
        (!al_truthy(&(xar_js_prim_tyname_p(tystr))))) {
        concat(vn, " instanceof ", tystr)
    } else {
        ""
    }
}

/// Split dispatcher entries into those carrying a cheap runtime test and those without one.
pub fn xar_split_testable(entries: Val, lang: String, vn: String, env: Val, stbl: Val, acc_t: Val, acc_u: Val) -> Val {
    if entries.is_none() {
        (reverse(acc_t), reverse(acc_u))
    } else {
        let e = head(entries);
        let eenv = al_vec_get_or(e, 5, env);
        let tst = xar_impl_type_test_ex(al_at(e, 1), al_at(e, 3), al_at(e, 4), vn, lang, al_at(e, 2), eenv, stbl);
        if (tst.len() == 0) {
            xar_split_testable(tail(entries), lang, vn, env, stbl, acc_t, cons(e, acc_u))
        } else {
            xar_split_testable(tail(entries), lang, vn, env, stbl, cons(e, acc_t), acc_u)
        }
    }
}

/// Order dispatcher entries so every testable impl is checked before the single untestable impl that
/// becomes the catch-all clause (a catch-all must never shadow a guarded one), with a `num` impl tested
/// after the `int`/`i64`/`f64` impls whose values it also accepts.
pub fn xar_order_entries(entries: Val, lang: String, vn: String, env: Val, stbl: Val) -> Val {
    let (tst0, unt) = xar_split_testable(entries, lang, vn, env, stbl, None, None);
    let tst = xar_num_impls_last(
        tst0,
        (|e| {
            al_at(e, 1)
        })
    );
    if unt.is_none() {
        tst
    } else {
        xar_append_fast(tst, vec![head(unt)])
    }
}

/// Check whether an impl defines a given trait method.
pub fn xar_impl_has_member_p(f: Val, mlow: String) -> bool {
    (!(xar_filter(
        xar_impl_members(f),
        (|d| {
            (string_downcase(xar_impl_member_name(d)) == mlow)
        })
    )).is_none())
}

/// Collect `(function-name head-label rendered-type sized-len elem-head impl-env)` for every impl record
/// defining one trait method, using each impl's own module scope for function names and type guards.
pub fn xar_impl_entries_for(mlow: String, tkey: String, recs: Val, lang: Val, kw: Val, env: Val, emit_mod: Val, stbl: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        let rec = head(recs);
        let f = xar_impl_rec_form(rec);
        let imod = xar_impl_rec_mod(rec);
        let ienv = xar_impl_rec_env(rec, env);
        let (_traw, ty) = xar_impl_hdr(f);
        xar_impl_entries_for(mlow, tkey, tail(recs), lang, kw, env, emit_mod, stbl, if al_truthy(&(xar_impl_has_member_p(f, mlow))) {
            cons(
                vec![
                    xar_impl_fn_name_for(concat(xar_impl_base_raw_in(tkey, imod, ty), "-", mlow), imod, emit_mod, lang, kw),
                    xar_ty_head_label(ty),
                    xar_render_type_in(ty, lang, kw, ienv, xar_stbl_rust_dyn(stbl, lang)),
                    xar_ty_sized_len(ty),
                    xar_ty_elem_head(ty),
                    ienv
                ],
                acc
            )
        } else {
            acc
        })
    }
}

/// Index of the parameter a trait method dispatches on: the first one declared with the trait's own
/// type variable, or -1 when the header names none (such a method cannot be dispatched on).
pub fn xar_trait_dispatch_idx_loop(params: Val, tyvar: String, i: i64) -> i64 {
    if (!pairp(params)) {
        -1
    } else {
        let (_ps, has_ty, ty) = xar_split_typed_item(head(params));
        if (al_truthy(&(has_ty)) && symbolp(ty) && (string_downcase(ty.to_string()) == tyvar)) {
            i
        } else {
            xar_trait_dispatch_idx_loop(tail(params), tyvar, al_wrap((i + 1)))
        }
    }
}

/// Dispatch parameter index of one trait method, read from the trait declaration when it is in scope.
pub fn xar_trait_dispatch_idx(mlow: String, tf: Val) -> i64 {
    if tf.is_none() {
        0
    } else {
        let (_tr, tyvar) = xar_trait_hdr(tf);
        let decls = xar_filter(
            xar_trait_methods(tf),
            (|d| {
                (string_downcase(head(d).to_string()) == mlow)
            })
        );
        if (decls.is_none() || (tyvar == "")) {
            -1
        } else {
            xar_trait_dispatch_idx_loop(head(tail(head(decls))), tyvar, 0)
        }
    }
}

/// Parameter names a forwarder declares, read from the trait method header when it is in scope and
/// from the defining impl member otherwise.
pub fn xar_forwarder_params(mlow: String, tf: Val, impls: Val, env: Val, stbl: Val, lang: Val, kw: Val) -> Val {
    let decls = if tf.is_none() {
        None
    } else {
        xar_filter(
            xar_trait_methods(tf),
            (|d| {
                (string_downcase(head(d).to_string()) == mlow)
            })
        )
    };
    let params = if (!decls.is_none()) {
        head(tail(head(decls)))
    } else {
        {
            let ds = if impls.is_none() {
                None
            } else {
                xar_filter(
                    xar_impl_members(head(impls)),
                    (|d| {
                        (string_downcase(xar_impl_member_name(d)) == mlow)
                    })
                )
            };
            if ds.is_none() {
                None
            } else {
                head(tail(tail(head(ds))))
            }
        }
    };
    let (pn, _pt) = xar_prep_struct_fields_in(params, env, stbl, lang, kw, None, None);
    pn
}

/// Emit the dispatch clauses of a multi-impl forwarder; unless `force-guard` is set, the last entry
/// stays unguarded so the forwarder always resolves to some impl.
pub fn xar_forwarder_clauses(entries: Val, pstr: String, vn: String, lang: String, force_guard: bool, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if entries.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let e = head(entries);
        let eenv = al_vec_get_or(e, 5, env);
        let last = ((!al_truthy(&(force_guard))) && tail(entries).is_none());
        let test = if al_truthy(&(last)) {
            ""
        } else {
            xar_impl_type_test_ex(al_at(e, 1), al_at(e, 3), al_at(e, 4), vn, lang, al_at(e, 2), eenv, stbl)
        };
        let call = concat(al_at(e, 0), "(", pstr, ")");
        xar_forwarder_clauses(tail(entries), pstr, vn, lang, force_guard, env, stbl, cons(
            (if (lang == "py") { if (test.len() == 0) {
                concat("    return ", call, "\n")
            } else {
                concat("    if ", test, ":\n        return ", call, "\n")
            } } else { if (test.len() == 0) {
                concat("  return ", call, ";\n")
            } else {
                concat("  if (", test, ") {\n    return ", call, ";\n  }\n")
            } }),
            acc
        ))
    }
}

/// Render the monomorphic forwarder for one trait method: a direct alias when a single impl provides
/// it, a first-argument type dispatch when several do, and fail-closed errors in TypeScript whenever
/// multiple struct impls share identical erased field-name sets; `ts-lhs` when non-empty emits an
/// assignment `(mod as any).nm = ...` for cross-namespace TypeScript impls.
pub fn xar_render_forwarder_ex(nm: String, entries0: Val, pns: XarStrlist, lang: String, didx: i64, ts_lhs: String, env: Val, stbl: Val) -> String {
    let note = "Alien resolves this trait method statically; this view forwards to the impls.";
    let vn = (if ((didx < 0) || (didx >= xar_proper_list_len(pns))) { "" } else { nth(didx, pns) });
    let use_assign = ((lang == "ts") && (ts_lhs.len() > 0));
    if ((lang == "ts") && (!(vn == "")) && pairp(tail(entries0))) {
        let sigmap = xar_ts_collect_struct_sigs(entries0, env, stbl, HashMap::new());
        let (ok_entries, ambigs) = xar_ts_split_ambig_structs(entries0, sigmap, env, stbl, HashMap::new(), None, None);
        if (!ambigs.is_none()) {
            let (tst, unt) = xar_split_testable(ok_entries, "ts", vn, env, stbl, None, None);
            let pstr = string_join(pns, ", ");
            let ok_code = xar_forwarder_clauses(tst, pstr, vn, "ts", true, env, stbl, None);
            let amb_code = xar_ts_ambig_clauses(nm, ambigs, vn, env, stbl, None);
            let tail_code = if unt.is_none() {
                concat("  throw new Error(", xar_escape_str(concat("no matching impl for ", nm)), ");\n")
            } else {
                concat("  return ", al_at(head(unt), 0), "(", pstr, ");\n")
            };
            if al_truthy(&(use_assign)) {
                concat("// ", note, "\n", ts_lhs, " = function(", xar_ts_any_params(pns, None), "): any {\n", ok_code, amb_code, tail_code, "};\n\n")
            } else {
                concat("// ", note, "\nexport function ", nm, "(", xar_ts_any_params(pns, None), "): any {\n", ok_code, amb_code, tail_code, "}\n\n")
            }
        } else {
            let entries = xar_order_entries(entries0, lang, vn, env, stbl);
            if tail(entries).is_none() {
                if al_truthy(&(use_assign)) {
                    concat("// ", note, "\n", ts_lhs, " = ", al_at(head(entries), 0), ";\n\n")
                } else {
                    concat("// ", note, "\nexport const ", nm, " = ", al_at(head(entries), 0), ";\n\n")
                }
            } else {
                let pstr = string_join(pns, ", ");
                let body = xar_forwarder_clauses(entries, pstr, vn, lang, None, env, stbl, None);
                if al_truthy(&(use_assign)) {
                    concat("// ", note, "\n", ts_lhs, " = function(", xar_ts_any_params(pns, None), "): any {\n", body, "};\n\n")
                } else {
                    concat("// ", note, "\nexport function ", nm, "(", xar_ts_any_params(pns, None), "): any {\n", body, "}\n\n")
                }
            }
        }
    } else {
        let entries = if (vn == "") {
            vec![head(entries0)]
        } else {
            xar_order_entries(entries0, lang, vn, env, stbl)
        };
        if tail(entries).is_none() {
            if (lang == "py") {
                concat("# ", note, "\n", nm, " = ", al_at(head(entries), 0), "\n\n")
            } else if al_truthy(&(use_assign)) {
                concat("// ", note, "\n", ts_lhs, " = ", al_at(head(entries), 0), ";\n\n")
            } else if (lang == "ts") {
                concat("// ", note, "\nexport const ", nm, " = ", al_at(head(entries), 0), ";\n\n")
            } else {
                concat("// ", note, "\nconst ", nm, " = ", al_at(head(entries), 0), ";\n\n")
            }
        } else {
            let pstr = string_join(pns, ", ");
            let body = xar_forwarder_clauses(entries, pstr, vn, lang, None, env, stbl, None);
            if (lang == "py") {
                concat("# ", note, "\ndef ", nm, "(", pstr, "):\n", body, "\n")
            } else if al_truthy(&(use_assign)) {
                concat("// ", note, "\n", ts_lhs, " = function(", xar_ts_any_params(pns, None), "): any {\n", body, "};\n\n")
            } else if (lang == "ts") {
                concat("// ", note, "\nexport function ", nm, "(", xar_ts_any_params(pns, None), "): any {\n", body, "}\n\n")
            } else {
                concat("// ", note, "\nfunction ", nm, "(", pstr, ") {\n", body, "}\n\n")
            }
        }
    }
}

/// Type every forwarder parameter `any` in TypeScript, since one forwarder spans several impls.
pub fn xar_ts_any_params(pns: XarStrlist, acc: XarStrlist) -> String {
    if pns.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_ts_any_params(tail(pns), cons(concat(head(pns), ": any"), acc))
    }
}

/// Method names a trait exposes, read from the declaration when it is in scope and from the first
/// impl otherwise.
pub fn xar_trait_method_lows(tf: Val, impls: Val) -> Val {
    if tf.is_none() {
        if impls.is_none() {
            None
        } else {
            xar_map_list(
                xar_impl_members(head(impls)),
                (|d| {
                    string_downcase(xar_impl_member_name(d))
                })
            )
        }
    } else {
        xar_map_list(
            xar_trait_methods(tf),
            (|d| {
                string_downcase(head(d).to_string())
            })
        )
    }
}

/// Qualified forwarder identifier for a trait method in Py/JS (`m__cmp` when declared in module `m`),
/// or bare identifier in TS/Rust where the enclosing namespace qualifies it.
pub fn xar_trait_fwd_ident(mlow: String, tmod: Val, lang: String, kw: Val) -> String {
    let base = xar_sanitize_ident(mlow, lang, kw);
    if ((!tmod.is_none()) && al_truthy(&(xar_str_eq2(lang, "py", "js")))) {
        xar_fix_ident_head(concat(xar_mod_flat_pfx(tmod, lang, kw), "__", base), kw)
    } else {
        base
    }
}

/// Emit every monomorphic forwarder of a trait once all its impls are known, skipping any method
/// name the trait's module already defines as an ordinary function.
pub fn xar_render_trait_forwarders_loop(mlows: Val, tkey: String, tf: Val, recs: Val, impls: Val, env: Val, emit_mod: Val, ts_assign: bool, stbl: Val, lang: Val, kw: Val, acc: XarStrlist) -> String {
    if mlows.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let mlow = head(mlows);
        let tmod = xar_key_mod(tkey);
        let entries = xar_impl_entries_for(mlow, tkey, recs, lang, kw, env, emit_mod, stbl, None);
        let skip = (entries.is_none() || (!(al_truthy(&(xar_trait_owns_method_p(tkey, mlow, stbl))))));
        let nm = xar_trait_fwd_ident(mlow, tmod, lang, kw);
        let ts_lhs = if (al_truthy(&(ts_assign)) && (!tmod.is_none())) {
            concat("(", xar_fmt_mod_path(tmod, "ts", kw), " as any).", nm)
        } else {
            ""
        };
        let code = if al_truthy(&(skip)) {
            ""
        } else {
            xar_render_forwarder_ex(nm, entries, xar_forwarder_params(mlow, tf, impls, env, stbl, lang, kw), lang, xar_trait_dispatch_idx(mlow, tf), ts_lhs, env, stbl)
        };
        xar_render_trait_forwarders_loop(tail(mlows), tkey, tf, recs, impls, env, emit_mod, ts_assign, stbl, lang, kw, (if (code.len() == 0) { acc } else { cons(code, acc) }))
    }
}

/// Monomorphic forwarders for one trait, emitted beside its last impl so bare and qualified
/// trait-method calls resolve in Py/JS/TS across both same-module and cross-module impls.
pub fn xar_render_trait_forwarders(tkey: String, env: Val, stbl: Val, lang: Val) -> String {
    let tf = xar_trait_form_of(tkey, stbl);
    let recs = xar_trait_impl_recs(tkey, stbl);
    let impls = xar_trait_impls(tkey, stbl);
    let kw = xar_env_kw(env);
    let tmod = xar_key_mod(tkey);
    let cm = xar_env_curmod(env);
    let ts_wrap_ns = ((lang == "ts") && (cm.is_none() && (!tmod.is_none())));
    let ts_assign = ((lang == "ts") && ((!cm.is_none()) && ((!tmod.is_none()) && (!(cm == tmod)))));
    let emit_mod = cm;
    let body = xar_render_trait_forwarders_loop(xar_trait_method_lows(tf, impls), tkey, tf, recs, impls, env, emit_mod, ts_assign, stbl, lang, kw, None);
    if (al_truthy(&(ts_wrap_ns)) && (body.len() > 0)) {
        concat("export namespace ", xar_fmt_mod_path(tmod, "ts", kw), " {\n", xar_indent_block(body, "  "), "}\n\n")
    } else {
        body
    }
}

/// Render the Rust forwarders of a trait: a generic free function per declared method, bounded by the
/// trait so a bare trait-method call resolves for every impl, and a concrete forwarder when only an
/// impl is in scope or a single impl provides a method no argument dispatches on (nothing could infer
/// the generic's type parameter at a call).
pub fn xar_rust_trait_fwd_loop(mlows: Val, tkey: String, tf: Val, recs: Val, env: Val, stbl: Val, kw: Val, acc: XarStrlist) -> String {
    if mlows.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let mlow = head(mlows);
        let defs = xar_filter(
            recs,
            (|r| {
                xar_impl_has_member_p(xar_impl_rec_form(r), mlow)
            })
        );
        let decls = if tf.is_none() {
            None
        } else {
            xar_filter(
                xar_trait_methods(tf),
                (|d| {
                    (string_downcase(head(d).to_string()) == mlow)
                })
            )
        };
        xar_rust_trait_fwd_loop(tail(mlows), tkey, tf, recs, env, stbl, kw, (if (defs.is_none() || (!(al_truthy(&(xar_trait_owns_method_p(tkey, mlow, stbl)))))) { acc } else { (if ((!decls.is_none()) && tail(defs).is_none() && (xar_trait_dispatch_idxs(mlow, tf)).is_none()) { cons(xar_rust_concrete_forwarder(mlow, tkey, head(defs), env, stbl, kw), acc) } else { (if (!decls.is_none()) { cons(xar_rust_generic_forwarder(mlow, head(decls), tf, tkey, env, stbl, kw), acc) } else { (if (!tail(defs).is_none()) { acc } else { cons(xar_rust_concrete_forwarder(mlow, tkey, head(defs), env, stbl, kw), acc) }) }) }) }))
    }
}

/// Emit the generic Rust forwarder of one declared trait method, taking its implementing arguments as
/// a bounded type parameter and calling the method through that bound.
pub fn xar_rust_generic_forwarder(mlow: String, decl: Val, tf: Val, tkey: String, env: Val, stbl: Val, kw: Val) -> String {
    let (_tr, tyvar) = xar_trait_hdr(tf);
    let tv = (if (tyvar == "") { "A" } else { xar_pascal_ident(tyvar, kw) });
    let tvlow = (if (tyvar == "") { "a" } else { tyvar });
    let stbl_tp = xar_stbl_with_tpset(stbl, map_put(HashMap::new(), tvlow, tv));
    let tname = xar_trait_pascal_in(tkey, env, stbl, kw, "rust");
    let nm = xar_sanitize_ident(mlow, "rust", kw);
    let (_m, params, has_ret, ret) = xar_trait_method_parts(decl);
    let (pn, pt) = xar_prep_struct_fields_in(params, env, stbl_tp, "rust", kw, None, None);
    concat("// ", xar_sanitize_comment(
        concat("Alien resolves trait method ", mlow, " statically; this view forwards through the trait bound."),
        true
    ), "\n", "pub fn ", nm, "<", tv, ": ", tname, if al_truthy(&(xar_str_in_list_p(mlow, xar_trait_default_lows(tf)))) {
        " + Clone"
    } else {
        ""
    }, ">(", xar_pjtr_m_fmt_fields(pn, pt, "Val", "", "", ", ", None), ") -> ", (if al_truthy(&(has_ret)) { xar_render_type_in(ret, "rust", kw, env, stbl_tp) } else { "Val" }), " {\n    ", tv, "::", nm, "(", string_join(pn, ", "), ")\n}\n\n")
}

/// Emit a concrete Rust forwarder for a method whose trait declaration is not in scope: call the
/// per-impl free function when the trait was never declared, or `<T as Trait>::m` when it was.
pub fn xar_rust_concrete_forwarder(mlow: String, tkey: String, rec: Val, env: Val, stbl: Val, kw: Val) -> String {
    let impl_ = xar_impl_rec_form(rec);
    let imod = xar_impl_rec_mod(rec);
    let (_traw, ty) = xar_impl_hdr(impl_);
    let has_trait = (!(xar_trait_form_of(tkey, stbl)).is_none());
    let d = head(xar_filter(
        xar_impl_members(impl_),
        (|m| {
            (string_downcase(xar_impl_member_name(m)) == mlow)
        })
    ));
    let tystr = xar_render_type_in(ty, "rust", kw, env, xar_stbl_rust_dyn(stbl, "rust"));
    let tname = xar_trait_pascal_in(tkey, env, stbl, kw, "rust");
    let nm = xar_sanitize_ident(mlow, "rust", kw);
    let target = if al_truthy(&(has_trait)) {
        concat("<", tystr, " as ", tname, ">::", nm)
    } else {
        xar_impl_fn_name_for(concat(xar_impl_base_raw_in(tkey, imod, ty), "-", mlow), imod, imod, "rust", kw)
    };
    let (params, has_ret, ret) = xar_def_sig_parts(d);
    let (pn, pt) = xar_prep_struct_fields_in(params, env, stbl, "rust", kw, None, None);
    concat("// ", xar_sanitize_comment(
        concat("Alien resolves trait method ", mlow, " statically; this view forwards to the single impl."),
        true
    ), "\n", "pub fn ", nm, "(", xar_pjtr_m_fmt_fields(pn, pt, "Val", "", "", ", ", None), ") -> ", (if al_truthy(&(has_ret)) { xar_render_type_in(ret, "rust", kw, env, stbl) } else { "Val" }), " {\n    ", target, "(", string_join(pn, ", "), ")\n}\n\n")
}

/// Monomorphic Rust forwarders for one trait, emitted in the trait's declaring module.
pub fn xar_rust_trait_forwarders(tkey: String, env: Val, stbl: Val) -> String {
    let tf = xar_trait_form_of(tkey, stbl);
    let recs = xar_trait_impl_recs(tkey, stbl);
    let impls = xar_trait_impls(tkey, stbl);
    xar_rust_trait_fwd_loop(xar_trait_method_lows(tf, impls), tkey, tf, recs, env, stbl, xar_env_kw(env), None)
}

/// Drop the trailing blank lines a nested rendered block carries, so an enclosing `impl` or class
/// closes right after its last item.
pub fn xar_trim_trailing_blank(s: String) -> String {
    let n = s.len();
    if ((n >= 2) && (al_at(s, al_wrap((n - 1))) == 10) && (al_at(s, al_wrap((n - 2))) == 10)) {
        xar_trim_trailing_blank((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s
    }
}

/// Render a Wave-T9C `(impl (Ord i64) ...)` declaration: the member bodies plus the idiomatic impl
/// bundle each target uses (Python class, frozen JS object, typed TS dictionary, Rust impl block).
/// When a trait was never declared in this unit, Rust emits plain functions instead of inventing an
/// `impl` block and TypeScript omits the undeclared interface annotation. Parameterized impls become
/// constrained generic classes, factories or `impl<...>` blocks.
pub fn xar_render_impl_env(f: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (traw, ty) = xar_impl_hdr(f);
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let tkey = xar_resolve_trait_key_env(traw, env, stbl);
    let tmod = xar_key_mod(tkey);
    let has_trait = (!(xar_trait_form_of(tkey, stbl)).is_none());
    let tname = xar_trait_pascal_in(traw, env, stbl, kw, lang);
    let label = xar_impl_label_in(tkey, tname, ty, env, stbl, kw, lang);
    let ds = xar_impl_members(f);
    let renamed = xar_impl_renamed_members_in(f, tkey, cm);
    let nms = xar_impl_member_names_in(f, tkey, env, lang, kw);
    let tbl = xar_impl_member_table(ds, nms, lang, kw, None);
    let note = xar_sanitize_comment(concat("Alien impl (", tname, " ", xar_ty_expr_label(ty), ")"), true);
    let recs = xar_trait_impl_recs(tkey, stbl);
    let is_last = xar_impl_is_last_rec_p(f, cm, recs);
    let rs_emit_fwd = if al_truthy(&(has_trait)) {
        (if (cm == tmod) { xar_impl_is_last_in_mod_p(f, cm, tmod, recs) } else { None })
    } else {
        is_last
    };
    let fwd = (if (lang == "rust") { (if al_truthy(&(rs_emit_fwd)) { xar_rust_trait_forwarders(tkey, env, stbl) } else { "" }) } else { (if (!al_truthy(&(is_last))) { "" } else { xar_render_trait_forwarders(tkey, env, stbl, lang) }) });
    let (tvars, bounds, stbl_ip) = xar_impl_tparams(f, stbl, lang, kw);
    let tystr = xar_render_type_in(ty, lang, kw, env, xar_stbl_rust_dyn(stbl_ip, lang));
    let cnote = if tvars.is_none() {
        ""
    } else {
        concat(" requires ", xar_bounds_note_in(tvars, bounds, env, stbl, kw, lang, None))
    };
    if (lang == "py") {
        let bodies = xar_render_impl_bodies(renamed, env, stbl, lang, None);
        concat(bodies, "# ", note, cnote, "\nclass ", label, xar_py_tgen(tvars, bounds, env, stbl, kw, None), ":\n", (if tbl.is_none() { "    pass\n" } else { xar_impl_py_binds(tbl, None) }), "\n", fwd)
    } else if (lang == "js") {
        let bodies = xar_render_impl_bodies(renamed, env, stbl, lang, None);
        concat(bodies, "/** ", note, cnote, (if tvars.is_none() { "" } else { concat(" @template ", string_join(tvars, ", ")) }), " @type {", tname, "<", tystr, ">} */\n", "const ", label, " = Object.freeze({", (if tbl.is_none() { "" } else { concat(" ", xar_impl_obj_entries(tbl, None), " ") }), "});\n\n", fwd)
    } else if ((lang == "ts") && (!tvars.is_none())) {
        let bodies = xar_render_impl_bodies(renamed, env, stbl, lang, None);
        let ents = xar_ts_impl_entries(f, ty, tbl, xar_impl_tpset_of(tvars, f), env, stbl, kw);
        concat(bodies, "/** ", note, " */\n", "const ", label, " = ", xar_br_tgen(tvars, bounds, env, stbl, kw, "ts", None), "()", (if al_truthy(&(has_trait)) { concat(": ", tname, "<", tystr, ">") } else { "" }), " => ({", (if (ents.len() == 0) { "" } else { concat(" ", ents, " ") }), "});\n\n", fwd)
    } else if (lang == "ts") {
        let bodies = xar_render_impl_bodies(renamed, env, stbl, lang, None);
        let tann = (if al_truthy(&(has_trait)) { concat(": ", tname, "<", tystr, ">") } else { "" });
        let ents = xar_ts_impl_entries(f, ty, tbl, HashMap::new(), env, stbl, kw);
        concat(bodies, "/** ", note, " */\n", "const ", label, tann, " = {", (if (ents.len() == 0) { "" } else { concat(" ", ents, " ") }), "};\n\n", fwd)
    } else if al_truthy(&(has_trait)) {
        concat("// ", note, "\nimpl", xar_br_tgen(tvars, bounds, env, stbl, kw, "rust", None), " ", tname, " for ", tystr, " {\n", xar_trim_trailing_blank(xar_render_impl_rust_items_of(f, env, stbl)), "}\n\n", fwd)
    } else {
        concat("// ", note, " (trait ", tname, " not declared in this unit)\n", xar_render_impl_bodies(renamed, env, stbl, "rust", None), fwd)
    }
}

/// Emit `this.field = field;` constructor assignments for a frozen JS struct class.
pub fn xar_js_struct_assigns(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_js_struct_assigns(tail(fs), cons(concat("    this.", head(fs), " = ", head(fs), ";\n"), acc))
    }
}

/// Render an `(export ...)` form as a sanitized target-language comment listing exported symbols.
pub fn xar_render_export(args: Val, lang: Val) -> Val {
    let cmt = (if (lang == "py") { "# export: " } else { "// export: " });
    let names = xar_export_names(args, None);
    concat(cmt, xar_sanitize_comment(string_join(names, ", "), None), "\n\n")
}

/// Stringify the symbol list of an `(export ...)` declaration for comment rendering, tolerating malformed dotted tails.
pub fn xar_export_names(args: Val, acc: XarStrlist) -> XarStrlist {
    if pairp(args) {
        let a = head(args);
        let s = (if symbolp(a) { a.to_string() } else { format_sexp(a) });
        xar_export_names(tail(args), cons(s, acc))
    } else if args.is_none() {
        reverse(acc)
    } else {
        let s = (if symbolp(args) { args.to_string() } else { format_sexp(args) });
        reverse(cons(s, acc))
    }
}

/// Prepare ADT variant fields for target emission, wrapping self-referential Rust field types in
/// `Box<...>`.
pub fn xar_prep_data_fields_in(fields: Val, env: Val, stbl: Val, lang: Val, kw: Val, tlow: Val, acc_n: Val, acc_t: Val, acc_rt: Val) -> Val {
    if fields.is_none() {
        (reverse(acc_n), reverse(acc_t), reverse(acc_rt))
    } else {
        let (fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let fnm = xar_sanitize_ident(fsym.to_string(), lang, kw);
        let fty = (if al_truthy(&(has_ty)) { xar_render_type_in(ty, lang, kw, env, stbl) } else { None });
        let is_self = if al_truthy(&(has_ty)) {
            (
                (symbolp(ty) && (string_downcase(ty.to_string()) == tlow)) ||
                (pairp(ty) && (symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == tlow)))
            )
        } else {
            None
        };
        let base_r = (if fty.is_none() { "Val" } else { fty });
        let rty = (if al_truthy(&(is_self)) { concat("Box<", base_r, ">") } else { base_r });
        xar_prep_data_fields_in(tail(fields), env, stbl, lang, kw, tlow, cons(fnm, acc_n), cons(fty, acc_t), cons(rty, acc_rt))
    }
}

/// Emit a JSDoc `/** ... */` signature comment for a JS ADT variant constructor function.
pub fn xar_js_data_jsdoc(fs: Val, ts: Val, ret_ty: Val, tvars: Val, acc: Val) -> Val {
    if fs.is_none() {
        let acc1 = (if tvars.is_none() { acc } else { cons(concat("@template ", string_join(tvars, ", ")), acc) });
        let acc2 = cons(concat("@returns {", ret_ty, "}"), acc1);
        concat("/** ", xar_sanitize_comment(string_join(reverse(acc2), " "), true), " */\n")
    } else {
        let ty = (if head(ts).is_none() { "*" } else { head(ts) });
        xar_js_data_jsdoc(tail(fs), tail(ts), ret_ty, tvars, cons(concat("@param {", ty, "} ", head(fs)), acc))
    }
}

/// Check whether any variant alias entry in a Python ADT shares the ADT's own class name `tname`.
pub fn xar_py_data_has_self_p(nms: Val, tname: Val, alias_gen: Val) -> Val {
    if nms.is_none() {
        None
    } else if ((head(nms) == tname) || (head(nms) == concat(tname, alias_gen))) {
        true
    } else {
        xar_py_data_has_self_p(tail(nms), tname, alias_gen)
    }
}

/// Render an ADT as frozen Python dataclasses for each variant followed by a union type alias,
/// avoiding runtime clobbering of `class T` whenever any variant shares the ADT's exact class name.
pub fn xar_render_data_py_in(variants: Val, env: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, acc_cls: Val, acc_nm: Val) -> Val {
    let cls_gen = (if tvars.is_none() { "" } else { concat("(Generic[", string_join(tvars, ", "), "])") });
    let alias_gen = (if tvars.is_none() { "" } else { concat("[", string_join(tvars, ", "), "]") });
    if variants.is_none() {
        let has_self = xar_py_data_has_self_p(acc_nm, tname, alias_gen);
        let alias = (if acc_nm.is_none() { concat(tname, " = object\n\n") } else { (if (tail(acc_nm).is_none() && al_truthy(&(has_self))) { "" } else { (if al_truthy(&(has_self)) { concat("# union ", tname, " = ", string_join(reverse(acc_nm), " | "), "\n\n") } else { concat(tname, " = ", string_join(reverse(acc_nm), " | "), "\n\n") }) }) });
        concat(bytes_concat(reverse(acc_cls)), alias)
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "py");
        let fields = (if pairp(v) { tail(v) } else { None });
        let (fnames, ftypes, _rtypes) = xar_prep_data_fields_in(fields, env, stbl, "py", kw, tlow, None, None, None);
        let flines = if fnames.is_none() {
            "    pass\n"
        } else {
            xar_pjtr_m_fmt_fields(fnames, ftypes, "object", "    ", "\n", "", None)
        };
        let cls = concat("@dataclass(frozen=True)\nclass ", cname, cls_gen, ":\n", flines, "\n");
        xar_render_data_py_in(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(cls, acc_cls), cons(concat(cname, alias_gen), acc_nm))
    }
}

/// Render an ADT as a `#[derive(Debug, Clone, PartialEq)] pub enum` with `Box<T>` on recursive fields.
pub fn xar_render_data_rust_in(variants: Val, env: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, acc: Val) -> Val {
    let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    if variants.is_none() {
        concat("#[derive(Debug, Clone, PartialEq)]\npub enum ", tname, tgen, " {\n", bytes_concat(reverse(acc)), "}\n\n")
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "rust");
        let fields = (if pairp(v) { tail(v) } else { None });
        let (_fn, _ft, rtypes) = xar_prep_data_fields_in(fields, env, stbl, "rust", kw, tlow, None, None, None);
        let line = if rtypes.is_none() {
            concat("    ", cname, ",\n")
        } else {
            concat("    ", cname, "(", string_join(rtypes, ", "), "),\n")
        };
        xar_render_data_rust_in(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(line, acc))
    }
}

/// Render an ADT as a discriminated TypeScript union type plus exported constructor functions using
/// the collision-free tag.
pub fn xar_render_data_ts_in(variants: Val, env: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, dtag: Val, acc_ty: Val, acc_fn: Val) -> Val {
    let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
    if variants.is_none() {
        let tline = concat("export type ", tname, tgen, " = ", (if acc_ty.is_none() { "never" } else { string_join(reverse(acc_ty), " | ") }), ";\n");
        concat(tline, bytes_concat(reverse(acc_fn)), "\n")
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "ts");
        let fields = (if pairp(v) { tail(v) } else { None });
        let (fnames, ftypes, _rt) = xar_prep_data_fields_in(fields, env, stbl, "ts", kw, tlow, None, None, None);
        let vty = if fnames.is_none() {
            concat("{ ", dtag, ": \"", cname, "\" }")
        } else {
            concat("{ ", dtag, ": \"", cname, "\"; ", xar_pjtr_m_fmt_fields(fnames, ftypes, "unknown", "", "", "; ", None), " }")
        };
        let fparams = xar_fmt_ts_params(fnames, ftypes, None);
        let ret_obj = if fnames.is_none() {
            concat("{ ", dtag, ": \"", cname, "\" }")
        } else {
            concat("{ ", dtag, ": \"", cname, "\", ", string_join(fnames, ", "), " }")
        };
        let fn_ = concat("export function ", cname, tgen, "(", fparams, "): ", tname, tgen, " { return ", ret_obj, "; }\n");
        xar_render_data_ts_in(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, acc_ty), cons(fn_, acc_fn))
    }
}

/// Render an ADT as a JSDoc `@typedef` tagged union plus constructor functions using the
/// collision-free discriminant tag.
pub fn xar_render_data_js_in(variants: Val, env: Val, tname: Val, tlow: Val, tvars: Val, stbl: Val, kw: Val, dtag: Val, acc_ty: Val, acc_fn: Val) -> Val {
    let tmpl = (if tvars.is_none() { "" } else { concat("@template ", string_join(tvars, ", "), " ") });
    let ret_t = (if tvars.is_none() { tname } else { concat(tname, "<", string_join(tvars, ", "), ">") });
    if variants.is_none() {
        let tdef = concat("/** ", tmpl, "@typedef {", xar_sanitize_comment(
            (if acc_ty.is_none() { "Object" } else { string_join(reverse(acc_ty), " | ") }),
            true
        ), "} ", xar_sanitize_comment(tname, true), " */\n");
        concat(tdef, bytes_concat(reverse(acc_fn)), "\n")
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "js");
        let fields = (if pairp(v) { tail(v) } else { None });
        let (fnames, ftypes, _rt) = xar_prep_data_fields_in(fields, env, stbl, "js", kw, tlow, None, None, None);
        let vty = if fnames.is_none() {
            concat("{ ", dtag, ": \"", cname, "\" }")
        } else {
            concat("{ ", dtag, ": \"", cname, "\", ", xar_pjtr_m_fmt_fields(fnames, ftypes, "*", "", "", ", ", None), " }")
        };
        let jsdoc = xar_js_data_jsdoc(fnames, ftypes, ret_t, tvars, None);
        let fparams = string_join(fnames, ", ");
        let ret_obj = if fnames.is_none() {
            concat("{ ", dtag, ": \"", cname, "\" }")
        } else {
            concat("{ ", dtag, ": \"", cname, "\", ", string_join(fnames, ", "), " }")
        };
        let fn_ = concat(jsdoc, "function ", cname, "(", fparams, ") { return ", ret_obj, "; }\n");
        xar_render_data_js_in(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, acc_ty), cons(fn_, acc_fn))
    }
}

/// Dispatch a `(data ...)` ADT declaration to Python, JS, TS, or Rust using its precomputed
/// discriminant tag and type params.
pub fn xar_render_data_env(form: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let tlow = string_downcase(tname_raw);
    let kw = xar_env_kw(env);
    let tname = xar_lookup_pascal_in(tname_raw, env, stbl, kw, lang);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang);
    let variants = tail(tail(form));
    let cm = xar_env_curmod(env);
    let dkey = (if cm.is_none() { tlow } else { concat(cm, "/", tlow) });
    let dt = (if stbl.is_none() { None } else { stbl.get(concat("__adt_dtag_", dkey)) });
    let dtag = (if dt.is_none() { "tag" } else { dt });
    if (lang == "py") {
        xar_render_data_py_in(variants, env, tname, tlow, tvars, stbl_tp, kw, None, None)
    } else if (lang == "js") {
        xar_render_data_js_in(variants, env, tname, tlow, tvars, stbl_tp, kw, dtag, None, None)
    } else if (lang == "ts") {
        xar_render_data_ts_in(variants, env, tname, tlow, tvars, stbl_tp, kw, dtag, None, None)
    } else {
        xar_render_data_rust_in(variants, env, tname, tlow, tvars, stbl_tp, kw, None)
    }
}

/// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` alias declaration across
/// Python (PEP 695), JS (JSDoc `@typedef`), TypeScript (`export type`), and Rust (`pub type`).
pub fn xar_render_type_alias_env(form: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let target_ty = head(tail(tail(form)));
    let kw = xar_env_kw(env);
    let cname = xar_lookup_pascal_in(tname_raw, env, stbl, kw, lang);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, None);
    let stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang);
    let rhs = xar_render_type_in(target_ty, lang, kw, env, stbl_tp);
    if (lang == "py") {
        let tgen = (if tvars.is_none() { "" } else { concat("[", string_join(tvars, ", "), "]") });
        concat("type ", cname, tgen, " = ", rhs, "\n\n")
    } else if (lang == "js") {
        let tmpl = (if tvars.is_none() { "" } else { concat("@template ", string_join(tvars, ", "), " ") });
        concat("/** ", tmpl, "@typedef {", xar_sanitize_comment(rhs, true), "} ", xar_sanitize_comment(cname, true), " */\n\n")
    } else if (lang == "ts") {
        let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
        concat("export type ", cname, tgen, " = ", rhs, ";\n\n")
    } else {
        let tgen = (if tvars.is_none() { "" } else { concat("<", string_join(tvars, ", "), ">") });
        concat("pub type ", cname, tgen, " = ", rhs, ";\n\n")
    }
}

/// Tail-recursively prepend an indentation prefix to every non-empty line in a rendered multi-line
/// block.
pub fn xar_indent_lines_loop(s: Val, i: Val, n: Val, pad: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        if (start < n) {
            bytes_concat(reverse(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cons(pad, acc))))
        } else {
            bytes_concat(reverse(acc))
        }
    } else if (al_at(s, i) == 10) {
        let line = (&s[start..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (i == start) {
            xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, al_wrap((i + 1)), cons("\n", acc))
        } else {
            xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, al_wrap((i + 1)), cons(line, cons(pad, acc)))
        }
    } else {
        xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, start, acc)
    }
}

/// Indent every non-blank line of a rendered code block (used when nesting TS namespaces and Rust `pub
/// mod` blocks).
pub fn xar_indent_block(s: Val, pad: Val) -> Val {
    xar_indent_lines_loop(s, 0, s.len(), pad, 0, None)
}

/// Parse optional `:as <alias>` and `:only (<syms>)` modifiers from an `(import ...)` form.
pub fn xar_parse_import_opts(opts: Val, has_al: Val, alias: Val, has_on: Val, onlys: Val) -> Val {
    if opts.is_none() {
        (has_al, alias, has_on, onlys)
    } else {
        let kw = head(opts);
        if (symbolp(kw) && pairp(tail(opts))) {
            let ks = string_downcase(kw.to_string());
            if (ks == ":as") {
                xar_parse_import_opts(tail(tail(opts)), true, head(tail(opts)), has_on, onlys)
            } else if (ks == ":only") {
                xar_parse_import_opts(tail(tail(opts)), has_al, alias, true, head(tail(opts)))
            } else {
                (has_al, alias, has_on, onlys)
            }
        } else {
            (has_al, alias, has_on, onlys)
        }
    }
}

/// Sanitize a list of imported symbol names into target-language identifiers.
pub fn xar_san_sym_list(xs: Val, lang: Val, kw: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_san_sym_list(tail(xs), lang, kw, cons(xar_sanitize_ident(head(xs).to_string(), lang, kw), acc))
    } else {
        reverse(acc)
    }
}

/// Format TypeScript `:only` ES import specifiers while filtering out `(module, chosen-id)` pairs
/// already emitted in `seen`, adding `as <alias>` when prescan disambiguated a colliding name.
pub fn xar_ts_fmt_only_specs_seen(only_l: Val, mlow: Val, stbl: Val, seen: Val, acc: Val) -> Val {
    if only_l.is_none() {
        (reverse(acc), seen)
    } else {
        let sym_id = head(only_l);
        let chosen = if stbl.is_none() {
            sym_id
        } else {
            al_map_get_or(stbl, concat("__ts_ext_only_", mlow, ":", sym_id), sym_id)
        };
        let skey = concat("only:", mlow, ":", chosen);
        if seen.contains_key(skey) {
            xar_ts_fmt_only_specs_seen(tail(only_l), mlow, stbl, seen, acc)
        } else {
            let spec = (if (chosen == sym_id) { sym_id } else { concat(sym_id, " as ", chosen) });
            xar_ts_fmt_only_specs_seen(tail(only_l), mlow, stbl, map_put(seen, skey, true), cons(spec, acc))
        }
    }
}

/// Format TypeScript `:only` ES import specifiers without prior-emission filtering.
pub fn xar_ts_fmt_only_specs(only_l: Val, mlow: Val, stbl: Val, acc: Val) -> Val {
    let (specs, _seen) = xar_ts_fmt_only_specs_seen(only_l, mlow, stbl, HashMap::new(), acc);
    string_join(specs, ", ")
}

/// Render an external TypeScript ES `import` while deduplicating individual `:only` bindings and
/// namespace aliases against `seen` so overlapping hoisted/top-level imports never redeclare bindings.
pub fn xar_ts_render_ext_import_seen(args: Val, stbl: Val, seen: Val) -> Val {
    if (args.is_none() || (!symbolp(head(args)))) {
        ("", seen)
    } else {
        let mraw = head(args).to_string();
        let mlow = string_downcase(mraw);
        let kw = xar_stbl_kw(stbl, "ts");
        let mpath = concat("./", string_join(xar_split_dot_loop(mraw, 0, mraw.len(), 0, None), "/"));
        let msan = xar_sanitize_ident(mraw, "ts", kw);
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(args), None, None, None, None);
        let only_l = if (al_truthy(&(has_on)) && al_truthy(&(xar_proper_list_p(onlys)))) {
            xar_san_sym_list(onlys, "ts", kw, None)
        } else {
            None
        };
        if (!only_l.is_none()) {
            let (specs, seen2) = xar_ts_fmt_only_specs_seen(only_l, mlow, stbl, seen, None);
            if specs.is_none() {
                ("", seen2)
            } else {
                let acmt = if al_truthy(&(has_al)) {
                    concat(" // as ", xar_sanitize_comment(alias.to_string(), None))
                } else {
                    ""
                };
                (concat("import { ", string_join(specs, ", "), " } from ", xar_escape_str(mpath), ";", acmt, "\n\n"), seen2)
            }
        } else {
            let want_id = (if al_truthy(&(has_al)) { xar_sanitize_ident(alias.to_string(), "ts", kw) } else { msan });
            let chosen = if stbl.is_none() {
                want_id
            } else {
                al_map_get_or(stbl, concat("__ts_ext_id_", mlow, ":", want_id), want_id)
            };
            let skey = concat("mod:", mlow, ":", chosen);
            if seen.contains_key(skey) {
                ("", seen)
            } else {
                (concat("import * as ", chosen, " from ", xar_escape_str(mpath), ";\n\n"), map_put(seen, skey, true))
            }
        }
    }
}

/// Format `:only` import symbols for Rust, preserving PascalCase for traits declared in inline module `mlow`.
pub fn xar_rust_only_syms(xs: Val, mlow: String, stbl: Val, kw: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        reverse(acc)
    } else {
        let raw = head(xs).to_string();
        let low = string_downcase(raw);
        let tkey = concat(mlow, "/", low);
        let nm = if ((!stbl.is_none()) && stbl.contains_key(concat("__trait_", tkey))) {
            {
                let hit = stbl.get(concat("__trait_pascal_", tkey));
                xar_fix_ident_head(
                    (if hit.is_none() { xar_pascal_loop(raw, 0, raw.len(), true, None) } else { hit }),
                    kw
                )
            }
        } else {
            xar_sanitize_ident(raw, "rust", kw)
        };
        xar_rust_only_syms(tail(xs), mlow, stbl, kw, cons(nm, acc))
    }
}

/// Render an `(import ...)` form per target (eliding flattened inline-module imports in Py/JS,
/// emitting `use crate::...` in Rust, and honoring disambiguated TS external import aliases).
pub fn xar_render_import_in(args: Val, lang: Val, stbl: Val) -> Val {
    if (args.is_none() || (!symbolp(head(args)))) {
        ""
    } else {
        let mraw = head(args).to_string();
        let mlow = string_downcase(mraw);
        if (al_truthy(&(xar_str_eq2(lang, "py", "js"))) && al_truthy(&(xar_inline_mod_p(mlow, stbl)))) {
            ""
        } else {
            let kw = xar_stbl_kw(stbl, lang);
            let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(args), None, None, None, None);
            let only_l = if (al_truthy(&(has_on)) && al_truthy(&(xar_proper_list_p(onlys)))) {
                xar_san_sym_list(onlys, lang, kw, None)
            } else {
                None
            };
            if (lang == "py") {
                let mp = xar_fmt_mod_path(mraw, "py", kw);
                if (!only_l.is_none()) {
                    let acmt = if al_truthy(&(has_al)) {
                        concat("  # as ", xar_sanitize_comment(alias.to_string(), None))
                    } else {
                        ""
                    };
                    concat("from ", mp, " import ", string_join(only_l, ", "), acmt, "\n\n")
                } else if al_truthy(&(has_al)) {
                    concat("import ", mp, " as ", xar_sanitize_ident(alias.to_string(), "py", kw), "\n\n")
                } else {
                    concat("import ", mp, "\n\n")
                }
            } else if (lang == "js") {
                let ap = (if al_truthy(&(has_al)) { concat(" as ", alias.to_string()) } else { "" });
                let op = (if (!only_l.is_none()) { concat(" (", string_join(only_l, ", "), ")") } else { "" });
                concat("// import ", xar_sanitize_comment(concat(mraw, ap, op), None), "\n\n")
            } else if (lang == "ts") {
                if al_truthy(&(xar_inline_mod_p(mlow, stbl))) {
                    let mp = xar_fmt_mod_path(mraw, "ts", kw);
                    if (!only_l.is_none()) {
                        let acmt = if al_truthy(&(has_al)) {
                            concat(" // as ", xar_sanitize_comment(alias.to_string(), None))
                        } else {
                            ""
                        };
                        concat("const { ", string_join(only_l, ", "), " } = ", mp, ";", acmt, "\n\n")
                    } else if al_truthy(&(has_al)) {
                        let al_low = string_downcase(alias.to_string());
                        let al_id = xar_sanitize_ident(alias.to_string(), "ts", kw);
                        if al_truthy(&(xar_inline_mod_root_p(al_low, stbl))) {
                            concat("// local namespace alias ", xar_sanitize_comment(alias.to_string(), None), " -> ", mp, "\n\n")
                        } else {
                            concat("import ", al_id, " = ", mp, ";\n\n")
                        }
                    } else {
                        concat("// local namespace ", mp, "\n\n")
                    }
                } else {
                    let mpath = concat("./", string_join(xar_split_dot_loop(mraw, 0, mraw.len(), 0, None), "/"));
                    let msan = xar_sanitize_ident(mraw, "ts", kw);
                    if (!only_l.is_none()) {
                        let acmt = if al_truthy(&(has_al)) {
                            concat(" // as ", xar_sanitize_comment(alias.to_string(), None))
                        } else {
                            ""
                        };
                        concat("import { ", xar_ts_fmt_only_specs(only_l, mlow, stbl, None), " } from ", xar_escape_str(mpath), ";", acmt, "\n\n")
                    } else if al_truthy(&(has_al)) {
                        let want_id = xar_sanitize_ident(alias.to_string(), "ts", kw);
                        let chosen = if stbl.is_none() {
                            want_id
                        } else {
                            al_map_get_or(stbl, concat("__ts_ext_id_", mlow, ":", want_id), want_id)
                        };
                        concat("import * as ", chosen, " from ", xar_escape_str(mpath), ";\n\n")
                    } else {
                        let chosen = if stbl.is_none() {
                            msan
                        } else {
                            al_map_get_or(stbl, concat("__ts_ext_id_", mlow, ":", msan), msan)
                        };
                        concat("import * as ", chosen, " from ", xar_escape_str(mpath), ";\n\n")
                    }
                }
            } else {
                let mp0 = xar_fmt_mod_path(mraw, "rust", kw);
                let mp = (if al_truthy(&(xar_inline_mod_p(mlow, stbl))) { concat("crate::", mp0) } else { mp0 });
                if (!only_l.is_none()) {
                    let acmt = if al_truthy(&(has_al)) {
                        concat(" // as ", xar_sanitize_comment(alias.to_string(), None))
                    } else {
                        ""
                    };
                    let rs_only = if (al_truthy(&(xar_inline_mod_p(mlow, stbl))) &&
                            (!stbl.is_none()) &&
                            stbl.contains_key("__has_traits")) {
                        xar_rust_only_syms(onlys, mlow, stbl, kw, None)
                    } else {
                        only_l
                    };
                    concat("use ", mp, "::{", string_join(rs_only, ", "), "};", acmt, "\n\n")
                } else if al_truthy(&(has_al)) {
                    concat("use ", mp, " as ", xar_sanitize_ident(alias.to_string(), "rust", kw), ";\n\n")
                } else {
                    concat("use ", mp, "::*;\n\n")
                }
            }
        }
    }
}

/// Wrap a rendered module body in nested `pub mod seg { ... }` blocks for dotted module paths in Rust.
pub fn xar_wrap_rust_mods(segs: Val, body: Val, kw: Val) -> Val {
    if segs.is_none() {
        body
    } else {
        let inner = xar_wrap_rust_mods(tail(segs), body, kw);
        let nm = xar_sanitize_ident(head(segs), "rust", kw);
        concat("pub mod ", nm, " {\n", xar_indent_block(inner, "    "), "}\n")
    }
}

/// Pre-register flattened `mod__fn` names of an inline module's definitions in the `used` set for
/// Py/JS.
pub fn xar_collect_mod_flat_defs(forms: Val, lang: Val, kw: Val, mlow: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xar_proper_list_len(f) >= 3) &&
            ((((head(f).to_string() == "defun") ||
                        (head(f).to_string() == "defun-local") ||
                        (head(f).to_string() == "def") ||
                        (head(f).to_string() == "def-")) &&
                    al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                ((head(f).to_string() == "defmacro") && symbolp(head(tail(f)))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            let base_fn = xar_sanitize_ident(fraw, lang, kw);
            let flat_fn = xar_fix_ident_head(concat(xar_mod_flat_pfx(mlow, lang, kw), "__", base_fn), kw);
            xar_collect_mod_flat_defs(rem, lang, kw, mlow, map_put(used, flat_fn, true))
        } else {
            xar_collect_mod_flat_defs(rem, lang, kw, mlow, used)
        }
    }
}

/// Seed the `used` set with all top-level and flattened inline-module function names to prevent local
/// binder shadowing.
pub fn xar_collect_top_defs_loop(forms: Val, lang: Val, kw: Val, curmod: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_collect_top_defs_loop(rem, lang, kw, curmod, used)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if ((flen >= 3) &&
                ((((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) &&
                        al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                    ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let base_fn = xar_sanitize_ident(fraw, lang, kw);
                let u1 = map_put(used, base_fn, true);
                let u2 = if ((!curmod.is_none()) && al_truthy(&(xar_str_eq2(lang, "py", "js")))) {
                    map_put(u1, xar_fix_ident_head(concat(xar_mod_flat_pfx(curmod, lang, kw), "__", base_fn), kw), true)
                } else {
                    u1
                };
                xar_collect_top_defs_loop(rem, lang, kw, curmod, u2)
            } else if ((hn == "module") &&
                (flen >= 2) &&
                symbolp(head(tail(f))) &&
                al_truthy(&(xar_str_eq2(lang, "py", "js")))) {
                let mlow = string_downcase(head(tail(f)).to_string());
                let u1 = xar_collect_mod_flat_defs(tail(tail(f)), lang, kw, mlow, used);
                xar_collect_top_defs_loop(rem, lang, kw, curmod, u1)
            } else {
                xar_collect_top_defs_loop(rem, lang, kw, curmod, used)
            }
        }
    }
}

/// Top-level (and module-level) defs shadow same-named builtins, as in the compiler: record every def's raw name in the
/// environment's rename map so heads/values with that name render as ordinary user calls, never as builtin helpers.
pub fn xar_seed_def_names_loop(forms: Val, rmap: Val, lang: Val, kw: Val, curmod: Val) -> Val {
    if forms.is_none() {
        rmap
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xar_proper_list_len(f) >= 3) &&
            (((al_eq(head(f), sym("def")) ||
                        al_eq(head(f), sym("defun")) ||
                        al_eq(head(f), sym("def-")) ||
                        al_eq(head(f), sym("defun-local"))) &&
                    al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f)))))) {
            let (_fsym, raw, _tps) = xar_split_fn_hdr(head(tail(f)));
            let base = xar_sanitize_ident(raw, lang, kw);
            let nm = if ((!curmod.is_none()) && ((lang == "py") || (lang == "js"))) {
                xar_fix_ident_head(concat(xar_mod_flat_pfx(curmod, lang, kw), "__", base), kw)
            } else {
                base
            };
            xar_seed_def_names_loop(tail(forms), map_put(rmap, raw, nm), lang, kw, curmod)
        } else {
            xar_seed_def_names_loop(tail(forms), rmap, lang, kw, curmod)
        }
    }
}

/// Populate a scope environment's `used` set and builtin-shadowing `rmap` from all definitions in a
/// form list, using canonical module-aware impl member names when `stbl` is supplied.
pub fn xar_env_seed_top_defs_in(forms0: Val, env: Val, stbl: Val, lang: Val) -> Val {
    let forms = xar_expand_impl_forms_in(forms0, env, stbl, None);
    let kw = xar_env_kw(env);
    let u1 = xar_collect_top_defs_loop(forms, lang, kw, xar_env_curmod(env), xar_env_used(env));
    let rm = xar_seed_def_names_loop(forms, xar_env_rmap(env), lang, kw, xar_env_curmod(env));
    vec![rm, u1, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]
}

/// Populate a scope environment's `used` set and builtin-shadowing `rmap` without a symbol table.
pub fn xar_env_seed_top_defs(forms0: Val, env: Val, lang: Val) -> Val {
    xar_env_seed_top_defs_in(forms0, env, None, lang)
}

/// Decide whether a parsed declaration form accepts an attached docblock (`def*`, `struct`, `defstruct`, `data`, `type`, `module`, `defmacro`).
pub fn xar_docblock_form_p(f: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = head(f).to_string();
        (
            (hn == "def") ||
            (
                (hn == "def-") ||
                (
                    (hn == "defun") ||
                    (
                        (hn == "defun-local") ||
                        (
                            (hn == "struct") ||
                            (
                                (hn == "defstruct") ||
                                (
                                    (hn == "data") ||
                                    (
                                        (hn == "type") ||
                                        (
                                            (hn == "module") ||
                                            (
                                                (hn == "defmacro") ||
                                                ((hn == "extern-c") || ((hn == "export-c") || ((hn == "trait") || (hn == "impl"))))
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
    } else {
        None
    }
}

/// Format sanitized docblock lines with a line-comment prefix (`# ` or `/// `), emitting bare prefixes on blank interior lines.
pub fn xar_render_doc_prefix_loop(lines: Val, pfx: Val, empty_line: Val, acc: Val) -> Val {
    if lines.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let clean = xar_sanitize_comment(head(lines), None);
        let ln = (if al_truthy(&(xar_doc_blank_line_p(clean))) { empty_line } else { concat(pfx, clean, "\n") });
        xar_render_doc_prefix_loop(tail(lines), pfx, empty_line, cons(ln, acc))
    }
}

/// Format interior lines of a multi-line JSDoc comment with ` * ` prefixes while escaping embedded `*/` sequences.
pub fn xar_render_doc_jsdoc_body(lines: Val, acc: Val) -> Val {
    if lines.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let clean = xar_sanitize_comment(head(lines), true);
        let ln = (if al_truthy(&(xar_doc_blank_line_p(clean))) { " *\n" } else { concat(" * ", clean, "\n") });
        xar_render_doc_jsdoc_body(tail(lines), cons(ln, acc))
    }
}

/// Render extracted docblock lines into native comment syntax for Python (`#`), JS/TS (`/** ... */`), Rust/C++20 (`///`), Go (`//`), or Erlang (`%%`).
pub fn xar_render_docblock_lines(lines: Val, lang: Val) -> Val {
    if lines.is_none() {
        ""
    } else if (lang == "py") {
        xar_render_doc_prefix_loop(lines, "# ", "#\n", None)
    } else if ((lang == "js") || (lang == "ts")) {
        if tail(lines).is_none() {
            concat("/** ", xar_sanitize_comment(head(lines), true), " */\n")
        } else {
            concat("/**\n", xar_render_doc_jsdoc_body(lines, None), " */\n")
        }
    } else if al_truthy(&(xar_str_eq2(lang, "rust", "cpp"))) {
        xar_render_doc_prefix_loop(lines, "/// ", "///\n", None)
    } else if (lang == "go") {
        xar_render_doc_prefix_loop(lines, "// ", "//\n", None)
    } else if (lang == "erl") {
        xar_render_doc_prefix_loop(lines, "%% ", "%%\n", None)
    } else {
        ""
    }
}

/// Look up and render the scanned docblock for an indexed top-level or module-level declaration when present.
pub fn xar_render_docblock_for(f: Val, docmap: Val, doc_pfx: Val, idx: Val, lang: Val) -> Val {
    if (docmap.is_none() || (doc_pfx.len() == 0) || (!al_truthy(&(xar_docblock_form_p(f))))) {
        ""
    } else {
        let lines = docmap.get(concat(doc_pfx, idx.to_string()));
        if lines.is_none() {
            ""
        } else {
            xar_render_docblock_lines(lines, lang)
        }
    }
}

/// Return true when a form is an external TypeScript `(import ...)` targeting a module not defined
/// inline in the current file (and therefore emitted as a top-level ES `import ... from "..."`).
pub fn xar_ts_ext_import_p(f: Val, stbl: Val) -> Val {
    (
        pairp(f) &&
        (
            symbolp(head(f)) &&
            (
                (head(f).to_string() == "import") &&
                (
                    pairp(tail(f)) &&
                    (
                        symbolp(head(tail(f))) &&
                        (!(al_truthy(&(xar_inline_mod_p(string_downcase(head(tail(f)).to_string()), stbl)))))
                    )
                )
            )
        )
    )
}

/// Recursively hoist external ES `import` declarations out of a TypeScript `(module ...)` (including
/// nested modules), deduplicating individual `:only` bindings and aliases against `seen`.
pub fn xar_ts_hoist_mod_imports(forms: Val, stbl: Val, annotate: Val, seen: Val, acc: Val) -> Val {
    if forms.is_none() {
        (bytes_concat(reverse(acc)), seen)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if al_truthy(&(xar_ts_ext_import_p(f, stbl))) {
            let (code, seen2) = xar_ts_render_ext_import_seen(tail(f), stbl, seen);
            if (code.len() == 0) {
                xar_ts_hoist_mod_imports(rem, stbl, annotate, seen2, acc)
            } else {
                let ann = (if al_truthy(&(annotate)) { xar_annotate_line(f, "ts") } else { "" });
                xar_ts_hoist_mod_imports(rem, stbl, annotate, seen2, cons(code, cons(ann, acc)))
            }
        } else if (pairp(f) &&
            symbolp(head(f)) &&
            (head(f).to_string() == "module") &&
            (xar_proper_list_len(f) >= 2) &&
            symbolp(head(tail(f)))) {
            let (nested, seen2) = xar_ts_hoist_mod_imports(tail(tail(f)), stbl, annotate, seen, None);
            xar_ts_hoist_mod_imports(rem, stbl, annotate, seen2, (if (nested.len() == 0) { acc } else { cons(nested, acc) }))
        } else {
            xar_ts_hoist_mod_imports(rem, stbl, annotate, seen, acc)
        }
    }
}

/// Render a `(module ...)` block: comment-delimited flattened defs in Py/JS, `export namespace` in TS,
/// nested `pub mod` in Rust.
pub fn xar_render_module_env(form: Val, env: Val, stbl: Val, lang: Val, annotate: Val, docmap: Val, doc_pfx: Val) -> Val {
    let mname = head(tail(form)).to_string();
    let mlow = string_downcase(mname);
    let body = tail(tail(form));
    let menv0 = xar_env_with_mod(
        xar_env_with_used(xar_env_empty_s(lang, stbl), xar_env_used(env)),
        mlow,
        HashMap::new(),
        HashMap::new()
    );
    let menv = xar_env_seed_top_defs_in(body, menv0, stbl, lang);
    let bstr = xar_render_top_loop_env(body, stbl, lang, annotate, menv, docmap, doc_pfx, 0, None);
    if (lang == "py") {
        concat("# module ", xar_sanitize_comment(mname, None), "\n\n", bstr)
    } else if (lang == "js") {
        concat("// module ", xar_sanitize_comment(mname, None), "\n\n", bstr)
    } else if (lang == "ts") {
        concat("export namespace ", xar_fmt_mod_path(mname, "ts", xar_stbl_kw(stbl, "ts")), " {\n", xar_indent_block(bstr, "  "), "}\n\n")
    } else {
        concat(xar_wrap_rust_mods(xar_split_dot_loop(mname, 0, mname.len(), 0, None), bstr, xar_stbl_kw(stbl, "rust")), "\n")
    }
}

/// Pick the lowest unused `<base>_<k>` identifier for a disambiguated TypeScript external ES import.
pub fn xar_ts_fresh_imp_id(base: Val, k: Val, taken: Val) -> Val {
    let cand = concat(base, "_", k.to_string());
    if taken.contains_key(cand) {
        xar_ts_fresh_imp_id(base, al_wrap((k + 1)), taken)
    } else {
        cand
    }
}

/// Seed a list of already-sanitized identifier strings into the TypeScript `taken` set.
pub fn xar_ts_seed_id_list(ids: Val, taken: Val) -> Val {
    if ids.is_none() {
        taken
    } else {
        xar_ts_seed_id_list(tail(ids), map_put(taken, head(ids), true))
    }
}

/// Seed all variant constructor names of a top-level `(data ...)` declaration into TypeScript `taken`.
pub fn xar_ts_seed_data_variants(vs: Val, kw: Val, stbl: Val, taken: Val) -> Val {
    if (!pairp(vs)) {
        taken
    } else {
        let v = head(vs);
        let vraw = (if (symbolp(v) && (!v.is_none())) { v.to_string() } else { (if (pairp(v) && symbolp(head(v)) && (!head(v).is_none())) { head(v).to_string() } else { None }) });
        let t2 = (if vraw.is_none() { taken } else { map_put(taken, xar_lookup_pascal(vraw, stbl, kw), true) });
        xar_ts_seed_data_variants(tail(vs), kw, stbl, t2)
    }
}

/// Seed file-level TypeScript names already claimed by inline module roots, top-level declarations,
/// `data` variant constructors, and inline `(import ...)` aliases/bindings so external ES imports
/// never redeclare an existing file-scope binding.
pub fn xar_ts_seed_top_taken(forms: Val, kw: Val, stbl: Val, taken: Val) -> Val {
    if forms.is_none() {
        taken
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_ts_seed_top_taken(rem, kw, stbl, taken)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mraw = head(tail(f)).to_string();
                let r0 = head(xar_split_dot_loop(mraw, 0, mraw.len(), 0, None));
                let rid = xar_sanitize_ident(r0, "ts", kw);
                xar_ts_seed_top_taken(rem, kw, stbl, map_put(taken, rid, true))
            } else if ((hn == "import") &&
                (flen >= 2) &&
                symbolp(head(tail(f))) &&
                al_truthy(&(xar_inline_mod_p(string_downcase(head(tail(f)).to_string()), stbl)))) {
                let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
                let t2 = (if (al_truthy(&(has_on)) && al_truthy(&(xar_proper_list_p(onlys)))) { xar_ts_seed_id_list(xar_san_sym_list(onlys, "ts", kw, None), taken) } else { (if al_truthy(&(has_al)) { map_put(taken, xar_sanitize_ident(alias.to_string(), "ts", kw), true) } else { taken }) });
                xar_ts_seed_top_taken(rem, kw, stbl, t2)
            } else if ((flen >= 3) &&
                ((((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) &&
                        al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                    ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                xar_ts_seed_top_taken(rem, kw, stbl, map_put(taken, xar_sanitize_ident(fraw, "ts", kw), true))
            } else if (al_truthy(&(xar_str_eq2(hn, "defstruct", "struct"))) &&
                (flen >= 2) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_ssym, sraw, _tps) = xar_split_type_hdr(head(tail(f)));
                xar_ts_seed_top_taken(rem, kw, stbl, map_put(taken, xar_lookup_pascal(sraw, stbl, kw), true))
            } else if ((hn == "data") &&
                (flen >= 2) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_dsym, draw, _tps) = xar_split_type_hdr(head(tail(f)));
                let t1 = map_put(taken, xar_lookup_pascal(draw, stbl, kw), true);
                xar_ts_seed_top_taken(rem, kw, stbl, xar_ts_seed_data_variants(tail(tail(f)), kw, stbl, t1))
            } else if ((hn == "type") &&
                (flen >= 3) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_tsym, traw, _tps) = xar_split_type_hdr(head(tail(f)));
                xar_ts_seed_top_taken(rem, kw, stbl, map_put(taken, xar_lookup_pascal(traw, stbl, kw), true))
            } else {
                xar_ts_seed_top_taken(rem, kw, stbl, taken)
            }
        }
    }
}

/// Assign unique file-level TypeScript names for each `:only` symbol of an external import, reusing
/// the same name for identical `(module, symbol)` pairs.
pub fn xar_ts_prescan_only_ids(only_l: Val, mlow: Val, stbl: Val, taken: Val) -> Val {
    if only_l.is_none() {
        (stbl, taken)
    } else {
        let sym_id = head(only_l);
        let okey = concat("__ts_ext_only_", mlow, ":", sym_id);
        if stbl.contains_key(okey) {
            xar_ts_prescan_only_ids(tail(only_l), mlow, stbl, taken)
        } else {
            let chosen = (if taken.contains_key(sym_id) { xar_ts_fresh_imp_id(sym_id, 2, taken) } else { sym_id });
            xar_ts_prescan_only_ids(tail(only_l), mlow, map_put(stbl, okey, chosen), map_put(taken, chosen, true))
        }
    }
}

/// Walk all top-level and nested module forms to pre-assign collision-free file-scope identifiers for
/// external TypeScript ES imports, preserving deduplication for identical imports.
pub fn xar_ts_prescan_imports_loop(forms: Val, kw: Val, stbl: Val, taken: Val) -> Val {
    if forms.is_none() {
        (stbl, taken)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if al_truthy(&(xar_ts_ext_import_p(f, stbl))) {
            let mraw = head(tail(f)).to_string();
            let mlow = string_downcase(mraw);
            let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
            let only_l = if (al_truthy(&(has_on)) && al_truthy(&(xar_proper_list_p(onlys)))) {
                xar_san_sym_list(onlys, "ts", kw, None)
            } else {
                None
            };
            if (!only_l.is_none()) {
                let (s1, t1) = xar_ts_prescan_only_ids(only_l, mlow, stbl, taken);
                xar_ts_prescan_imports_loop(rem, kw, s1, t1)
            } else {
                let want_id = if al_truthy(&(has_al)) {
                    xar_sanitize_ident(alias.to_string(), "ts", kw)
                } else {
                    xar_sanitize_ident(mraw, "ts", kw)
                };
                let ikey = concat("__ts_ext_id_", mlow, ":", want_id);
                if stbl.contains_key(ikey) {
                    xar_ts_prescan_imports_loop(rem, kw, stbl, taken)
                } else {
                    let chosen = (if taken.contains_key(want_id) { xar_ts_fresh_imp_id(want_id, 2, taken) } else { want_id });
                    xar_ts_prescan_imports_loop(rem, kw, map_put(stbl, ikey, chosen), map_put(taken, chosen, true))
                }
            }
        } else if (pairp(f) &&
            symbolp(head(f)) &&
            (head(f).to_string() == "module") &&
            (xar_proper_list_len(f) >= 2) &&
            symbolp(head(tail(f)))) {
            let (s1, t1) = xar_ts_prescan_imports_loop(tail(tail(f)), kw, stbl, taken);
            xar_ts_prescan_imports_loop(rem, kw, s1, t1)
        } else {
            xar_ts_prescan_imports_loop(rem, kw, stbl, taken)
        }
    }
}

/// Precompute file-level disambiguated identifiers for all external TypeScript ES imports into `stbl`.
pub fn xar_ts_prescan_imports(forms: Val, stbl: Val) -> Val {
    let kw = xar_stbl_kw(stbl, "ts");
    let taken0 = xar_ts_seed_top_taken(forms, kw, stbl, HashMap::new());
    let (stbl2, _t) = xar_ts_prescan_imports_loop(forms, kw, stbl, taken0);
    stbl2
}

/// Top-level wrapper rendering a `(module ...)` form with an empty scope environment (hoisting
/// external TypeScript ES imports above `export namespace`).
pub fn xar_render_module(form: Val, stbl: Val, lang: Val, annotate: Val) -> Val {
    let stbl1 = (if (lang == "ts") { xar_ts_prescan_imports(vec![form], stbl) } else { stbl });
    let body = xar_render_module_env(form, xar_env_empty_s(lang, stbl1), stbl1, lang, annotate, HashMap::new(), "");
    if (lang == "ts") {
        let (hoisted, _seen) = xar_ts_hoist_mod_imports(tail(tail(form)), stbl1, annotate, HashMap::new(), None);
        concat(hoisted, body)
    } else {
        body
    }
}

/// Map an Alien FFI boundary type name to its Rust C-ABI type string.
pub fn xar_ffi_rust_ty(tname: String) -> String {
    if ((tname == "i64") || (tname == "int")) {
        "i64"
    } else if (tname == "u64") {
        "u64"
    } else if (tname == "i32") {
        "i32"
    } else if (tname == "u32") {
        "u32"
    } else if (tname == "f64") {
        "f64"
    } else if (tname == "f32") {
        "f32"
    } else if (tname == "bool") {
        "bool"
    } else if (tname == "c-ptr") {
        "*mut core::ffi::c_void"
    } else if (tname == "c-str") {
        "*const core::ffi::c_char"
    } else if (tname == "void") {
        "()"
    } else {
        tname
    }
}

/// Format typed FFI parameter list `((p1 t1) ...)` for Rust signatures or comment declarations.
pub fn xar_ffi_fmt_params_loop(ps: Val, lang: Val, kw: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        string_join(reverse(acc), ", ")
    } else {
        let p = head(ps);
        let pn = if (pairp(p) && symbolp(head(p))) {
            xar_sanitize_ident(head(p).to_string(), lang, kw)
        } else {
            xar_sanitize_ident(p.to_string(), lang, kw)
        };
        let pty = (if (pairp(p) && pairp(tail(p))) { head(tail(p)) } else { None });
        let ts = (if al_truthy(&(xar_ffi_cfn_ty_p(pty))) { xar_ffi_cfn_text(pty, lang) } else { (if pty.is_none() { "i64" } else { (if (lang == "rust") { xar_ffi_rust_ty(string_downcase(pty.to_string())) } else { string_downcase(pty.to_string()) }) }) });
        xar_ffi_fmt_params_loop(tail(ps), lang, kw, cons(concat(pn, ": ", ts), acc))
    }
}

/// Recognize a structured FFI v2 callback type `(c-fn ((p t) ...) -> ret)` in an extern-c parameter position.
pub fn xar_ffi_cfn_ty_p(ty: Val) -> bool {
    (
        pairp(ty) &&
        (
            symbolp(head(ty)) &&
            (
                (string_downcase(head(ty).to_string()) == "c-fn") &&
                (pairp(tail(ty)) && (pairp(tail(tail(ty))) && pairp(tail(tail(tail(ty))))))
            )
        )
    )
}

/// Collect the member type spellings of a `c-fn` parameter list (Rust C-ABI types for `rust`, Alien names otherwise).
pub fn xar_ffi_cfn_member_tys(ps: Val, lang: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        reverse(acc)
    } else {
        let p = head(ps);
        let t0 = (if (pairp(p) && pairp(tail(p))) { string_downcase(head(tail(p)).to_string()) } else { "i64" });
        xar_ffi_cfn_member_tys(tail(ps), lang, cons((if (lang == "rust") { xar_ffi_rust_ty(t0) } else { t0 }), acc))
    }
}

/// Render a `c-fn` callback type: a Rust `extern "C" fn(..) -> R` pointer type, or `c-fn(..) -> R` text in comments.
pub fn xar_ffi_cfn_text(ty: Val, lang: String) -> String {
    let ps = head(tail(ty));
    let rty = string_downcase((nth(3, ty)).to_string());
    let mts = string_join(xar_ffi_cfn_member_tys(ps, lang, None), ", ");
    if (lang == "rust") {
        concat("extern \"C\" fn(", mts, ")", (if (rty == "void") { "" } else { concat(" -> ", xar_ffi_rust_ty(rty)) }))
    } else {
        concat("c-fn(", mts, ") -> ", rty)
    }
}

/// Render-side canonical callback signature text `t1,t2->ret` for an `ffi-callback` parameter list and return type.
pub fn xar_ffi_cb_sig_text(ps: Val, rty: Val) -> String {
    concat(string_join(xar_ffi_cfn_member_tys(ps, "alien", None), ","), "->", string_downcase(rty.to_string()))
}

/// Rewrite executable callbacks for target-language emitters, keeping syntax and data positions intact.
pub fn xar_ffi_cb_norm_expr(e: Val) -> Val {
    if (!pairp(e)) {
        e
    } else {
        let hd = head(e);
        let args = tail(e);
        let hn = (if symbolp(hd) { string_downcase(hd.to_string()) } else { "" });
        if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "extern-c") || (hn == "export-c")) {
            e
        } else if ((hn == "quasiquote") && pairp(args) && tail(args).is_none()) {
            vec![hd, xar_ffi_cb_norm_qq(head(args), 1)]
        } else if ((hn == "ffi-callback") &&
            (xar_proper_list_len(e) == 5) &&
            symbolp(head(tail(e))) &&
            symbolp(nth(3, e)) &&
            ((nth(3, e)).to_string() == "->")) {
            vec![hd, head(tail(e)), xar_ffi_cb_sig_text(nth(2, e), nth(4, e))]
        } else if (((hn == "case") || (hn == "match")) && pairp(args)) {
            cons(hd, cons(xar_ffi_cb_norm_expr(head(args)), xar_ffi_cb_norm_items(tail(args), None)))
        } else if (hn == "recv-match") {
            cons(hd, xar_ffi_cb_norm_items(args, None))
        } else if (hn == "cond") {
            cons(hd, xar_ffi_cb_norm_clauses(args, None))
        } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) && pairp(args)) {
            cons(hd, cons(xar_ffi_cb_norm_items(head(args), None), xar_ffi_cb_norm_list(tail(args), None)))
        } else if (((hn == "lambda") || (hn == "bind") || (hn == "mv-let")) && pairp(args)) {
            cons(hd, cons(head(args), xar_ffi_cb_norm_list(tail(args), None)))
        } else if (((hn == "def") ||
                (hn == "def-") ||
                (hn == "defun") ||
                (hn == "defun-local") ||
                (hn == "defmacro")) &&
            pairp(args) &&
            pairp(tail(args))) {
            cons(hd, cons(head(args), cons(head(tail(args)), xar_ffi_cb_norm_list(tail(tail(args)), None))))
        } else {
            xar_ffi_cb_norm_list(e, None)
        }
    }
}

/// Walk quasiquoted data without rewriting it; only depth-one unquotes return to executable code.
// local
fn xar_ffi_cb_norm_qq(e: Val, depth: i64) -> Val {
    if (!pairp(e)) {
        e
    } else {
        let hd = head(e);
        let args = tail(e);
        let hn = if (symbolp(hd) && pairp(args) && tail(args).is_none()) {
            string_downcase(hd.to_string())
        } else {
            ""
        };
        if (hn == "quasiquote") {
            vec![hd, xar_ffi_cb_norm_qq(head(args), al_wrap((depth + 1)))]
        } else if ((hn == "unquote") || (hn == "unquote-splicing")) {
            vec![
                hd,
                if (depth == 1) {
                    xar_ffi_cb_norm_expr(head(args))
                } else {
                    xar_ffi_cb_norm_qq(head(args), al_wrap((depth - 1)))
                }
            ]
        } else {
            cons(xar_ffi_cb_norm_qq(hd, depth), xar_ffi_cb_norm_qq(args, depth))
        }
    }
}

/// Keep case keys, match patterns, and let binders opaque while normalizing each executable tail.
// local
fn xar_ffi_cb_norm_items(xs: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        xar_ffi_cb_rev_onto(acc, xs)
    } else {
        let it = head(xs);
        let item = (if pairp(it) { cons(head(it), xar_ffi_cb_norm_list(tail(it), None)) } else { it });
        xar_ffi_cb_norm_items(tail(xs), cons(item, acc))
    }
}

/// Normalize each executable test and body in a cond clause, not the clause spine itself.
// local
fn xar_ffi_cb_norm_clauses(xs: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        xar_ffi_cb_rev_onto(acc, xs)
    } else {
        xar_ffi_cb_norm_clauses(tail(xs), cons(xar_ffi_cb_norm_list(head(xs), None), acc))
    }
}

/// Rewrite each element of (possibly improper) list `xs` with `xar-ffi-cb-norm-expr`, preserving any dotted tail.
pub fn xar_ffi_cb_norm_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        xar_ffi_cb_norm_list(tail(xs), cons(xar_ffi_cb_norm_expr(head(xs)), acc))
    } else {
        xar_ffi_cb_rev_onto(acc, xar_ffi_cb_norm_expr(xs))
    }
}

/// Cons reversed accumulator `racc` back onto tail `tl`, rebuilding a dotted list in original order.
pub fn xar_ffi_cb_rev_onto(racc: Val, tl: Val) -> Val {
    if racc.is_none() {
        tl
    } else {
        xar_ffi_cb_rev_onto(tail(racc), cons(head(racc), tl))
    }
}

/// Test whether any `ffi-callback` head occurs in `stk` (iterative), so callback-free programs skip normalization.
pub fn xar_ffi_cb_any_p(stk: Val) -> bool {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        if (!pairp(e)) {
            xar_ffi_cb_any_p(tail(stk))
        } else if (symbolp(head(e)) && (string_downcase(head(e).to_string()) == "ffi-callback")) {
            true
        } else {
            xar_ffi_cb_any_p(cons(head(e), cons(tail(e), tail(stk))))
        }
    }
}

/// Normalize `ffi-callback` forms in a whole program before rendering (identity when the program has none).
pub fn xar_ffi_cb_norm_forms(forms: Val) -> Val {
    if al_truthy(&(xar_ffi_cb_any_p(vec![forms]))) {
        xar_ffi_cb_norm_list(forms, None)
    } else {
        forms
    }
}

/// Extract sanitized argument names from an FFI parameter list for Rust `export-c` forwarding calls.
pub fn xar_ffi_arg_names_loop(ps: Val, lang: Val, kw: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        string_join(reverse(acc), ", ")
    } else {
        let p = head(ps);
        let pn = if (pairp(p) && symbolp(head(p))) {
            xar_sanitize_ident(head(p).to_string(), lang, kw)
        } else {
            xar_sanitize_ident(p.to_string(), lang, kw)
        };
        xar_ffi_arg_names_loop(tail(ps), lang, kw, cons(pn, acc))
    }
}

/// Extract the lowercased return type name following optional `->` in an FFI declaration tail.
pub fn xar_ffi_ret_name(tail_2: Val) -> String {
    if (pairp(tail_2) &&
        symbolp(head(tail_2)) &&
        (head(tail_2).to_string() == "->") &&
        pairp(tail(tail_2))) {
        string_downcase(head(tail(tail_2)).to_string())
    } else if pairp(tail_2) {
        string_downcase(head(tail_2).to_string())
    } else {
        "void"
    }
}

/// Render `(extern-c alien-name "c_sym" ((p t) ...) -> ret)` across Py, JS, TS, Rust, Go, and Erlang.
pub fn xar_render_extern_c(f: Val, env: Val, lang: Val) -> String {
    let kw = xar_env_kw(env);
    let aname = (if pairp(tail(f)) { head(tail(f)).to_string() } else { "extern_fn" });
    let csym = (if (pairp(tail(f)) && pairp(tail(tail(f)))) { (nth(2, f)).to_string() } else { aname });
    let ps = (if (xar_proper_list_len(f) >= 4) { nth(3, f) } else { None });
    let rtail = (if (xar_proper_list_len(f) >= 5) { tail(tail(tail(tail(f)))) } else { None });
    let rname = xar_ffi_ret_name(rtail);
    let san = xar_sanitize_ident(aname, lang, kw);
    let pstr = xar_ffi_fmt_params_loop(ps, lang, kw, None);
    let csan = xar_sanitize_comment(csym, None);
    if (lang == "rust") {
        let ret_s = (if (rname == "void") { "" } else { concat(" -> ", xar_ffi_rust_ty(rname)) });
        let lnk = (if (san == csym) { "" } else { concat("    #[link_name = ", xar_escape_str(csym), "]\n") });
        concat("// !caps: !ffi\nextern \"C\" {\n", lnk, "    pub fn ", san, "(", pstr, ")", ret_s, ";\n}\n\n")
    } else if (lang == "py") {
        concat("# !caps: !ffi\n# extern-c: ", xar_sanitize_comment(aname, None), " -> \"", csan, "\"(", pstr, ") -> ", rname, "\n\n")
    } else if (lang == "erl") {
        concat("% !caps: !ffi\n% extern-c: ", xar_sanitize_comment(aname, None), " -> \"", csan, "\"(", pstr, ") -> ", rname, "\n\n")
    } else {
        concat("// !caps: !ffi\n// extern-c: ", xar_sanitize_comment(aname, None), " -> \"", csan, "\"(", pstr, ") -> ", rname, "\n\n")
    }
}

/// Render `(export-c "c_sym" alien-fn ((p t) ...) -> ret)` across Py, JS, TS, Rust, Go, and Erlang.
pub fn xar_render_export_c(f: Val, env: Val, lang: Val) -> String {
    let kw = xar_env_kw(env);
    let csym = (if pairp(tail(f)) { head(tail(f)).to_string() } else { "export_fn" });
    let afn = (if (pairp(tail(f)) && pairp(tail(tail(f)))) { (nth(2, f)).to_string() } else { csym });
    let ps = (if (xar_proper_list_len(f) >= 4) { nth(3, f) } else { None });
    let rtail = (if (xar_proper_list_len(f) >= 5) { tail(tail(tail(tail(f)))) } else { None });
    let rname = xar_ffi_ret_name(rtail);
    let pstr = xar_ffi_fmt_params_loop(ps, lang, kw, None);
    let csan = xar_sanitize_comment(csym, None);
    let asan = xar_sanitize_comment(afn, None);
    if (lang == "rust") {
        let fn_san = xar_sanitize_ident(afn, "rust", kw);
        let args_s = xar_ffi_arg_names_loop(ps, "rust", kw, None);
        let is_void = (rname == "void");
        let ret_s = (if al_truthy(&(is_void)) { "" } else { concat(" -> ", xar_ffi_rust_ty(rname)) });
        let call_s = concat(fn_san, "(", args_s, ")", (if al_truthy(&(is_void)) { ";" } else { "" }));
        concat("#[no_mangle]\npub extern \"C\" fn ", csym, "(", pstr, ")", ret_s, " {\n    ", call_s, "\n}\n\n")
    } else if (lang == "py") {
        concat("# export-c: \"", csan, "\" -> ", asan, "(", pstr, ") -> ", rname, "\n\n")
    } else if (lang == "erl") {
        concat("% export-c: \"", csan, "\" -> ", asan, "(", pstr, ") -> ", rname, "\n\n")
    } else {
        concat("// export-c: \"", csan, "\" -> ", asan, "(", pstr, ") -> ", rname, "\n\n")
    }
}

/// Return true when a top-level or module form renders as a declaration item rather than a bare statement.
pub fn xar_top_decl_form_p(f: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = head(f).to_string();
        let flen = xar_proper_list_len(f);
        al_or(
            if ((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) {
                (if (flen >= 3) { xar_fn_hdr_p(head(tail(f))) } else { None })
            } else {
                None
            },
            || if ((hn == "defmacro") && (flen >= 3) && symbolp(head(tail(f)))) {
                true
            } else {
                al_or(
                    if al_truthy(&(xar_str_eq2(hn, "defstruct", "struct"))) {
                        (
                            (flen >= 2) &&
                            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))
                        )
                    } else {
                        None
                    },
                    || if ((hn == "data") &&
                            (flen >= 2) &&
                            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                        true
                    } else {
                        if ((hn == "type") &&
                                (flen >= 3) &&
                                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                            true
                        } else {
                            if (hn == "export") {
                                true
                            } else {
                                if (hn == "import") {
                                    true
                                } else {
                                    if (hn == "extern-c") {
                                        true
                                    } else {
                                        if (hn == "export-c") {
                                            true
                                        } else {
                                            if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                                                true
                                            } else {
                                                al_or(xar_trait_form_p(f), || xar_impl_form_p(f))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                )
            }
        )
    } else {
        None
    }
}

/// Dispatch a single top-level or module-level form
/// (`def`/`defmacro`/`struct`/`data`/`export`/`import`/`module`/statement) to its renderer.
pub fn xar_render_top_form_env(f: Val, env: Val, stbl: Val, lang: Val, annotate: Val, docmap: Val, doc_pfx: Val, idx: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = head(f).to_string();
        let flen = xar_proper_list_len(f);
        if (((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) &&
            (flen >= 3) &&
            al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) {
            xar_render_defun_env(f, xar_str_eq2(hn, "defun-local", "def-"), env, stbl, lang)
        } else if ((hn == "defmacro") && (flen >= 3) && symbolp(head(tail(f)))) {
            xar_render_defun_env_ex(f, None, true, env, stbl, lang)
        } else if (al_truthy(&(xar_str_eq2(hn, "defstruct", "struct"))) &&
            (flen >= 2) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_render_defstruct_env(f, env, stbl, lang)
        } else if ((hn == "data") &&
            (flen >= 2) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_render_data_env(f, env, stbl, lang)
        } else if ((hn == "type") &&
            (flen >= 3) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_render_type_alias_env(f, env, stbl, lang)
        } else if (hn == "export") {
            xar_render_export(tail(f), lang)
        } else if (hn == "extern-c") {
            xar_render_extern_c(f, env, lang)
        } else if (hn == "export-c") {
            xar_render_export_c(f, env, lang)
        } else if (hn == "import") {
            if ((lang == "ts") &&
                (!xar_env_curmod(env).is_none()) &&
                al_truthy(&(xar_ts_ext_import_p(f, stbl)))) {
                ""
            } else {
                xar_render_import_in(tail(f), lang, stbl)
            }
        } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
            let cpfx = (if (doc_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { "" });
            xar_render_module_env(f, env, stbl, lang, annotate, docmap, cpfx)
        } else if al_truthy(&(xar_trait_form_p(f))) {
            xar_render_trait_env(f, env, stbl, lang)
        } else if al_truthy(&(xar_impl_form_p(f))) {
            xar_render_impl_env(f, env, stbl, lang)
        } else if (lang == "rust") {
            concat("pub fn al_toplevel() {\n", xar_render_stmts(vec![f], "void", 1, env, stbl, "rust", None), "}\n\n")
        } else if (al_truthy(&(xar_str_eq2(lang, "js", "ts"))) && al_truthy(&(xar_stmt_needs_block_p(f, None)))) {
            concat("{\n", xar_render_stmts(vec![f], "void", 1, env, stbl, lang, None), "}\n\n")
        } else {
            concat(xar_render_stmts(vec![f], "void", 0, env, stbl, lang, None), "\n")
        }
    } else if (lang == "rust") {
        concat("pub fn al_toplevel() {\n", xar_render_stmts(vec![f], "void", 1, env, stbl, "rust", None), "}\n\n")
    } else {
        concat(xar_render_stmts(vec![f], "void", 0, env, stbl, lang, None), "\n")
    }
}

/// Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
/// TypeScript ES import hoisting/deduplication, Rust top-level statement wrapping, and `--annotate`.
pub fn xar_render_top_loop_env_full(forms: Val, stbl: Val, lang: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, idx: Val, seen: Val, rust_tops: Val, acc: Val) -> Val {
    if forms.is_none() {
        if rust_tops.is_none() {
            bytes_concat(reverse(acc))
        } else {
            let (tl_nm, _e) = xar_env_alloc(sym("al_toplevel"), env, "rust", true);
            let tl_fn = concat("pub fn ", tl_nm, "() {\n", bytes_concat(reverse(rust_tops)), "}\n\n");
            bytes_concat(reverse(cons(tl_fn, acc)))
        }
    } else {
        let f = head(forms);
        let is_imp = (pairp(f) && (symbolp(head(f)) && (head(f).to_string() == "import")));
        let is_top_ts = ((lang == "ts") && xar_env_curmod(env).is_none());
        let is_top_ts_mod = if al_truthy(&(is_top_ts)) {
            (
                pairp(f) &&
                (
                    symbolp(head(f)) &&
                    ((head(f).to_string() == "module") && ((xar_proper_list_len(f) >= 2) && symbolp(head(tail(f)))))
                )
            )
        } else {
            None
        };
        let env2 = (if al_truthy(&(is_imp)) { xar_env_apply_import(env, f, stbl, lang) } else { env });
        if ((lang == "rust") && (!al_truthy(&(xar_top_decl_form_p(f))))) {
            let ann = (if al_truthy(&(annotate)) { concat("    ", xar_annotate_line(f, "rust")) } else { "" });
            let st0 = if al_truthy(&(xar_stmt_needs_block_p(f, None))) {
                concat("    {\n", xar_render_stmts(vec![f], "void", 2, env, stbl, "rust", None), "    }\n")
            } else {
                xar_render_stmts(vec![f], "void", 1, env, stbl, "rust", None)
            };
            xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, cons(concat(ann, st0), rust_tops), acc)
        } else if (al_truthy(&(is_top_ts)) && al_truthy(&(is_imp)) && al_truthy(&(xar_ts_ext_import_p(f, stbl)))) {
            let (code, seen2) = xar_ts_render_ext_import_seen(tail(f), stbl, seen);
            if (code.len() == 0) {
                xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, rust_tops, acc)
            } else {
                let ann = (if al_truthy(&(annotate)) { xar_annotate_line(f, lang) } else { "" });
                let doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang);
                xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, rust_tops, cons(code, cons(doc, cons(ann, acc))))
            }
        } else {
            let code = xar_render_top_form_env(f, env, stbl, lang, annotate, docmap, doc_pfx, idx);
            if (al_truthy(&(is_imp)) && (code.len() == 0)) {
                xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, rust_tops, acc)
            } else if al_truthy(&(is_top_ts_mod)) {
                let (hoisted, seen2) = xar_ts_hoist_mod_imports(tail(tail(f)), stbl, annotate, seen, None);
                let ann = (if al_truthy(&(annotate)) { xar_annotate_line(f, lang) } else { "" });
                let doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang);
                xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, rust_tops, cons(code, cons(doc, cons(ann, (if (hoisted.len() == 0) { acc } else { cons(hoisted, acc) })))))
            } else {
                let ann = (if al_truthy(&(annotate)) { xar_annotate_line(f, lang) } else { "" });
                let doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang);
                xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, rust_tops, cons(code, cons(doc, cons(ann, acc))))
            }
        }
    }
}

/// Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
/// TypeScript ES import hoisting/deduplication, and optional `--annotate` comments.
pub fn xar_render_top_loop_env_seen(forms: Val, stbl: Val, lang: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, idx: Val, seen: Val, acc: Val) -> Val {
    xar_render_top_loop_env_full(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, seen, None, acc)
}

/// Render a sequence of top-level forms while threading `(import ...)` scope updates and optional
/// `--annotate` comments.
pub fn xar_render_top_loop_env(forms: Val, stbl: Val, lang: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, idx: Val, acc: Val) -> Val {
    xar_render_top_loop_env_seen(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, HashMap::new(), acc)
}

