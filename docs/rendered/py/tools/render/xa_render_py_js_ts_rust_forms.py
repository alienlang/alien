# [Alien pure view (python) | 219 fns, 0 structs | 0 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Format paired `(name, optional-type)` lists as `<pfx><name>: <ty|dflt><sfx>` joined by `jsep`.
# local
def xar_pjtr_m_fmt_fields(fs, ts, dflt: str, pfx: str, sfx: str, jsep: str, acc: XarStrlist) -> str:
    if (fs is None):
        if al_num_eq(al_len(jsep), 0):
            return bytes_concat(reverse(acc))
        else:
            return string_join(reverse(acc), jsep)
    else:
        ty = (dflt if (head(ts) is None) else head(ts))
        return xar_pjtr_m_fmt_fields(tail(fs), tail(ts), dflt, pfx, sfx, jsep, cons((pfx + head(fs) + ": " + ty + sfx), acc))

# Emit rendered trait method signatures for Python, JS, TS, or Rust.
# local
def xar_pjtr_m_trait_methods(ms, tyvar: str, env, stbl_tp, lang: str, kw, acc: XarStrlist) -> str:
    if (ms is None):
        return bytes_concat(reverse(acc))
    else:
        d = head(ms)
        nm, ps, rt = xar_trait_method_sig(d, env, stbl_tp, lang, kw)
        line = (xar_trait_default_method_code(d, xar_trait_dflt_of(d, stbl_tp), nm, ps, rt, env, stbl_tp, lang, kw) if (al_truthy(xar_str_eq2(lang, "py", "rust")) and al_truthy(xar_trait_dflt_of(d, stbl_tp))) else (("    def " + nm + "(self" + ("" if al_num_eq(al_len(ps), 0) else (", " + ps)) + ")" + ("" if (rt is None) else (" -> " + rt)) + ": ...\n") if al_equal(lang, "py") else ((" * @property {(" + ps + ") => " + ("any" if (rt is None) else rt) + "} " + nm + "\n") if al_equal(lang, "js") else (("  " + nm + "(" + ps + "): " + ("unknown" if (rt is None) else rt) + ";\n") if al_equal(lang, "ts") else (
            lambda sized:
                ("    fn " + nm + "(" + ps + ") -> " + ("Val" if (rt is None) else rt) + sized + ";\n")
        )((" where Self: Sized" if al_truthy(xar_trait_method_needs_sized_p(d, tyvar)) else ""))))))
        return xar_pjtr_m_trait_methods(tail(ms), tyvar, env, stbl_tp, lang, kw, cons(line, acc))

# Emit a rendered expression as a void statement, a `result = ...` contract binding, or a function
# return expression.
def xar_emit_ret_str(s, mode, lvl, lang):
    pad = xar_lang_indent(lang, lvl)
    s2 = xar_indent_cont(s, pad)
    if al_equal(mode, "void"):
        if al_equal(lang, "py"):
            return (pad + s2 + "\n")
        else:
            return (pad + s2 + ";\n")
    elif al_equal(mode, "result"):
        if al_equal(lang, "py"):
            return (pad + "result = " + s2 + "\n")
        else:
            return (pad + "let result = " + s2 + ";\n")
    elif al_equal(lang, "py"):
        return (pad + "return " + s2 + "\n")
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        return (pad + "return " + s2 + ";\n")
    else:
        return (pad + s2 + "\n")

# Emit an empty-body fallback (`return nil` in value modes, `pass` in Python void mode, or empty
# string in brace languages).
def xar_emit_pass(mode, lvl, lang):
    pad = xar_lang_indent(lang, lvl)
    if (not al_equal(mode, "void")):
        return xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
    elif al_equal(lang, "py"):
        return (pad + "pass\n")
    else:
        return ""

# Unwrap an Alien function type `(fn (P...) R [eff])` (ignoring `!` or `(struct ...)` wrappers) into
# `(values t param-types ret-type)`, or `(values nil nil nil)` for non-function types.
def xar_unwrap_fn_type(ty):
    if (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        args = tail(ty)
        if (al_equal(hn, "struct") and pairp(args) and (tail(args) is None)):
            return xar_unwrap_fn_type(head(args))
        elif (al_truthy(xar_str_eq2(hn, "fn", "function")) and
            pairp(args) and
            al_truthy(xar_proper_list_p(head(args))) and
            pairp(tail(args)) and
            ((tail(tail(args)) is None) or
                ((tail(tail(tail(args))) is None) and al_truthy(xar_eff_spec_valid_p(head(tail(tail(args)))))))):
            return (True, head(args), head(tail(args)))
        else:
            return (None, None, None)
    else:
        return (None, None, None)

# Format Rust closure parameters with explicit `: Type` annotations (`p0: T0, p1: T1`).
def xar_fmt_rust_closure_params(ps, ptys, acc):
    if (ps is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_fmt_rust_closure_params(tail(ps), tail(ptys), cons((head(ps) + ": " + head(ptys)), acc))

# Render a Rust `(lambda ...)` bound to a local `(fn (P...) R)` type with explicit closure parameter
# and concrete return types so omitting `: impl Fn(...)` on `let` still guides `rustc` inference.
def xar_render_rust_typed_lambda(params, rest, fn_ptys, fn_rty, env, stbl):
    _has_ret, _raw_ret, body = xar_split_defun_body(rest)
    ps, has_rest, env2 = xar_bind_params(params, env, stbl, "rust")
    kw = xar_env_kw(env)
    stbl_dyn = xar_stbl_rust_dyn(stbl, "rust")
    rptys = xar_render_type_list_in(fn_ptys, "rust", kw, env, stbl_dyn, None)
    if ((not al_truthy(has_rest)) and al_num_eq(xar_proper_list_len(ps), xar_proper_list_len(rptys))):
        r_is_fn, _rp, _rr = xar_unwrap_fn_type(fn_rty)
        pstr = xar_fmt_rust_closure_params(ps, rptys, None)
        rstr = ("" if al_truthy(r_is_fn) else (" -> " + xar_render_type_in(fn_rty, "rust", kw, env, stbl_dyn)))
        b1 = ([None] if (body is None) else body)
        stbl_b = xar_stbl_lambda_tys(stbl, params, "rust")
        bstr = xar_render_stmts(b1, "ret", 1, env2, stbl_b, "rust", None)
        return ("(|" + pstr + "|" + rstr + " {\n" + bstr + "})")
    else:
        return xar_render_lambda_expr(params, rest, env, stbl, "rust")

# True when rendered type-parameter name `tv` appears in any trait's bounded-parameter list in `bm`.
def xar_bounds_has_tv_loop(ks: list[str], bm, tv: str) -> bool:
    if (ks is None):
        return None
    elif al_truthy(xar_str_in_list_p(tv, bm.get(head(ks)))):
        return True
    else:
        return xar_bounds_has_tv_loop(tail(ks), bm, tv)

# True when `rhs` is a bare symbol bound to an enclosing Rust type parameter carrying a trait
# bound (and therefore `+ Clone`), so aliasing it in `let` clones instead of moving.
def xar_rust_rhs_bounded_var_p(rhs, stbl) -> bool:
    if ((not (stbl is None)) and
        ("__cur_bounds" in stbl) and
        symbolp(rhs) and
        (not (rhs is None)) and
        (not al_eq(rhs, True))):
        aty = xar_infer_arg_ty(rhs, stbl)
        tpset = xar_eff_tpset(None, stbl)
        bm = stbl.get("__cur_bounds")
        return (
            (
                (
                    (
                        lambda _isb, nm:
                            (
                                lambda tv:
                                    (xar_bounds_has_tv_loop(map_keys(bm), bm, tv) if (not (tv is None)) else None)
                            )(tpset.get(nm))
                    )(*(xar_strip_bang(string_downcase(str(aty)))))
                    if (not (bm is None))
                    else None
                )
                if (not (tpset is None))
                else None
            )
            if symbolp(aty)
            else None
        )
    else:
        return None

# Render a `let`/`let*`/`par-let` RHS expression, propagating Rust `(fn ...)` binding types onto
# direct `(lambda ...)` initializers when the local `: impl Fn(...)` annotation is elided, and
# cloning bare bounded-type-parameter aliases in Rust so the source variable stays usable.
def xar_render_let_rhs(rhs, has_ty, ty, env, stbl, lang):
    if (al_truthy(has_ty) and
        al_equal(lang, "rust") and
        pairp(rhs) and
        symbolp(head(rhs)) and
        al_equal(str(head(rhs)), "lambda") and
        pairp(tail(rhs))):
        is_fn, ptys, rty = xar_unwrap_fn_type(ty)
        if al_truthy(is_fn):
            return xar_render_rust_typed_lambda(head(tail(rhs)), tail(tail(rhs)), ptys, rty, env, stbl)
        else:
            return xar_render_expr(rhs, env, stbl, lang)
    elif (al_equal(lang, "rust") and al_truthy(xar_rust_rhs_bounded_var_p(rhs, stbl))):
        return (xar_render_expr(rhs, env, stbl, lang) + ".clone()")
    else:
        return xar_render_expr(rhs, env, stbl, lang)

# Render a local `let`/`let*`/`par-let` type annotation, omitting top-level Rust `impl Fn(...)`
# types that `rustc` rejects with E0562 while preserving concrete and container types.
def xar_render_let_type(ty, lang, kw, env, stbl):
    ts = xar_render_type_in(ty, lang, kw, env, stbl)
    if (al_equal(lang, "rust") and (al_len(ts) >= 5) and al_equal(al_sub(ts, 0, 5), "impl ")):
        return None
    else:
        return ts

# Flatten `let` bindings into statements (parallel evaluation on outer-env!)
def xar_let_prep_loop(bnds, outer_env, env, stbl, lang, dedup, acc_bnds):
    if (bnds is None):
        return (reverse(acc_bnds), env)
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        rstr = xar_render_let_rhs(rhs, has_ty, ty, outer_env, stbl, lang)
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, dedup)
        ty_s = (xar_render_let_type(ty, lang, xar_env_kw(env), outer_env, stbl) if al_truthy(has_ty) else None)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        return xar_let_prep_loop(tail(bnds), outer_env, env2, stbl, lang, dedup, cons([nm, rstr, ty_s, is_u], acc_bnds))

# Format a single local binding line with optional gradual type annotation and `!unique` trailing
# comment.
def xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang):
    r2 = xar_indent_cont(rstr, pad)
    tann = ("" if (ty_s is None) else (": " + ty_s))
    ucmt = (("  # !unique" if al_equal(lang, "py") else " // !unique") if al_truthy(is_u) else "")
    if al_equal(lang, "py"):
        return (pad + nm + tann + " = " + r2 + ucmt + "\n")
    elif al_equal(lang, "js"):
        return (pad + "const " + nm + " = " + r2 + ";" + ucmt + "\n")
    elif al_equal(lang, "ts"):
        return (pad + "const " + nm + tann + " = " + r2 + ";" + ucmt + "\n")
    else:
        return (pad + "let " + nm + tann + " = " + r2 + ";" + ucmt + "\n")

# Render a prepared list of parallel `let` bindings into indented target-language declaration
# statements.
def xar_emit_let_bnds(pbnds, lvl, lang, acc):
    if (pbnds is None):
        return bytes_concat(reverse(acc))
    else:
        b = head(pbnds)
        nm = al_at(b, 0)
        rstr = al_at(b, 1)
        ty_s = al_at(b, 2)
        is_u = al_vec_get_or(b, 3, None)
        pad = xar_lang_indent(lang, lvl)
        line = xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang)
        return xar_emit_let_bnds(tail(pbnds), lvl, lang, cons(line, acc))

# Flatten `let*` bindings sequentially (tail-recursive!)
def xar_letstar_emit_loop(bnds, lvl, env, stbl, lang, acc):
    if (bnds is None):
        return (env, bytes_concat(reverse(acc)))
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, has_ty, ty = xar_split_let_lhs(lhs)
        rstr = xar_render_let_rhs(rhs, has_ty, ty, env, stbl, lang)
        ty_s = (xar_render_let_type(ty, lang, xar_env_kw(env), env, stbl) if al_truthy(has_ty) else None)
        is_u = (xar_ty_is_unique_p(ty) if al_truthy(has_ty) else None)
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
        pad = xar_lang_indent(lang, lvl)
        line = xar_emit_let_line(nm, rstr, ty_s, is_u, pad, lang)
        stbl2 = xar_stbl_let_tys(stbl, [b], None, lang)
        return xar_letstar_emit_loop(tail(bnds), lvl, env2, stbl2, lang, cons(line, acc))

# Replace nil entries in a list of optional type strings with a target fallback (e.g. `unknown` in TS, `_` in Rust).
def xar_fill_default_tys(tys, dflt, acc):
    if (tys is None):
        return reverse(acc)
    else:
        return xar_fill_default_tys(tail(tys), dflt, cons((dflt if (head(tys) is None) else head(tys)), acc))

# Allocate fresh lexical binder names and optional rendered types for each target variable of an `mv-let`/`bind` destructuring.
def xar_mvlet_bind_loop(vars, env, stbl, lang, acc_n, acc_t):
    if (vars is None):
        return (reverse(acc_n), reverse(acc_t), env)
    else:
        sym_2, has_ty, ty = xar_split_let_lhs(head(vars))
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
        ty_s = (xar_render_let_type(ty, lang, xar_env_kw(env), env, stbl) if al_truthy(has_ty) else None)
        return xar_mvlet_bind_loop(tail(vars), env2, stbl, lang, cons(nm, acc_n), cons(ty_s, acc_t))

# Render a multiple-value `mv-let`/`bind` statement as Python tuple unpacking, JS/TS array
# destructuring, or Rust tuple destructuring, preserving optional gradual types where supported.
def xar_emit_mvlet(vars, prod, lvl, env, stbl, lang):
    pstr = xar_render_expr(prod, env, stbl, lang)
    pad = xar_lang_indent(lang, lvl)
    if ((vars is None) or (not al_truthy(xar_proper_list_p(vars)))):
        return (env, xar_emit_ret_str(pstr, "void", lvl, lang))
    else:
        nms, tys, env2 = xar_mvlet_bind_loop(vars, env, stbl, lang, None, None)
        has_ty = xar_any_nonnull_p(tys)
        line = ((
            (
                (pad + head(nms) + ": " + head(tys) + " = " + pstr + "\n")
                if (not (head(tys) is None))
                else (pad + head(nms) + " = " + pstr + "\n")
            )
            if (tail(nms) is None)
            else (pad + string_join(nms, ", ") + " = " + pstr + "\n")
        ) if al_equal(lang, "py") else ((
            (pad + "const " + head(nms) + " = " + pstr + ";\n")
            if (tail(nms) is None)
            else (pad + "const [" + string_join(nms, ", ") + "] = " + pstr + ";\n")
        ) if al_equal(lang, "js") else (((
            (pad + "const " + head(nms) + ": " + head(tys) + " = " + pstr + ";\n")
            if (not (head(tys) is None))
            else (pad + "const " + head(nms) + " = " + pstr + ";\n")
        ) if (tail(nms) is None) else ((pad + "const [" + string_join(nms, ", ") + "]: [" + string_join(xar_fill_default_tys(tys, "unknown", None), ", ") + "] = " + pstr + ";\n") if al_truthy(has_ty) else (pad + "const [" + string_join(nms, ", ") + "] = " + pstr + ";\n"))) if al_equal(lang, "ts") else (
            (
                (pad + "let " + head(nms) + ": " + head(tys) + " = " + pstr + ";\n")
                if (tail(nms) is None)
                else (pad + "let (" + string_join(nms, ", ") + "): (" + string_join(xar_fill_default_tys(tys, "_", None), ", ") + ") = " + pstr + ";\n")
            )
            if al_truthy(has_ty)
            else (pad + "let (" + string_join(nms, ", ") + ") = " + pstr + ";\n")
        ))))
        return (env2, line)

# If / Cond statement renderer (with elif / else if flattening!)
# Render nested `(if c a (if c2 b d))` statements as flat `if`/`elif`/`else` (or `if`/`else
# if`/`else`) chains.
def xar_render_if_chain(tst, thn, els, mode, lvl, env, stbl, lang, is_first, acc):
    pad = xar_lang_indent(lang, lvl)
    cstr = xar_render_cond(tst, env, stbl, lang)
    hdr = xar_fmt_if_hdr(
        pad,
        ("if" if al_truthy(is_first) else ("elif" if al_equal(lang, "py") else "} else if")),
        cstr,
        lang
    )
    thn_s = xar_render_stmts([thn], mode, al_wrap((lvl + 1)), env, stbl, lang, None)
    acc1 = cons(thn_s, cons(hdr, acc))
    if (pairp(els) and
        symbolp(head(els)) and
        al_eq(head(els), sym("if")) and
        (xar_proper_list_len(tail(els)) >= 2)):
        ea = tail(els)
        et = head(ea)
        eth = head(tail(ea))
        eel = (head(tail(tail(ea))) if pairp(tail(tail(ea))) else None)
        return xar_render_if_chain(et, eth, eel, mode, lvl, env, stbl, lang, None, acc1)
    elif ((els is None) and al_equal(mode, "void")):
        if al_equal(lang, "py"):
            return bytes_concat(reverse(acc1))
        else:
            return bytes_concat(reverse(cons((pad + "}\n"), acc1)))
    else:
        ehdr = ((pad + "else:\n") if al_equal(lang, "py") else (pad + "} else {\n"))
        els_s = xar_render_stmts([els], mode, al_wrap((lvl + 1)), env, stbl, lang, None)
        acc2 = cons(els_s, cons(ehdr, acc1))
        if al_equal(lang, "py"):
            return bytes_concat(reverse(acc2))
        else:
            return bytes_concat(reverse(cons((pad + "}\n"), acc2)))

# Lower a statement-position `(cond ...)` into a flat `if`/`elif`/`else` chain, treating `(t ...)` as
# the final `else` branch.
def xar_render_cond_chain(clauses, mode, lvl, env, stbl, lang, is_first, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_lang_indent(lang, lvl)
            ret_s = xar_emit_ret_str(xar_lit_nil(lang), mode, al_wrap((lvl + 1)), lang)
            tail_2 = ((
                xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
                if al_truthy(is_first)
                else (pad + "else:\n" + ret_s)
            ) if al_equal(lang, "py") else (
                xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
                if al_truthy(is_first)
                else (pad + "} else {\n" + ret_s + pad + "}\n")
            ))
            return bytes_concat(reverse(cons(tail_2, acc)))
        elif (al_truthy(is_first) or al_equal(lang, "py")):
            return bytes_concat(reverse(acc))
        else:
            return bytes_concat(reverse(cons((xar_lang_indent(lang, lvl) + "}\n"), acc)))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_cond_chain(rem, mode, lvl, env, stbl, lang, is_first, acc)
        else:
            tst = head(cl)
            body = ([tst] if (tail(cl) is None) else tail(cl))
            is_else = (
                (al_eq(tst, True) and al_bool((xar_env_rmap(env).get("t") is None))) or
                (pairp(tst) and (al_eq(head(tst), sym("quote")) and al_eq(head(tail(tst)), True)))
            )
            pad = xar_lang_indent(lang, lvl)
            if al_truthy(is_else):
                if al_truthy(is_first):
                    b0 = xar_render_stmts(body, mode, lvl, env, stbl, lang, None)
                    return bytes_concat(reverse(cons(b0, acc)))
                else:
                    hdr = ((pad + "else:\n") if al_equal(lang, "py") else (pad + "} else {\n"))
                    bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                    acc2 = cons(bstr, cons(hdr, acc))
                    if al_equal(lang, "py"):
                        return bytes_concat(reverse(acc2))
                    else:
                        return bytes_concat(reverse(cons((pad + "}\n"), acc2)))
            else:
                cstr = xar_render_cond(tst, env, stbl, lang)
                hdr = xar_fmt_if_hdr(
                    pad,
                    ("if" if al_truthy(is_first) else ("elif" if al_equal(lang, "py") else "} else if")),
                    cstr,
                    lang
                )
                bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                return xar_render_cond_chain(rem, mode, lvl, env, stbl, lang, None, cons(bstr, cons(hdr, acc)))

# `case` statement helpers
# Check whether a `case` key is a literal (`nil`, `t`, integer, finite f64, or string) directly
# expressible in Python/Rust native `match`.
def xar_py_lit_key_p(k):
    return (
        True
        if (k is None)
        else (
            True
            if al_eq(k, True)
            else (True if numberp(k) else al_or(xar_finite_f64_p(k), lambda: stringp(k)))
        )
    )

# Check whether every key in a multi-key `case` clause is a native-matchable literal.
def xar_py_lit_keys_p(ks):
    if (ks is None):
        return True
    elif (pairp(ks) and al_truthy(xar_py_lit_key_p(head(ks)))):
        return xar_py_lit_keys_p(tail(ks))
    else:
        return None

# Verify that a `case` form can emit native Python/Rust `match` (all literal keys, non-empty key
# lists, default only in last position).
def xar_py_case_match_ok_p(clauses):
    if (clauses is None):
        return True
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return None
        else:
            kpat = head(cl)
            if al_truthy(xar_case_default_p(kpat)):
                return al_bool((tail(clauses) is None))
            elif (kpat is None):
                return None
            elif pairp(kpat):
                return (
                    (xar_py_case_match_ok_p(tail(clauses)) if al_truthy(xar_py_lit_keys_p(kpat)) else None)
                    if (not (kpat is None))
                    else None
                )
            else:
                return (xar_py_case_match_ok_p(tail(clauses)) if al_truthy(xar_py_lit_key_p(kpat)) else None)

# Render a single literal `case` key into a Python `match` pattern token.
def xar_py_lit_pat_str(k):
    if (k is None):
        return "None"
    elif al_eq(k, True):
        return "True"
    elif (numberp(k) or f64p(k)):
        return xar_num_lit(k, "py")
    elif stringp(k):
        return xar_escape_str(k)
    else:
        return "_"

# Join multiple literal `case` keys into a Python `k1 | k2` OR-pattern.
def xar_py_lit_pat_list(ks, acc):
    if (not pairp(ks)):
        return string_join(reverse(acc), " | ")
    else:
        return xar_py_lit_pat_list(tail(ks), cons(xar_py_lit_pat_str(head(ks)), acc))

# Emit Python 3.10+ `case` clauses for a literal-key `(case ...)`, adding a `case _: return None`
# default in value modes.
def xar_render_py_case_match(clauses, mode, lvl, env, stbl, has_else, acc):
    if (clauses is None):
        acc2 = (
            cons(
                (xar_indent(lvl) + "case _:\n" + xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), "py")),
                acc
            )
            if ((not al_truthy(has_else)) and (not al_equal(mode, "void")))
            else acc
        )
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_py_case_match(rem, mode, lvl, env, stbl, has_else, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pstr = ("_" if al_truthy(is_else) else xar_py_lit_pat_list(xar_case_keys(kpat), None))
            hdr = (xar_indent(lvl) + "case " + pstr + ":\n")
            bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, "py", None)
            return xar_render_py_case_match(rem, mode, lvl, env, stbl, (has_else if al_truthy(has_else) else is_else), cons(bstr, cons(hdr, acc)))

# Lower `(case ...)` into an `if`/`elif`/`else` chain when keys include symbols, empty key lists, or
# a non-final default clause.
def xar_render_case_if(kvar, clauses, mode, lvl, env, stbl, lang, first, acc):
    if (clauses is None):
        if (not al_equal(mode, "void")):
            pad = xar_lang_indent(lang, lvl)
            if al_equal(lang, "py"):
                tail_2 = (
                    xar_emit_ret_str("None", mode, lvl, lang)
                    if al_truthy(first)
                    else (pad + "else:\n" + xar_emit_ret_str("None", mode, al_wrap((lvl + 1)), lang))
                )
                return bytes_concat(reverse(cons(tail_2, acc)))
            else:
                tail_2 = (
                    xar_emit_ret_str(xar_lit_nil(lang), mode, lvl, lang)
                    if al_truthy(first)
                    else (pad + "} else {\n" + xar_emit_ret_str(xar_lit_nil(lang), mode, al_wrap((lvl + 1)), lang) + pad + "}\n")
                )
                return bytes_concat(reverse(cons(tail_2, acc)))
        elif (al_truthy(first) or al_equal(lang, "py")):
            return bytes_concat(reverse(acc))
        else:
            return bytes_concat(reverse(cons((xar_lang_indent(lang, lvl) + "}\n"), acc)))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_case_if(kvar, rem, mode, lvl, env, stbl, lang, first, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pad = xar_lang_indent(lang, lvl)
            if al_truthy(is_else):
                if al_truthy(first):
                    b0 = xar_render_stmts(body, mode, lvl, env, stbl, lang, None)
                    return bytes_concat(reverse(cons(b0, acc)))
                else:
                    hdr = ((pad + "else:\n") if al_equal(lang, "py") else (pad + "} else {\n"))
                    bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                    acc2 = cons(bstr, cons(hdr, acc))
                    if al_equal(lang, "py"):
                        return bytes_concat(reverse(acc2))
                    else:
                        return bytes_concat(reverse(cons((pad + "}\n"), acc2)))
            else:
                keys = xar_case_keys(kpat)
                eq_op = (" === " if al_truthy(xar_str_eq2(lang, "js", "ts")) else " == ")
                or_op = (" or " if al_equal(lang, "py") else " || ")
                cond_s = (
                    xar_lit_false(lang)
                    if (keys is None)
                    else xar_case_if_cond(kvar, keys, eq_op, or_op, lang, None)
                )
                hdr = ((pad + ("if " if al_truthy(first) else "elif ") + cond_s + ":\n") if al_equal(lang, "py") else ((pad + ("if (" if al_truthy(first) else "} else if (") + cond_s + ") {\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + ("if " if al_truthy(first) else "} else if ") + cond_s + " {\n")))
                bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                return xar_render_case_if(kvar, rem, mode, lvl, env, stbl, lang, None, cons(bstr, cons(hdr, acc)))

# Build a disjunction of equality checks (`k == key1 or k == key2`) for a `case`-as-`if` clause.
def xar_case_if_cond(kvar, keys, eq_op, or_op, lang, acc):
    if (not pairp(keys)):
        return string_join(reverse(acc), or_op)
    else:
        chk = (
            ("al_equal(" + kvar + ", " + xar_render_quote(head(keys), lang) + ")")
            if al_equal(lang, "py")
            else (kvar + eq_op + xar_render_quote(head(keys), lang))
        )
        return xar_case_if_cond(kvar, tail(keys), eq_op, or_op, lang, cons(chk, acc))

# Emit stacked JS/TS `case <quoted-key>:` labels for a multi-key `case` branch.
def xar_js_switch_labels(keys, pad, lang, acc):
    if (not pairp(keys)):
        return bytes_concat(reverse(acc))
    else:
        return xar_js_switch_labels(tail(keys), pad, lang, cons((pad + "case " + xar_render_quote(head(keys), lang) + ":\n"), acc))

# Emit JS/TS `switch` cases, dropping unreachable clauses after `else`/`t` so JS `default:` semantics
# match Alien's ordered dispatch.
def xar_render_js_switch(clauses, mode, lvl, env, stbl, lang, has_def, acc):
    if (clauses is None):
        acc2 = (
            cons(
                (xar_lang_indent(lang, lvl) + "default: {\n" + xar_lang_indent(lang, al_wrap((lvl + 1))) + "return null;\n" + xar_lang_indent(lang, lvl) + "}\n"),
                acc
            )
            if ((not al_truthy(has_def)) and al_equal(mode, "ret"))
            else acc
        )
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_js_switch(rem, mode, lvl, env, stbl, lang, has_def, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pad = xar_lang_indent(lang, lvl)
            keys = (None if al_truthy(is_else) else xar_case_keys(kpat))
            if ((not al_truthy(is_else)) and (keys is None)):
                return xar_render_js_switch(rem, mode, lvl, env, stbl, lang, has_def, acc)
            elif (al_truthy(is_else) and al_truthy(has_def)):
                return xar_render_js_switch(None, mode, lvl, env, stbl, lang, has_def, acc)
            else:
                lbls = ((pad + "default:\n") if al_truthy(is_else) else xar_js_switch_labels(keys, pad, lang, None))
                open = (pad + "{\n")
                bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                brk = (
                    (xar_lang_indent(lang, al_wrap((lvl + 1))) + "break;\n")
                    if (al_equal(mode, "void") and (not al_truthy(is_else)))
                    else ""
                )
                cls = (pad + "}\n")
                return xar_render_js_switch((None if al_truthy(is_else) else rem), mode, lvl, env, stbl, lang, (has_def if al_truthy(has_def) else is_else), cons(cls, cons(brk, cons(bstr, cons(open, cons(lbls, acc))))))

# Python PEP 634 `case 0:` / `case 1:` matches bool (`False`/`True`) and floats (`0.0`/`1.0`),
# so only use Python `match` for `case` when no numeric literal keys are present; otherwise use al_equal if-chain.
def xar_py_case_no_num_key_p(k):
    return (al_bool((k is None)) or (al_eq(k, True) or stringp(k)))

def xar_py_case_no_num_keys_p(ks):
    if (ks is None):
        return True
    elif (pairp(ks) and al_truthy(xar_py_case_no_num_key_p(head(ks)))):
        return xar_py_case_no_num_keys_p(tail(ks))
    else:
        return None

def xar_py_case_match_safe_p(clauses):
    if (clauses is None):
        return True
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return None
        else:
            kpat = head(cl)
            if al_truthy(xar_case_default_p(kpat)):
                return al_bool((tail(clauses) is None))
            elif (kpat is None):
                return None
            elif pairp(kpat):
                return (
                    xar_py_case_match_safe_p(tail(clauses))
                    if al_truthy(xar_py_case_no_num_keys_p(kpat))
                    else None
                )
            else:
                return (xar_py_case_match_safe_p(tail(clauses)) if al_truthy(xar_py_case_no_num_key_p(kpat)) else None)

# Dispatch statement-position `(case ...)` to native Python/Rust `match`, JS/TS `switch`, or an
# `if`/`elif` fallback.
def xar_render_case_stmt(key, clauses, mode, lvl, env, stbl, lang):
    kstr = xar_render_expr(key, env, stbl, lang)
    pad = xar_lang_indent(lang, lvl)
    if al_equal(lang, "py"):
        if al_truthy(xar_py_case_match_safe_p(clauses)):
            return (pad + "match " + kstr + ":\n" + xar_render_py_case_match(clauses, mode, al_wrap((lvl + 1)), env, stbl, None, None))
        else:
            kv, env2 = xar_env_alloc(sym("__xar_case_k"), env, "py", True)
            return (pad + kv + " = " + kstr + "\n" + xar_render_case_if(kv, clauses, mode, lvl, env2, stbl, "py", True, None))
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        return (pad + "switch (" + kstr + ") {\n" + xar_render_js_switch(clauses, mode, al_wrap((lvl + 1)), env, stbl, lang, None, None) + pad + "}\n")
    else:
        if al_truthy(xar_py_case_match_ok_p(clauses)):
            return (pad + "match " + kstr + " {\n" + xar_render_rust_case_match(clauses, mode, al_wrap((lvl + 1)), env, stbl, None, None) + pad + "}\n")
        else:
            kv, env2 = xar_env_alloc(sym("__xar_case_k"), env, "rust", True)
            return (pad + "let " + kv + " = " + kstr + ";\n" + xar_render_case_if(kv, clauses, mode, lvl, env2, stbl, "rust", True, None))

# Render a single literal `case` key into a Rust `match` pattern token.
def xar_rust_lit_pat_str(k):
    if (k is None):
        return "None"
    elif al_eq(k, True):
        return "true"
    elif (numberp(k) or f64p(k)):
        return xar_num_lit(k, "rust")
    elif stringp(k):
        return xar_escape_str(k)
    else:
        return "_"

# Join multiple literal `case` keys into a Rust `k1 | k2` pattern.
def xar_rust_lit_pat_list(ks, acc):
    if (not pairp(ks)):
        return string_join(reverse(acc), " | ")
    else:
        return xar_rust_lit_pat_list(tail(ks), cons(xar_rust_lit_pat_str(head(ks)), acc))

# Emit Rust `match` arms for a literal-key `(case ...)`, appending an exhaustive `_ =>` arm when no
# default clause exists.
def xar_render_rust_case_match(clauses, mode, lvl, env, stbl, has_else, acc):
    if (clauses is None):
        acc2 = (
            cons((xar_indent(lvl) + "_ => " + ("None,\n" if al_equal(mode, "ret") else "{},\n")), acc)
            if (not al_truthy(has_else))
            else acc
        )
        return bytes_concat(reverse(acc2))
    else:
        cl = head(clauses)
        rem = tail(clauses)
        if (not pairp(cl)):
            return xar_render_rust_case_match(rem, mode, lvl, env, stbl, has_else, acc)
        else:
            kpat = head(cl)
            body = ([None] if (tail(cl) is None) else tail(cl))
            is_else = xar_case_default_p(kpat)
            pstr = ("_" if al_truthy(is_else) else xar_rust_lit_pat_list(xar_case_keys(kpat), None))
            pad = xar_indent(lvl)
            hdr = (pad + pstr + " => {\n")
            bstr = xar_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, "rust", None)
            cls = (pad + "}\n")
            return xar_render_rust_case_match(rem, mode, lvl, env, stbl, (has_else if al_truthy(has_else) else is_else), cons(cls, cons(bstr, cons(hdr, acc))))

# Render `match` clauses against an already-bound scrutinee variable, choosing native `match` or
# `if`-chain per target.
def xar_render_match_clauses_on_var(mv, clauses, mode, lvl, env2, stbl, lang, is_adt):
    if al_equal(lang, "py"):
        if al_truthy(xar_py_match_all_ok_in_p(clauses, env2, stbl)):
            return (xar_lang_indent(lang, lvl) + "match " + mv + ":\n" + xar_render_py_match_clauses(clauses, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, None))
        else:
            return xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "py", True, is_adt, None)
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        return xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, lang, True, is_adt, None)
    elif al_truthy(xar_rust_match_all_ok_in_p(clauses, env2, stbl)):
        return (xar_lang_indent(lang, lvl) + "match " + mv + " {\n" + xar_render_rust_match_clauses(clauses, mode, al_wrap((lvl + 1)), env2, stbl, is_adt, None, None) + xar_lang_indent(lang, lvl) + "}\n")
    else:
        return xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "rust", True, is_adt, None)

# Evaluate a `match` scrutinee once and dispatch its clauses to Python `match`, Rust `match`, or a
# JS/TS/fallback `if`-chain.
def xar_render_match_stmt(scrut, clauses, mode, lvl, env, stbl, lang):
    sstr = xar_render_expr(scrut, env, stbl, lang)
    pad = xar_lang_indent(lang, lvl)
    is_adt = xar_match_adt_in_p(clauses, env, stbl)
    if al_equal(lang, "py"):
        if al_truthy(xar_py_match_all_ok_in_p(clauses, env, stbl)):
            return (pad + "match " + sstr + ":\n" + xar_render_py_match_clauses(clauses, mode, al_wrap((lvl + 1)), env, stbl, is_adt, None))
        else:
            mv, env2 = xar_env_alloc(sym("__xar_m"), env, "py", True)
            return (pad + mv + " = " + sstr + "\n" + xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, "py", True, is_adt, None))
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        mv, env2 = xar_env_alloc(sym("__xar_m"), env, lang, True)
        return (pad + "const " + mv + " = " + sstr + ";\n" + xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl, lang, True, is_adt, None))
    elif al_truthy(xar_rust_match_all_ok_in_p(clauses, env, stbl)):
        stbl_m = (
            map_put(stbl, "__cur_match_scrut_ty", xar_infer_arg_ty(scrut, stbl))
            if ((not (stbl is None)) and (("__cur_bounds" in stbl) or ("__has_traits" in stbl)))
            else stbl
        )
        return (pad + "match " + sstr + " {\n" + xar_render_rust_match_clauses(clauses, mode, al_wrap((lvl + 1)), env, stbl_m, is_adt, None, None) + pad + "}\n")
    else:
        mv, env2 = xar_env_alloc(sym("__xar_m"), env, "rust", True)
        stbl_m = (
            map_put(stbl, "__cur_match_scrut_ty", xar_infer_arg_ty(scrut, stbl))
            if ((not (stbl is None)) and (("__cur_bounds" in stbl) or ("__has_traits" in stbl)))
            else stbl
        )
        return (pad + "let " + mv + " = " + sstr + ";\n" + xar_render_if_match_clauses(mv, clauses, mode, lvl, env2, stbl_m, "rust", True, is_adt, None))

# Render an actor `(recv-match ...)` statement using `recv()` or `recv_timeout(...)` with optional
# `:after` timeout handling.
def xar_render_recv_match_stmt(clauses, mode, lvl, env, stbl, lang):
    pcls, has_after, to_e, abody = xar_split_recv_clauses(clauses, None)
    pad = xar_lang_indent(lang, lvl)
    is_adt = xar_match_adt_in_p(pcls, env, stbl)
    stbl_r = (xar_stbl_clear_match_scrut(stbl) if al_equal(lang, "rust") else stbl)
    if (not al_truthy(has_after)):
        mv, env2 = xar_env_alloc(sym("__xar_msg"), env, lang, True)
        if al_equal(lang, "py"):
            return (pad + mv + " = recv()  # recv-match\n" + (
                xar_emit_pass(mode, lvl, lang)
                if (pcls is None)
                else xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt)
            ))
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return (pad + "const " + mv + " = recv(); // recv-match\n" + (
                xar_emit_pass(mode, lvl, lang)
                if (pcls is None)
                else xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl, lang, is_adt)
            ))
        else:
            return (pad + "let " + mv + " = recv(); // recv-match\n" + (
                xar_emit_pass(mode, lvl, lang)
                if (pcls is None)
                else xar_render_match_clauses_on_var(mv, pcls, mode, lvl, env2, stbl_r, lang, is_adt)
            ))
    else:
        msgv, env1 = xar_env_alloc(sym("__xar_msg"), env, lang, True)
        mv, env2 = xar_env_alloc(sym("__xar_m"), env1, lang, True)
        tstr = xar_render_expr(to_e, env, stbl, lang)
        pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)))
        astr = xar_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, lang, None)
        mstr = (
            xar_emit_pass(mode, al_wrap((lvl + 1)), lang)
            if (pcls is None)
            else xar_render_match_clauses_on_var(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl_r, lang, is_adt)
        )
        if al_equal(lang, "py"):
            return (pad + msgv + " = recv_timeout(" + tstr + ")  # recv-match\n" + pad + "if " + msgv + " is None:\n" + astr + pad + "else:\n" + ("" if (pcls is None) else (pad1 + mv + " = " + msgv + "[1]\n")) + mstr)
        elif al_truthy(xar_str_eq2(lang, "js", "ts")):
            return (pad + "const " + msgv + " = recvTimeout(" + tstr + "); // recv-match\n" + pad + "if (" + msgv + " === null) {\n" + astr + pad + "} else {\n" + ("" if (pcls is None) else (pad1 + "const " + mv + " = " + msgv + "[1];\n")) + mstr + pad + "}\n")
        else:
            astr2 = xar_render_stmts(abody, mode, al_wrap((lvl + 2)), env1, stbl, "rust", None)
            mstr2 = (
                xar_emit_pass(mode, al_wrap((lvl + 2)), lang)
                if (pcls is None)
                else xar_render_match_clauses_on_var(mv, pcls, mode, al_wrap((lvl + 2)), env2, stbl_r, "rust", is_adt)
            )
            pad2 = xar_lang_indent(lang, al_wrap((lvl + 2)))
            return (pad + "let " + msgv + " = recv_timeout(" + tstr + "); // recv-match\n" + pad + "match " + msgv + " {\n" + pad1 + "None => {\n" + astr2 + pad1 + "}\n" + pad1 + "Some(" + mv + ") => {\n" + (pad2 if (pcls is None) else "") + mstr2 + pad1 + "}\n" + pad + "}\n")

# Return true if any statement in a sequence emits block-level local declarations.
def xar_stmts_any_need_block_p(xs, wrap_arena):
    if (not pairp(xs)):
        return None
    elif al_truthy(xar_stmt_needs_block_p(head(xs), wrap_arena)):
        return True
    else:
        return xar_stmts_any_need_block_p(tail(xs), wrap_arena)

# Return true when a non-tail statement emits block-level local declarations that need `{ ... }`
# scoping in brace-delimited targets (JS/TS/Rust/Go) to avoid duplicate bindings across siblings.
def xar_stmt_needs_block_p(expr, wrap_arena):
    if (pairp(expr) and symbolp(head(expr))):
        hn = str(head(expr))
        if (al_equal(hn, "let") or
            al_equal(hn, "par-let") or
            al_equal(hn, "let*") or
            al_equal(hn, "mv-let") or
            al_equal(hn, "bind") or
            al_equal(hn, "->>") or
            al_equal(hn, "match") or
            al_equal(hn, "case") or
            al_equal(hn, "recv-match")):
            return True
        elif al_equal(hn, "progn"):
            return xar_stmts_any_need_block_p(tail(expr), wrap_arena)
        elif (al_truthy(wrap_arena) and al_equal(hn, "with-arena")):
            return xar_stmts_any_need_block_p(tail(expr), wrap_arena)
        else:
            return None
    else:
        return None

# Tail-recursive statement sequence renderer!
# Flattens tail-position `let`, `let*`, `mv-let`, `progn` in O(1) stack!
def xar_render_stmts(stmts, mode, lvl, env, stbl, lang, acc):
    if (stmts is None):
        return bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
    else:
        cur = head(stmts)
        rem = tail(stmts)
        if pairp(rem):
            s1 = (
                (
                    lambda pad:
                        (pad + "{\n" + xar_render_stmts([cur], "void", al_wrap((lvl + 1)), env, stbl, lang, None) + pad + "}\n")
                )(xar_lang_indent(lang, lvl))
                if ((not al_equal(lang, "py")) and al_truthy(xar_stmt_needs_block_p(cur, None)))
                else xar_render_stmts([cur], "void", lvl, env, stbl, lang, None)
            )
            return xar_render_stmts(rem, mode, lvl, env, stbl, lang, cons(s1, acc))
        elif (pairp(cur) and symbolp(head(cur))):
            hn = str(head(cur))
            args = tail(cur)
            if al_equal(hn, "progn"):
                if (args is None):
                    return bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
                else:
                    return xar_render_stmts(args, mode, lvl, env, stbl, lang, acc)
            elif al_equal(hn, "with-arena"):
                pad = xar_lang_indent(lang, lvl)
                cbody = ([None] if (args is None) else args)
                if al_equal(lang, "py"):
                    return bytes_concat(reverse(cons((pad + "# with-arena\n" + xar_render_stmts(cbody, mode, lvl, env, stbl, "py", None)), acc)))
                elif (al_truthy(xar_str_eq2(lang, "js", "ts")) and (not al_equal(mode, "result"))):
                    pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)))
                    bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                    return bytes_concat(reverse(cons((pad + "{\n" + pad1 + "// with-arena\n" + bstr + pad + "}\n"), acc)))
                elif al_equal(lang, "rust"):
                    pad1 = xar_lang_indent(lang, al_wrap((lvl + 1)))
                    bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, "rust", None)
                    return bytes_concat(reverse(cons((pad + "{\n" + pad1 + "// with-arena\n" + bstr + pad + "}\n"), acc)))
                else:
                    return bytes_concat(reverse(cons((pad + "// with-arena\n" + xar_render_stmts(cbody, mode, lvl, env, stbl, lang, None)), acc)))
            elif (al_truthy(xar_str_eq2(hn, "let", "par-let")) and pairp(args)):
                bnds = head(args)
                body = ([None] if (tail(args) is None) else tail(args))
                is_par = al_equal(hn, "par-let")
                pad = xar_lang_indent(lang, lvl)
                if (not al_truthy(xar_proper_list_p(bnds))):
                    return xar_render_stmts(body, mode, lvl, env, stbl, lang, acc)
                else:
                    dedup = True
                    pbnds, env2 = xar_let_prep_loop(bnds, env, env, stbl, lang, dedup, None)
                    cmt = (
                        (pad + ("# par-let\n" if al_equal(lang, "py") else "// par-let\n"))
                        if al_truthy(is_par)
                        else ""
                    )
                    bstr = (cmt + xar_emit_let_bnds(pbnds, lvl, lang, None))
                    stbl2 = xar_stbl_let_tys(stbl, bnds, None, lang)
                    return xar_render_stmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc))
            elif (al_equal(hn, "let*") and pairp(args)):
                bnds = head(args)
                body = ([None] if (tail(args) is None) else tail(args))
                if (not al_truthy(xar_proper_list_p(bnds))):
                    return xar_render_stmts(body, mode, lvl, env, stbl, lang, acc)
                else:
                    env2, bstr = xar_letstar_emit_loop(bnds, lvl, env, stbl, lang, None)
                    stbl2 = xar_stbl_let_tys(stbl, bnds, True, lang)
                    return xar_render_stmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc))
            elif (al_truthy(xar_str_eq2(hn, "mv-let", "bind")) and pairp(args) and pairp(tail(args))):
                vars = head(args)
                prod = head(tail(args))
                body = ([None] if (tail(tail(args)) is None) else tail(tail(args)))
                env2, bstr = xar_emit_mvlet(vars, prod, lvl, env, stbl, lang)
                stbl2 = xar_stbl_mvlet_tys(stbl, vars, prod, lang)
                return xar_render_stmts(body, mode, lvl, env2, stbl2, lang, cons(bstr, acc))
            elif al_equal(hn, "if"):
                n = xar_proper_list_len(args)
                if (n < 2):
                    return bytes_concat(reverse(cons(xar_emit_pass(mode, lvl, lang), acc)))
                else:
                    tst = head(args)
                    thn = head(tail(args))
                    els = (head(tail(tail(args))) if (n >= 3) else None)
                    s = xar_render_if_chain(tst, thn, els, mode, lvl, env, stbl, lang, True, None)
                    return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "cond"):
                s = xar_render_cond_chain(args, mode, lvl, env, stbl, lang, True, None)
                return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "->>"):
                return xar_render_stmts([xar_desugar_thread(args, env)], mode, lvl, env, stbl, lang, acc)
            elif (al_equal(hn, "case") and pairp(args)):
                s = xar_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, lang)
                return bytes_concat(reverse(cons(s, acc)))
            elif (al_equal(hn, "match") and pairp(args)):
                s = xar_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, lang)
                return bytes_concat(reverse(cons(s, acc)))
            elif (al_equal(hn, "recv-match") and pairp(args)):
                s = xar_render_recv_match_stmt(args, mode, lvl, env, stbl, lang)
                return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "error"):
                pad = xar_lang_indent(lang, lvl)
                vals = xar_render_expr_list(args, env, stbl, lang, None)
                arg_s = ("\"error\"" if (vals is None) else string_join(vals, ", "))
                line = ((pad + "raise RuntimeError(" + arg_s + ")\n") if al_equal(lang, "py") else ((pad + "throw new Error(" + arg_s + ");\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + "panic!(\"{}\", " + al_list_head_or(vals, "\"error\"") + ");\n")))
                return bytes_concat(reverse(cons(line, acc)))
            elif al_equal(hn, "catch-return"):
                pad = xar_lang_indent(lang, lvl)
                cbody = ([None] if (args is None) else args)
                bstr = xar_render_stmts(cbody, mode, al_wrap((lvl + 1)), env, stbl, lang, None)
                s = ((pad + "try:\n" + bstr + pad + "except ReturnVal as _rv:\n" + xar_indent(al_wrap((lvl + 1))) + ("return _rv.value\n" if al_equal(mode, "ret") else ("result = _rv.value\n" if al_equal(mode, "result") else "_rv.value\n"))) if al_equal(lang, "py") else ((pad + "try {\n" + bstr + pad + "} catch (_rv) {\n" + xar_indent2(al_wrap((lvl + 1))) + ("return _rv;\n" if al_equal(mode, "ret") else "void _rv;\n") + pad + "}\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + "catch_return(|| {\n" + bstr + pad + "})\n")))
                return bytes_concat(reverse(cons(s, acc)))
            elif al_equal(hn, "return-val"):
                pad = xar_lang_indent(lang, lvl)
                vstr = (xar_lit_nil(lang) if (args is None) else xar_render_expr(head(args), env, stbl, lang))
                line = ((pad + "raise ReturnVal(" + vstr + ")\n") if al_equal(lang, "py") else ((pad + "throw " + vstr + ";\n") if al_truthy(xar_str_eq2(lang, "js", "ts")) else (pad + "return " + vstr + ";\n")))
                return bytes_concat(reverse(cons(line, acc)))
            elif al_equal(hn, "values"):
                vals = xar_render_expr_list(args, env, stbl, lang, None)
                vstr = (head(vals) if al_num_eq(xar_proper_list_len(vals), 1) else (("[" + string_join(vals, ", ") + "]") if al_truthy(xar_str_eq2(lang, "js", "ts")) else ("()" if al_num_eq(xar_proper_list_len(vals), 0) else ("(" + string_join(vals, ", ") + ")"))))
                return bytes_concat(reverse(cons(xar_emit_ret_str(vstr, mode, lvl, lang), acc)))
            else:
                estr = xar_render_expr(cur, env, stbl, lang)
                return bytes_concat(reverse(cons(xar_emit_ret_str(estr, mode, lvl, lang), acc)))
        else:
            estr = xar_render_expr(cur, env, stbl, lang)
            return bytes_concat(reverse(cons(xar_emit_ret_str(estr, mode, lvl, lang), acc)))

# Unwrap a typed `&rest` annotation to the per-element type every target's variadic syntax expects:
# a bare type alias is expanded first (so `(type Ids (list i64))` yields `i64`, never `Vec<Ids>`),
# `(list T)`, `(vec T)`, and `(pvec T)` yield `T`, and a bare or empty sequence annotation yields
# `any` so the element type is never wrapped in a sequence twice.
def xar_rest_elem_ty(ty, env, stbl):
    ety = xar_expand_ty_alias(ty, env, stbl, 8)
    if (symbolp(ety) and
        al_truthy((
            lambda nm:
                (
                    al_equal(nm, "list") or
                    (al_equal(nm, "vec") or (al_equal(nm, "vector") or al_equal(nm, "pvec")))
                )
        )(string_downcase(str(ety))))):
        return sym("any")
    elif (pairp(ety) and
        symbolp(head(ety)) and
        al_truthy(xar_proper_list_p(ety)) and
        al_truthy((
            lambda hn:
                (al_equal(hn, "list") or (al_equal(hn, "vec") or al_equal(hn, "pvec")))
        )(string_downcase(str(head(ety)))))):
        if pairp(tail(ety)):
            return head(tail(ety))
        else:
            return sym("any")
    else:
        return ty

# Bind function parameters in lexical scope while collecting rendered types, `&rest`/dotted
# variadic flags, parameter refinement predicates, and `!unique` notes.
def xar_bind_typed_params_rest(ps, is_macro, env, stbl, lang, acc_n, acc_t, acc_p, acc_u):
    kw = xar_env_kw(env)
    if (ps is None):
        return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    elif (pairp(ps) and symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        if pairp(tail(ps)):
            sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(tail(ps)))
            nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
            stbl_r = (xar_stbl_rust_dyn(stbl, lang) if al_equal(lang, "rust") else stbl)
            tys = (
                xar_render_type_in(xar_rest_elem_ty(ty, env, stbl), lang, kw, env, stbl_r)
                if al_truthy(has_ty)
                else None
            )
            nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
            nacc_u = (
                cons((nm + ": " + str(ty)), acc_u)
                if (al_truthy(has_ty) and al_truthy(xar_ty_is_unique_p(ty)))
                else acc_u
            )
            return (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), True, reverse(nacc_p), reverse(nacc_u), env2)
        else:
            return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
    elif pairp(ps):
        sym_2, has_ty, ty, has_pred, pred = xar_split_typed_param(head(ps))
        nm, env2 = xar_env_alloc_wild(sym_2, env, lang, True)
        tys = (xar_render_type_in(ty, lang, kw, env, stbl) if al_truthy(has_ty) else None)
        nacc_p = (cons(pred, acc_p) if al_truthy(has_pred) else acc_p)
        nacc_u = (
            cons((nm + ": " + str(ty)), acc_u)
            if (al_truthy(has_ty) and al_truthy(xar_ty_is_unique_p(ty)))
            else acc_u
        )
        return xar_bind_typed_params_rest(tail(ps), is_macro, env2, stbl, lang, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
    elif symbolp(ps):
        nm, env2 = xar_env_alloc_wild(ps, env, lang, True)
        return (reverse(cons(nm, acc_n)), reverse(cons(None, acc_t)), is_macro, reverse(acc_p), reverse(acc_u), env2)
    else:
        return (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)

# Bind function parameters and return `(values param-names param-types has-rest new-env)` without
# refinement or uniqueness lists (non-macro).
def xar_bind_typed_params_loop(ps, env, stbl, lang, acc_n, acc_t):
    nms, tys, has_rest, _ps, _us, env2 = xar_bind_typed_params_rest(ps, None, env, stbl, lang, acc_n, acc_t, None, None)
    return (nms, tys, has_rest, env2)

# Bind parameter names and variadic rest flag in lexical scope, discarding type annotations (used for
# untyped lambdas).
def xar_bind_params(ps, env, stbl, lang):
    nms, _tys, has_rest, env2 = xar_bind_typed_params_loop(ps, env, stbl, lang, None, None)
    return (nms, has_rest, env2)

# Format Python function parameters, emitting `*name` for trailing `&rest` params and `: Type` where
# annotated.
def xar_fmt_py_params_ex(pnames, ptypes, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        pfx = ("*" if (al_truthy(has_rest) and (tail(pnames) is None)) else "")
        entry = ((pfx + nm) if (ty is None) else (pfx + nm + ": " + ty))
        return xar_fmt_py_params_ex(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))

# Format JavaScript function parameters, emitting `...name` for a trailing `&rest` parameter.
def xar_fmt_js_params(pnames, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        entry = (("..." + nm) if (al_truthy(has_rest) and (tail(pnames) is None)) else nm)
        return xar_fmt_js_params(tail(pnames), has_rest, cons(entry, acc))

# Format TypeScript function parameters, emitting `...name: readonly T[]` for trailing `&rest` params
# and defaulting untyped params to `unknown`.
def xar_fmt_ts_params_ex(pnames, ptypes, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        et = ("unknown" if (ty is None) else ty)
        is_rest = (al_bool((tail(pnames) is None)) if al_truthy(has_rest) else None)
        entry = (
            (
                lambda arr:
                    ("..." + nm + ": " + arr)
            )((
                    ("readonly (" + et + ")[]")
                    if (al_truthy(xar_str_contains_p(et, "=>")) or
                        al_truthy(xar_str_contains_p(et, " | ")) or
                        ((al_len(et) >= 9) and al_equal(al_sub(et, 0, 9), "readonly ")))
                    else ("readonly " + et + "[]")
                ))
            if al_truthy(is_rest)
            else (nm + ": " + et)
        )
        return xar_fmt_ts_params_ex(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))

# Format TypeScript function parameters, defaulting untyped parameters to `unknown`.
def xar_fmt_ts_params(pnames, ptypes, acc):
    return xar_fmt_ts_params_ex(pnames, ptypes, None, acc)

# Format Rust function parameters, wrapping typed `&rest` params in `Vec<T>` and defaulting untyped
# parameters to `Val`.
def xar_fmt_rust_params_ex(pnames, ptypes, has_rest, acc):
    if (pnames is None):
        return string_join(reverse(acc), ", ")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        is_rest = (al_bool((tail(pnames) is None)) if al_truthy(has_rest) else None)
        rt = ("Val" if (ty is None) else (("Vec<" + ty + ">") if al_truthy(is_rest) else ty))
        return xar_fmt_rust_params_ex(tail(pnames), tail(ptypes), has_rest, cons((nm + ": " + rt), acc))

# Extend a function's lexical scope with `result -> result` so `(ensures ...)` postconditions
# reference the captured return value.
def xar_make_ens_env(env, lang):
    rmap = xar_env_rmap(env)
    used = xar_env_used(env)
    kw = xar_env_kw(env)
    return [
        map_put(rmap, "result", "result"),
        map_put(used, "result", True),
        kw,
        xar_env_curmod(env),
        xar_env_aliases(env),
        xar_env_unqual(env)
    ]

# Copy key/value entries from a map into a module-context map under a given key prefix (`__al_` or
# `__uq_`).
def xar_ctx_add_kv_loop(m, pfx, ks, acc):
    if (ks is None):
        return acc
    else:
        return xar_ctx_add_kv_loop(m, pfx, tail(ks), map_put(acc, (pfx + head(ks)), m.get(head(ks))))

# Project the module, alias, and unqualified-import fields of a render environment into the flat map
# format expected by type-context lookups.
def xar_env_to_mod_ctx(env):
    if (env is None):
        return {}
    else:
        cm = xar_env_curmod(env)
        al = xar_env_aliases(env)
        uq = xar_env_unqual(env)
        c0 = ({} if (cm is None) else map_put({}, "__curmod", cm))
        c1 = (c0 if (al is None) else xar_ctx_add_kv_loop(al, "__al_", map_keys(al), c0))
        if (uq is None):
            return c1
        else:
            return xar_ctx_add_kv_loop(uq, "__uq_", map_keys(uq), c1)

# Register explicitly listed `:only` symbols from an `(import ...)` in the unqualified-import lookup
# map.
def xar_env_add_only(uq, tm, xs):
    if (xs is None):
        return uq
    elif pairp(xs):
        return xar_env_add_only((map_put(uq, string_downcase(str(head(xs))), tm) if symbolp(head(xs)) else uq), tm, tail(xs))
    else:
        return uq

# Tail-recursively map a list of lowercased member names to their defining inline module.
def xar_env_add_keys(uq, tm, ks):
    if (ks is None):
        return uq
    else:
        return xar_env_add_keys(map_put(uq, head(ks), tm), tm, tail(ks))

# Reserve sanitized imported identifier names in the `used` set so local variables do not collide
# with imported symbols.
def xar_add_used_idents(ks, lang, kw, used):
    if (ks is None):
        return used
    else:
        return xar_add_used_idents(tail(ks), lang, kw, map_put(used, xar_sanitize_ident(head(ks), lang, kw), True))

# Bind disambiguated TypeScript external `:only` imported symbols in `rmap` when hoisted aliases
# needed a `_2` suffix to avoid colliding with another external import or inline module root.
def xar_ts_bind_only_rmap(onlys, tm, kw, stbl, rmap):
    if (not pairp(onlys)):
        return rmap
    else:
        s = head(onlys)
        if symbolp(s):
            raw = str(s)
            san = xar_sanitize_ident(raw, "ts", kw)
            chosen = (san if (stbl is None) else al_map_get_or(stbl, ("__ts_ext_only_" + tm + ":" + san), san))
            rm1 = (rmap if al_equal(chosen, san) else map_put(rmap, raw, chosen))
            return xar_ts_bind_only_rmap(tail(onlys), tm, kw, stbl, rm1)
        else:
            return xar_ts_bind_only_rmap(tail(onlys), tm, kw, stbl, rmap)

# Apply an `(import ...)` form to the lexical scope environment, updating aliases, unqualified
# imports, disambiguated TypeScript external import bindings, and reserved `used` names.
def xar_env_apply_import(env, f, stbl, lang):
    if (not (pairp(tail(f)) and symbolp(head(tail(f))))):
        return env
    else:
        tm = string_downcase(str(head(tail(f))))
        has_al, alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
        apfx = (string_downcase(str(alias)) if al_truthy(has_al) else tm)
        kw = xar_env_kw(env)
        al0 = xar_env_aliases(env)
        al1a = map_put(({} if (al0 is None) else al0), apfx, tm)
        is_ts_ext = (al_equal(lang, "ts") and al_bool((not al_truthy(xar_inline_mod_p(tm, stbl)))))
        has_only_l = (
            (al_bool((not (onlys is None))) if al_truthy(xar_proper_list_p(onlys)) else None)
            if al_truthy(has_on)
            else None
        )
        al1 = (
            (
                lambda want_id:
                    (
                        lambda chosen:
                            map_put(al1a, ("__ts_alias_" + apfx), chosen)
                    )((
                            want_id
                            if (stbl is None)
                            else al_map_get_or(stbl, ("__ts_ext_id_" + tm + ":" + want_id), want_id)
                        ))
            )((
                    xar_sanitize_ident(str(alias), "ts", kw)
                    if al_truthy(has_al)
                    else xar_sanitize_ident(str(head(tail(f))), "ts", kw)
                ))
            if (al_truthy(is_ts_ext) and (not al_truthy(has_only_l)))
            else al1a
        )
        rm1 = (
            xar_ts_bind_only_rmap(onlys, tm, kw, stbl, xar_env_rmap(env))
            if (al_truthy(is_ts_ext) and al_truthy(has_only_l))
            else xar_env_rmap(env)
        )
        uq0 = (lambda m: ({} if (m is None) else m))(xar_env_unqual(env))
        uq1 = (xar_env_add_only(uq0, tm, onlys) if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))) else (uq0 if al_truthy(has_al) else (
            lambda exp_all:
                (
                    lambda exps:
                        (
                            xar_env_add_keys(uq0, tm, map_keys(exps))
                            if ((not al_truthy(exp_all)) and (not (exps is None)))
                            else (
                                lambda defs:
                                    (uq0 if (defs is None) else xar_env_add_keys(uq0, tm, map_keys(defs)))
                            )((None if (stbl is None) else stbl.get(("__mod_defs_" + tm))))
                        )
                )((None if (stbl is None) else stbl.get(("__mod_exps_" + tm))))
        )((None if (stbl is None) else stbl.get(("__mod_exp_all_" + tm))))))
        u1 = xar_add_used_idents(map_keys(uq1), lang, kw, xar_env_used(env))
        u2 = map_put(u1, xar_sanitize_ident(apfx, lang, kw), True)
        return [rm1, u2, kw, xar_env_curmod(env), al1, uq1]

# Render `(requires ...)` or `(ensures ...)` contract clauses as Python `assert` or Rust
# `debug_assert!` statements.
def xar_render_contract_asserts(exprs, kind, env, stbl, lang, acc):
    if (exprs is None):
        return bytes_concat(reverse(acc))
    else:
        es = xar_render_cond(head(exprs), env, stbl, lang)
        line = (
            ("    assert " + es + ", \"" + kind + "\"\n")
            if al_equal(lang, "py")
            else ("    debug_assert!(" + es + ");\n")
        )
        return xar_render_contract_asserts(tail(exprs), kind, env, stbl, lang, cons(line, acc))

# Format contract predicates as sanitized JSDoc `@requires` / `@ensures` tags for JS and TS.
def xar_jsdoc_contract_tags(exprs, tag, env, stbl, lang, acc):
    if (exprs is None):
        return reverse(acc)
    else:
        es = xar_sanitize_comment(xar_render_cond(head(exprs), env, stbl, lang), True)
        return xar_jsdoc_contract_tags(tail(exprs), tag, env, stbl, lang, cons(("@" + tag + " " + es), acc))

# Assemble a single-line JSDoc `/** ... */` block combining `@param` (with a `...` rest marker on a
# variadic tail), `@returns`, `@caps`, `@unique`, and contract tags.
def xar_js_jsdoc_tags(pnames, ptypes, has_ret, ret_ty, has_rest, extra_tags, acc):
    if (pnames is None):
        acc1 = xar_rev_append(extra_tags, acc)
        acc2 = (cons(("@returns {" + ret_ty + "}"), acc1) if al_truthy(has_ret) else acc1)
        if (acc2 is None):
            return ""
        else:
            return ("/** " + xar_sanitize_comment(string_join(reverse(acc2), " "), True) + " */\n")
    else:
        nm = head(pnames)
        ty = head(ptypes)
        dots = ("..." if (al_truthy(has_rest) and (tail(pnames) is None)) else "")
        return xar_js_jsdoc_tags(tail(pnames), tail(ptypes), has_ret, ret_ty, has_rest, extra_tags, (acc if (ty is None) else cons(("@param {" + dots + ty + "} " + nm), acc)))

# Render `(decreases ...)` termination measures as indented comments at the top of a function body.
def xar_render_decreases_comments(decs, env, stbl, lang, acc):
    if (decs is None):
        return bytes_concat(reverse(acc))
    else:
        es = xar_sanitize_comment(xar_render_expr(head(decs), env, stbl, lang), None)
        pad = xar_lang_indent(lang, 1)
        cmt = ("# decreases: " if al_equal(lang, "py") else "// decreases: ")
        line = (pad + cmt + es + "\n")
        return xar_render_decreases_comments(tail(decs), env, stbl, lang, cons(line, acc))

# Render a function's static capability annotation (`!caps: ...`) as a preceding header comment for
# Python and Rust.
def xar_render_cap_comment(cap_s, lang):
    if ((cap_s is None) or al_num_eq(al_len(cap_s), 0)):
        return ""
    else:
        cmt = ("# " if al_equal(lang, "py") else "// ")
        clean = xar_sanitize_comment(cap_s, None)
        return (cmt + "!caps: " + clean + "\n")

# Render `!unique` ownership annotations on parameters and return types as a preceding header comment
# for Python and Rust.
def xar_render_uniq_comment(uniq_notes, lang):
    if (uniq_notes is None):
        return ""
    else:
        cmt = ("# " if al_equal(lang, "py") else "// ")
        return (cmt + "!unique: " + xar_sanitize_comment(string_join(uniq_notes, ", "), None) + "\n")

# Allocate function parameters cleanly without colliding with top-level `used` names, then merge
# top-level `used` back for the body, keeping the parameter env's own entries (including the
# `__xar_loc_*` shadow markers) so a parameter always masks a same-named global.
def xar_bind_defun_params_keep_used(params, is_macro, env0, stbl, lang):
    top_used = xar_env_used(env0)
    param_env0 = xar_env_with_used(env0, {})
    pnames, ptypes, has_rest, param_reqs, uniq_ps, env1_raw = xar_bind_typed_params_rest(params, is_macro, param_env0, stbl, lang, None, None, None, None)
    env1 = xar_env_with_used(
        env1_raw,
        xar_merge_used_loop(
            pnames,
            xar_merge_used_loop(xar_env_loc_marks(xar_env_used(env1_raw)), top_used)
        )
    )
    return (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1)

# Render a `def`/`defun`/`def-`/`defun-local`/`defmacro` form with optional generic type parameters,
# effect parameters, gradual types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
# Extend a declaration's own type-parameter map with the enclosing scope's parameters (a
# parameterized impl's `A`, or a trait's type variable spelled `Self`), own parameters winning.
def xar_outer_tpset(otps, onames, kw, tpset):
    if (otps is None):
        return tpset
    else:
        nm = head(otps)
        base = ({} if (tpset is None) else tpset)
        return xar_outer_tpset(tail(otps), onames, kw, (
            base
            if (nm in base)
            else map_put(base, nm, al_map_get_or(({} if (onames is None) else onames), nm, xar_pascal_ident(nm, kw)))
        ))

# Render one definition. A symbol table carrying `__outer_tparams` (and optional `__outer_tp_names`)
# scopes and bounds those enclosing type parameters without declaring them on this definition.
def xar_render_defun_env_ex(form, is_local, is_macro, env0, stbl, lang):
    _fn_sym, fn_raw, tparams0 = xar_split_fn_hdr(head(tail(form)))
    tparams, evars = xar_partition_tparams(tparams0)
    params = head(tail(tail(form)))
    rest = tail(tail(tail(form)))
    kw = xar_env_kw(env0)
    cm = xar_env_curmod(env0)
    cmap = xar_hdr_constraints(head(tail(form)))
    in_trait_impl = (al_bool((not (stbl is None))) and al_bool(("__in_trait_impl" in stbl)))
    base_fn0 = xar_sanitize_ident(fn_raw, lang, kw)
    base_fn = ("_wild" if (al_equal(lang, "rust") and al_equal(base_fn0, "_")) else base_fn0)
    fn_name = (
        xar_fix_ident_head((xar_mod_flat_pfx(cm, lang, kw) + "__" + base_fn), kw)
        if ((not (cm is None)) and al_truthy(xar_str_eq2(lang, "py", "js")))
        else base_fn
    )
    mod_ctx = xar_env_to_mod_ctx(env0)
    tvars, tpset0 = xar_disambig_tparams(tparams, kw, None)
    outer = (None if (stbl is None) else stbl.get("__outer_tparams"))
    otps = xar_tparam_strs(outer, None)
    onames = (None if (stbl is None) else stbl.get("__outer_tp_names"))
    tpset = xar_outer_tpset(otps, onames, kw, tpset0)
    stbl_in = (stbl if (outer is None) else map_del(map_del(stbl, "__outer_tparams"), "__outer_tp_names"))
    evset = (None if (evars is None) else xar_tparam_strs_to_set(evars, {}))
    bounds = xar_tparam_bounds(tparams, cmap, None)
    has_bounds = xar_any_bounds_p(bounds)
    all_tps = xar_append_fast(otps, tparams)
    all_bounds = xar_tparam_bounds(all_tps, xar_hdr_constraints_loop(outer, cmap), None)
    has_all_bounds = xar_any_bounds_p(all_bounds)
    bnote = (xar_bounds_note_in(tvars, bounds, env0, stbl, kw, lang, None) if al_truthy(has_bounds) else "")
    stbl_tp0 = xar_stbl_with_evset(xar_stbl_with_tpset(stbl_in, tpset), evset)
    stbl_tp1 = (
        xar_stbl_with_bounds_in(stbl_tp0, env0, all_tps, all_bounds, tpset)
        if al_truthy(has_all_bounds)
        else stbl_tp0
    )
    stbl_tp = (
        xar_stbl_with_param_tys(stbl_tp1, params)
        if (al_equal(lang, "rust") and al_truthy(has_all_bounds))
        else stbl_tp1
    )
    tgen_py = xar_py_tgen(tvars, bounds, env0, stbl, kw, None)
    tgen_ts = xar_br_tgen(tvars, bounds, env0, stbl, kw, "ts", None)
    tgen_rs = xar_br_tgen(tvars, bounds, env0, stbl, kw, "rust", None)
    tgen_br = (tgen_rs if al_equal(lang, "rust") else tgen_ts)
    req_cmt = (
        ("# requires: " + xar_sanitize_comment(bnote, True) + "\n")
        if (al_truthy(has_bounds) and al_equal(lang, "py") and al_truthy(xar_multi_bound_p(bounds)))
        else ""
    )
    tmpl_acc = (
        None
        if (tvars is None)
        else (
            lambda base:
                (
                    xar_append_fast(base, [("@requires " + xar_sanitize_comment(bnote, True))])
                    if (al_len(bnote) > 0)
                    else base
                )
        )([("@template " + string_join(tvars, ", "))])
    )
    has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body = xar_split_defun_parts_ev(rest, evset)
    ret_ty_expr, has_rpred, rpred = (
    xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx)
    if al_truthy(has_ret)
    else (None, None, None)
)
    pnames, ptypes, has_rest, param_reqs, uniq_ps, env1 = xar_bind_defun_params_keep_used(params, is_macro, env0, stbl_tp, lang)
    reqs = xar_append_fast(param_reqs, reqs0)
    ens = (cons(rpred, ens0) if al_truthy(has_rpred) else ens0)
    ret_ty = (xar_render_type_in(ret_ty_expr, lang, kw, env1, stbl_tp) if al_truthy(has_ret) else None)
    uniq_all = (
        xar_append_fast(uniq_ps, [("-> " + str(ret_ty_expr))])
        if (al_truthy(has_ret) and al_truthy(xar_ty_is_unique_p(ret_ty_expr)))
        else uniq_ps
    )
    cap_s = (xar_fmt_cap_spec(cap_spec) if al_truthy(has_cap) else (string_join(evars, " ") if (not (evars is None)) else None))
    cap_tag = (None if (cap_s is None) else [("@caps " + xar_sanitize_comment(cap_s, True))])
    uniq_tag = (
        None
        if (uniq_all is None)
        else [("@unique " + xar_sanitize_comment(string_join(uniq_all, ", "), True))]
    )
    ens_env = xar_make_ens_env(env1, lang)
    dec_s = xar_render_decreases_comments(decs, env1, stbl_tp, lang, None)
    pstr = (xar_fmt_py_params_ex(pnames, ptypes, has_rest, None) if al_equal(lang, "py") else (xar_fmt_ts_params_ex(pnames, ptypes, has_rest, None) if al_equal(lang, "ts") else (xar_fmt_rust_params_ex(pnames, ptypes, has_rest, None) if al_equal(lang, "rust") else xar_fmt_js_params(pnames, has_rest, None))))
    loc_cmt = ("" if al_truthy(in_trait_impl) else (("# macro\n" if al_equal(lang, "py") else "// macro\n") if al_truthy(is_macro) else (("# local\n" if al_equal(lang, "py") else "// local\n") if al_truthy(is_local) else "")))
    if al_equal(lang, "py"):
        cap_cmt = xar_render_cap_comment(cap_s, "py")
        uniq_cmt = xar_render_uniq_comment(uniq_all, "py")
        ret_ann = ((" -> " + ret_ty) if al_truthy(has_ret) else "")
        req_s = xar_render_contract_asserts(reqs, "requires", env1, stbl_tp, "py", None)
        bstr = (
            xar_render_stmts(body, "ret", 1, env1, stbl_tp, "py", None)
            if (ens is None)
            else (xar_render_stmts(body, "result", 1, env1, stbl_tp, "py", None) + xar_render_contract_asserts(ens, "ensures", ens_env, stbl_tp, "py", None) + "    return result\n")
        )
        return (loc_cmt + req_cmt + cap_cmt + uniq_cmt + "def " + fn_name + tgen_py + "(" + pstr + ")" + ret_ann + ":\n" + dec_s + req_s + bstr + "\n")
    elif al_equal(lang, "js"):
        ctags = xar_append_fast(
            cap_tag,
            xar_append_fast(
                uniq_tag,
                xar_append_fast(
                    xar_jsdoc_contract_tags(reqs, "requires", env1, stbl_tp, "js", None),
                    xar_jsdoc_contract_tags(ens, "ensures", ens_env, stbl_tp, "js", None)
                )
            )
        )
        jsdoc = xar_js_jsdoc_tags(pnames, ptypes, has_ret, ret_ty, has_rest, ctags, tmpl_acc)
        bstr = xar_render_stmts(body, "ret", 1, env1, stbl_tp, lang, None)
        return (loc_cmt + jsdoc + "function " + fn_name + "(" + pstr + ") {\n" + dec_s + bstr + "}\n\n")
    elif al_equal(lang, "ts"):
        exp2 = ("" if (al_truthy(is_local) or al_truthy(in_trait_impl)) else "export ")
        ret_ann = (ret_ty if al_truthy(has_ret) else "unknown")
        ctags = xar_append_fast(
            cap_tag,
            xar_append_fast(
                uniq_tag,
                xar_append_fast(
                    xar_jsdoc_contract_tags(reqs, "requires", env1, stbl_tp, "ts", None),
                    xar_jsdoc_contract_tags(ens, "ensures", ens_env, stbl_tp, "ts", None)
                )
            )
        )
        jsdoc = (
            ""
            if (ctags is None)
            else ("/** " + xar_sanitize_comment(string_join(ctags, " "), True) + " */\n")
        )
        bstr = xar_render_stmts(body, "ret", 1, env1, stbl_tp, lang, None)
        return (loc_cmt + jsdoc + exp2 + "function " + fn_name + tgen_br + "(" + pstr + "): " + ret_ann + " {\n" + dec_s + bstr + "}\n\n")
    else:
        cap_cmt = xar_render_cap_comment(cap_s, "rust")
        uniq_cmt = xar_render_uniq_comment(uniq_all, "rust")
        pub = ("" if (al_truthy(is_local) or al_truthy(in_trait_impl)) else "pub ")
        ret_ann = (ret_ty if al_truthy(has_ret) else "Val")
        req_s = xar_render_contract_asserts(reqs, "requires", env1, stbl_tp, "rust", None)
        bstr = (
            xar_render_stmts(body, "ret", 1, env1, stbl_tp, "rust", None)
            if (ens is None)
            else (
                lambda res_bind:
                    (res_bind + xar_render_contract_asserts(ens, "ensures", ens_env, stbl_tp, "rust", None) + "    result\n")
            )((
                    ("    let result = " + xar_indent_cont(xar_render_expr(head(body), env1, stbl_tp, "rust"), "    ") + ";\n")
                    if (tail(body) is None)
                    else ("    let result = {\n" + xar_render_stmts(body, "ret", 2, env1, stbl_tp, "rust", None) + "    };\n")
                ))
        )
        return (loc_cmt + req_cmt + cap_cmt + uniq_cmt + pub + "fn " + fn_name + tgen_br + "(" + pstr + ") -> " + ret_ann + " {\n" + dec_s + req_s + bstr + "}\n\n")

# Render a `def`/`defun`/`def-`/`defun-local` form with optional generic type parameters, gradual
# types, capabilities, `!unique` notes, contracts, and inline-module prefixing.
def xar_render_defun_env(form, is_local, env0, stbl, lang):
    return xar_render_defun_env_ex(form, is_local, None, env0, stbl, lang)

# Sanitize struct/variant field names and render their optional gradual types within the active
# scope.
def xar_prep_struct_fields_in(fields, env, stbl, lang, kw, acc_n, acc_t):
    if (fields is None):
        return (reverse(acc_n), reverse(acc_t))
    else:
        fsym, has_ty, ty = xar_split_typed_item(head(fields))
        fnm = xar_sanitize_ident(str(fsym), lang, kw)
        fty = (xar_render_type_in(ty, lang, kw, env, stbl) if al_truthy(has_ty) else None)
        return xar_prep_struct_fields_in(tail(fields), env, stbl, lang, kw, cons(fnm, acc_n), cons(fty, acc_t))

# Convert generic type-parameter names into keyword-safe PascalCase identifiers (e.g. `a` -> `A`).
def xar_pascal_tparams(tparams, kw, acc):
    if (tparams is None):
        return reverse(acc)
    else:
        return xar_pascal_tparams(tail(tparams), kw, cons(xar_pascal_ident(head(tparams), kw), acc))

# Render a `struct`/`defstruct` declaration as a frozen Python dataclass, frozen JS class, TS
# interface, or Rust struct plus its `make_*` constructor.
def xar_render_defstruct_env(form, env, stbl, lang):
    _ssym, sname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    kw = xar_env_kw(env)
    cname = xar_lookup_pascal_in(sname_raw, env, stbl, kw, lang)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang)
    tgen_py = ("" if (tvars is None) else ("(Generic[" + string_join(tvars, ", ") + "])"))
    tgen_br = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    fields = xar_struct_fields_ctx(form, stbl_tp, ({} if (tpset is None) else tpset), xar_env_to_mod_ctx(env))
    fnames, ftypes = xar_prep_struct_fields_in(fields, env, stbl_tp, lang, kw, None, None)
    if al_equal(lang, "py"):
        flines = (
            "    pass\n"
            if (fnames is None)
            else xar_pjtr_m_fmt_fields(fnames, ftypes, "object", "    ", "\n", "", None)
        )
        return ("@dataclass(frozen=True)\nclass " + cname + tgen_py + ":\n" + flines + "\n")
    elif al_equal(lang, "js"):
        tmpl = ("" if (tvars is None) else ("/** @template " + string_join(tvars, ", ") + " */\n"))
        args = string_join(fnames, ", ")
        assigns = xar_js_struct_assigns(fnames, None)
        return (tmpl + "class " + cname + " {\n  constructor(" + args + ") {\n" + assigns + "    Object.freeze(this);\n  }\n}\n\n")
    elif al_equal(lang, "ts"):
        flines = xar_pjtr_m_fmt_fields(fnames, ftypes, "unknown", "  readonly ", ";\n", "", None)
        return ("export interface " + cname + tgen_br + " {\n" + flines + "}\n\n")
    else:
        flines = xar_pjtr_m_fmt_fields(fnames, ftypes, "Val", "    pub ", ",\n", "", None)
        return ("pub struct " + cname + tgen_br + " {\n" + flines + "}\n\n" + xar_rust_struct_ctor(sname_raw, cname, tgen_br, fnames, ftypes, env, kw))

# Emit the Rust `make_*` struct constructor (the counterpart of the Go and Erlang ones) so rendered
# `(make-X ...)` calls resolve, skipping it when the program defines that function itself.
def xar_rust_struct_ctor(sname_raw, cname, tgen, fnames, ftypes, env, kw):
    make_raw = ("make-" + sname_raw)
    if (not (xar_env_rmap(env).get(make_raw) is None)):
        return ""
    else:
        return ("pub fn " + xar_sanitize_ident(make_raw, "rust", kw) + tgen + "(" + xar_pjtr_m_fmt_fields(fnames, ftypes, "Val", "", "", ", ", None) + ") -> " + cname + tgen + " {\n" + "    " + cname + " {" + ("" if (fnames is None) else (" " + string_join(fnames, ", ") + " ")) + "}\n}\n\n")

# Scoped symbol table and rendered spelling of a trait's type variable: inside a Rust trait it is
# `Self`, every other target binds it to a PascalCase type parameter. Keep top-level `(fn ...)`
# parameters as `impl Fn(...)` in Rust so trait declarations match their `impl` blocks.
def xar_trait_tp_stbl(tyvar, lang, kw, stbl):
    if al_equal(tyvar, ""):
        return (stbl, "")
    else:
        tv = ("Self" if al_equal(lang, "rust") else xar_pascal_ident(tyvar, kw))
        return (xar_stbl_with_tpset(stbl, map_put({}, tyvar, tv)), tv)

# Parameter type each target falls back to when a trait method header leaves a parameter untyped.
def xar_trait_dflt_ty(lang: str) -> str:
    if al_equal(lang, "py"):
        return "object"
    elif al_equal(lang, "rust"):
        return "Val"
    elif al_equal(lang, "ts"):
        return "unknown"
    else:
        return "any"

# Render one trait method header into `(values name params-str ret-str)` under the trait's scoped
# type variable, so every target formats the same resolved signature.
def xar_trait_method_sig(d, env, stbl_tp, lang, kw):
    mraw, params, has_ret, ret = xar_trait_method_parts(d)
    pn, pt = xar_prep_struct_fields_in(params, env, stbl_tp, lang, kw, None, None)
    return (xar_sanitize_ident(mraw, lang, kw), xar_pjtr_m_fmt_fields(pn, pt, xar_trait_dflt_ty(lang), "", "", ", ", None), (xar_render_type_in(ret, lang, kw, env, stbl_tp) if al_truthy(has_ret) else None))

# Check whether any expression in a proper list mentions `tyvar` inside a compound type.
def xar_ty_list_mentions_sym_p(xs, tyvar: str) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xar_ty_mentions_sym_nested_p(head(xs), tyvar, None)):
        return True
    else:
        return xar_ty_list_mentions_sym_p(tail(xs), tyvar)

# Check whether a raw type expression mentions `tyvar` inside a compound type (not bare at top
# level), the case where Rust requires `where Self: Sized` on a trait method item.
def xar_ty_mentions_sym_nested_p(ty, tyvar: str, top: bool) -> bool:
    if al_equal(tyvar, ""):
        return None
    elif symbolp(ty):
        if al_truthy(top):
            return None
        else:
            _isb, nm = xar_strip_bang(string_downcase(str(ty)))
            return al_equal(nm, tyvar)
    elif (pairp(ty) and symbolp(head(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        if al_truthy(xar_str_eq2(hn, "fn", "function")):
            args = tail(ty)
            return al_or(
                (xar_ty_list_mentions_sym_p(head(args), tyvar) if pairp(args) else None),
                lambda: (
                    (xar_ty_mentions_sym_nested_p(head(tail(args)), tyvar, None) if pairp(tail(args)) else None)
                    if pairp(args)
                    else None
                )
            )
        else:
            return xar_ty_list_mentions_sym_p(tail(ty), tyvar)
    elif pairp(ty):
        return xar_ty_list_mentions_sym_p(ty, tyvar)
    else:
        return None

# Check whether any parameter of a trait method header mentions `tyvar` inside a compound type.
def xar_params_mention_sym_nested_p(params, tyvar: str) -> bool:
    if (not pairp(params)):
        return None
    else:
        _ps, has_ty, ty = xar_split_typed_item(head(params))
        if (al_truthy(has_ty) and al_truthy(xar_ty_mentions_sym_nested_p(ty, tyvar, True))):
            return True
        else:
            return xar_params_mention_sym_nested_p(tail(params), tyvar)

# True when a Rust trait method needs `where Self: Sized` because `Self` appears inside a compound
# type such as `[Self; N]` or `impl Fn(Self, ...) -> R`.
def xar_trait_method_needs_sized_p(d, tyvar: str) -> bool:
    if al_equal(tyvar, ""):
        return None
    else:
        _m, params, has_ret, ret = xar_trait_method_parts(d)
        return al_or(
            xar_params_mention_sym_nested_p(params, tyvar),
            lambda: (xar_ty_mentions_sym_nested_p(ret, tyvar, True) if al_truthy(has_ret) else None)
        )

# One-line note repeated on every rendered trait so a reviewer sees that dispatch is resolved at
# compile time and costs nothing at run time.
def xar_trait_note(tname: str) -> str:
    return ("Alien trait " + tname + ": statically monomorphized, zero runtime dispatch.")

# Join one parameter's Wave-T9C constraints with a target separator, rendering each trait name in `env`
# the way that target spells the trait itself.
def xar_bounds_join(cs, env, stbl, kw, lang: str, sep: str, acc: XarStrlist) -> str:
    if (cs is None):
        return string_join(reverse(acc), sep)
    else:
        return xar_bounds_join(tail(cs), env, stbl, kw, lang, sep, cons(xar_trait_pascal_in(head(cs), env, stbl, kw, lang), acc))

# Render a Python PEP 695 type-parameter list, carrying a single constraint as the parameter's bound
# (Python has no intersection bound, so several constraints stay in the `requires` comment).
def xar_py_tgen(tvars, bounds, env, stbl, kw, acc: XarStrlist) -> str:
    if (tvars is None):
        if (acc is None):
            return ""
        else:
            return ("[" + string_join(reverse(acc), ", ") + "]")
    else:
        cs = (None if (bounds is None) else head(bounds))
        return xar_py_tgen(tail(tvars), (None if (bounds is None) else tail(bounds)), env, stbl, kw, cons(
            (
                (head(tvars) + ": " + xar_trait_pascal_in(head(cs), env, stbl, kw, "py"))
                if ((not (cs is None)) and (tail(cs) is None))
                else head(tvars)
            ),
            acc
        ))

# Render a TypeScript (`A extends Ord & Eq`) or Rust (`A: Ord + Eq`) angle-bracket type-parameter
# list from the declaration's constraints.
def xar_br_tgen(tvars, bounds, env, stbl, kw, lang: str, acc: XarStrlist) -> str:
    if (tvars is None):
        if (acc is None):
            return ""
        else:
            return ("<" + string_join(reverse(acc), ", ") + ">")
    else:
        cs = (None if (bounds is None) else head(bounds))
        is_ts = al_equal(lang, "ts")
        txt = (
            head(tvars)
            if (cs is None)
            else (head(tvars) + (" extends " if al_truthy(is_ts) else ": ") + xar_bounds_join(cs, env, stbl, kw, lang, (" & " if al_truthy(is_ts) else " + "), None) + ("" if al_truthy(is_ts) else " + Clone"))
        )
        return xar_br_tgen(tail(tvars), (None if (bounds is None) else tail(bounds)), env, stbl, kw, lang, cons(txt, acc))

# Spell a declaration's constraints as `A: Ord, B: Show` in `env` for comment and JSDoc tags.
def xar_bounds_note_in(tvars, bounds, env, stbl, kw, lang: str, acc: XarStrlist) -> str:
    if (tvars is None):
        return string_join(reverse(acc), ", ")
    else:
        cs = (None if (bounds is None) else head(bounds))
        return xar_bounds_note_in(tail(tvars), (None if (bounds is None) else tail(bounds)), env, stbl, kw, lang, (
            acc
            if (cs is None)
            else cons((head(tvars) + ": " + xar_bounds_join(cs, env, stbl, kw, lang, " + ", None)), acc)
        ))

# Spell a declaration's constraints as `A: Ord, B: Show` without module scope.
def xar_bounds_note(tvars, bounds, stbl, kw, acc: XarStrlist) -> str:
    return xar_bounds_note_in(tvars, bounds, None, stbl, kw, "py", acc)

# True when some parameter carries more than one constraint, the case Python and TypeScript explain
# in a comment instead of a single bound.
def xar_multi_bound_p(bounds) -> bool:
    if (bounds is None):
        return None
    elif ((not (head(bounds) is None)) and (not (tail(head(bounds)) is None))):
        return True
    else:
        return xar_multi_bound_p(tail(bounds))

# Emit `export let <m>: any;` stubs inside a TS trait's namespace when its forwarder will be
# assigned from another module's namespace (`(a as any).show = ...`), ensuring the namespace is
# instantiated at runtime and `<m>` is a declared member.
def xar_ts_ext_fwd_decls(mlows, tkey: str, stbl, kw, acc: XarStrlist) -> str:
    if (mlows is None):
        return bytes_concat(reverse(acc))
    else:
        mlow = head(mlows)
        return xar_ts_ext_fwd_decls(tail(mlows), tkey, stbl, kw, (
            cons(("export let " + xar_sanitize_ident(mlow, "ts", kw) + ": any;\n"), acc)
            if al_truthy(xar_trait_owns_method_p(tkey, mlow, stbl))
            else acc
        ))

# Render a Wave-T9C `(trait (Ord a) ...)` declaration as a Python `Protocol`, a JSDoc typedef, a
# TypeScript interface or a Rust trait, carrying Wave-T11 `:super` supertraits and default methods.
def xar_render_trait_env(f, env, stbl, lang):
    traw, tyvar = xar_trait_hdr(f)
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    tkey = xar_resolve_trait_key_env(traw, env, stbl)
    tname = xar_trait_pascal_in(traw, env, stbl, kw, lang)
    ms = xar_trait_methods(f)
    note = xar_sanitize_comment(xar_trait_note(tname), True)
    sups = xar_map_list(xar_trait_super_raws(f), (lambda r: xar_trait_pascal_in(r, env, stbl, kw, lang)))
    stbl_tp0, tv = xar_trait_tp_stbl(tyvar, lang, kw, stbl)
    stbl_tp = map_put(({} if (stbl_tp0 is None) else stbl_tp0), "__cur_trait_form", f)
    body = xar_pjtr_m_trait_methods(ms, tyvar, env, stbl_tp, lang, kw, None)
    sup_app = (lambda s: (
        s
        if al_equal(tv, "")
        else (s + ("[" if al_equal(lang, "py") else "<") + tv + ("]" if al_equal(lang, "py") else ">"))
    ))
    dcomp = xar_trait_defaults_companion(f, tname, env, stbl, lang, kw)
    if al_equal(lang, "py"):
        return ("# " + note + "\n" + "class " + tname + ("" if al_equal(tv, "") else ("[" + tv + "]")) + "(" + ("" if (sups is None) else (string_join(xar_map_list(sups, sup_app), ", ") + ", ")) + "Protocol):\n" + ("    pass\n" if al_num_eq(al_len(body), 0) else body) + "\n")
    elif al_equal(lang, "js"):
        return ("/**\n * " + note + "\n" + ("" if al_equal(tv, "") else (" * @template " + tv + "\n")) + " * @typedef {Object} " + tname + "\n" + bytes_concat(
            xar_map_list(
                sups,
                (lambda s: (" * @see " + s + " supertrait: every " + tname + " impl also implements " + sup_app(s) + "\n"))
            )
        ) + body + " */\n\n" + dcomp)
    elif al_equal(lang, "ts"):
        recs = xar_trait_impl_recs(tkey, stbl)
        lmod = (None if (recs is None) else xar_impl_rec_mod(xar_list_last(recs)))
        ext_decls = (
            xar_ts_ext_fwd_decls(xar_trait_method_lows(f, xar_trait_impls(tkey, stbl)), tkey, stbl, kw, None)
            if ((not (cm is None)) and (not (lmod is None)) and (not al_equal(lmod, cm)))
            else ""
        )
        return ("/** " + note + " */\n" + "export interface " + tname + ("" if al_equal(tv, "") else ("<" + tv + " = unknown>")) + ("" if (sups is None) else (" extends " + string_join(xar_map_list(sups, sup_app), ", "))) + " {\n" + body + "}\n\n" + dcomp + ("" if al_num_eq(al_len(ext_decls), 0) else (ext_decls + "\n")))
    else:
        recs = xar_trait_impl_recs(tkey, stbl)
        fwd = (
            xar_rust_trait_forwarders(tkey, env, stbl)
            if ((not (recs is None)) and (not al_truthy(xar_trait_has_impl_in_mod_p(cm, recs))))
            else ""
        )
        return ("// " + note + "\n" + "pub trait " + tname + ("" if (sups is None) else (": " + string_join(sups, " + "))) + " {\n" + body + "}\n\n" + fwd)

# Identifier-safe label of an impl's concrete type resolved in `env`/`stbl` (`i64`, `m_pt`, `n_pt`),
# keeping impl-record labels distinct across modules that implement one trait for same-named types.
def xar_impl_ty_label_in(ty, env, stbl) -> str:
    return xar_label_ident(xar_ty_expr_label_in(ty, env, stbl))

# Default method definition of trait method header `d` in the trait being rendered, or `nil`.
def xar_trait_dflt_of(d, stbl):
    tf = (None if (stbl is None) else stbl.get("__cur_trait_form"))
    if (tf is None):
        return None
    else:
        mlow = string_downcase(str(head(d)))
        return head(xar_filter(xar_trait_defaults(tf), (lambda x: al_equal(string_downcase(str(head(tail(x)))), mlow))))

# Render a default method inside its trait: a Rust default trait method carrying the real body, or a
# concrete Python `Protocol` method delegating to the shared default function.
def xar_trait_default_method_code(d, dd, nm: str, ps: str, rt, env, stbl, lang: str, kw) -> str:
    tf = stbl.get("__cur_trait_form")
    params = head(tail(d))
    args = string_join(
        xar_map_list(
            xar_param_syms(xar_strip_rest_marker(params, None), None),
            (lambda p: xar_sanitize_ident(str(p), lang, kw))
        ),
        ", "
    )
    traw, _tv = xar_trait_hdr(tf)
    if al_equal(lang, "py"):
        return ("    def " + nm + "(self" + ("" if al_num_eq(al_len(ps), 0) else (", " + ps)) + ")" + ("" if (rt is None) else (" -> " + rt)) + ":\n" + "        return " + xar_render_expr(xar_trait_default_ref(tf, string_downcase(str(head(tail(dd))))), env, stbl, lang) + "(" + args + ")\n")
    else:
        return ("    fn " + nm + "(" + ps + ") -> " + ("Val" if (rt is None) else rt) + " where Self: Sized + Clone {\n" + xar_rust_default_body(tf, dd, env, stbl) + "    }\n")

# Real body of a Rust default trait method: render the default itself with the trait's type
# variable scoped as `Self`, bounded by the trait and its transitive supertraits, so every trait call
# resolves through `Self::`; only the generated header line is dropped, the body is kept verbatim.
def xar_rust_default_body(tf, dd, env, stbl) -> str:
    _traw, tyvar = xar_trait_hdr(tf)
    lookup = (lambda tl: xar_trait_form_of(tl, stbl))
    st0 = map_del(map_del(stbl, "__cur_trait_form"), "__cur_tpset")
    st1 = (
        map_put(st0, "__in_trait_impl", True)
        if al_equal(tyvar, "")
        else map_put(map_put(map_put(st0, "__outer_tparams", [xar_trait_self_bound(tf, head(tail(head(tail(tf)))), lookup)]), "__outer_tp_names", map_put({}, tyvar, "Self")), "__in_trait_impl", True)
    )
    code = xar_render_defun_env(cons(sym("def"), tail(dd)), None, env, st1, "rust")
    open = string_find(code, " {\n", 0)
    inner = ("" if (open < 0) else xar_trim_trailing_blank(al_sub(code, al_wrap((open + 3)), al_len(code))))
    n = al_len(inner)
    inner2 = (
        al_sub(inner, 0, al_wrap((n - 2)))
        if ((n >= 2) and al_equal(al_sub(inner, al_wrap((n - 2)), n), "}\n"))
        else inner
    )
    return xar_indent_block(inner2, "    ")

# Companion object listing a trait's default methods in JavaScript and TypeScript, the base an impl
# that omits a method reaches through its stub (TypeScript lists only defaults homed in the trait's own
# namespace, since a module-private function in another namespace is not visible there).
def xar_trait_defaults_companion(f, tname: str, env, stbl, lang: str, kw) -> str:
    ds = xar_filter(
        xar_trait_defaults(f),
        (lambda d: al_bool((not (al_equal(lang, "ts") and
            (string_find(str(xar_trait_default_ref(f, string_downcase(str(head(tail(d)))))), "/", 0) >= 0)))))
    )
    if (ds is None):
        return ""
    else:
        traw, _tv = xar_trait_hdr(f)
        tlow = string_downcase(traw)
        ents = string_join(
            xar_map_list(
                ds,
                (lambda d: (
                    lambda ml:
                        (xar_sanitize_ident(ml, lang, kw) + ": " + xar_render_expr(xar_trait_default_ref(f, ml), env, stbl, lang))
                )(string_downcase(str(head(tail(d))))))
            ),
            ", "
        )
        if al_equal(lang, "ts"):
            return ("/** Default methods of " + tname + ": an impl omitting one forwards here. */\n" + "export const " + xar_t11_fresh((tname + "Defaults"), stbl) + " = { " + ents + " } as const;\n\n")
        else:
            return ("/** Default methods of " + tname + ": an impl omitting one forwards here. */\n" + "const " + xar_t11_fresh((tname + "Defaults"), stbl) + " = Object.freeze({ " + ents + " });\n\n")

# Identifier-safe label of an impl's concrete type (`i64`, `point`, `list_i64`), the stem that keeps
# several impls of one trait distinct in every target namespace.
def xar_impl_ty_label(ty) -> str:
    return xar_label_ident(xar_ty_expr_label(ty))

# Name of the object, class or dictionary one impl renders to (`Ord_i64`, `M__Ord_i64`, `A__Show_m_pt`).
def xar_impl_label_in(tkey: str, tname: str, ty, env, stbl, kw, lang: str) -> str:
    tmod = xar_key_mod(tkey)
    tbase = xar_key_base(tkey)
    stem = (
        (
            lambda hit:
                (
                    lambda pbase:
                        xar_fix_ident_head((xar_mod_pascal_pfx(tmod, kw) + "__" + pbase), kw)
                )(xar_fix_ident_head(
                        (xar_pascal_loop(tbase, 0, al_len(tbase), True, None) if (hit is None) else hit),
                        kw
                    ))
        )((None if (stbl is None) else stbl.get(("__trait_pascal_" + tkey))))
        if (al_equal(lang, "ts") and (not (tmod is None)) and (not al_equal(xar_env_curmod(env), tmod)))
        else tname
    )
    return xar_t11_fresh((stem + "_" + xar_impl_ty_label_in(ty, env, stbl)), stbl)

# TypeScript getters exposing the supertrait methods an impl object owes its declared `extends`
# interface: each reads the same type's supertrait impl object (or factory call) lazily, so the object
# type-checks against `Sub<T>` regardless of declaration order.
def xar_ts_super_getters(f, tf, ty, tpset, env, stbl, kw) -> XarStrlist:
    lab = xar_ty_expr_label(ty)
    lookup = (lambda tl: xar_trait_form_of(tl, stbl))
    return xar_ts_super_getters_loop(xar_trait_super_closure(tf, lookup), lab, tpset, env, stbl, kw, None)

# Accumulate getters per supertrait of `xar-ts-super-getters`, resolving each supertrait and its
# impl through `env` so a module-scoped supertrait is found under its canonical key.
# local
def xar_ts_super_getters_loop(raws, lab: str, tpset, env, stbl, kw, acc):
    if (raws is None):
        return reverse(acc)
    else:
        r = head(raws)
        skey = xar_resolve_trait_key_env(r, env, stbl)
        sf = xar_trait_form_of(skey, stbl)
        hit = head(xar_filter(
            xar_trait_impls(skey, stbl),
            (lambda i: (lambda _t, ity: al_equal(xar_ty_expr_label(ity), lab))(*(xar_impl_hdr(i))))
        ))
        if ((sf is None) or (hit is None)):
            return xar_ts_super_getters_loop(tail(raws), lab, tpset, env, stbl, kw, acc)
        else:
            _t, ity = xar_impl_hdr(hit)
            cs = xar_impl_cons(hit)
            obj0 = xar_impl_label_in(skey, xar_trait_pascal_in(r, env, stbl, kw, "ts"), ity, env, stbl, kw, "ts")
            obj = (
                obj0
                if (cs is None)
                else (obj0 + "<" + string_join(
                    xar_map_list(
                        cs,
                        (lambda c: (lambda v: al_map_get_or(tpset, v, xar_pascal_ident(v, kw)))(string_downcase(str(head(c)))))
                    ),
                    ", "
                ) + ">()")
            )
            gets = xar_map_list(
                xar_trait_methods(sf),
                (lambda d: (
                    lambda m:
                        ("get " + m + "() { return " + obj + "." + m + "; }")
                )(xar_sanitize_ident(string_downcase(str(head(d))), "ts", kw)))
            )
            return xar_ts_super_getters_loop(tail(raws), lab, tpset, env, stbl, kw, xar_rev_append(gets, acc))

# Render the member definitions of an impl as ordinary top-level functions under their per-impl
# names, which every target without overloading calls through.
def xar_render_impl_bodies(ds, env, stbl, lang, acc: XarStrlist) -> str:
    if (ds is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_render_impl_bodies(tail(ds), env, stbl, lang, cons(xar_render_defun_env(head(ds), None, env, stbl, lang), acc))

# Render the Rust `impl Trait for Type` items by emitting each member inside the block with its
# source name, so calls through the trait bound resolve to these associated functions.
def xar_render_impl_rust_items(ds, env, stbl, acc: XarStrlist) -> str:
    if (ds is None):
        return bytes_concat(reverse(acc))
    else:
        code = xar_render_defun_env(head(ds), None, env, map_put(stbl, "__in_trait_impl", True), "rust")
        return xar_render_impl_rust_items(tail(ds), env, stbl, cons(xar_indent_block(code, "    "), acc))

# Rendered name of one per-impl function defined in `imod`, as referenced from `emit-mod`.
def xar_impl_fn_name_for(raw: str, imod, emit_mod, lang: str, kw) -> str:
    base = xar_sanitize_ident(raw, lang, kw)
    if (al_truthy(xar_str_eq2(lang, "py", "js")) and (not (imod is None))):
        return xar_fix_ident_head((xar_mod_flat_pfx(imod, lang, kw) + "__" + base), kw)
    elif (al_equal(lang, "ts") and (not (imod is None)) and (not al_equal(imod, emit_mod))):
        return (xar_fmt_mod_path(imod, "ts", kw) + "." + base)
    else:
        return base

# Rust items of one impl: user members only (an inherited default is reached through the trait's
# own default method); a parameterized impl's type parameters are scoped and bounded around each
# member without being redeclared on it, since the `impl<...>` line declares them.
def xar_render_impl_rust_items_of(f, env, stbl) -> str:
    cs = xar_impl_cons(f)
    ds = xar_filter(xar_impl_members(f), (lambda d: al_bool((not al_truthy(xar_impl_member_stub_p(f, d))))))
    st = (stbl if (cs is None) else map_put(({} if (stbl is None) else stbl), "__outer_tparams", cs))
    return xar_render_impl_rust_items(ds, env, st, None)

# Entries of a TypeScript impl object: lazy supertrait getters, then the impl's own members.
def xar_ts_impl_entries(f, ty, tbl, tpset, env, stbl, kw) -> str:
    traw, _ty = xar_impl_hdr(f)
    tf = xar_trait_form_of(xar_resolve_trait_key_env(traw, env, stbl), stbl)
    gets = (None if (tf is None) else xar_ts_super_getters(f, tf, ty, tpset, env, stbl, kw))
    own = (None if (tbl is None) else [xar_impl_obj_entries(tbl, None)])
    return string_join(xar_append_fast(gets, own), ", ")

# Lowercased type-parameter names of a parameterized impl mapped to their rendered names.
def xar_impl_tpset_of(tvars, f):
    return xar_impl_tpset_loop(xar_impl_cons(f), tvars, {})

# Rendered type-parameter names and constraint lists of a parameterized impl, plus the symbol table
# that resolves those parameters while its type and members render.
def xar_impl_tparams(f, stbl, lang: str, kw):
    cs = xar_impl_cons(f)
    tvars = xar_map_list(cs, (lambda c: xar_pascal_ident(string_downcase(str(head(c))), kw)))
    bounds = xar_map_list(cs, (lambda c: xar_map_list(tail(c), (lambda b: string_downcase(str(b))))))
    tpset = xar_impl_tpset_loop(cs, tvars, {})
    return (tvars, bounds, (stbl if (cs is None) else xar_stbl_with_tpset(stbl, tpset)))

# Map each lowercased impl type parameter to its rendered name.
# local
def xar_impl_tpset_loop(cs, tvars, m):
    if ((cs is None) or (tvars is None)):
        return m
    else:
        return xar_impl_tpset_loop(tail(cs), tail(tvars), map_put(m, string_downcase(str(head(head(cs)))), head(tvars)))

# Rendered name of one per-impl function in a target, resolved through the active scope so a trait
# inside an inline module gets the same flattened module prefix its definitions carry.
def xar_impl_fn_name(raw: str, env, stbl, lang, kw) -> str:
    cm = (None if (env is None) else xar_env_curmod(env))
    return xar_impl_fn_name_for(raw, cm, cm, lang, kw)

# Pair every impl member with its canonical per-impl function name in `env` for the impl dictionary.
def xar_impl_member_names_in(f, tkey: str, env, lang, kw) -> XarStrlist:
    _traw, ty = xar_impl_hdr(f)
    cm = (None if (env is None) else xar_env_curmod(env))
    base = xar_impl_base_raw_in(tkey, cm, ty)
    return xar_map_list(
        xar_impl_members(f),
        (lambda d: xar_impl_fn_name_for((base + "-" + string_downcase(xar_impl_member_name(d))), cm, cm, lang, kw))
    )

# Format the `cmp: ord_i64_cmp` style member table one impl exposes, the shared body of the Python
# class, the frozen JavaScript object and the TypeScript dictionary.
def xar_impl_member_table(ds, nms, lang, kw, acc):
    if (ds is None):
        return reverse(acc)
    else:
        mn = xar_sanitize_ident(string_downcase(xar_impl_member_name(head(ds))), lang, kw)
        return xar_impl_member_table(tail(ds), tail(nms), lang, kw, cons(cons(mn, head(nms)), acc))

# Emit Python `name = staticmethod(fn)` bindings for one impl.
def xar_impl_py_binds(tbl, acc: XarStrlist) -> str:
    if (tbl is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_impl_py_binds(tail(tbl), cons(("    " + head(head(tbl)) + " = staticmethod(" + tail(head(tbl)) + ")\n"), acc))

# Emit `name: fn` object entries for one impl (JavaScript and TypeScript).
def xar_impl_obj_entries(tbl, acc: XarStrlist) -> str:
    if (tbl is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_impl_obj_entries(tail(tbl), cons((head(head(tbl)) + ": " + tail(head(tbl))), acc))

# True when `f` is the last registered impl of its trait, the point at which the monomorphic
# forwarders covering every impl can be emitted.
def xar_impl_is_last_p(f, impls) -> bool:
    if (impls is None):
        return True
    elif (tail(impls) is None):
        return al_equal(f, head(impls))
    else:
        return xar_impl_is_last_p(f, tail(impls))

# True when every byte of a rendered type name is identifier-safe, the condition for using it in a
# generated `isinstance` or `instanceof` test.
def xar_ident_like_p(s: str) -> bool:
    return (
        al_bool((al_len(s) > 0)) and
        (
            al_equal(s, xar_label_ident(s)) and
            al_bool((not ((al_at(s, 0) >= 48) and (al_at(s, 0) <= 57))))
        )
    )

# Clone the identifier arguments of a Rust call that goes through a trait bound: an Alien value
# stays usable after it is passed, while Rust would move it out of the caller.
def xar_rust_clone_bound_args(vals, acc: XarStrlist) -> XarStrlist:
    if (vals is None):
        return reverse(acc)
    else:
        return xar_rust_clone_bound_args(tail(vals), cons(((head(vals) + ".clone()") if al_truthy(xar_ident_like_p(head(vals))) else head(vals)), acc))

# Head label of a concrete impl type (`i64`, `list`, `point`), the part a runtime test keys on.
def xar_ty_head_label(ty) -> str:
    if symbolp(ty):
        return string_downcase(str(ty))
    elif (pairp(ty) and symbolp(head(ty))):
        return string_downcase(str(head(ty)))
    else:
        return ""

# Extract the lowercased element type head of a parameterized container (`(vec i64 3)` -> `"i64"`),
# or `""` when untyped or not a sequence container.
def xar_ty_elem_head(ty) -> str:
    if (pairp(ty) and symbolp(head(ty)) and pairp(tail(ty))):
        _isb, hn = xar_strip_bang(string_downcase(str(head(ty))))
        if (al_equal(hn, "vec") or al_equal(hn, "pvec") or al_equal(hn, "list")):
            return xar_ty_head_label(head(tail(ty)))
        else:
            return ""
    else:
        return ""

# Append a Python first-element type check for typed sequence containers so `(vec i64 4)` and
# `(f64-vec 4)` stay disjoint regardless of impl declaration order.
def xar_py_elem_guard(base: str, vn: str, elem: str) -> str:
    if al_equal(elem, "f64"):
        return (base + " and (len(" + vn + ") == 0 or isinstance(" + vn + "[0], float))")
    elif al_equal(elem, "i64"):
        return (base + " and (len(" + vn + ") == 0 or (isinstance(" + vn + "[0], int) and not isinstance(" + vn + "[0], bool)))")
    elif al_equal(elem, "str"):
        return (base + " and (len(" + vn + ") == 0 or isinstance(" + vn + "[0], str))")
    elif al_equal(elem, "bool"):
        return (base + " and (len(" + vn + ") == 0 or " + vn + "[0] is None or isinstance(" + vn + "[0], bool))")
    elif al_equal(elem, "sym"):
        return (base + " and (len(" + vn + ") == 0 or isinstance(" + vn + "[0], _AlSym))")
    else:
        return base

# Append an optional length guard for sized vector types in Python, JS, and TS dispatchers.
def xar_impl_len_guard(base: str, vn: str, vlen: int, lang: str) -> str:
    if (vlen < 0):
        return base
    elif al_equal(lang, "py"):
        return (base + " and len(" + vn + ") == " + str(vlen))
    else:
        return (base + " && " + vn + ".length === " + str(vlen))

# Resolve a concrete impl type head label (`point`, `color`, `m/color`) to its canonical struct or
# ADT key in `stbl` (handling current module, import aliases, and unqualified imports), or `nil`.
def xar_impl_resolve_tkey(tlab: str, env, stbl):
    if ((stbl is None) or al_num_eq(al_len(tlab), 0)):
        return None
    else:
        n = al_len(tlab)
        sl = xar_last_slash_loop(tlab, 0, n, -1)
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(tlab, 0, sl))
            meml = string_downcase(al_sub(tlab, al_wrap((sl + 1)), n))
            al = (None if (env is None) else xar_env_aliases(env))
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            qk = (tm + "/" + meml)
            if ((("__is_struct_" + qk) in stbl) or (("__adt_vraws_" + qk) in stbl)):
                return qk
            else:
                return None
        else:
            cm = (None if (env is None) else xar_env_curmod(env))
            uq = (None if (env is None) else xar_env_unqual(env))
            tm = (None if (uq is None) else uq.get(tlab))
            ck = (None if (cm is None) else (cm + "/" + tlab))
            uk = (None if (tm is None) else (tm + "/" + tlab))
            if ((not (ck is None)) and ((("__is_struct_" + ck) in stbl) or (("__adt_vraws_" + ck) in stbl))):
                return ck
            elif ((not (uk is None)) and ((("__is_struct_" + uk) in stbl) or (("__adt_vraws_" + uk) in stbl))):
                return uk
            elif ((("__is_struct_" + tlab) in stbl) or (("__adt_vraws_" + tlab) in stbl)):
                return tlab
            else:
                return None

# Recognize primitive JS/TS type keywords that are never valid right-hand operands of `instanceof`.
def xar_js_prim_tyname_p(s: str) -> bool:
    return (
        al_equal(s, "string") or
        (
            al_equal(s, "number") or
            (
                al_equal(s, "boolean") or
                (
                    al_equal(s, "bigint") or
                    (
                        al_equal(s, "symbol") or
                        (
                            al_equal(s, "object") or
                            (
                                al_equal(s, "unknown") or
                                (
                                    al_equal(s, "any") or
                                    (
                                        al_equal(s, "void") or
                                        (al_equal(s, "never") or (al_equal(s, "null") or al_equal(s, "undefined")))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Extract the declaring module prefix of a resolved struct/ADT key (`geo/color` -> `"geo"`),
# returning `nil` for top-level types (including bar-escaped slash names like `|V/a|`).
def xar_tkey_mod(tkey: str, stbl):
    sl = xar_last_slash_loop(tkey, 0, al_len(tkey), -1)
    if ((sl > 0) and
        (al_wrap((sl + 1)) < al_len(tkey)) and
        al_truthy(xar_mod_has_type_p(al_sub(tkey, 0, sl), al_sub(tkey, al_wrap((sl + 1)), al_len(tkey)), stbl))):
        return al_sub(tkey, 0, sl)
    else:
        return None

# Render the Python class names of one ADT's variants for an `isinstance(x, (...))` guard.
def xar_py_adt_variant_names(vraws, tmod, env, stbl, kw, acc):
    if (not pairp(vraws)):
        return reverse(acc)
    else:
        vraw = head(vraws)
        qname = (vraw if (tmod is None) else (tmod + "/" + vraw))
        nm = xar_lookup_pascal_in(qname, env, stbl, kw, "py")
        return xar_py_adt_variant_names(tail(vraws), tmod, env, stbl, kw, cons(nm, acc))

# Build a JS/TS tag-discriminant test checking `vn.<dtag> === "<Variant>"` across every variant
# of a declared ADT, honoring flattened module tags in JS and namespace-local tags in TS.
def xar_js_adt_tag_checks(vraws, tmod, vn: str, dtag: str, lang: str, env, stbl, kw, acc):
    if (not pairp(vraws)):
        return reverse(acc)
    else:
        vraw = head(vraws)
        cname = (
            (
                lambda qlow:
                    (
                        lambda hit:
                            (
                                lambda base:
                                    xar_fix_ident_head(base, kw)
                            )((xar_pascal_loop(vraw, 0, al_len(vraw), True, None) if (hit is None) else hit))
                    )((None if (stbl is None) else stbl.get(("__pascal_" + qlow))))
            )((string_downcase(vraw) if (tmod is None) else (tmod + "/" + string_downcase(vraw))))
            if al_equal(lang, "ts")
            else xar_lookup_pascal_in((vraw if (tmod is None) else (tmod + "/" + vraw)), env, stbl, kw, lang)
        )
        return xar_js_adt_tag_checks(tail(vraws), tmod, vn, dtag, lang, env, stbl, kw, cons((vn + "." + dtag + " === \"" + cname + "\""), acc))

# Lexicographical byte-order less-than comparison on strings, used to canonicalize TS struct field sets.
def xar_str_lt_loop(a: str, b: str, i: int) -> bool:
    if (i >= al_len(b)):
        return None
    elif (i >= al_len(a)):
        return True
    elif (al_at(a, i) < al_at(b, i)):
        return True
    elif (al_at(a, i) > al_at(b, i)):
        return None
    else:
        return xar_str_lt_loop(a, b, al_wrap((i + 1)))

# Insert a string into an ascending-sorted list without duplicates.
def xar_str_insert_sorted(s: str, xs):
    if (xs is None):
        return [s]
    elif al_equal(s, head(xs)):
        return xs
    elif al_truthy(xar_str_lt_loop(s, head(xs), 0)):
        return cons(s, xs)
    else:
        return cons(head(xs), xar_str_insert_sorted(s, tail(xs)))

# Sort and deduplicate the sanitized TypeScript field names of a declared struct.
def xar_ts_sort_field_names(fnames, kw, acc):
    if (not pairp(fnames)):
        return acc
    else:
        raw = (str(head(fnames)) if symbolp(head(fnames)) else head(fnames))
        fnm = xar_sanitize_ident(raw, "ts", kw)
        return xar_ts_sort_field_names(tail(fnames), kw, xar_str_insert_sorted(fnm, acc))

# Canonical sorted field-name set signature for a TypeScript struct entry (or `nil` for non-structs),
# used to detect indistinguishable structural interfaces across multi-impl trait dispatchers.
def xar_ts_entry_struct_sig(e, env, stbl):
    eenv = al_vec_get_or(e, 5, env)
    tlab = al_at(e, 1)
    tkey = xar_impl_resolve_tkey(tlab, eenv, stbl)
    if ((not (tkey is None)) and (("__is_struct_" + tkey) in stbl)):
        kw = (None if (eenv is None) else xar_env_kw(eenv))
        fnames = stbl.get(tkey)
        sorted = xar_ts_sort_field_names(fnames, kw, None)
        return ("S:" + string_join(sorted, ","))
    else:
        return None

# Map each TypeScript struct field-set signature across `entries` to the list of struct type names
# sharing that exact structural shape.
def xar_ts_collect_struct_sigs(entries, env, stbl, acc):
    if (not pairp(entries)):
        return acc
    else:
        e = head(entries)
        sig = xar_ts_entry_struct_sig(e, env, stbl)
        return xar_ts_collect_struct_sigs(tail(entries), env, stbl, (acc if (sig is None) else map_put(acc, sig, cons(al_at(e, 2), al_map_get_or(acc, sig, None)))))

# Partition TypeScript forwarder entries into unambiguous entries and deduplicated ambiguous struct
# field-set groups `(vec representative-entry type-names)` so colliding structs never dispatch silently.
def xar_ts_split_ambig_structs(entries, sigmap, env, stbl, seen, acc_ok, acc_amb):
    if (not pairp(entries)):
        return (reverse(acc_ok), reverse(acc_amb))
    else:
        e = head(entries)
        sig = xar_ts_entry_struct_sig(e, env, stbl)
        hit = (None if (sig is None) else sigmap.get(sig))
        is_amb = (pairp(hit) and pairp(tail(hit)))
        if (not al_truthy(is_amb)):
            return xar_ts_split_ambig_structs(tail(entries), sigmap, env, stbl, seen, cons(e, acc_ok), acc_amb)
        elif (sig in seen):
            return xar_ts_split_ambig_structs(tail(entries), sigmap, env, stbl, seen, acc_ok, acc_amb)
        else:
            return xar_ts_split_ambig_structs(tail(entries), sigmap, env, stbl, map_put(seen, sig, True), acc_ok, cons([e, reverse(hit)], acc_amb))

# Emit fail-closed TypeScript guards for struct impls sharing identical erased field-name sets.
def xar_ts_ambig_clauses(nm: str, ambigs, vn: str, env, stbl, acc: XarStrlist) -> str:
    if (not pairp(ambigs)):
        return bytes_concat(reverse(acc))
    else:
        g = head(ambigs)
        e = al_at(g, 0)
        eenv = al_vec_get_or(e, 5, env)
        names = string_join(al_at(g, 1), ", ")
        test = xar_impl_type_test_ex(al_at(e, 1), al_at(e, 3), al_at(e, 4), vn, "ts", al_at(e, 2), eenv, stbl)
        msg = xar_escape_str(("ambiguous TypeScript struct dispatch for " + nm + ": " + names + " share identical fields (Alien resolves this statically)"))
        return xar_ts_ambig_clauses(nm, tail(ambigs), vn, env, stbl, cons(("  if (" + test + ") {\n    throw new Error(" + msg + ");\n  }\n"), acc))

# Build TypeScript `"field" in x` property checks for every field of a declared struct interface.
def xar_ts_struct_in_checks(fnames, vn: str, kw, acc):
    if (not pairp(fnames)):
        return reverse(acc)
    else:
        raw = (str(head(fnames)) if symbolp(head(fnames)) else head(fnames))
        fnm = xar_sanitize_ident(raw, "ts", kw)
        return xar_ts_struct_in_checks(tail(fnames), vn, kw, cons(("\"" + fnm + "\" in " + vn), acc))

# Runtime test a dispatching forwarder uses for one impl's concrete type (including primitives,
# symbols, nil-inclusive booleans, structs, ADTs, primitive vectors, maps, and length-indexed
# vectors), or `""` when the type has no cheap test and becomes the fallback clause.
def xar_impl_type_test_ex(tlab: str, vlen: int, elem: str, vn: str, lang: str, tystr: str, env, stbl) -> str:
    kw = (None if (env is None) else xar_env_kw(env))
    tkey = xar_impl_resolve_tkey(tlab, env, stbl)
    vraws = (None if (tkey is None) else stbl.get(("__adt_vraws_" + tkey)))
    is_struct = (al_bool((not (tkey is None))) and al_bool((("__is_struct_" + tkey) in stbl)))
    if al_equal(lang, "py"):
        if al_truthy(xar_pjtr_m_str_in(tlab, "int", "num", "number")):
            if al_truthy(xar_str_eq2(tlab, "num", "number")):
                return ("isinstance(" + vn + ", (int, float)) and not isinstance(" + vn + ", bool)")
            else:
                return ("isinstance(" + vn + ", int) and not isinstance(" + vn + ", bool)")
        elif al_truthy(xar_pjtr_m_str_in(tlab, "bool", "i64", "f64", "str", "sym", "map")):
            return xar_pjtr_m_str_case(
                tlab,
                "bool"(("(" + vn + " is None or isinstance(" + vn + ", bool))")),
                "i64"(("isinstance(" + vn + ", int) and not isinstance(" + vn + ", bool)")),
                "f64"(("isinstance(" + vn + ", float)")),
                "str"(("isinstance(" + vn + ", str)")),
                "sym"(("isinstance(" + vn + ", _AlSym)")),
                else_(("isinstance(" + vn + ", dict)"))
            )
        elif al_truthy(xar_pjtr_m_str_in(tlab, "f64-vec", "f32-vec")):
            return xar_py_elem_guard(xar_impl_len_guard(("isinstance(" + vn + ", list)"), vn, vlen, "py"), vn, "f64")
        elif al_truthy(xar_pjtr_m_str_in(tlab, "i64-vec", "i32-vec", "u8-vec")):
            return xar_py_elem_guard(xar_impl_len_guard(("isinstance(" + vn + ", list)"), vn, vlen, "py"), vn, "i64")
        elif al_truthy(xar_pjtr_m_str_in(tlab, "list", "vec", "pvec")):
            return xar_py_elem_guard(xar_impl_len_guard(("isinstance(" + vn + ", list)"), vn, vlen, "py"), vn, elem)
        elif (not (vraws is None)):
            tmod = xar_tkey_mod(tkey, stbl)
            cls = xar_py_adt_variant_names(vraws, tmod, env, stbl, kw, None)
            if (cls is None):
                return ""
            elif (tail(cls) is None):
                return ("isinstance(" + vn + ", " + head(cls) + ")")
            else:
                return ("isinstance(" + vn + ", (" + string_join(cls, ", ") + "))")
        elif al_truthy(xar_ident_like_p(tystr)):
            return ("isinstance(" + vn + ", " + tystr + ")")
        else:
            return ""
    elif al_truthy(xar_pjtr_m_str_in(tlab, "int", "num", "number")):
        if al_truthy(xar_str_eq2(tlab, "num", "number")):
            return ("(typeof " + vn + " === \"bigint\" || typeof " + vn + " === \"number\")")
        else:
            return ("typeof " + vn + " === \"bigint\"")
    elif al_truthy(xar_pjtr_m_str_in(tlab, "bool", "i64", "f64", "str", "sym", "map")):
        return xar_pjtr_m_str_case(
            tlab,
            "bool"(("(" + vn + " === null || typeof " + vn + " === \"boolean\")")),
            "i64"(("typeof " + vn + " === \"bigint\"")),
            "f64"(("typeof " + vn + " === \"number\"")),
            "str"(("typeof " + vn + " === \"string\"")),
            "sym"(("typeof " + vn + " === \"symbol\"")),
            else_((vn + " instanceof Map"))
        )
    elif al_truthy(xar_pjtr_m_str_in(tlab, "f64-vec", "f32-vec", "i32-vec", "u8-vec")):
        ct = xar_pjtr_m_str_case(
            tlab,
            "f64-vec"("Float64Array"),
            "f32-vec"("Float32Array"),
            "i32-vec"("Int32Array"),
            else_("Uint8Array")
        )
        return xar_impl_len_guard((vn + " instanceof " + ct), vn, vlen, lang)
    elif al_truthy(xar_pjtr_m_str_in(tlab, "i64-vec", "list", "vec", "pvec")):
        return xar_impl_len_guard(("Array.isArray(" + vn + ")"), vn, vlen, lang)
    elif (not (vraws is None)):
        tmod = xar_tkey_mod(tkey, stbl)
        dtag = al_map_get_or(stbl, ("__adt_dtag_" + tkey), "tag")
        chks = xar_js_adt_tag_checks(vraws, tmod, vn, dtag, lang, env, stbl, kw, None)
        if (chks is None):
            return ""
        elif (tail(chks) is None):
            return ("(" + vn + " !== null && typeof " + vn + " === \"object\" && " + head(chks) + ")")
        else:
            return ("(" + vn + " !== null && typeof " + vn + " === \"object\" && (" + string_join(chks, " || ") + "))")
    elif (al_equal(lang, "ts") and al_truthy(is_struct)):
        fnames = stbl.get(tkey)
        inchks = xar_ts_struct_in_checks(fnames, vn, kw, None)
        nf = xar_proper_list_len(fnames)
        if (inchks is None):
            return ("(" + vn + " !== null && typeof " + vn + " === \"object\" && !Array.isArray(" + vn + ") && !(" + vn + " instanceof Map) && Object.keys(" + vn + ").length === 0)")
        else:
            return ("(" + vn + " !== null && typeof " + vn + " === \"object\" && !Array.isArray(" + vn + ") && " + string_join(inchks, " && ") + " && Object.keys(" + vn + ").length === " + str(nf) + ")")
    elif (al_equal(lang, "js") and
        al_truthy(xar_ident_like_p(tystr)) and
        (not al_truthy(xar_js_prim_tyname_p(tystr)))):
        return (vn + " instanceof " + tystr)
    else:
        return ""

# Split dispatcher entries into those carrying a cheap runtime test and those without one.
def xar_split_testable(entries, lang: str, vn: str, env, stbl, acc_t, acc_u):
    if (entries is None):
        return (reverse(acc_t), reverse(acc_u))
    else:
        e = head(entries)
        eenv = al_vec_get_or(e, 5, env)
        tst = xar_impl_type_test_ex(al_at(e, 1), al_at(e, 3), al_at(e, 4), vn, lang, al_at(e, 2), eenv, stbl)
        if al_num_eq(al_len(tst), 0):
            return xar_split_testable(tail(entries), lang, vn, env, stbl, acc_t, cons(e, acc_u))
        else:
            return xar_split_testable(tail(entries), lang, vn, env, stbl, cons(e, acc_t), acc_u)

# Order dispatcher entries so every testable impl is checked before the single untestable impl that
# becomes the catch-all clause (a catch-all must never shadow a guarded one), with a `num` impl tested
# after the `int`/`i64`/`f64` impls whose values it also accepts.
def xar_order_entries(entries, lang: str, vn: str, env, stbl):
    tst0, unt = xar_split_testable(entries, lang, vn, env, stbl, None, None)
    tst = xar_num_impls_last(tst0, (lambda e: al_at(e, 1)))
    if (unt is None):
        return tst
    else:
        return xar_append_fast(tst, [head(unt)])

# Check whether an impl defines a given trait method.
def xar_impl_has_member_p(f, mlow: str) -> bool:
    return al_bool((not (xar_filter(
        xar_impl_members(f),
        (lambda d: al_equal(string_downcase(xar_impl_member_name(d)), mlow))
    ) is None)))

# Collect `(function-name head-label rendered-type sized-len elem-head impl-env)` for every impl record
# defining one trait method, using each impl's own module scope for function names and type guards.
def xar_impl_entries_for(mlow: str, tkey: str, recs, lang, kw, env, emit_mod, stbl, acc):
    if (recs is None):
        return reverse(acc)
    else:
        rec = head(recs)
        f = xar_impl_rec_form(rec)
        imod = xar_impl_rec_mod(rec)
        ienv = xar_impl_rec_env(rec, env)
        _traw, ty = xar_impl_hdr(f)
        return xar_impl_entries_for(mlow, tkey, tail(recs), lang, kw, env, emit_mod, stbl, (
            cons(
                [
                    xar_impl_fn_name_for((xar_impl_base_raw_in(tkey, imod, ty) + "-" + mlow), imod, emit_mod, lang, kw),
                    xar_ty_head_label(ty),
                    xar_render_type_in(ty, lang, kw, ienv, xar_stbl_rust_dyn(stbl, lang)),
                    xar_ty_sized_len(ty),
                    xar_ty_elem_head(ty),
                    ienv
                ],
                acc
            )
            if al_truthy(xar_impl_has_member_p(f, mlow))
            else acc
        ))

# Index of the parameter a trait method dispatches on: the first one declared with the trait's own
# type variable, or -1 when the header names none (such a method cannot be dispatched on).
def xar_trait_dispatch_idx_loop(params, tyvar: str, i: int) -> int:
    if (not pairp(params)):
        return -1
    else:
        _ps, has_ty, ty = xar_split_typed_item(head(params))
        if (al_truthy(has_ty) and symbolp(ty) and al_equal(string_downcase(str(ty)), tyvar)):
            return i
        else:
            return xar_trait_dispatch_idx_loop(tail(params), tyvar, al_wrap((i + 1)))

# Dispatch parameter index of one trait method, read from the trait declaration when it is in scope.
def xar_trait_dispatch_idx(mlow: str, tf) -> int:
    if (tf is None):
        return 0
    else:
        _tr, tyvar = xar_trait_hdr(tf)
        decls = xar_filter(xar_trait_methods(tf), (lambda d: al_equal(string_downcase(str(head(d))), mlow)))
        if ((decls is None) or al_equal(tyvar, "")):
            return -1
        else:
            return xar_trait_dispatch_idx_loop(head(tail(head(decls))), tyvar, 0)

# Parameter names a forwarder declares, read from the trait method header when it is in scope and
# from the defining impl member otherwise.
def xar_forwarder_params(mlow: str, tf, impls, env, stbl, lang, kw):
    decls = (
        None
        if (tf is None)
        else xar_filter(xar_trait_methods(tf), (lambda d: al_equal(string_downcase(str(head(d))), mlow)))
    )
    params = (
        head(tail(head(decls)))
        if (not (decls is None))
        else (
            lambda ds:
                (None if (ds is None) else head(tail(tail(head(ds)))))
        )((
                None
                if (impls is None)
                else xar_filter(
                    xar_impl_members(head(impls)),
                    (lambda d: al_equal(string_downcase(xar_impl_member_name(d)), mlow))
                )
            ))
    )
    pn, _pt = xar_prep_struct_fields_in(params, env, stbl, lang, kw, None, None)
    return pn

# Emit the dispatch clauses of a multi-impl forwarder; unless `force-guard` is set, the last entry
# stays unguarded so the forwarder always resolves to some impl.
def xar_forwarder_clauses(entries, pstr: str, vn: str, lang: str, force_guard: bool, env, stbl, acc: XarStrlist) -> str:
    if (entries is None):
        return bytes_concat(reverse(acc))
    else:
        e = head(entries)
        eenv = al_vec_get_or(e, 5, env)
        last = (al_bool((not al_truthy(force_guard))) and al_bool((tail(entries) is None)))
        test = (
            ""
            if al_truthy(last)
            else xar_impl_type_test_ex(al_at(e, 1), al_at(e, 3), al_at(e, 4), vn, lang, al_at(e, 2), eenv, stbl)
        )
        call = (al_at(e, 0) + "(" + pstr + ")")
        return xar_forwarder_clauses(tail(entries), pstr, vn, lang, force_guard, env, stbl, cons(
            ((
                ("    return " + call + "\n")
                if al_num_eq(al_len(test), 0)
                else ("    if " + test + ":\n        return " + call + "\n")
            ) if al_equal(lang, "py") else (
                ("  return " + call + ";\n")
                if al_num_eq(al_len(test), 0)
                else ("  if (" + test + ") {\n    return " + call + ";\n  }\n")
            )),
            acc
        ))

# Render the monomorphic forwarder for one trait method: a direct alias when a single impl provides
# it, a first-argument type dispatch when several do, and fail-closed errors in TypeScript whenever
# multiple struct impls share identical erased field-name sets; `ts-lhs` when non-empty emits an
# assignment `(mod as any).nm = ...` for cross-namespace TypeScript impls.
def xar_render_forwarder_ex(nm: str, entries0, pns: XarStrlist, lang: str, didx: int, ts_lhs: str, env, stbl) -> str:
    note = "Alien resolves this trait method statically; this view forwards to the impls."
    vn = ("" if ((didx < 0) or (didx >= xar_proper_list_len(pns))) else nth(didx, pns))
    use_assign = (al_equal(lang, "ts") and al_bool((al_len(ts_lhs) > 0)))
    if (al_equal(lang, "ts") and (not al_equal(vn, "")) and pairp(tail(entries0))):
        sigmap = xar_ts_collect_struct_sigs(entries0, env, stbl, {})
        ok_entries, ambigs = xar_ts_split_ambig_structs(entries0, sigmap, env, stbl, {}, None, None)
        if (not (ambigs is None)):
            tst, unt = xar_split_testable(ok_entries, "ts", vn, env, stbl, None, None)
            pstr = string_join(pns, ", ")
            ok_code = xar_forwarder_clauses(tst, pstr, vn, "ts", True, env, stbl, None)
            amb_code = xar_ts_ambig_clauses(nm, ambigs, vn, env, stbl, None)
            tail_code = (
                ("  throw new Error(" + xar_escape_str(("no matching impl for " + nm)) + ");\n")
                if (unt is None)
                else ("  return " + al_at(head(unt), 0) + "(" + pstr + ");\n")
            )
            if al_truthy(use_assign):
                return ("// " + note + "\n" + ts_lhs + " = function(" + xar_ts_any_params(pns, None) + "): any {\n" + ok_code + amb_code + tail_code + "};\n\n")
            else:
                return ("// " + note + "\nexport function " + nm + "(" + xar_ts_any_params(pns, None) + "): any {\n" + ok_code + amb_code + tail_code + "}\n\n")
        else:
            entries = xar_order_entries(entries0, lang, vn, env, stbl)
            if (tail(entries) is None):
                if al_truthy(use_assign):
                    return ("// " + note + "\n" + ts_lhs + " = " + al_at(head(entries), 0) + ";\n\n")
                else:
                    return ("// " + note + "\nexport const " + nm + " = " + al_at(head(entries), 0) + ";\n\n")
            else:
                pstr = string_join(pns, ", ")
                body = xar_forwarder_clauses(entries, pstr, vn, lang, None, env, stbl, None)
                if al_truthy(use_assign):
                    return ("// " + note + "\n" + ts_lhs + " = function(" + xar_ts_any_params(pns, None) + "): any {\n" + body + "};\n\n")
                else:
                    return ("// " + note + "\nexport function " + nm + "(" + xar_ts_any_params(pns, None) + "): any {\n" + body + "}\n\n")
    else:
        entries = ([head(entries0)] if al_equal(vn, "") else xar_order_entries(entries0, lang, vn, env, stbl))
        if (tail(entries) is None):
            if al_equal(lang, "py"):
                return ("# " + note + "\n" + nm + " = " + al_at(head(entries), 0) + "\n\n")
            elif al_truthy(use_assign):
                return ("// " + note + "\n" + ts_lhs + " = " + al_at(head(entries), 0) + ";\n\n")
            elif al_equal(lang, "ts"):
                return ("// " + note + "\nexport const " + nm + " = " + al_at(head(entries), 0) + ";\n\n")
            else:
                return ("// " + note + "\nconst " + nm + " = " + al_at(head(entries), 0) + ";\n\n")
        else:
            pstr = string_join(pns, ", ")
            body = xar_forwarder_clauses(entries, pstr, vn, lang, None, env, stbl, None)
            if al_equal(lang, "py"):
                return ("# " + note + "\ndef " + nm + "(" + pstr + "):\n" + body + "\n")
            elif al_truthy(use_assign):
                return ("// " + note + "\n" + ts_lhs + " = function(" + xar_ts_any_params(pns, None) + "): any {\n" + body + "};\n\n")
            elif al_equal(lang, "ts"):
                return ("// " + note + "\nexport function " + nm + "(" + xar_ts_any_params(pns, None) + "): any {\n" + body + "}\n\n")
            else:
                return ("// " + note + "\nfunction " + nm + "(" + pstr + ") {\n" + body + "}\n\n")

# Type every forwarder parameter `any` in TypeScript, since one forwarder spans several impls.
def xar_ts_any_params(pns: XarStrlist, acc: XarStrlist) -> str:
    if (pns is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_ts_any_params(tail(pns), cons((head(pns) + ": any"), acc))

# Method names a trait exposes, read from the declaration when it is in scope and from the first
# impl otherwise.
def xar_trait_method_lows(tf, impls):
    if (tf is None):
        if (impls is None):
            return None
        else:
            return xar_map_list(xar_impl_members(head(impls)), (lambda d: string_downcase(xar_impl_member_name(d))))
    else:
        return xar_map_list(xar_trait_methods(tf), (lambda d: string_downcase(str(head(d)))))

# Qualified forwarder identifier for a trait method in Py/JS (`m__cmp` when declared in module `m`),
# or bare identifier in TS/Rust where the enclosing namespace qualifies it.
def xar_trait_fwd_ident(mlow: str, tmod, lang: str, kw) -> str:
    base = xar_sanitize_ident(mlow, lang, kw)
    if ((not (tmod is None)) and al_truthy(xar_str_eq2(lang, "py", "js"))):
        return xar_fix_ident_head((xar_mod_flat_pfx(tmod, lang, kw) + "__" + base), kw)
    else:
        return base

# Emit every monomorphic forwarder of a trait once all its impls are known, skipping any method
# name the trait's module already defines as an ordinary function.
def xar_render_trait_forwarders_loop(mlows, tkey: str, tf, recs, impls, env, emit_mod, ts_assign: bool, stbl, lang, kw, acc: XarStrlist) -> str:
    if (mlows is None):
        return bytes_concat(reverse(acc))
    else:
        mlow = head(mlows)
        tmod = xar_key_mod(tkey)
        entries = xar_impl_entries_for(mlow, tkey, recs, lang, kw, env, emit_mod, stbl, None)
        skip = (
            al_bool((entries is None)) or
            al_bool((not al_truthy(xar_trait_owns_method_p(tkey, mlow, stbl))))
        )
        nm = xar_trait_fwd_ident(mlow, tmod, lang, kw)
        ts_lhs = (
            ("(" + xar_fmt_mod_path(tmod, "ts", kw) + " as any)." + nm)
            if (al_truthy(ts_assign) and (not (tmod is None)))
            else ""
        )
        code = (
            ""
            if al_truthy(skip)
            else xar_render_forwarder_ex(nm, entries, xar_forwarder_params(mlow, tf, impls, env, stbl, lang, kw), lang, xar_trait_dispatch_idx(mlow, tf), ts_lhs, env, stbl)
        )
        return xar_render_trait_forwarders_loop(tail(mlows), tkey, tf, recs, impls, env, emit_mod, ts_assign, stbl, lang, kw, (acc if al_num_eq(al_len(code), 0) else cons(code, acc)))

# Monomorphic forwarders for one trait, emitted beside its last impl so bare and qualified
# trait-method calls resolve in Py/JS/TS across both same-module and cross-module impls.
def xar_render_trait_forwarders(tkey: str, env, stbl, lang) -> str:
    tf = xar_trait_form_of(tkey, stbl)
    recs = xar_trait_impl_recs(tkey, stbl)
    impls = xar_trait_impls(tkey, stbl)
    kw = xar_env_kw(env)
    tmod = xar_key_mod(tkey)
    cm = xar_env_curmod(env)
    ts_wrap_ns = (al_equal(lang, "ts") and (al_bool((cm is None)) and al_bool((not (tmod is None)))))
    ts_assign = (
        al_equal(lang, "ts") and
        (
            al_bool((not (cm is None))) and
            (al_bool((not (tmod is None))) and al_bool((not al_equal(cm, tmod))))
        )
    )
    emit_mod = cm
    body = xar_render_trait_forwarders_loop(xar_trait_method_lows(tf, impls), tkey, tf, recs, impls, env, emit_mod, ts_assign, stbl, lang, kw, None)
    if (al_truthy(ts_wrap_ns) and (al_len(body) > 0)):
        return ("export namespace " + xar_fmt_mod_path(tmod, "ts", kw) + " {\n" + xar_indent_block(body, "  ") + "}\n\n")
    else:
        return body

# Render the Rust forwarders of a trait: a generic free function per declared method, bounded by the
# trait so a bare trait-method call resolves for every impl, and a concrete forwarder when only an
# impl is in scope or a single impl provides a method no argument dispatches on (nothing could infer
# the generic's type parameter at a call).
def xar_rust_trait_fwd_loop(mlows, tkey: str, tf, recs, env, stbl, kw, acc: XarStrlist) -> str:
    if (mlows is None):
        return bytes_concat(reverse(acc))
    else:
        mlow = head(mlows)
        defs = xar_filter(recs, (lambda r: xar_impl_has_member_p(xar_impl_rec_form(r), mlow)))
        decls = (
            None
            if (tf is None)
            else xar_filter(xar_trait_methods(tf), (lambda d: al_equal(string_downcase(str(head(d))), mlow)))
        )
        return xar_rust_trait_fwd_loop(tail(mlows), tkey, tf, recs, env, stbl, kw, (acc if ((defs is None) or (not al_truthy(xar_trait_owns_method_p(tkey, mlow, stbl)))) else (cons(xar_rust_concrete_forwarder(mlow, tkey, head(defs), env, stbl, kw), acc) if ((not (decls is None)) and (tail(defs) is None) and (xar_trait_dispatch_idxs(mlow, tf) is None)) else (cons(xar_rust_generic_forwarder(mlow, head(decls), tf, tkey, env, stbl, kw), acc) if (not (decls is None)) else (acc if (not (tail(defs) is None)) else cons(xar_rust_concrete_forwarder(mlow, tkey, head(defs), env, stbl, kw), acc))))))

# Emit the generic Rust forwarder of one declared trait method, taking its implementing arguments as
# a bounded type parameter and calling the method through that bound.
def xar_rust_generic_forwarder(mlow: str, decl, tf, tkey: str, env, stbl, kw) -> str:
    _tr, tyvar = xar_trait_hdr(tf)
    tv = ("A" if al_equal(tyvar, "") else xar_pascal_ident(tyvar, kw))
    tvlow = ("a" if al_equal(tyvar, "") else tyvar)
    stbl_tp = xar_stbl_with_tpset(stbl, map_put({}, tvlow, tv))
    tname = xar_trait_pascal_in(tkey, env, stbl, kw, "rust")
    nm = xar_sanitize_ident(mlow, "rust", kw)
    _m, params, has_ret, ret = xar_trait_method_parts(decl)
    pn, pt = xar_prep_struct_fields_in(params, env, stbl_tp, "rust", kw, None, None)
    return ("// " + xar_sanitize_comment(
        ("Alien resolves trait method " + mlow + " statically; this view forwards through the trait bound."),
        True
    ) + "\n" + "pub fn " + nm + "<" + tv + ": " + tname + (" + Clone" if al_truthy(xar_str_in_list_p(mlow, xar_trait_default_lows(tf))) else "") + ">(" + xar_pjtr_m_fmt_fields(pn, pt, "Val", "", "", ", ", None) + ") -> " + (xar_render_type_in(ret, "rust", kw, env, stbl_tp) if al_truthy(has_ret) else "Val") + " {\n    " + tv + "::" + nm + "(" + string_join(pn, ", ") + ")\n}\n\n")

# Emit a concrete Rust forwarder for a method whose trait declaration is not in scope: call the
# per-impl free function when the trait was never declared, or `<T as Trait>::m` when it was.
def xar_rust_concrete_forwarder(mlow: str, tkey: str, rec, env, stbl, kw) -> str:
    impl = xar_impl_rec_form(rec)
    imod = xar_impl_rec_mod(rec)
    _traw, ty = xar_impl_hdr(impl)
    has_trait = al_bool((not (xar_trait_form_of(tkey, stbl) is None)))
    d = head(xar_filter(
        xar_impl_members(impl),
        (lambda m: al_equal(string_downcase(xar_impl_member_name(m)), mlow))
    ))
    tystr = xar_render_type_in(ty, "rust", kw, env, xar_stbl_rust_dyn(stbl, "rust"))
    tname = xar_trait_pascal_in(tkey, env, stbl, kw, "rust")
    nm = xar_sanitize_ident(mlow, "rust", kw)
    target = (
        ("<" + tystr + " as " + tname + ">::" + nm)
        if al_truthy(has_trait)
        else xar_impl_fn_name_for((xar_impl_base_raw_in(tkey, imod, ty) + "-" + mlow), imod, imod, "rust", kw)
    )
    params, has_ret, ret = xar_def_sig_parts(d)
    pn, pt = xar_prep_struct_fields_in(params, env, stbl, "rust", kw, None, None)
    return ("// " + xar_sanitize_comment(
        ("Alien resolves trait method " + mlow + " statically; this view forwards to the single impl."),
        True
    ) + "\n" + "pub fn " + nm + "(" + xar_pjtr_m_fmt_fields(pn, pt, "Val", "", "", ", ", None) + ") -> " + (xar_render_type_in(ret, "rust", kw, env, stbl) if al_truthy(has_ret) else "Val") + " {\n    " + target + "(" + string_join(pn, ", ") + ")\n}\n\n")

# Monomorphic Rust forwarders for one trait, emitted in the trait's declaring module.
def xar_rust_trait_forwarders(tkey: str, env, stbl) -> str:
    tf = xar_trait_form_of(tkey, stbl)
    recs = xar_trait_impl_recs(tkey, stbl)
    impls = xar_trait_impls(tkey, stbl)
    return xar_rust_trait_fwd_loop(xar_trait_method_lows(tf, impls), tkey, tf, recs, env, stbl, xar_env_kw(env), None)

# Drop the trailing blank lines a nested rendered block carries, so an enclosing `impl` or class
# closes right after its last item.
def xar_trim_trailing_blank(s: str) -> str:
    n = al_len(s)
    if ((n >= 2) and
        al_num_eq(al_at(s, al_wrap((n - 1))), 10) and
        al_num_eq(al_at(s, al_wrap((n - 2))), 10)):
        return xar_trim_trailing_blank(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return s

# Render a Wave-T9C `(impl (Ord i64) ...)` declaration: the member bodies plus the idiomatic impl
# bundle each target uses (Python class, frozen JS object, typed TS dictionary, Rust impl block).
# When a trait was never declared in this unit, Rust emits plain functions instead of inventing an
# `impl` block and TypeScript omits the undeclared interface annotation. Parameterized impls become
# constrained generic classes, factories or `impl<...>` blocks.
def xar_render_impl_env(f, env, stbl, lang):
    traw, ty = xar_impl_hdr(f)
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    tkey = xar_resolve_trait_key_env(traw, env, stbl)
    tmod = xar_key_mod(tkey)
    has_trait = al_bool((not (xar_trait_form_of(tkey, stbl) is None)))
    tname = xar_trait_pascal_in(traw, env, stbl, kw, lang)
    label = xar_impl_label_in(tkey, tname, ty, env, stbl, kw, lang)
    ds = xar_impl_members(f)
    renamed = xar_impl_renamed_members_in(f, tkey, cm)
    nms = xar_impl_member_names_in(f, tkey, env, lang, kw)
    tbl = xar_impl_member_table(ds, nms, lang, kw, None)
    note = xar_sanitize_comment(("Alien impl (" + tname + " " + xar_ty_expr_label(ty) + ")"), True)
    recs = xar_trait_impl_recs(tkey, stbl)
    is_last = xar_impl_is_last_rec_p(f, cm, recs)
    rs_emit_fwd = (
        (xar_impl_is_last_in_mod_p(f, cm, tmod, recs) if al_equal(cm, tmod) else None)
        if al_truthy(has_trait)
        else is_last
    )
    fwd = ((xar_rust_trait_forwarders(tkey, env, stbl) if al_truthy(rs_emit_fwd) else "") if al_equal(lang, "rust") else ("" if (not al_truthy(is_last)) else xar_render_trait_forwarders(tkey, env, stbl, lang)))
    tvars, bounds, stbl_ip = xar_impl_tparams(f, stbl, lang, kw)
    tystr = xar_render_type_in(ty, lang, kw, env, xar_stbl_rust_dyn(stbl_ip, lang))
    cnote = (
        ""
        if (tvars is None)
        else (" requires " + xar_bounds_note_in(tvars, bounds, env, stbl, kw, lang, None))
    )
    if al_equal(lang, "py"):
        bodies = xar_render_impl_bodies(renamed, env, stbl, lang, None)
        return (bodies + "# " + note + cnote + "\nclass " + label + xar_py_tgen(tvars, bounds, env, stbl, kw, None) + ":\n" + ("    pass\n" if (tbl is None) else xar_impl_py_binds(tbl, None)) + "\n" + fwd)
    elif al_equal(lang, "js"):
        bodies = xar_render_impl_bodies(renamed, env, stbl, lang, None)
        return (bodies + "/** " + note + cnote + ("" if (tvars is None) else (" @template " + string_join(tvars, ", "))) + " @type {" + tname + "<" + tystr + ">} */\n" + "const " + label + " = Object.freeze({" + ("" if (tbl is None) else (" " + xar_impl_obj_entries(tbl, None) + " ")) + "});\n\n" + fwd)
    elif (al_equal(lang, "ts") and (not (tvars is None))):
        bodies = xar_render_impl_bodies(renamed, env, stbl, lang, None)
        ents = xar_ts_impl_entries(f, ty, tbl, xar_impl_tpset_of(tvars, f), env, stbl, kw)
        return (bodies + "/** " + note + " */\n" + "const " + label + " = " + xar_br_tgen(tvars, bounds, env, stbl, kw, "ts", None) + "()" + ((": " + tname + "<" + tystr + ">") if al_truthy(has_trait) else "") + " => ({" + ("" if al_num_eq(al_len(ents), 0) else (" " + ents + " ")) + "});\n\n" + fwd)
    elif al_equal(lang, "ts"):
        bodies = xar_render_impl_bodies(renamed, env, stbl, lang, None)
        tann = ((": " + tname + "<" + tystr + ">") if al_truthy(has_trait) else "")
        ents = xar_ts_impl_entries(f, ty, tbl, {}, env, stbl, kw)
        return (bodies + "/** " + note + " */\n" + "const " + label + tann + " = {" + ("" if al_num_eq(al_len(ents), 0) else (" " + ents + " ")) + "};\n\n" + fwd)
    elif al_truthy(has_trait):
        return ("// " + note + "\nimpl" + xar_br_tgen(tvars, bounds, env, stbl, kw, "rust", None) + " " + tname + " for " + tystr + " {\n" + xar_trim_trailing_blank(xar_render_impl_rust_items_of(f, env, stbl)) + "}\n\n" + fwd)
    else:
        return ("// " + note + " (trait " + tname + " not declared in this unit)\n" + xar_render_impl_bodies(renamed, env, stbl, "rust", None) + fwd)

# Emit `this.field = field;` constructor assignments for a frozen JS struct class.
def xar_js_struct_assigns(fs, acc):
    if (fs is None):
        return bytes_concat(reverse(acc))
    else:
        return xar_js_struct_assigns(tail(fs), cons(("    this." + head(fs) + " = " + head(fs) + ";\n"), acc))

# Render an `(export ...)` form as a sanitized target-language comment listing exported symbols.
def xar_render_export(args, lang):
    cmt = ("# export: " if al_equal(lang, "py") else "// export: ")
    names = xar_export_names(args, None)
    return (cmt + xar_sanitize_comment(string_join(names, ", "), None) + "\n\n")

# Stringify the symbol list of an `(export ...)` declaration for comment rendering, tolerating malformed dotted tails.
def xar_export_names(args, acc: XarStrlist) -> XarStrlist:
    if pairp(args):
        a = head(args)
        s = (str(a) if symbolp(a) else format_sexp(a))
        return xar_export_names(tail(args), cons(s, acc))
    elif (args is None):
        return reverse(acc)
    else:
        s = (str(args) if symbolp(args) else format_sexp(args))
        return reverse(cons(s, acc))

# Prepare ADT variant fields for target emission, wrapping self-referential Rust field types in
# `Box<...>`.
def xar_prep_data_fields_in(fields, env, stbl, lang, kw, tlow, acc_n, acc_t, acc_rt):
    if (fields is None):
        return (reverse(acc_n), reverse(acc_t), reverse(acc_rt))
    else:
        fsym, has_ty, ty = xar_split_typed_item(head(fields))
        fnm = xar_sanitize_ident(str(fsym), lang, kw)
        fty = (xar_render_type_in(ty, lang, kw, env, stbl) if al_truthy(has_ty) else None)
        is_self = (
            (
                (symbolp(ty) and al_equal(string_downcase(str(ty)), tlow)) or
                (pairp(ty) and (symbolp(head(ty)) and al_equal(string_downcase(str(head(ty))), tlow)))
            )
            if al_truthy(has_ty)
            else None
        )
        base_r = ("Val" if (fty is None) else fty)
        rty = (("Box<" + base_r + ">") if al_truthy(is_self) else base_r)
        return xar_prep_data_fields_in(tail(fields), env, stbl, lang, kw, tlow, cons(fnm, acc_n), cons(fty, acc_t), cons(rty, acc_rt))

# Emit a JSDoc `/** ... */` signature comment for a JS ADT variant constructor function.
def xar_js_data_jsdoc(fs, ts, ret_ty, tvars, acc):
    if (fs is None):
        acc1 = (acc if (tvars is None) else cons(("@template " + string_join(tvars, ", ")), acc))
        acc2 = cons(("@returns {" + ret_ty + "}"), acc1)
        return ("/** " + xar_sanitize_comment(string_join(reverse(acc2), " "), True) + " */\n")
    else:
        ty = ("*" if (head(ts) is None) else head(ts))
        return xar_js_data_jsdoc(tail(fs), tail(ts), ret_ty, tvars, cons(("@param {" + ty + "} " + head(fs)), acc))

# Check whether any variant alias entry in a Python ADT shares the ADT's own class name `tname`.
def xar_py_data_has_self_p(nms, tname, alias_gen):
    if (nms is None):
        return None
    elif (al_equal(head(nms), tname) or al_equal(head(nms), (tname + alias_gen))):
        return True
    else:
        return xar_py_data_has_self_p(tail(nms), tname, alias_gen)

# Render an ADT as frozen Python dataclasses for each variant followed by a union type alias,
# avoiding runtime clobbering of `class T` whenever any variant shares the ADT's exact class name.
def xar_render_data_py_in(variants, env, tname, tlow, tvars, stbl, kw, acc_cls, acc_nm):
    cls_gen = ("" if (tvars is None) else ("(Generic[" + string_join(tvars, ", ") + "])"))
    alias_gen = ("" if (tvars is None) else ("[" + string_join(tvars, ", ") + "]"))
    if (variants is None):
        has_self = xar_py_data_has_self_p(acc_nm, tname, alias_gen)
        alias = ((tname + " = object\n\n") if (acc_nm is None) else ("" if ((tail(acc_nm) is None) and al_truthy(has_self)) else (("# union " + tname + " = " + string_join(reverse(acc_nm), " | ") + "\n\n") if al_truthy(has_self) else (tname + " = " + string_join(reverse(acc_nm), " | ") + "\n\n"))))
        return (bytes_concat(reverse(acc_cls)) + alias)
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "py")
        fields = (tail(v) if pairp(v) else None)
        fnames, ftypes, _rtypes = xar_prep_data_fields_in(fields, env, stbl, "py", kw, tlow, None, None, None)
        flines = (
            "    pass\n"
            if (fnames is None)
            else xar_pjtr_m_fmt_fields(fnames, ftypes, "object", "    ", "\n", "", None)
        )
        cls = ("@dataclass(frozen=True)\nclass " + cname + cls_gen + ":\n" + flines + "\n")
        return xar_render_data_py_in(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(cls, acc_cls), cons((cname + alias_gen), acc_nm))

# Render an ADT as a `#[derive(Debug, Clone, PartialEq)] pub enum` with `Box<T>` on recursive fields.
def xar_render_data_rust_in(variants, env, tname, tlow, tvars, stbl, kw, acc):
    tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    if (variants is None):
        return ("#[derive(Debug, Clone, PartialEq)]\npub enum " + tname + tgen + " {\n" + bytes_concat(reverse(acc)) + "}\n\n")
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "rust")
        fields = (tail(v) if pairp(v) else None)
        _fn, _ft, rtypes = xar_prep_data_fields_in(fields, env, stbl, "rust", kw, tlow, None, None, None)
        line = (
            ("    " + cname + ",\n")
            if (rtypes is None)
            else ("    " + cname + "(" + string_join(rtypes, ", ") + "),\n")
        )
        return xar_render_data_rust_in(tail(variants), env, tname, tlow, tvars, stbl, kw, cons(line, acc))

# Render an ADT as a discriminated TypeScript union type plus exported constructor functions using
# the collision-free tag.
def xar_render_data_ts_in(variants, env, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn):
    tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    if (variants is None):
        tline = ("export type " + tname + tgen + " = " + ("never" if (acc_ty is None) else string_join(reverse(acc_ty), " | ")) + ";\n")
        return (tline + bytes_concat(reverse(acc_fn)) + "\n")
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "ts")
        fields = (tail(v) if pairp(v) else None)
        fnames, ftypes, _rt = xar_prep_data_fields_in(fields, env, stbl, "ts", kw, tlow, None, None, None)
        vty = (
            ("{ " + dtag + ": \"" + cname + "\" }")
            if (fnames is None)
            else ("{ " + dtag + ": \"" + cname + "\"; " + xar_pjtr_m_fmt_fields(fnames, ftypes, "unknown", "", "", "; ", None) + " }")
        )
        fparams = xar_fmt_ts_params(fnames, ftypes, None)
        ret_obj = (
            ("{ " + dtag + ": \"" + cname + "\" }")
            if (fnames is None)
            else ("{ " + dtag + ": \"" + cname + "\", " + string_join(fnames, ", ") + " }")
        )
        fn = ("export function " + cname + tgen + "(" + fparams + "): " + tname + tgen + " { return " + ret_obj + "; }\n")
        return xar_render_data_ts_in(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, acc_ty), cons(fn, acc_fn))

# Render an ADT as a JSDoc `@typedef` tagged union plus constructor functions using the
# collision-free discriminant tag.
def xar_render_data_js_in(variants, env, tname, tlow, tvars, stbl, kw, dtag, acc_ty, acc_fn):
    tmpl = ("" if (tvars is None) else ("@template " + string_join(tvars, ", ") + " "))
    ret_t = (tname if (tvars is None) else (tname + "<" + string_join(tvars, ", ") + ">"))
    if (variants is None):
        tdef = ("/** " + tmpl + "@typedef {" + xar_sanitize_comment(("Object" if (acc_ty is None) else string_join(reverse(acc_ty), " | ")), True) + "} " + xar_sanitize_comment(tname, True) + " */\n")
        return (tdef + bytes_concat(reverse(acc_fn)) + "\n")
    else:
        v = head(variants)
        vraw = (str(head(v)) if pairp(v) else str(v))
        cname = xar_lookup_pascal_in(vraw, env, stbl, kw, "js")
        fields = (tail(v) if pairp(v) else None)
        fnames, ftypes, _rt = xar_prep_data_fields_in(fields, env, stbl, "js", kw, tlow, None, None, None)
        vty = (
            ("{ " + dtag + ": \"" + cname + "\" }")
            if (fnames is None)
            else ("{ " + dtag + ": \"" + cname + "\", " + xar_pjtr_m_fmt_fields(fnames, ftypes, "*", "", "", ", ", None) + " }")
        )
        jsdoc = xar_js_data_jsdoc(fnames, ftypes, ret_t, tvars, None)
        fparams = string_join(fnames, ", ")
        ret_obj = (
            ("{ " + dtag + ": \"" + cname + "\" }")
            if (fnames is None)
            else ("{ " + dtag + ": \"" + cname + "\", " + string_join(fnames, ", ") + " }")
        )
        fn = (jsdoc + "function " + cname + "(" + fparams + ") { return " + ret_obj + "; }\n")
        return xar_render_data_js_in(tail(variants), env, tname, tlow, tvars, stbl, kw, dtag, cons(vty, acc_ty), cons(fn, acc_fn))

# Dispatch a `(data ...)` ADT declaration to Python, JS, TS, or Rust using its precomputed
# discriminant tag and type params.
def xar_render_data_env(form, env, stbl, lang):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    tlow = string_downcase(tname_raw)
    kw = xar_env_kw(env)
    tname = xar_lookup_pascal_in(tname_raw, env, stbl, kw, lang)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang)
    variants = tail(tail(form))
    cm = xar_env_curmod(env)
    dkey = (tlow if (cm is None) else (cm + "/" + tlow))
    dt = (None if (stbl is None) else stbl.get(("__adt_dtag_" + dkey)))
    dtag = ("tag" if (dt is None) else dt)
    if al_equal(lang, "py"):
        return xar_render_data_py_in(variants, env, tname, tlow, tvars, stbl_tp, kw, None, None)
    elif al_equal(lang, "js"):
        return xar_render_data_js_in(variants, env, tname, tlow, tvars, stbl_tp, kw, dtag, None, None)
    elif al_equal(lang, "ts"):
        return xar_render_data_ts_in(variants, env, tname, tlow, tvars, stbl_tp, kw, dtag, None, None)
    else:
        return xar_render_data_rust_in(variants, env, tname, tlow, tvars, stbl_tp, kw, None)

# Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` alias declaration across
# Python (PEP 695), JS (JSDoc `@typedef`), TypeScript (`export type`), and Rust (`pub type`).
def xar_render_type_alias_env(form, env, stbl, lang):
    _tsym, tname_raw, tparams = xar_split_type_hdr(head(tail(form)))
    target_ty = head(tail(tail(form)))
    kw = xar_env_kw(env)
    cname = xar_lookup_pascal_in(tname_raw, env, stbl, kw, lang)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang)
    rhs = xar_render_type_in(target_ty, lang, kw, env, stbl_tp)
    if al_equal(lang, "py"):
        tgen = ("" if (tvars is None) else ("[" + string_join(tvars, ", ") + "]"))
        return ("type " + cname + tgen + " = " + rhs + "\n\n")
    elif al_equal(lang, "js"):
        tmpl = ("" if (tvars is None) else ("@template " + string_join(tvars, ", ") + " "))
        return ("/** " + tmpl + "@typedef {" + xar_sanitize_comment(rhs, True) + "} " + xar_sanitize_comment(cname, True) + " */\n\n")
    elif al_equal(lang, "ts"):
        tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
        return ("export type " + cname + tgen + " = " + rhs + ";\n\n")
    else:
        tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
        return ("pub type " + cname + tgen + " = " + rhs + ";\n\n")

# Tail-recursively prepend an indentation prefix to every non-empty line in a rendered multi-line
# block.
def xar_indent_lines_loop(s, i, n, pad, start, acc):
    if (i >= n):
        if (start < n):
            return bytes_concat(reverse(cons(al_sub(s, start, n), cons(pad, acc))))
        else:
            return bytes_concat(reverse(acc))
    elif al_num_eq(al_at(s, i), 10):
        line = al_sub(s, start, al_wrap((i + 1)))
        if al_num_eq(i, start):
            return xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, al_wrap((i + 1)), cons("\n", acc))
        else:
            return xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, al_wrap((i + 1)), cons(line, cons(pad, acc)))
    else:
        return xar_indent_lines_loop(s, al_wrap((i + 1)), n, pad, start, acc)

# Indent every non-blank line of a rendered code block (used when nesting TS namespaces and Rust `pub
# mod` blocks).
def xar_indent_block(s, pad):
    return xar_indent_lines_loop(s, 0, al_len(s), pad, 0, None)

# Parse optional `:as <alias>` and `:only (<syms>)` modifiers from an `(import ...)` form.
def xar_parse_import_opts(opts, has_al, alias, has_on, onlys):
    if (opts is None):
        return (has_al, alias, has_on, onlys)
    else:
        kw = head(opts)
        if (symbolp(kw) and pairp(tail(opts))):
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                return xar_parse_import_opts(tail(tail(opts)), True, head(tail(opts)), has_on, onlys)
            elif al_equal(ks, ":only"):
                return xar_parse_import_opts(tail(tail(opts)), has_al, alias, True, head(tail(opts)))
            else:
                return (has_al, alias, has_on, onlys)
        else:
            return (has_al, alias, has_on, onlys)

# Sanitize a list of imported symbol names into target-language identifiers.
def xar_san_sym_list(xs, lang, kw, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_san_sym_list(tail(xs), lang, kw, cons(xar_sanitize_ident(str(head(xs)), lang, kw), acc))
    else:
        return reverse(acc)

# Format TypeScript `:only` ES import specifiers while filtering out `(module, chosen-id)` pairs
# already emitted in `seen`, adding `as <alias>` when prescan disambiguated a colliding name.
def xar_ts_fmt_only_specs_seen(only_l, mlow, stbl, seen, acc):
    if (only_l is None):
        return (reverse(acc), seen)
    else:
        sym_id = head(only_l)
        chosen = (
            sym_id
            if (stbl is None)
            else al_map_get_or(stbl, ("__ts_ext_only_" + mlow + ":" + sym_id), sym_id)
        )
        skey = ("only:" + mlow + ":" + chosen)
        if (skey in seen):
            return xar_ts_fmt_only_specs_seen(tail(only_l), mlow, stbl, seen, acc)
        else:
            spec = (sym_id if al_equal(chosen, sym_id) else (sym_id + " as " + chosen))
            return xar_ts_fmt_only_specs_seen(tail(only_l), mlow, stbl, map_put(seen, skey, True), cons(spec, acc))

# Format TypeScript `:only` ES import specifiers without prior-emission filtering.
def xar_ts_fmt_only_specs(only_l, mlow, stbl, acc):
    specs, _seen = xar_ts_fmt_only_specs_seen(only_l, mlow, stbl, {}, acc)
    return string_join(specs, ", ")

# Render an external TypeScript ES `import` while deduplicating individual `:only` bindings and
# namespace aliases against `seen` so overlapping hoisted/top-level imports never redeclare bindings.
def xar_ts_render_ext_import_seen(args, stbl, seen):
    if ((args is None) or (not symbolp(head(args)))):
        return ("", seen)
    else:
        mraw = str(head(args))
        mlow = string_downcase(mraw)
        kw = xar_stbl_kw(stbl, "ts")
        mpath = ("./" + string_join(xar_split_dot_loop(mraw, 0, al_len(mraw), 0, None), "/"))
        msan = xar_sanitize_ident(mraw, "ts", kw)
        has_al, alias, has_on, onlys = xar_parse_import_opts(tail(args), None, None, None, None)
        only_l = (
            xar_san_sym_list(onlys, "ts", kw, None)
            if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys)))
            else None
        )
        if (not (only_l is None)):
            specs, seen2 = xar_ts_fmt_only_specs_seen(only_l, mlow, stbl, seen, None)
            if (specs is None):
                return ("", seen2)
            else:
                acmt = ((" // as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                return (("import { " + string_join(specs, ", ") + " } from " + xar_escape_str(mpath) + ";" + acmt + "\n\n"), seen2)
        else:
            want_id = (xar_sanitize_ident(str(alias), "ts", kw) if al_truthy(has_al) else msan)
            chosen = (
                want_id
                if (stbl is None)
                else al_map_get_or(stbl, ("__ts_ext_id_" + mlow + ":" + want_id), want_id)
            )
            skey = ("mod:" + mlow + ":" + chosen)
            if (skey in seen):
                return ("", seen)
            else:
                return (("import * as " + chosen + " from " + xar_escape_str(mpath) + ";\n\n"), map_put(seen, skey, True))

# Format `:only` import symbols for Rust, preserving PascalCase for traits declared in inline module `mlow`.
def xar_rust_only_syms(xs, mlow: str, stbl, kw, acc):
    if (not pairp(xs)):
        return reverse(acc)
    else:
        raw = str(head(xs))
        low = string_downcase(raw)
        tkey = (mlow + "/" + low)
        nm = (
            (
                lambda hit:
                    xar_fix_ident_head((xar_pascal_loop(raw, 0, al_len(raw), True, None) if (hit is None) else hit), kw)
            )(stbl.get(("__trait_pascal_" + tkey)))
            if ((not (stbl is None)) and (("__trait_" + tkey) in stbl))
            else xar_sanitize_ident(raw, "rust", kw)
        )
        return xar_rust_only_syms(tail(xs), mlow, stbl, kw, cons(nm, acc))

# Render an `(import ...)` form per target (eliding flattened inline-module imports in Py/JS,
# emitting `use crate::...` in Rust, and honoring disambiguated TS external import aliases).
def xar_render_import_in(args, lang, stbl):
    if ((args is None) or (not symbolp(head(args)))):
        return ""
    else:
        mraw = str(head(args))
        mlow = string_downcase(mraw)
        if (al_truthy(xar_str_eq2(lang, "py", "js")) and al_truthy(xar_inline_mod_p(mlow, stbl))):
            return ""
        else:
            kw = xar_stbl_kw(stbl, lang)
            has_al, alias, has_on, onlys = xar_parse_import_opts(tail(args), None, None, None, None)
            only_l = (
                xar_san_sym_list(onlys, lang, kw, None)
                if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys)))
                else None
            )
            if al_equal(lang, "py"):
                mp = xar_fmt_mod_path(mraw, "py", kw)
                if (not (only_l is None)):
                    acmt = (("  # as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                    return ("from " + mp + " import " + string_join(only_l, ", ") + acmt + "\n\n")
                elif al_truthy(has_al):
                    return ("import " + mp + " as " + xar_sanitize_ident(str(alias), "py", kw) + "\n\n")
                else:
                    return ("import " + mp + "\n\n")
            elif al_equal(lang, "js"):
                ap = ((" as " + str(alias)) if al_truthy(has_al) else "")
                op = ((" (" + string_join(only_l, ", ") + ")") if (not (only_l is None)) else "")
                return ("// import " + xar_sanitize_comment((mraw + ap + op), None) + "\n\n")
            elif al_equal(lang, "ts"):
                if al_truthy(xar_inline_mod_p(mlow, stbl)):
                    mp = xar_fmt_mod_path(mraw, "ts", kw)
                    if (not (only_l is None)):
                        acmt = ((" // as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                        return ("const { " + string_join(only_l, ", ") + " } = " + mp + ";" + acmt + "\n\n")
                    elif al_truthy(has_al):
                        al_low = string_downcase(str(alias))
                        al_id = xar_sanitize_ident(str(alias), "ts", kw)
                        if al_truthy(xar_inline_mod_root_p(al_low, stbl)):
                            return ("// local namespace alias " + xar_sanitize_comment(str(alias), None) + " -> " + mp + "\n\n")
                        else:
                            return ("import " + al_id + " = " + mp + ";\n\n")
                    else:
                        return ("// local namespace " + mp + "\n\n")
                else:
                    mpath = ("./" + string_join(xar_split_dot_loop(mraw, 0, al_len(mraw), 0, None), "/"))
                    msan = xar_sanitize_ident(mraw, "ts", kw)
                    if (not (only_l is None)):
                        acmt = ((" // as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                        return ("import { " + xar_ts_fmt_only_specs(only_l, mlow, stbl, None) + " } from " + xar_escape_str(mpath) + ";" + acmt + "\n\n")
                    elif al_truthy(has_al):
                        want_id = xar_sanitize_ident(str(alias), "ts", kw)
                        chosen = (
                            want_id
                            if (stbl is None)
                            else al_map_get_or(stbl, ("__ts_ext_id_" + mlow + ":" + want_id), want_id)
                        )
                        return ("import * as " + chosen + " from " + xar_escape_str(mpath) + ";\n\n")
                    else:
                        chosen = (msan if (stbl is None) else al_map_get_or(stbl, ("__ts_ext_id_" + mlow + ":" + msan), msan))
                        return ("import * as " + chosen + " from " + xar_escape_str(mpath) + ";\n\n")
            else:
                mp0 = xar_fmt_mod_path(mraw, "rust", kw)
                mp = (("crate::" + mp0) if al_truthy(xar_inline_mod_p(mlow, stbl)) else mp0)
                if (not (only_l is None)):
                    acmt = ((" // as " + xar_sanitize_comment(str(alias), None)) if al_truthy(has_al) else "")
                    rs_only = (
                        xar_rust_only_syms(onlys, mlow, stbl, kw, None)
                        if (al_truthy(xar_inline_mod_p(mlow, stbl)) and (not (stbl is None)) and ("__has_traits" in stbl))
                        else only_l
                    )
                    return ("use " + mp + "::{" + string_join(rs_only, ", ") + "};" + acmt + "\n\n")
                elif al_truthy(has_al):
                    return ("use " + mp + " as " + xar_sanitize_ident(str(alias), "rust", kw) + ";\n\n")
                else:
                    return ("use " + mp + "::*;\n\n")

# Wrap a rendered module body in nested `pub mod seg { ... }` blocks for dotted module paths in Rust.
def xar_wrap_rust_mods(segs, body, kw):
    if (segs is None):
        return body
    else:
        inner = xar_wrap_rust_mods(tail(segs), body, kw)
        nm = xar_sanitize_ident(head(segs), "rust", kw)
        return ("pub mod " + nm + " {\n" + xar_indent_block(inner, "    ") + "}\n")

# Pre-register flattened `mod__fn` names of an inline module's definitions in the `used` set for
# Py/JS.
def xar_collect_mod_flat_defs(forms, lang, kw, mlow, used):
    if (forms is None):
        return used
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (xar_proper_list_len(f) >= 3) and
            (((al_equal(str(head(f)), "defun") or
                        al_equal(str(head(f)), "defun-local") or
                        al_equal(str(head(f)), "def") or
                        al_equal(str(head(f)), "def-")) and
                    al_truthy(xar_fn_hdr_p(head(tail(f))))) or
                (al_equal(str(head(f)), "defmacro") and symbolp(head(tail(f)))))):
            _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
            base_fn = xar_sanitize_ident(fraw, lang, kw)
            flat_fn = xar_fix_ident_head((xar_mod_flat_pfx(mlow, lang, kw) + "__" + base_fn), kw)
            return xar_collect_mod_flat_defs(rem, lang, kw, mlow, map_put(used, flat_fn, True))
        else:
            return xar_collect_mod_flat_defs(rem, lang, kw, mlow, used)

# Seed the `used` set with all top-level and flattened inline-module function names to prevent local
# binder shadowing.
def xar_collect_top_defs_loop(forms, lang, kw, curmod, used):
    if (forms is None):
        return used
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_collect_top_defs_loop(rem, lang, kw, curmod, used)
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            if ((flen >= 3) and
                (((al_equal(hn, "defun") or
                            al_equal(hn, "defun-local") or
                            al_equal(hn, "def") or
                            al_equal(hn, "def-")) and
                        al_truthy(xar_fn_hdr_p(head(tail(f))))) or
                    (al_equal(hn, "defmacro") and symbolp(head(tail(f)))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                base_fn = xar_sanitize_ident(fraw, lang, kw)
                u1 = map_put(used, base_fn, True)
                u2 = (
                    map_put(u1, xar_fix_ident_head((xar_mod_flat_pfx(curmod, lang, kw) + "__" + base_fn), kw), True)
                    if ((not (curmod is None)) and al_truthy(xar_str_eq2(lang, "py", "js")))
                    else u1
                )
                return xar_collect_top_defs_loop(rem, lang, kw, curmod, u2)
            elif (al_equal(hn, "module") and
                (flen >= 2) and
                symbolp(head(tail(f))) and
                al_truthy(xar_str_eq2(lang, "py", "js"))):
                mlow = string_downcase(str(head(tail(f))))
                u1 = xar_collect_mod_flat_defs(tail(tail(f)), lang, kw, mlow, used)
                return xar_collect_top_defs_loop(rem, lang, kw, curmod, u1)
            else:
                return xar_collect_top_defs_loop(rem, lang, kw, curmod, used)

# Top-level (and module-level) defs shadow same-named builtins, as in the compiler: record every def's raw name in the
# environment's rename map so heads/values with that name render as ordinary user calls, never as builtin helpers.
def xar_seed_def_names_loop(forms, rmap, lang, kw, curmod):
    if (forms is None):
        return rmap
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (xar_proper_list_len(f) >= 3) and
            (((al_eq(head(f), sym("def")) or
                        al_eq(head(f), sym("defun")) or
                        al_eq(head(f), sym("def-")) or
                        al_eq(head(f), sym("defun-local"))) and
                    al_truthy(xar_fn_hdr_p(head(tail(f))))) or
                (al_eq(head(f), sym("defmacro")) and symbolp(head(tail(f)))))):
            _fsym, raw, _tps = xar_split_fn_hdr(head(tail(f)))
            base = xar_sanitize_ident(raw, lang, kw)
            nm = (
                xar_fix_ident_head((xar_mod_flat_pfx(curmod, lang, kw) + "__" + base), kw)
                if ((not (curmod is None)) and (al_equal(lang, "py") or al_equal(lang, "js")))
                else base
            )
            return xar_seed_def_names_loop(tail(forms), map_put(rmap, raw, nm), lang, kw, curmod)
        else:
            return xar_seed_def_names_loop(tail(forms), rmap, lang, kw, curmod)

# Populate a scope environment's `used` set and builtin-shadowing `rmap` from all definitions in a
# form list, using canonical module-aware impl member names when `stbl` is supplied.
def xar_env_seed_top_defs_in(forms0, env, stbl, lang):
    forms = xar_expand_impl_forms_in(forms0, env, stbl, None)
    kw = xar_env_kw(env)
    u1 = xar_collect_top_defs_loop(forms, lang, kw, xar_env_curmod(env), xar_env_used(env))
    rm = xar_seed_def_names_loop(forms, xar_env_rmap(env), lang, kw, xar_env_curmod(env))
    return [rm, u1, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)]

# Populate a scope environment's `used` set and builtin-shadowing `rmap` without a symbol table.
def xar_env_seed_top_defs(forms0, env, lang):
    return xar_env_seed_top_defs_in(forms0, env, None, lang)

# Decide whether a parsed declaration form accepts an attached docblock (`def*`, `struct`, `defstruct`, `data`, `type`, `module`, `defmacro`).
def xar_docblock_form_p(f):
    if (pairp(f) and symbolp(head(f))):
        hn = str(head(f))
        return (
            al_equal(hn, "def") or
            (
                al_equal(hn, "def-") or
                (
                    al_equal(hn, "defun") or
                    (
                        al_equal(hn, "defun-local") or
                        (
                            al_equal(hn, "struct") or
                            (
                                al_equal(hn, "defstruct") or
                                (
                                    al_equal(hn, "data") or
                                    (
                                        al_equal(hn, "type") or
                                        (
                                            al_equal(hn, "module") or
                                            (
                                                al_equal(hn, "defmacro") or
                                                (
                                                    al_equal(hn, "extern-c") or
                                                    (al_equal(hn, "export-c") or (al_equal(hn, "trait") or al_equal(hn, "impl")))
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
        )
    else:
        return None

# Format sanitized docblock lines with a line-comment prefix (`# ` or `/// `), emitting bare prefixes on blank interior lines.
def xar_render_doc_prefix_loop(lines, pfx, empty_line, acc):
    if (lines is None):
        return bytes_concat(reverse(acc))
    else:
        clean = xar_sanitize_comment(head(lines), None)
        ln = (empty_line if al_truthy(xar_doc_blank_line_p(clean)) else (pfx + clean + "\n"))
        return xar_render_doc_prefix_loop(tail(lines), pfx, empty_line, cons(ln, acc))

# Format interior lines of a multi-line JSDoc comment with ` * ` prefixes while escaping embedded `*/` sequences.
def xar_render_doc_jsdoc_body(lines, acc):
    if (lines is None):
        return bytes_concat(reverse(acc))
    else:
        clean = xar_sanitize_comment(head(lines), True)
        ln = (" *\n" if al_truthy(xar_doc_blank_line_p(clean)) else (" * " + clean + "\n"))
        return xar_render_doc_jsdoc_body(tail(lines), cons(ln, acc))

# Render extracted docblock lines into native comment syntax for Python (`#`), JS/TS (`/** ... */`), Rust/C++20 (`///`), Go (`//`), or Erlang (`%%`).
def xar_render_docblock_lines(lines, lang):
    if (lines is None):
        return ""
    elif al_equal(lang, "py"):
        return xar_render_doc_prefix_loop(lines, "# ", "#\n", None)
    elif (al_equal(lang, "js") or al_equal(lang, "ts")):
        if (tail(lines) is None):
            return ("/** " + xar_sanitize_comment(head(lines), True) + " */\n")
        else:
            return ("/**\n" + xar_render_doc_jsdoc_body(lines, None) + " */\n")
    elif al_truthy(xar_str_eq2(lang, "rust", "cpp")):
        return xar_render_doc_prefix_loop(lines, "/// ", "///\n", None)
    elif al_equal(lang, "go"):
        return xar_render_doc_prefix_loop(lines, "// ", "//\n", None)
    elif al_equal(lang, "erl"):
        return xar_render_doc_prefix_loop(lines, "%% ", "%%\n", None)
    else:
        return ""

# Look up and render the scanned docblock for an indexed top-level or module-level declaration when present.
def xar_render_docblock_for(f, docmap, doc_pfx, idx, lang):
    if ((docmap is None) or al_num_eq(al_len(doc_pfx), 0) or (not al_truthy(xar_docblock_form_p(f)))):
        return ""
    else:
        lines = docmap.get((doc_pfx + str(idx)))
        if (lines is None):
            return ""
        else:
            return xar_render_docblock_lines(lines, lang)

# Return true when a form is an external TypeScript `(import ...)` targeting a module not defined
# inline in the current file (and therefore emitted as a top-level ES `import ... from "..."`).
def xar_ts_ext_import_p(f, stbl):
    return (
        pairp(f) and
        (
            symbolp(head(f)) and
            (
                al_equal(str(head(f)), "import") and
                (
                    pairp(tail(f)) and
                    (
                        symbolp(head(tail(f))) and
                        al_bool((not al_truthy(xar_inline_mod_p(string_downcase(str(head(tail(f)))), stbl))))
                    )
                )
            )
        )
    )

# Recursively hoist external ES `import` declarations out of a TypeScript `(module ...)` (including
# nested modules), deduplicating individual `:only` bindings and aliases against `seen`.
def xar_ts_hoist_mod_imports(forms, stbl, annotate, seen, acc):
    if (forms is None):
        return (bytes_concat(reverse(acc)), seen)
    else:
        f = head(forms)
        rem = tail(forms)
        if al_truthy(xar_ts_ext_import_p(f, stbl)):
            code, seen2 = xar_ts_render_ext_import_seen(tail(f), stbl, seen)
            if al_num_eq(al_len(code), 0):
                return xar_ts_hoist_mod_imports(rem, stbl, annotate, seen2, acc)
            else:
                ann = (xar_annotate_line(f, "ts") if al_truthy(annotate) else "")
                return xar_ts_hoist_mod_imports(rem, stbl, annotate, seen2, cons(code, cons(ann, acc)))
        elif (pairp(f) and
            symbolp(head(f)) and
            al_equal(str(head(f)), "module") and
            (xar_proper_list_len(f) >= 2) and
            symbolp(head(tail(f)))):
            nested, seen2 = xar_ts_hoist_mod_imports(tail(tail(f)), stbl, annotate, seen, None)
            return xar_ts_hoist_mod_imports(rem, stbl, annotate, seen2, (acc if al_num_eq(al_len(nested), 0) else cons(nested, acc)))
        else:
            return xar_ts_hoist_mod_imports(rem, stbl, annotate, seen, acc)

# Render a `(module ...)` block: comment-delimited flattened defs in Py/JS, `export namespace` in TS,
# nested `pub mod` in Rust.
def xar_render_module_env(form, env, stbl, lang, annotate, docmap, doc_pfx):
    mname = str(head(tail(form)))
    mlow = string_downcase(mname)
    body = tail(tail(form))
    menv0 = xar_env_with_mod(xar_env_with_used(xar_env_empty_s(lang, stbl), xar_env_used(env)), mlow, {}, {})
    menv = xar_env_seed_top_defs_in(body, menv0, stbl, lang)
    bstr = xar_render_top_loop_env(body, stbl, lang, annotate, menv, docmap, doc_pfx, 0, None)
    if al_equal(lang, "py"):
        return ("# module " + xar_sanitize_comment(mname, None) + "\n\n" + bstr)
    elif al_equal(lang, "js"):
        return ("// module " + xar_sanitize_comment(mname, None) + "\n\n" + bstr)
    elif al_equal(lang, "ts"):
        return ("export namespace " + xar_fmt_mod_path(mname, "ts", xar_stbl_kw(stbl, "ts")) + " {\n" + xar_indent_block(bstr, "  ") + "}\n\n")
    else:
        return (xar_wrap_rust_mods(xar_split_dot_loop(mname, 0, al_len(mname), 0, None), bstr, xar_stbl_kw(stbl, "rust")) + "\n")

# Pick the lowest unused `<base>_<k>` identifier for a disambiguated TypeScript external ES import.
def xar_ts_fresh_imp_id(base, k, taken):
    cand = (base + "_" + str(k))
    if (cand in taken):
        return xar_ts_fresh_imp_id(base, al_wrap((k + 1)), taken)
    else:
        return cand

# Seed a list of already-sanitized identifier strings into the TypeScript `taken` set.
def xar_ts_seed_id_list(ids, taken):
    if (ids is None):
        return taken
    else:
        return xar_ts_seed_id_list(tail(ids), map_put(taken, head(ids), True))

# Seed all variant constructor names of a top-level `(data ...)` declaration into TypeScript `taken`.
def xar_ts_seed_data_variants(vs, kw, stbl, taken):
    if (not pairp(vs)):
        return taken
    else:
        v = head(vs)
        vraw = (str(v) if (symbolp(v) and (not (v is None))) else (str(head(v)) if (pairp(v) and symbolp(head(v)) and (not (head(v) is None))) else None))
        t2 = (taken if (vraw is None) else map_put(taken, xar_lookup_pascal(vraw, stbl, kw), True))
        return xar_ts_seed_data_variants(tail(vs), kw, stbl, t2)

# Seed file-level TypeScript names already claimed by inline module roots, top-level declarations,
# `data` variant constructors, and inline `(import ...)` aliases/bindings so external ES imports
# never redeclare an existing file-scope binding.
def xar_ts_seed_top_taken(forms, kw, stbl, taken):
    if (forms is None):
        return taken
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_ts_seed_top_taken(rem, kw, stbl, taken)
        else:
            hn = str(head(f))
            flen = xar_proper_list_len(f)
            if (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
                mraw = str(head(tail(f)))
                r0 = head(xar_split_dot_loop(mraw, 0, al_len(mraw), 0, None))
                rid = xar_sanitize_ident(r0, "ts", kw)
                return xar_ts_seed_top_taken(rem, kw, stbl, map_put(taken, rid, True))
            elif (al_equal(hn, "import") and
                (flen >= 2) and
                symbolp(head(tail(f))) and
                al_truthy(xar_inline_mod_p(string_downcase(str(head(tail(f)))), stbl))):
                has_al, alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
                t2 = (xar_ts_seed_id_list(xar_san_sym_list(onlys, "ts", kw, None), taken) if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys))) else (map_put(taken, xar_sanitize_ident(str(alias), "ts", kw), True) if al_truthy(has_al) else taken))
                return xar_ts_seed_top_taken(rem, kw, stbl, t2)
            elif ((flen >= 3) and
                (((al_equal(hn, "defun") or
                            al_equal(hn, "defun-local") or
                            al_equal(hn, "def") or
                            al_equal(hn, "def-")) and
                        al_truthy(xar_fn_hdr_p(head(tail(f))))) or
                    (al_equal(hn, "defmacro") and symbolp(head(tail(f)))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                return xar_ts_seed_top_taken(rem, kw, stbl, map_put(taken, xar_sanitize_ident(fraw, "ts", kw), True))
            elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and
                (flen >= 2) and
                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _ssym, sraw, _tps = xar_split_type_hdr(head(tail(f)))
                return xar_ts_seed_top_taken(rem, kw, stbl, map_put(taken, xar_lookup_pascal(sraw, stbl, kw), True))
            elif (al_equal(hn, "data") and
                (flen >= 2) and
                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _dsym, draw, _tps = xar_split_type_hdr(head(tail(f)))
                t1 = map_put(taken, xar_lookup_pascal(draw, stbl, kw), True)
                return xar_ts_seed_top_taken(rem, kw, stbl, xar_ts_seed_data_variants(tail(tail(f)), kw, stbl, t1))
            elif (al_equal(hn, "type") and
                (flen >= 3) and
                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
                _tsym, traw, _tps = xar_split_type_hdr(head(tail(f)))
                return xar_ts_seed_top_taken(rem, kw, stbl, map_put(taken, xar_lookup_pascal(traw, stbl, kw), True))
            else:
                return xar_ts_seed_top_taken(rem, kw, stbl, taken)

# Assign unique file-level TypeScript names for each `:only` symbol of an external import, reusing
# the same name for identical `(module, symbol)` pairs.
def xar_ts_prescan_only_ids(only_l, mlow, stbl, taken):
    if (only_l is None):
        return (stbl, taken)
    else:
        sym_id = head(only_l)
        okey = ("__ts_ext_only_" + mlow + ":" + sym_id)
        if (okey in stbl):
            return xar_ts_prescan_only_ids(tail(only_l), mlow, stbl, taken)
        else:
            chosen = (xar_ts_fresh_imp_id(sym_id, 2, taken) if (sym_id in taken) else sym_id)
            return xar_ts_prescan_only_ids(tail(only_l), mlow, map_put(stbl, okey, chosen), map_put(taken, chosen, True))

# Walk all top-level and nested module forms to pre-assign collision-free file-scope identifiers for
# external TypeScript ES imports, preserving deduplication for identical imports.
def xar_ts_prescan_imports_loop(forms, kw, stbl, taken):
    if (forms is None):
        return (stbl, taken)
    else:
        f = head(forms)
        rem = tail(forms)
        if al_truthy(xar_ts_ext_import_p(f, stbl)):
            mraw = str(head(tail(f)))
            mlow = string_downcase(mraw)
            has_al, alias, has_on, onlys = xar_parse_import_opts(tail(tail(f)), None, None, None, None)
            only_l = (
                xar_san_sym_list(onlys, "ts", kw, None)
                if (al_truthy(has_on) and al_truthy(xar_proper_list_p(onlys)))
                else None
            )
            if (not (only_l is None)):
                s1, t1 = xar_ts_prescan_only_ids(only_l, mlow, stbl, taken)
                return xar_ts_prescan_imports_loop(rem, kw, s1, t1)
            else:
                want_id = (
                    xar_sanitize_ident(str(alias), "ts", kw)
                    if al_truthy(has_al)
                    else xar_sanitize_ident(mraw, "ts", kw)
                )
                ikey = ("__ts_ext_id_" + mlow + ":" + want_id)
                if (ikey in stbl):
                    return xar_ts_prescan_imports_loop(rem, kw, stbl, taken)
                else:
                    chosen = (xar_ts_fresh_imp_id(want_id, 2, taken) if (want_id in taken) else want_id)
                    return xar_ts_prescan_imports_loop(rem, kw, map_put(stbl, ikey, chosen), map_put(taken, chosen, True))
        elif (pairp(f) and
            symbolp(head(f)) and
            al_equal(str(head(f)), "module") and
            (xar_proper_list_len(f) >= 2) and
            symbolp(head(tail(f)))):
            s1, t1 = xar_ts_prescan_imports_loop(tail(tail(f)), kw, stbl, taken)
            return xar_ts_prescan_imports_loop(rem, kw, s1, t1)
        else:
            return xar_ts_prescan_imports_loop(rem, kw, stbl, taken)

# Precompute file-level disambiguated identifiers for all external TypeScript ES imports into `stbl`.
def xar_ts_prescan_imports(forms, stbl):
    kw = xar_stbl_kw(stbl, "ts")
    taken0 = xar_ts_seed_top_taken(forms, kw, stbl, {})
    stbl2, _t = xar_ts_prescan_imports_loop(forms, kw, stbl, taken0)
    return stbl2

# Top-level wrapper rendering a `(module ...)` form with an empty scope environment (hoisting
# external TypeScript ES imports above `export namespace`).
def xar_render_module(form, stbl, lang, annotate):
    stbl1 = (xar_ts_prescan_imports([form], stbl) if al_equal(lang, "ts") else stbl)
    body = xar_render_module_env(form, xar_env_empty_s(lang, stbl1), stbl1, lang, annotate, {}, "")
    if al_equal(lang, "ts"):
        hoisted, _seen = xar_ts_hoist_mod_imports(tail(tail(form)), stbl1, annotate, {}, None)
        return (hoisted + body)
    else:
        return body

# Map an Alien FFI boundary type name to its Rust C-ABI type string.
def xar_ffi_rust_ty(tname: str) -> str:
    if (al_equal(tname, "i64") or al_equal(tname, "int")):
        return "i64"
    elif al_equal(tname, "u64"):
        return "u64"
    elif al_equal(tname, "i32"):
        return "i32"
    elif al_equal(tname, "u32"):
        return "u32"
    elif al_equal(tname, "f64"):
        return "f64"
    elif al_equal(tname, "f32"):
        return "f32"
    elif al_equal(tname, "bool"):
        return "bool"
    elif al_equal(tname, "c-ptr"):
        return "*mut core::ffi::c_void"
    elif al_equal(tname, "c-str"):
        return "*const core::ffi::c_char"
    elif al_equal(tname, "void"):
        return "()"
    else:
        return tname

# Format typed FFI parameter list `((p1 t1) ...)` for Rust signatures or comment declarations.
def xar_ffi_fmt_params_loop(ps, lang, kw, acc):
    if (not pairp(ps)):
        return string_join(reverse(acc), ", ")
    else:
        p = head(ps)
        pn = (
            xar_sanitize_ident(str(head(p)), lang, kw)
            if (pairp(p) and symbolp(head(p)))
            else xar_sanitize_ident(str(p), lang, kw)
        )
        pty = (head(tail(p)) if (pairp(p) and pairp(tail(p))) else None)
        ts = (xar_ffi_cfn_text(pty, lang) if al_truthy(xar_ffi_cfn_ty_p(pty)) else ("i64" if (pty is None) else (xar_ffi_rust_ty(string_downcase(str(pty))) if al_equal(lang, "rust") else string_downcase(str(pty)))))
        return xar_ffi_fmt_params_loop(tail(ps), lang, kw, cons((pn + ": " + ts), acc))

# Recognize a structured FFI v2 callback type `(c-fn ((p t) ...) -> ret)` in an extern-c parameter position.
def xar_ffi_cfn_ty_p(ty) -> bool:
    return (
        pairp(ty) and
        (
            symbolp(head(ty)) and
            (
                al_equal(string_downcase(str(head(ty))), "c-fn") and
                (pairp(tail(ty)) and (pairp(tail(tail(ty))) and pairp(tail(tail(tail(ty))))))
            )
        )
    )

# Collect the member type spellings of a `c-fn` parameter list (Rust C-ABI types for `rust`, Alien names otherwise).
def xar_ffi_cfn_member_tys(ps, lang, acc):
    if (not pairp(ps)):
        return reverse(acc)
    else:
        p = head(ps)
        t0 = (string_downcase(str(head(tail(p)))) if (pairp(p) and pairp(tail(p))) else "i64")
        return xar_ffi_cfn_member_tys(tail(ps), lang, cons((xar_ffi_rust_ty(t0) if al_equal(lang, "rust") else t0), acc))

# Render a `c-fn` callback type: a Rust `extern "C" fn(..) -> R` pointer type, or `c-fn(..) -> R` text in comments.
def xar_ffi_cfn_text(ty, lang: str) -> str:
    ps = head(tail(ty))
    rty = string_downcase(str(nth(3, ty)))
    mts = string_join(xar_ffi_cfn_member_tys(ps, lang, None), ", ")
    if al_equal(lang, "rust"):
        return ("extern \"C\" fn(" + mts + ")" + ("" if al_equal(rty, "void") else (" -> " + xar_ffi_rust_ty(rty))))
    else:
        return ("c-fn(" + mts + ") -> " + rty)

# Render-side canonical callback signature text `t1,t2->ret` for an `ffi-callback` parameter list and return type.
def xar_ffi_cb_sig_text(ps, rty) -> str:
    return (string_join(xar_ffi_cfn_member_tys(ps, "alien", None), ",") + "->" + string_downcase(str(rty)))

# Rewrite executable callbacks for target-language emitters, keeping syntax and data positions intact.
def xar_ffi_cb_norm_expr(e):
    if (not pairp(e)):
        return e
    else:
        hd = head(e)
        args = tail(e)
        hn = (string_downcase(str(hd)) if symbolp(hd) else "")
        if (al_equal(hn, "quote") or
            al_equal(hn, "__xa_vec_lit") or
            al_equal(hn, "extern-c") or
            al_equal(hn, "export-c")):
            return e
        elif (al_equal(hn, "quasiquote") and pairp(args) and (tail(args) is None)):
            return [hd, xar_ffi_cb_norm_qq(head(args), 1)]
        elif (al_equal(hn, "ffi-callback") and
            al_num_eq(xar_proper_list_len(e), 5) and
            symbolp(head(tail(e))) and
            symbolp(nth(3, e)) and
            al_equal(str(nth(3, e)), "->")):
            return [hd, head(tail(e)), xar_ffi_cb_sig_text(nth(2, e), nth(4, e))]
        elif ((al_equal(hn, "case") or al_equal(hn, "match")) and pairp(args)):
            return cons(hd, cons(xar_ffi_cb_norm_expr(head(args)), xar_ffi_cb_norm_items(tail(args), None)))
        elif al_equal(hn, "recv-match"):
            return cons(hd, xar_ffi_cb_norm_items(args, None))
        elif al_equal(hn, "cond"):
            return cons(hd, xar_ffi_cb_norm_clauses(args, None))
        elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and pairp(args)):
            return cons(hd, cons(xar_ffi_cb_norm_items(head(args), None), xar_ffi_cb_norm_list(tail(args), None)))
        elif ((al_equal(hn, "lambda") or al_equal(hn, "bind") or al_equal(hn, "mv-let")) and pairp(args)):
            return cons(hd, cons(head(args), xar_ffi_cb_norm_list(tail(args), None)))
        elif ((al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "defmacro")) and
            pairp(args) and
            pairp(tail(args))):
            return cons(hd, cons(head(args), cons(head(tail(args)), xar_ffi_cb_norm_list(tail(tail(args)), None))))
        else:
            return xar_ffi_cb_norm_list(e, None)

# Walk quasiquoted data without rewriting it; only depth-one unquotes return to executable code.
# local
def xar_ffi_cb_norm_qq(e, depth: int):
    if (not pairp(e)):
        return e
    else:
        hd = head(e)
        args = tail(e)
        hn = (string_downcase(str(hd)) if (symbolp(hd) and pairp(args) and (tail(args) is None)) else "")
        if al_equal(hn, "quasiquote"):
            return [hd, xar_ffi_cb_norm_qq(head(args), al_wrap((depth + 1)))]
        elif (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")):
            return [
                hd,
                (
                    xar_ffi_cb_norm_expr(head(args))
                    if al_num_eq(depth, 1)
                    else xar_ffi_cb_norm_qq(head(args), al_wrap((depth - 1)))
                )
            ]
        else:
            return cons(xar_ffi_cb_norm_qq(hd, depth), xar_ffi_cb_norm_qq(args, depth))

# Keep case keys, match patterns, and let binders opaque while normalizing each executable tail.
# local
def xar_ffi_cb_norm_items(xs, acc):
    if (not pairp(xs)):
        return xar_ffi_cb_rev_onto(acc, xs)
    else:
        it = head(xs)
        item = (cons(head(it), xar_ffi_cb_norm_list(tail(it), None)) if pairp(it) else it)
        return xar_ffi_cb_norm_items(tail(xs), cons(item, acc))

# Normalize each executable test and body in a cond clause, not the clause spine itself.
# local
def xar_ffi_cb_norm_clauses(xs, acc):
    if (not pairp(xs)):
        return xar_ffi_cb_rev_onto(acc, xs)
    else:
        return xar_ffi_cb_norm_clauses(tail(xs), cons(xar_ffi_cb_norm_list(head(xs), None), acc))

# Rewrite each element of (possibly improper) list `xs` with `xar-ffi-cb-norm-expr`, preserving any dotted tail.
def xar_ffi_cb_norm_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        return xar_ffi_cb_norm_list(tail(xs), cons(xar_ffi_cb_norm_expr(head(xs)), acc))
    else:
        return xar_ffi_cb_rev_onto(acc, xar_ffi_cb_norm_expr(xs))

# Cons reversed accumulator `racc` back onto tail `tl`, rebuilding a dotted list in original order.
def xar_ffi_cb_rev_onto(racc, tl):
    if (racc is None):
        return tl
    else:
        return xar_ffi_cb_rev_onto(tail(racc), cons(head(racc), tl))

# Test whether any `ffi-callback` head occurs in `stk` (iterative), so callback-free programs skip normalization.
def xar_ffi_cb_any_p(stk) -> bool:
    if (stk is None):
        return None
    else:
        e = head(stk)
        if (not pairp(e)):
            return xar_ffi_cb_any_p(tail(stk))
        elif (symbolp(head(e)) and al_equal(string_downcase(str(head(e))), "ffi-callback")):
            return True
        else:
            return xar_ffi_cb_any_p(cons(head(e), cons(tail(e), tail(stk))))

# Normalize `ffi-callback` forms in a whole program before rendering (identity when the program has none).
def xar_ffi_cb_norm_forms(forms):
    if al_truthy(xar_ffi_cb_any_p([forms])):
        return xar_ffi_cb_norm_list(forms, None)
    else:
        return forms

# Extract sanitized argument names from an FFI parameter list for Rust `export-c` forwarding calls.
def xar_ffi_arg_names_loop(ps, lang, kw, acc):
    if (not pairp(ps)):
        return string_join(reverse(acc), ", ")
    else:
        p = head(ps)
        pn = (
            xar_sanitize_ident(str(head(p)), lang, kw)
            if (pairp(p) and symbolp(head(p)))
            else xar_sanitize_ident(str(p), lang, kw)
        )
        return xar_ffi_arg_names_loop(tail(ps), lang, kw, cons(pn, acc))

# Extract the lowercased return type name following optional `->` in an FFI declaration tail.
def xar_ffi_ret_name(tail_2) -> str:
    if (pairp(tail_2) and
        symbolp(head(tail_2)) and
        al_equal(str(head(tail_2)), "->") and
        pairp(tail(tail_2))):
        return string_downcase(str(head(tail(tail_2))))
    elif pairp(tail_2):
        return string_downcase(str(head(tail_2)))
    else:
        return "void"

# Render `(extern-c alien-name "c_sym" ((p t) ...) -> ret)` across Py, JS, TS, Rust, Go, and Erlang.
def xar_render_extern_c(f, env, lang) -> str:
    kw = xar_env_kw(env)
    aname = (str(head(tail(f))) if pairp(tail(f)) else "extern_fn")
    csym = (str(nth(2, f)) if (pairp(tail(f)) and pairp(tail(tail(f)))) else aname)
    ps = (nth(3, f) if (xar_proper_list_len(f) >= 4) else None)
    rtail = (tail(tail(tail(tail(f)))) if (xar_proper_list_len(f) >= 5) else None)
    rname = xar_ffi_ret_name(rtail)
    san = xar_sanitize_ident(aname, lang, kw)
    pstr = xar_ffi_fmt_params_loop(ps, lang, kw, None)
    csan = xar_sanitize_comment(csym, None)
    if al_equal(lang, "rust"):
        ret_s = ("" if al_equal(rname, "void") else (" -> " + xar_ffi_rust_ty(rname)))
        lnk = ("" if al_equal(san, csym) else ("    #[link_name = " + xar_escape_str(csym) + "]\n"))
        return ("// !caps: !ffi\nextern \"C\" {\n" + lnk + "    pub fn " + san + "(" + pstr + ")" + ret_s + ";\n}\n\n")
    elif al_equal(lang, "py"):
        return ("# !caps: !ffi\n# extern-c: " + xar_sanitize_comment(aname, None) + " -> \"" + csan + "\"(" + pstr + ") -> " + rname + "\n\n")
    elif al_equal(lang, "erl"):
        return ("% !caps: !ffi\n% extern-c: " + xar_sanitize_comment(aname, None) + " -> \"" + csan + "\"(" + pstr + ") -> " + rname + "\n\n")
    else:
        return ("// !caps: !ffi\n// extern-c: " + xar_sanitize_comment(aname, None) + " -> \"" + csan + "\"(" + pstr + ") -> " + rname + "\n\n")

# Render `(export-c "c_sym" alien-fn ((p t) ...) -> ret)` across Py, JS, TS, Rust, Go, and Erlang.
def xar_render_export_c(f, env, lang) -> str:
    kw = xar_env_kw(env)
    csym = (str(head(tail(f))) if pairp(tail(f)) else "export_fn")
    afn = (str(nth(2, f)) if (pairp(tail(f)) and pairp(tail(tail(f)))) else csym)
    ps = (nth(3, f) if (xar_proper_list_len(f) >= 4) else None)
    rtail = (tail(tail(tail(tail(f)))) if (xar_proper_list_len(f) >= 5) else None)
    rname = xar_ffi_ret_name(rtail)
    pstr = xar_ffi_fmt_params_loop(ps, lang, kw, None)
    csan = xar_sanitize_comment(csym, None)
    asan = xar_sanitize_comment(afn, None)
    if al_equal(lang, "rust"):
        fn_san = xar_sanitize_ident(afn, "rust", kw)
        args_s = xar_ffi_arg_names_loop(ps, "rust", kw, None)
        is_void = al_equal(rname, "void")
        ret_s = ("" if al_truthy(is_void) else (" -> " + xar_ffi_rust_ty(rname)))
        call_s = (fn_san + "(" + args_s + ")" + (";" if al_truthy(is_void) else ""))
        return ("#[no_mangle]\npub extern \"C\" fn " + csym + "(" + pstr + ")" + ret_s + " {\n    " + call_s + "\n}\n\n")
    elif al_equal(lang, "py"):
        return ("# export-c: \"" + csan + "\" -> " + asan + "(" + pstr + ") -> " + rname + "\n\n")
    elif al_equal(lang, "erl"):
        return ("% export-c: \"" + csan + "\" -> " + asan + "(" + pstr + ") -> " + rname + "\n\n")
    else:
        return ("// export-c: \"" + csan + "\" -> " + asan + "(" + pstr + ") -> " + rname + "\n\n")

# Return true when a top-level or module form renders as a declaration item rather than a bare statement.
def xar_top_decl_form_p(f):
    if (pairp(f) and symbolp(head(f))):
        hn = str(head(f))
        flen = xar_proper_list_len(f)
        return al_or(
            (
                (xar_fn_hdr_p(head(tail(f))) if (flen >= 3) else None)
                if (al_equal(hn, "defun") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "def") or
                    al_equal(hn, "def-"))
                else None
            ),
            lambda: (
                True
                if (al_equal(hn, "defmacro") and (flen >= 3) and symbolp(head(tail(f))))
                else al_or(
                    (
                        (
                            al_bool((flen >= 2)) and
                            (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))
                        )
                        if al_truthy(xar_str_eq2(hn, "defstruct", "struct"))
                        else None
                    ),
                    lambda: (
                        True
                        if (al_equal(hn, "data") and
                            (flen >= 2) and
                            (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f)))))))
                        else (
                            True
                            if (al_equal(hn, "type") and
                                (flen >= 3) and
                                (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f)))))))
                            else (
                                True
                                if al_equal(hn, "export")
                                else (
                                    True
                                    if al_equal(hn, "import")
                                    else (
                                        True
                                        if al_equal(hn, "extern-c")
                                        else (
                                            True
                                            if al_equal(hn, "export-c")
                                            else (
                                                True
                                                if (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f))))
                                                else al_or(xar_trait_form_p(f), lambda: xar_impl_form_p(f))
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
    else:
        return None

# Dispatch a single top-level or module-level form
# (`def`/`defmacro`/`struct`/`data`/`export`/`import`/`module`/statement) to its renderer.
def xar_render_top_form_env(f, env, stbl, lang, annotate, docmap, doc_pfx, idx):
    if (pairp(f) and symbolp(head(f))):
        hn = str(head(f))
        flen = xar_proper_list_len(f)
        if ((al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "def") or
                al_equal(hn, "def-")) and
            (flen >= 3) and
            al_truthy(xar_fn_hdr_p(head(tail(f))))):
            return xar_render_defun_env(f, xar_str_eq2(hn, "defun-local", "def-"), env, stbl, lang)
        elif (al_equal(hn, "defmacro") and (flen >= 3) and symbolp(head(tail(f)))):
            return xar_render_defun_env_ex(f, None, True, env, stbl, lang)
        elif (al_truthy(xar_str_eq2(hn, "defstruct", "struct")) and
            (flen >= 2) and
            (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_render_defstruct_env(f, env, stbl, lang)
        elif (al_equal(hn, "data") and
            (flen >= 2) and
            (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_render_data_env(f, env, stbl, lang)
        elif (al_equal(hn, "type") and
            (flen >= 3) and
            (symbolp(head(tail(f))) or (pairp(head(tail(f))) and symbolp(head(head(tail(f))))))):
            return xar_render_type_alias_env(f, env, stbl, lang)
        elif al_equal(hn, "export"):
            return xar_render_export(tail(f), lang)
        elif al_equal(hn, "extern-c"):
            return xar_render_extern_c(f, env, lang)
        elif al_equal(hn, "export-c"):
            return xar_render_export_c(f, env, lang)
        elif al_equal(hn, "import"):
            if (al_equal(lang, "ts") and
                (not (xar_env_curmod(env) is None)) and
                al_truthy(xar_ts_ext_import_p(f, stbl))):
                return ""
            else:
                return xar_render_import_in(tail(f), lang, stbl)
        elif (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
            cpfx = (("m:" + str(idx) + ":") if al_equal(doc_pfx, "t:") else "")
            return xar_render_module_env(f, env, stbl, lang, annotate, docmap, cpfx)
        elif al_truthy(xar_trait_form_p(f)):
            return xar_render_trait_env(f, env, stbl, lang)
        elif al_truthy(xar_impl_form_p(f)):
            return xar_render_impl_env(f, env, stbl, lang)
        elif al_equal(lang, "rust"):
            return ("pub fn al_toplevel() {\n" + xar_render_stmts([f], "void", 1, env, stbl, "rust", None) + "}\n\n")
        elif (al_truthy(xar_str_eq2(lang, "js", "ts")) and al_truthy(xar_stmt_needs_block_p(f, None))):
            return ("{\n" + xar_render_stmts([f], "void", 1, env, stbl, lang, None) + "}\n\n")
        else:
            return (xar_render_stmts([f], "void", 0, env, stbl, lang, None) + "\n")
    elif al_equal(lang, "rust"):
        return ("pub fn al_toplevel() {\n" + xar_render_stmts([f], "void", 1, env, stbl, "rust", None) + "}\n\n")
    else:
        return (xar_render_stmts([f], "void", 0, env, stbl, lang, None) + "\n")

# Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
# TypeScript ES import hoisting/deduplication, Rust top-level statement wrapping, and `--annotate`.
def xar_render_top_loop_env_full(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, seen, rust_tops, acc):
    if (forms is None):
        if (rust_tops is None):
            return bytes_concat(reverse(acc))
        else:
            tl_nm, _e = xar_env_alloc(sym("al_toplevel"), env, "rust", True)
            tl_fn = ("pub fn " + tl_nm + "() {\n" + bytes_concat(reverse(rust_tops)) + "}\n\n")
            return bytes_concat(reverse(cons(tl_fn, acc)))
    else:
        f = head(forms)
        is_imp = (pairp(f) and (symbolp(head(f)) and al_equal(str(head(f)), "import")))
        is_top_ts = (al_equal(lang, "ts") and al_bool((xar_env_curmod(env) is None)))
        is_top_ts_mod = (
            (
                pairp(f) and
                (
                    symbolp(head(f)) and
                    (
                        al_equal(str(head(f)), "module") and
                        (al_bool((xar_proper_list_len(f) >= 2)) and symbolp(head(tail(f))))
                    )
                )
            )
            if al_truthy(is_top_ts)
            else None
        )
        env2 = (xar_env_apply_import(env, f, stbl, lang) if al_truthy(is_imp) else env)
        if (al_equal(lang, "rust") and (not al_truthy(xar_top_decl_form_p(f)))):
            ann = (("    " + xar_annotate_line(f, "rust")) if al_truthy(annotate) else "")
            st0 = (
                ("    {\n" + xar_render_stmts([f], "void", 2, env, stbl, "rust", None) + "    }\n")
                if al_truthy(xar_stmt_needs_block_p(f, None))
                else xar_render_stmts([f], "void", 1, env, stbl, "rust", None)
            )
            return xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, cons((ann + st0), rust_tops), acc)
        elif (al_truthy(is_top_ts) and al_truthy(is_imp) and al_truthy(xar_ts_ext_import_p(f, stbl))):
            code, seen2 = xar_ts_render_ext_import_seen(tail(f), stbl, seen)
            if al_num_eq(al_len(code), 0):
                return xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, rust_tops, acc)
            else:
                ann = (xar_annotate_line(f, lang) if al_truthy(annotate) else "")
                doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang)
                return xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, rust_tops, cons(code, cons(doc, cons(ann, acc))))
        else:
            code = xar_render_top_form_env(f, env, stbl, lang, annotate, docmap, doc_pfx, idx)
            if (al_truthy(is_imp) and al_num_eq(al_len(code), 0)):
                return xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, rust_tops, acc)
            elif al_truthy(is_top_ts_mod):
                hoisted, seen2 = xar_ts_hoist_mod_imports(tail(tail(f)), stbl, annotate, seen, None)
                ann = (xar_annotate_line(f, lang) if al_truthy(annotate) else "")
                doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang)
                return xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen2, rust_tops, cons(code, cons(doc, cons(ann, (acc if al_num_eq(al_len(hoisted), 0) else cons(hoisted, acc))))))
            else:
                ann = (xar_annotate_line(f, lang) if al_truthy(annotate) else "")
                doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, lang)
                return xar_render_top_loop_env_full(tail(forms), stbl, lang, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), seen, rust_tops, cons(code, cons(doc, cons(ann, acc))))

# Render a sequence of top-level or module forms while threading `(import ...)` scope updates,
# TypeScript ES import hoisting/deduplication, and optional `--annotate` comments.
def xar_render_top_loop_env_seen(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, seen, acc):
    return xar_render_top_loop_env_full(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, seen, None, acc)

# Render a sequence of top-level forms while threading `(import ...)` scope updates and optional
# `--annotate` comments.
def xar_render_top_loop_env(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, acc):
    return xar_render_top_loop_env_seen(forms, stbl, lang, annotate, env, docmap, doc_pfx, idx, {}, acc)

