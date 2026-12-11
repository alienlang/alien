# [Alien pure view (python) | 30 fns, 0 structs | 0 effectful]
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
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True when `f` is a well-formed `(newtype Hdr Base [field])` declaration.
def xar_t21a_newtype_form_p(f) -> bool:
    return (
        (
            (
                (xar_core_m_type_hdr_p(head(tail(f))) if (xar_proper_list_len(f) >= 3) else None)
                if al_equal(str(head(f)), "newtype")
                else None
            )
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`).
def xar_t21a_field_name(f) -> str:
    if ((xar_proper_list_len(f) >= 4) and symbolp(nth(3, f)) and (not (nth(3, f) is None))):
        return string_downcase(str(nth(3, f)))
    else:
        return "val"

# Unwrap a refinement `(Base x pred ...)` and detect `!`-prefixed affine bases, returning `(values base-clean is-affine)`.
def xar_t21a_unwrap_base(base, stbl, mod_ctx):
    b1 = (xar_t12_refine_base(base) if al_truthy(xar_t12_refine_p(base, stbl, mod_ctx)) else base)
    is_aff = ((lambda s: (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(b1)) if (symbolp(b1) and (not (b1 is None))) else ((lambda s: (al_bool((al_len(s) > 1)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(head(b1))) if (pairp(b1) and symbolp(head(b1)) and (not (head(b1) is None))) else None))
    return (b1, is_aff)

# Prescan a `(newtype Hdr Base [field])` declaration into `stbl` with its type header and generated helper keys.
def xar_t21a_prescan_newtype(f, stbl, cases, mod_pfx):
    _nsym, nraw, tps = xar_split_type_hdr(head(tail(f)))
    nlow = string_downcase(nraw)
    pbase = xar_pascal_base_for(nraw, cases)
    field = xar_t21a_field_name(f)
    base = nth(2, f)
    key = (nlow if (mod_pfx is None) else (mod_pfx + "/" + nlow))
    mk_key = (("make-" + nlow) if (mod_pfx is None) else (mod_pfx + "/make-" + nlow))
    acc_key = (key + "-" + field)
    upd_key = (key + "-with-" + field)
    pred_key = (key + "-p")
    rec = [nraw, tps, base, field]
    st00 = map_put(map_put(map_put(map_put(stbl, "__has_newtype", True), ("__type_" + key), True), ("__is_newtype_" + key), rec), ("__pascal_" + key), pbase)
    st0 = map_put(map_put(map_put(map_put(map_put(st00, (("__top_type_" if (mod_pfx is None) else "__mod_type_") + key), True), ("__nt_make_" + mk_key), key), ("__nt_acc_" + acc_key), key), ("__nt_with_" + upd_key), key), ("__nt_pred_" + pred_key), key)
    st1 = (
        st0
        if (tps is None)
        else xar_add_tparams_map(tps, map_put(st0, ("__type_tparams_" + key), tps))
    )
    st2 = xar_mod_put_def(
        xar_mod_put_def(
            xar_mod_put_def(
                xar_mod_put_def(xar_mod_put_def(st1, mod_pfx, nlow), mod_pfx, ("make-" + nlow)),
                mod_pfx,
                (nlow + "-p")
            ),
            mod_pfx,
            (nlow + "-" + field)
        ),
        mod_pfx,
        (nlow + "-with-" + field)
    )
    return st2

# Register newtype helper names in the compact-mode top-level shadow set so they are never renamed.
def xar_t21a_compact_add_topfns(f, acc):
    _nsym, nraw, _tps = xar_split_type_hdr(head(tail(f)))
    if al_num_eq(al_len(nraw), 0):
        return acc
    else:
        sn = string_downcase(nraw)
        fn = xar_t21a_field_name(f)
        return map_put(map_put(map_put(map_put(acc, ("make-" + sn), True), (sn + "-p"), True), (sn + "-" + fn), True), (sn + "-with-" + fn), True)

# Look up canonical key `k` across `__nt_make_`, `__nt_acc_`, `__nt_with_`, `__nt_pred_` in `stbl`.
# local
def xar_t21a_lookup_helper_key(k: str, stbl):
    if (("__nt_make_" + k) in stbl):
        nk = stbl.get(("__nt_make_" + k))
        return [sym("make"), nk, stbl.get(("__is_newtype_" + nk))]
    elif (("__nt_acc_" + k) in stbl):
        nk = stbl.get(("__nt_acc_" + k))
        return [sym("acc"), nk, stbl.get(("__is_newtype_" + nk))]
    elif (("__nt_with_" + k) in stbl):
        nk = stbl.get(("__nt_with_" + k))
        return [sym("with"), nk, stbl.get(("__is_newtype_" + nk))]
    elif (("__nt_pred_" + k) in stbl):
        nk = stbl.get(("__nt_pred_" + k))
        return [sym("pred"), nk, stbl.get(("__is_newtype_" + nk))]
    else:
        return None

# Resolve a call head `hn` (qualified, module-local, unqualified import, or top-level) to `#(kind nt-key nt-rec)` or nil.
def xar_t21a_resolve_call(hn: str, env, stbl):
    if ((stbl is None) or (not ("__has_newtype" in stbl)) or (not stringp(hn))):
        return None
    else:
        n = al_len(hn)
        sl = (
            -1
            if (al_equal(hn, "/") or al_equal(hn, "fx/") or al_equal(hn, "f64/"))
            else xar_last_slash_loop(hn, 0, n, -1)
        )
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(hn, 0, sl))
            meml = string_downcase(al_sub(hn, al_wrap((sl + 1)), n))
            al = (None if (env is None) else xar_env_aliases(env))
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            return xar_t21a_lookup_helper_key((tm + "/" + meml), stbl)
        else:
            low = string_downcase(hn)
            cm = (None if (env is None) else xar_env_curmod(env))
            h1 = (None if (cm is None) else xar_t21a_lookup_helper_key((cm + "/" + low), stbl))
            if (not (h1 is None)):
                return h1
            else:
                uq = (None if (env is None) else xar_env_unqual(env))
                tm = (None if (uq is None) else uq.get(low))
                h2 = (None if (tm is None) else xar_t21a_lookup_helper_key((tm + "/" + low), stbl))
                if (not (h2 is None)):
                    return h2
                else:
                    return xar_t21a_lookup_helper_key(low, stbl)

# True when `hn` is an unshadowed call to a declared newtype helper (`make-<n>`, `<n>-<f>`, `<n>-with-<f>`, `<n>-p`).
def xar_t21a_call_p(hn: str, env, stbl) -> bool:
    return (
        al_bool((not (stbl is None))) and
        (
            al_bool(("__has_newtype" in stbl)) and
            (
                al_bool((xar_env_rmap(env).get(hn) is None)) and
                al_bool((not (xar_t21a_resolve_call(hn, env, stbl) is None)))
            )
        )
    )

# True when `hn` is an unshadowed Erlang call to a declared newtype helper.
def xar_t21a_erl_call_p(hn: str, env, stbl) -> bool:
    return (
        al_bool((not (stbl is None))) and
        (
            al_bool(("__has_newtype" in stbl)) and
            (
                al_bool((xar_erl_env_rmap(env).get(hn) is None)) and
                al_bool((not (xar_t21a_resolve_erl_call(hn, env, stbl) is None)))
            )
        )
    )

# Resolve an Erlang call head `hn` against Erlang's `env` aliases/curmod/unqual to `#(kind nt-key nt-rec)` or nil.
def xar_t21a_resolve_erl_call(hn: str, env, stbl):
    if ((stbl is None) or (not ("__has_newtype" in stbl)) or (not stringp(hn))):
        return None
    else:
        n = al_len(hn)
        sl = (
            -1
            if (al_equal(hn, "/") or al_equal(hn, "fx/") or al_equal(hn, "f64/"))
            else xar_last_slash_loop(hn, 0, n, -1)
        )
        if ((sl > 0) and (al_wrap((sl + 1)) < n)):
            pfx = string_downcase(al_sub(hn, 0, sl))
            meml = string_downcase(al_sub(hn, al_wrap((sl + 1)), n))
            al = xar_erl_env_aliases(env)
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            return xar_t21a_lookup_helper_key((tm + "/" + meml), stbl)
        else:
            low = string_downcase(hn)
            cm = xar_erl_env_curmod(env)
            h1 = (None if (cm is None) else xar_t21a_lookup_helper_key((cm + "/" + low), stbl))
            if (not (h1 is None)):
                return h1
            else:
                uq = xar_erl_env_unqual(env)
                tm = (None if (uq is None) else uq.get(low))
                h2 = (None if (tm is None) else xar_t21a_lookup_helper_key((tm + "/" + low), stbl))
                if (not (h2 is None)):
                    return h2
                else:
                    return xar_t21a_lookup_helper_key(low, stbl)

# Classify a clean newtype base type into `'int`, `'bool`, `'float`, `'str`, `'fn`, `'tparam`, or `'heap`.
# local
def xar_t21a_base_kind(base, tpset, stbl, depth: int) -> str:
    if (depth > 16):
        return sym("heap")
    elif (symbolp(base) and (not (base is None))):
        raw = string_downcase(str(base))
        s = (al_sub(raw, 1, al_len(raw)) if ((al_len(raw) > 1) and al_num_eq(al_at(raw, 0), 33)) else raw)
        if ((not (tpset is None)) and (s in tpset)):
            return sym("tparam")
        elif (al_equal(s, "i64") or al_equal(s, "int") or al_equal(s, "fixnum")):
            return sym("int")
        elif (al_equal(s, "bool") or al_equal(s, "boolean")):
            return sym("bool")
        elif (al_equal(s, "f64") or
            al_equal(s, "float") or
            al_equal(s, "f32") or
            al_equal(s, "num") or
            al_equal(s, "number")):
            return sym("float")
        elif (al_equal(s, "str") or al_equal(s, "string") or al_equal(s, "sym") or al_equal(s, "symbol")):
            return sym("str")
        elif ((not (stbl is None)) and (("__is_newtype_" + s) in stbl)):
            nr = stbl.get(("__is_newtype_" + s))
            return xar_t21a_base_kind(al_at(nr, 2), {}, stbl, al_wrap((depth + 1)))
        elif ((not (stbl is None)) and (("__type_target_" + s) in stbl)):
            return xar_t21a_base_kind(stbl.get(("__type_target_" + s)), {}, stbl, al_wrap((depth + 1)))
        else:
            return sym("heap")
    elif (pairp(base) and symbolp(head(base)) and (not (head(base) is None))):
        raw = string_downcase(str(head(base)))
        s = (al_sub(raw, 1, al_len(raw)) if ((al_len(raw) > 1) and al_num_eq(al_at(raw, 0), 33)) else raw)
        if (al_equal(s, "fn") or al_equal(s, "function")):
            return sym("fn")
        elif ((not (stbl is None)) and (("__is_newtype_" + s) in stbl)):
            nr = stbl.get(("__is_newtype_" + s))
            return xar_t21a_base_kind(al_at(nr, 2), {}, stbl, al_wrap((depth + 1)))
        else:
            return sym("heap")
    else:
        return sym("heap")

# True when `tvlow` occurs as a free type symbol inside `expr`.
# local
def xar_t21a_sym_occurs_p(tvlow: str, expr) -> bool:
    if (symbolp(expr) and (not (expr is None))):
        return al_equal(string_downcase(str(expr)), tvlow)
    elif pairp(expr):
        return al_or(
            xar_t21a_sym_occurs_p(tvlow, head(expr)),
            lambda: xar_t21a_sym_occurs_p(tvlow, tail(expr))
        )
    else:
        return None

# Return the rendered PascalCase type vars of `tparams` that do not appear in `base` (Rust PhantomData slots).
# local
def xar_t21a_phantom_tvars(vtps, tvars, base, acc):
    if ((vtps is None) or (tvars is None)):
        return reverse(acc)
    else:
        return xar_t21a_phantom_tvars(tail(vtps), tail(tvars), base, (
            acc
            if al_truthy(xar_t21a_sym_occurs_p(string_downcase(head(vtps)), base))
            else cons(head(tvars), acc)
        ))

# Build the Rust `#[derive(...)]` attribute line gated by Section 8.2 rules for `base-clean` and `is-affine`.
# local
def xar_t21a_rust_derive_line(base_clean, is_affine: bool, tpset, stbl) -> str:
    bk = xar_t21a_base_kind(base_clean, tpset, stbl, 0)
    if al_eq(bk, sym("fn")):
        return ""
    elif al_truthy(is_affine):
        return "#[derive(Debug)]\n"
    elif (al_eq(bk, sym("int")) or al_eq(bk, sym("bool"))):
        return "#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]\n"
    elif al_eq(bk, sym("float")):
        return "#[derive(Clone, Copy, Debug, PartialEq)]\n"
    elif al_eq(bk, sym("str")):
        return "#[derive(Clone, Debug, PartialEq, Eq, Hash)]\n"
    else:
        return "#[derive(Clone, Debug, PartialEq)]\n"

# Format a Rust `PhantomData<...>` tuple field suffix for unused generic type parameters, or `""` when none.
# local
def xar_t21a_rust_phantom_field(ptvs) -> str:
    if (ptvs is None):
        return ""
    elif (tail(ptvs) is None):
        return (", pub std::marker::PhantomData<" + head(ptvs) + ">")
    else:
        return (", pub std::marker::PhantomData<(" + string_join(ptvs, ", ") + ")>")

# True when a declared newtype has any phantom value type parameters (for Rust constructor calls).
# local
def xar_t21a_has_phantom_p(nt_rec, stbl, mod_ctx) -> bool:
    vtps = xar_value_tparams(al_at(nt_rec, 1))
    if (vtps is None):
        return None
    else:
        bclean, _aff = xar_t21a_unwrap_base(al_at(nt_rec, 2), stbl, mod_ctx)
        return al_bool((not (xar_t21a_phantom_tvars(vtps, vtps, bclean, None) is None)))

# Render `(newtype Hdr Base [field])` in Python, JavaScript, TypeScript, or Rust.
def xar_t21a_render_pjtr_decl(form, env, stbl, lang) -> str:
    _nsym, nraw, tparams = xar_split_type_hdr(head(tail(form)))
    bclean, is_aff = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env))
    kw = xar_env_kw(env)
    cname = xar_lookup_pascal_in(nraw, env, stbl, kw, lang)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(stbl, tpset, tparams), lang)
    rhs0 = xar_render_type_in(bclean, lang, kw, env, stbl_tp)
    tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    if al_equal(lang, "py"):
        py_rhs = ("Any" if al_eq(xar_t21a_base_kind(bclean, tpset, stbl, 0), sym("tparam")) else rhs0)
        return (cname + " = NewType(\"" + cname + "\", " + py_rhs + ")\n\n")
    elif al_equal(lang, "js"):
        tmpl = ("" if (tvars is None) else ("@template " + string_join(tvars, ", ") + " "))
        return ("/** " + tmpl + "@typedef {" + xar_sanitize_comment(rhs0, True) + "} " + xar_sanitize_comment(cname, True) + " */\n\n")
    elif al_equal(lang, "ts"):
        return ("export type " + cname + tgen + " = " + rhs0 + " & { readonly __brand: \"" + cname + "\" };\n\n")
    else:
        drv = xar_t21a_rust_derive_line(bclean, is_aff, tpset, stbl)
        ptvs = xar_t21a_phantom_tvars(xar_value_tparams(tparams), tvars, bclean, None)
        ph = xar_t21a_rust_phantom_field(ptvs)
        return ("#[repr(transparent)]\n" + drv + "pub struct " + cname + tgen + "(pub " + rhs0 + ph + ");\n\n")

# Render `(newtype Hdr Base [field])` in Go (`type UserId int64`, or generic `type Tagged[A any] struct{ Val A }` + constructor).
def xar_t21a_render_go_decl(form, env, stbl) -> str:
    _nsym, nraw, tparams = xar_split_type_hdr(head(tail(form)))
    bclean, _aff = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env))
    kw = xar_env_kw(env)
    cname = xar_go_lookup_pascal(nraw, env, stbl, kw)
    fraw = xar_t21a_field_name(form)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams)
    rhs = xar_strip_blk_cmts(xar_go_render_type_tp(bclean, kw, env, stbl_tp, tpset))
    if (tvars is None):
        return ("type " + cname + " " + rhs + "\n\n")
    else:
        fnm = xar_pascal_ident(fraw, kw)
        tdecl = ("[" + string_join(xar_map_list(tvars, (lambda tv: (tv + " any"))), ", ") + "]")
        targs = ("[" + string_join(tvars, ", ") + "]")
        mk_name = xar_go_sanitize_ident(("make-" + nraw), kw)
        return ("type " + cname + tdecl + " struct{ " + fnm + " " + rhs + " }\n\n" + "func " + mk_name + tdecl + "(v " + rhs + ") " + cname + targs + " {\n" + "\treturn " + cname + targs + "{" + fnm + ": v}\n}\n\n")

# Render `(newtype Hdr Base [field])` in C++20 (`struct UserId { int64_t val; bool operator==(...) const = default; };`).
def xar_t21a_render_cpp_decl(form, env, stbl) -> str:
    _nsym, nraw, tparams = xar_split_type_hdr(head(tail(form)))
    bclean, _aff = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env))
    kw = xar_env_kw(env)
    cm = xar_env_curmod(env)
    cname = xar_cpp_decl_pascal(nraw, cm, stbl, kw)
    fraw = xar_t21a_field_name(form)
    fnm = xar_cpp_sanitize_ident(fraw, kw)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams)
    rhs = xar_strip_blk_cmts(xar_cpp_render_type_tp(bclean, kw, env, stbl_tp, tpset))
    tdecl = (
        ""
        if (tvars is None)
        else ("template <" + string_join(xar_map_list(tvars, (lambda tv: ("typename " + tv))), ", ") + ">\n")
    )
    eq_op = (
        ""
        if al_eq(xar_t21a_base_kind(bclean, tpset, stbl, 0), sym("fn"))
        else (" bool operator==(const " + cname + "&) const = default;")
    )
    return (tdecl + "struct " + cname + " { " + rhs + " " + fnm + ";" + eq_op + " };\n\n")

# Render `(newtype Hdr Base [field])` in Swift (`struct UserId: Hashable { var val: Int64 }`, `Equatable` for floats).
def xar_t21a_render_sw_decl(form, lvl: int, env, stbl) -> str:
    _nsym, nraw, tparams = xar_split_type_hdr(head(tail(form)))
    bclean, _aff = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env))
    kw = xar_env_kw(env)
    pad = xar_sw_indent(lvl)
    cname = xar_sw_lookup_pascal(nraw, env, stbl, kw)
    fraw = xar_t21a_field_name(form)
    fnm = xar_sw_sanitize_ident(fraw, kw)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams)
    rhs = xar_strip_blk_cmts(xar_sw_render_type_tp(bclean, kw, env, stbl_tp, tpset))
    tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    bk = xar_t21a_base_kind(bclean, tpset, stbl, 0)
    proto = ("" if (al_eq(bk, sym("fn")) or al_eq(bk, sym("tparam"))) else (": Equatable" if al_eq(bk, sym("float")) else ": Hashable"))
    return (pad + "struct " + cname + tgen + proto + " { var " + fnm + ": " + rhs + " }\n\n")

# Format a Kotlin newtype property name, backtick-quoting `val` (and other Kotlin keywords) per Section 8.2.
# local
def xar_t21a_kt_field_ident(fraw: str, kw) -> str:
    if (al_equal(fraw, "val") or (fraw in kw)):
        return ("`" + fraw + "`")
    else:
        return xar_kt_sanitize_ident(fraw, kw)

# Render `(newtype Hdr Base [field])` in Kotlin (`@JvmInline value class UserId(val \`val\`: Long)`).
def xar_t21a_render_kt_decl(form, lvl: int, env, stbl) -> str:
    _nsym, nraw, tparams = xar_split_type_hdr(head(tail(form)))
    bclean, _aff = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env))
    kw = xar_env_kw(env)
    pad = xar_kt_indent(lvl)
    cname = xar_kt_lookup_pascal(nraw, env, stbl, kw)
    fraw = xar_t21a_field_name(form)
    fnm = xar_t21a_kt_field_ident(fraw, kw)
    tvars, tpset = xar_disambig_tparams(tparams, kw, None)
    stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams)
    rhs = xar_strip_blk_cmts(xar_kt_render_type_tp(bclean, kw, env, stbl_tp, tpset))
    tgen = ("" if (tvars is None) else ("<" + string_join(tvars, ", ") + ">"))
    return (pad + "@JvmInline value class " + cname + tgen + "(val " + fnm + ": " + rhs + ")\n\n")

# Render `(newtype Hdr Base [field])` in Erlang (`-opaque userid() :: integer().`).
def xar_t21a_render_erl_decl(form, env, stbl, doc, annotate, pos_key) -> str:
    _nsym, nraw, tparams0 = xar_split_type_hdr(head(tail(form)))
    tparams, _evs = xar_partition_tparams(tparams0)
    bclean, _aff = xar_t21a_unwrap_base(nth(2, form), stbl, xar_env_to_mod_ctx(env))
    kw = xar_erl_env_kw(env)
    cm = xar_erl_env_curmod(env)
    tatom = xar_erl_flat_fn_name(nraw, cm, kw, stbl)
    tpset = (None if (tparams is None) else xar_tparam_strs_to_set(tparams, {}))
    stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams0)
    tvars = xar_erl_alias_tparams_vars(tparams, bclean, None)
    rhs = xar_erl_render_type(bclean, env, stbl_tp, tpset)
    ann = (xar_erl_annotate_line(form) if al_truthy(annotate) else "")
    spos = (None if (stbl is None) else stbl.get("__erl_safe_pos"))
    pfx = ("-opaque " if ((not (spos is None)) and (pos_key in spos)) else "%% -opaque ")
    return (ann + doc + pfx + tatom + "(" + string_join(tvars, ", ") + ") :: " + rhs + ".\n\n")

# Render a base representation predicate check in Python/JS/TS for `(<n>-p v)`.
# local
def xar_t21a_pjtr_pred(v: str, base_clean, tpset, stbl, lang: str) -> str:
    bk = xar_t21a_base_kind(base_clean, tpset, stbl, 0)
    if al_equal(lang, "py"):
        if al_eq(bk, sym("int")):
            return ("(isinstance(" + v + ", int) and not isinstance(" + v + ", bool))")
        elif al_eq(bk, sym("float")):
            return ("isinstance(" + v + ", float)")
        elif al_eq(bk, sym("bool")):
            return ("isinstance(" + v + ", bool)")
        elif al_eq(bk, sym("str")):
            return ("isinstance(" + v + ", str)")
        elif al_eq(bk, sym("tparam")):
            return "True"
        else:
            return "True"
    elif al_truthy(xar_str_eq2(lang, "js", "ts")):
        if al_eq(bk, sym("int")):
            return ("(typeof " + v + " === \"bigint\")")
        elif al_eq(bk, sym("float")):
            return ("(typeof " + v + " === \"number\")")
        elif al_eq(bk, sym("bool")):
            return ("(typeof " + v + " === \"boolean\")")
        elif al_eq(bk, sym("str")):
            return ("(typeof " + v + " === \"string\")")
        else:
            return "true"
    else:
        return "true"

# Render a newtype helper call (`make-<n>`, `<n>-<field>`, `<n>-with-<field>`, `<n>-p`) in Python, JS, TS, or Rust.
def xar_t21a_pjtr_call(hn: str, args, env, stbl, lang: str) -> str:
    hit = xar_t21a_resolve_call(hn, env, stbl)
    kind = al_at(hit, 0)
    nkey = al_at(hit, 1)
    rec = al_at(hit, 2)
    kw = xar_env_kw(env)
    cname = xar_lookup_pascal_in(nkey, env, stbl, kw, lang)
    tparams = al_at(rec, 1)
    tpset = xar_tparam_strs_to_set(xar_value_tparams(tparams), {})
    vals = xar_render_expr_list(args, env, stbl, lang, None)
    a0 = (head(vals) if pairp(vals) else "")
    a1 = (head(tail(vals)) if (pairp(vals) and pairp(tail(vals))) else a0)
    bclean, _aff = xar_t21a_unwrap_base(al_at(rec, 2), stbl, xar_env_to_mod_ctx(env))
    if (al_eq(kind, sym("make")) or al_eq(kind, sym("with"))):
        v = (a0 if al_eq(kind, sym("make")) else a1)
        if al_equal(lang, "py"):
            return (cname + "(" + v + ")")
        elif al_equal(lang, "js"):
            return v
        elif al_equal(lang, "ts"):
            vtps = xar_value_tparams(tparams)
            targs = (
                ""
                if (vtps is None)
                else ("<" + string_join(xar_map_list(vtps, (lambda _t: "any")), ", ") + ">")
            )
            return ("(" + v + " as " + cname + targs + ")")
        else:
            if al_truthy(xar_t21a_has_phantom_p(rec, stbl, xar_env_to_mod_ctx(env))):
                return (cname + "(" + v + ", std::marker::PhantomData)")
            else:
                return (cname + "(" + v + ")")
    elif al_eq(kind, sym("acc")):
        if (al_equal(lang, "py") or al_equal(lang, "js")):
            return a0
        elif al_equal(lang, "ts"):
            bstr = (
                "any"
                if al_eq(xar_t21a_base_kind(bclean, tpset, stbl, 0), sym("tparam"))
                else xar_render_type_in(bclean, "ts", kw, env, stbl)
            )
            return ("(" + a0 + " as " + bstr + ")")
        else:
            return (xar_wrap_recv(a0) + ".0")
    else:
        return xar_t21a_pjtr_pred(a0, bclean, tpset, stbl, lang)

# Render a newtype helper call in Go (`UserId(x)` / `int64(u)` for non-generic; `makeTagged(x)` / `u.Val` for generic).
def xar_t21a_go_call(hn: str, args, env, stbl) -> str:
    hit = xar_t21a_resolve_call(hn, env, stbl)
    kind = al_at(hit, 0)
    nkey = al_at(hit, 1)
    rec = al_at(hit, 2)
    kw = xar_env_kw(env)
    cname = xar_go_lookup_pascal(nkey, env, stbl, kw)
    vtps = xar_value_tparams(al_at(rec, 1))
    is_gen = al_bool((not (vtps is None)))
    fnm = xar_pascal_ident(al_at(rec, 3), kw)
    vals = xar_go_render_expr_list(args, env, stbl, None)
    a0 = (head(vals) if pairp(vals) else "")
    a1 = (head(tail(vals)) if (pairp(vals) and pairp(tail(vals))) else a0)
    bclean, _aff = xar_t21a_unwrap_base(al_at(rec, 2), stbl, xar_env_to_mod_ctx(env))
    if (al_eq(kind, sym("make")) or al_eq(kind, sym("with"))):
        raw_a = ((head(args) if pairp(args) else None) if al_eq(kind, sym("make")) else (head(tail(args)) if (pairp(args) and pairp(tail(args))) else None))
        v0 = (a0 if al_eq(kind, sym("make")) else a1)
        v = (("int64(" + v0 + ")") if (al_truthy(is_gen) and numberp(raw_a)) else v0)
        if al_truthy(is_gen):
            return (xar_go_sanitize_ident(("make-" + al_at(rec, 0)), kw) + "(" + v + ")")
        else:
            return (cname + "(" + v + ")")
    elif al_eq(kind, sym("acc")):
        if al_truthy(is_gen):
            return (xar_go_wrap_recv(a0) + "." + fnm)
        else:
            bstr = xar_strip_blk_cmts(xar_go_render_type(bclean, kw, env, stbl))
            return (bstr + "(" + a0 + ")")
    else:
        return "true"

# Render a newtype helper call in C++20 (`UserId{x}` / `u.val`).
def xar_t21a_cpp_call(hn: str, args, env, stbl) -> str:
    hit = xar_t21a_resolve_call(hn, env, stbl)
    kind = al_at(hit, 0)
    nkey = al_at(hit, 1)
    rec = al_at(hit, 2)
    kw = xar_env_kw(env)
    cname = xar_cpp_lookup_pascal(nkey, env, stbl, kw)
    fnm = xar_cpp_sanitize_ident(al_at(rec, 3), kw)
    vals = xar_cpp_render_expr_list(args, env, stbl, None)
    a0 = (head(vals) if pairp(vals) else "")
    a1 = (head(tail(vals)) if (pairp(vals) and pairp(tail(vals))) else a0)
    if (al_eq(kind, sym("make")) or al_eq(kind, sym("with"))):
        v = (a0 if al_eq(kind, sym("make")) else a1)
        has_ph = xar_t21a_has_phantom_p(rec, stbl, xar_env_to_mod_ctx(env))
        targs = (
            ("<" + string_join(xar_map_list(xar_value_tparams(al_at(rec, 1)), (lambda _t: "AlVal")), ", ") + ">")
            if al_truthy(has_ph)
            else ""
        )
        return (cname + targs + "{" + v + "}")
    elif al_eq(kind, sym("acc")):
        return (xar_cpp_wrap_recv(a0) + "." + fnm)
    else:
        return "true"

# Render a newtype helper call in Swift (`UserId(val: x)` / `u.val`).
def xar_t21a_sw_call(hn: str, args, env, stbl) -> str:
    hit = xar_t21a_resolve_call(hn, env, stbl)
    kind = al_at(hit, 0)
    nkey = al_at(hit, 1)
    rec = al_at(hit, 2)
    kw = xar_env_kw(env)
    cname = xar_sw_lookup_pascal(nkey, env, stbl, kw)
    fnm = xar_sw_sanitize_ident(al_at(rec, 3), kw)
    vals = xar_sw_render_expr_list(args, env, stbl, None)
    a0 = (head(vals) if pairp(vals) else "")
    a1 = (head(tail(vals)) if (pairp(vals) and pairp(tail(vals))) else a0)
    if (al_eq(kind, sym("make")) or al_eq(kind, sym("with"))):
        v = (a0 if al_eq(kind, sym("make")) else a1)
        return (cname + "(" + fnm + ": " + v + ")")
    elif al_eq(kind, sym("acc")):
        return (xar_sw_wrap_recv(a0) + "." + fnm)
    else:
        return "true"

# Render a newtype helper call in Kotlin (`UserId(x)` / ``u.`val` ``).
def xar_t21a_kt_call(hn: str, args, env, stbl) -> str:
    hit = xar_t21a_resolve_call(hn, env, stbl)
    kind = al_at(hit, 0)
    nkey = al_at(hit, 1)
    rec = al_at(hit, 2)
    kw = xar_env_kw(env)
    cname = xar_kt_lookup_pascal(nkey, env, stbl, kw)
    fnm = xar_t21a_kt_field_ident(al_at(rec, 3), kw)
    vals = xar_kt_render_expr_list(args, env, stbl, None)
    a0 = (head(vals) if pairp(vals) else "")
    a1 = (head(tail(vals)) if (pairp(vals) and pairp(tail(vals))) else a0)
    if (al_eq(kind, sym("make")) or al_eq(kind, sym("with"))):
        v = (a0 if al_eq(kind, sym("make")) else a1)
        return (cname + "(" + v + ")")
    elif al_eq(kind, sym("acc")):
        return (xar_kt_wrap_recv(a0) + "." + fnm)
    else:
        return "true"

# Render a newtype helper call in Erlang (`make`/`acc`/`with` erase to identity, `pred` to base guard).
def xar_t21a_erl_call(hn: str, args, env, stbl):
    hit = xar_t21a_resolve_erl_call(hn, env, stbl)
    kind = al_at(hit, 0)
    rec = al_at(hit, 2)
    tpset = xar_tparam_strs_to_set(xar_value_tparams(al_at(rec, 1)), {})
    avals, u1 = xar_erl_expr_list(args, env, stbl, None)
    a0 = (head(avals) if pairp(avals) else "nil")
    a1 = (head(tail(avals)) if (pairp(avals) and pairp(tail(avals))) else "nil")
    bclean, _aff = xar_t21a_unwrap_base(al_at(rec, 2), stbl, xar_env_to_mod_ctx(env))
    if (al_eq(kind, sym("make")) or al_eq(kind, sym("acc"))):
        return (a0, u1)
    elif al_eq(kind, sym("with")):
        return (a1, u1)
    else:
        bk = xar_t21a_base_kind(bclean, tpset, stbl, 0)
        return ((("is_integer(" + a0 + ")") if al_eq(bk, sym("int")) else (("is_float(" + a0 + ")") if al_eq(bk, sym("float")) else (("is_boolean(" + a0 + ")") if al_eq(bk, sym("bool")) else (("is_list(" + a0 + ")") if al_eq(bk, sym("str")) else "true")))), u1)

