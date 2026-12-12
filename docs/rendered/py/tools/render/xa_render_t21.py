# [Alien pure view (python) | 31 fns, 0 structs | 0 effectful]
from __future__ import annotations
from collections.abc import Mapping, Sequence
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

# True for any `&`-prefixed borrow head (built-in or user type), excluding `&rest` and `&open`.
def xar_t21_bor_head_p(s: str) -> bool:
    return (
        stringp(s) and
        (
            al_bool((al_len(s) > 1)) and
            (
                al_bool(al_num_eq(al_at(s, 0), 38)) and
                (al_bool((not al_equal(s, "&rest"))) and al_bool((not al_equal(s, "&open"))))
            )
        )
    )

# True when a raw Alien type expression is a read-only borrow type (`&i64-vec`, `(&vec T)`, `&Buf`, ...).
def xar_t21_bor_type_p(ty) -> bool:
    if (symbolp(ty) and (not (ty is None))):
        return xar_t21_bor_head_p(string_downcase(str(ty)))
    elif (pairp(ty) and symbolp(head(ty)) and (not (head(ty) is None))):
        return xar_t21_bor_head_p(string_downcase(str(head(ty))))
    else:
        return None

# Lowercased base head name of a borrow type with its leading `&` removed (`(&vec i64)` -> `"vec"`).
def xar_t21_bor_base_head(ty) -> str:
    s = string_downcase(str((head(ty) if pairp(ty) else ty)))
    if al_truthy(xar_t21_bor_head_p(s)):
        return al_sub(s, 1, al_len(s))
    else:
        return s

# Strip the leading `&` from a borrow type while preserving original symbol casing (`&Buf` -> `Buf`).
def xar_t21_bor_erase(ty):
    if (symbolp(ty) and (not (ty is None)) and al_truthy(xar_t21_bor_head_p(string_downcase(str(ty))))):
        s = str(ty)
        return string_to_symbol(al_sub(s, 1, al_len(s)))
    elif (pairp(ty) and
        symbolp(head(ty)) and
        (not (head(ty) is None)) and
        al_truthy(xar_t21_bor_head_p(string_downcase(str(head(ty)))))):
        s = str(head(ty))
        return cons(string_to_symbol(al_sub(s, 1, al_len(s))), tail(ty))
    else:
        return ty

# Wrap a Python borrowed sequence type with `Annotated[..., N]` when a vector length annotation is present.
# local
def xar_t21_py_sized(base: str, vlen: int, slen: str) -> str:
    if (al_len(slen) > 0):
        return xar_t12_sym_len_str(base, "", "", slen, "py", True)
    elif (vlen >= 0):
        return ("Annotated[" + base + ", " + str(vlen) + "]")
    else:
        return base

# Render a borrowed parameter type in Python (`Sequence[T]`, `Mapping[K, V]`, `Strbuf`, record/newtype).
# local
def xar_t21_bor_view_py(ety, head_2: str, kw, env, stbl) -> str:
    stbl_sub = xar_stbl_rust_dyn(stbl, "py")
    if al_equal(head_2, "vec"):
        if pairp(ety):
            args = xar_strip_eff_type_args(tail(ety), "vec", stbl, xar_env_to_mod_ctx(env))
            elem = (xar_render_type_in(head(args), "py", kw, env, stbl_sub) if pairp(args) else "Any")
            vlen = xar_vec_tail_len(args)
            slen = xar_t12_len_ident(xar_t12_vec_tail_len_sym(args, stbl, xar_eff_tpset(None, stbl)), kw)
            return xar_t21_py_sized(("Sequence[" + elem + "]"), vlen, slen)
        else:
            return "Sequence[Any]"
    elif al_equal(head_2, "map"):
        if pairp(ety):
            args = xar_strip_eff_type_args(tail(ety), "map", stbl, xar_env_to_mod_ctx(env))
            kt = (xar_render_type_in(head(args), "py", kw, env, stbl_sub) if pairp(args) else "Any")
            vt = (
                xar_render_type_in(head(tail(args)), "py", kw, env, stbl_sub)
                if (pairp(args) and pairp(tail(args)))
                else "Any"
            )
            return ("Mapping[" + kt + ", " + vt + "]")
        else:
            return "Mapping[Any, Any]"
    elif (al_equal(head_2, "i64-vec") or
        al_equal(head_2, "i32-vec") or
        al_equal(head_2, "u8-vec") or
        al_equal(head_2, "f64-vec") or
        al_equal(head_2, "f32-vec")):
        base = (
            "Sequence[float]"
            if (al_equal(head_2, "f64-vec") or al_equal(head_2, "f32-vec"))
            else "Sequence[int]"
        )
        args = (tail(ety) if pairp(ety) else None)
        vlen = (xar_prim_vec_len(args) if pairp(ety) else -1)
        slen = (
            xar_t12_len_ident(xar_t12_prim_vec_len_sym(args, stbl, xar_eff_tpset(None, stbl)), kw)
            if pairp(ety)
            else ""
        )
        return xar_t21_py_sized(base, vlen, slen)
    else:
        return xar_render_type_in(ety, "py", kw, env, stbl)

# Append an optional length comment to a TypeScript borrowed packed-vector view.
# local
def xar_t21_ts_sized(base: str, ety, kw, stbl) -> str:
    if (not pairp(ety)):
        return base
    else:
        args = tail(ety)
        vlen = xar_prim_vec_len(args)
        slen = xar_t12_len_ident(xar_t12_prim_vec_len_sym(args, stbl, xar_eff_tpset(None, stbl)), kw)
        if (al_len(slen) > 0):
            return xar_t12_sym_len_str(base, "", "", slen, "ts", True)
        elif (vlen >= 0):
            return (base + xar_len_cmt(vlen))
        else:
            return base

# Render a borrowed parameter type in TypeScript (`readonly T[]`, `ReadonlyMap<K, V>`, `Readonly<...>`).
# local
def xar_t21_bor_view_ts(ety, head_2: str, kw, env, stbl) -> str:
    if (al_equal(head_2, "vec") or al_equal(head_2, "map")):
        return xar_render_type_in(ety, "ts", kw, env, stbl)
    elif al_equal(head_2, "i64-vec"):
        return xar_t21_ts_sized("readonly bigint[]", ety, kw, stbl)
    elif al_equal(head_2, "u8-vec"):
        return xar_t21_ts_sized("Readonly<Uint8Array>", ety, kw, stbl)
    elif al_equal(head_2, "i32-vec"):
        return xar_t21_ts_sized("Readonly<Int32Array>", ety, kw, stbl)
    elif al_equal(head_2, "f64-vec"):
        return xar_t21_ts_sized("Readonly<Float64Array>", ety, kw, stbl)
    elif al_equal(head_2, "f32-vec"):
        return xar_t21_ts_sized("Readonly<Float32Array>", ety, kw, stbl)
    elif al_equal(head_2, "record"):
        r = xar_render_type_in(ety, "ts", kw, env, stbl)
        if ((al_len(r) >= 12) and al_equal(al_sub(r, 0, 12), "ReadonlyMap<")):
            return r
        else:
            return ("Readonly<" + r + ">")
    else:
        return ("Readonly<" + xar_render_type_in(ety, "ts", kw, env, stbl) + ">")

# Render a borrowed parameter type in Rust (`&[T]`, `&HashMap<K, V>`, `&HashMap<Val, Val>`, `&Strbuf`, `&Buf`).
# local
def xar_t21_bor_view_rust(ety, head_2: str, kw, env, stbl) -> str:
    stbl_sub = xar_stbl_rust_dyn(stbl, "rust")
    if al_equal(head_2, "vec"):
        if pairp(ety):
            args = xar_strip_eff_type_args(tail(ety), "vec", stbl, xar_env_to_mod_ctx(env))
            elem = (xar_render_type_in(head(args), "rust", kw, env, stbl_sub) if pairp(args) else "Val")
            return ("&[" + elem + "]")
        else:
            return "&[Val]"
    elif al_equal(head_2, "i64-vec"):
        return "&[i64]"
    elif al_equal(head_2, "u8-vec"):
        return "&[u8]"
    elif al_equal(head_2, "i32-vec"):
        return "&[i32]"
    elif al_equal(head_2, "f64-vec"):
        return "&[f64]"
    elif al_equal(head_2, "f32-vec"):
        return "&[f32]"
    else:
        return ("&" + xar_render_type_in(ety, "rust", kw, env, stbl))

# Render a parameter type for shared targets (`py`, `js`, `ts`, `rust`), applying idiomatic borrow views for `&T`.
def xar_t21_bor_view(ty, lang: str, kw, env, stbl) -> str:
    if (not al_truthy(xar_t21_bor_type_p(ty))):
        return xar_render_type_in(ty, lang, kw, env, stbl)
    else:
        ety = xar_t21_bor_erase(ty)
        head_2 = xar_t21_bor_base_head(ty)
        if al_equal(lang, "py"):
            return xar_t21_bor_view_py(ety, head_2, kw, env, stbl)
        elif al_equal(lang, "ts"):
            return xar_t21_bor_view_ts(ety, head_2, kw, env, stbl)
        elif al_equal(lang, "rust"):
            return xar_t21_bor_view_rust(ety, head_2, kw, env, stbl)
        else:
            return xar_render_type_in(ety, lang, kw, env, stbl)

# Index of the first ` /* ` comment outside every `<...>` and `(...)` of rendered C++ type `b` (the trailing record
# or length note that must follow the `&`), or -1. Element comments such as `std::vector<AlMap /* record */>` stay put.
# local
def xar_t21_cpp_top_cmt(b: str, i: int, depth: int) -> int:
    if (al_wrap((i + 1)) >= al_len(b)):
        return -1
    elif (al_num_eq(al_at(b, i), 47) and al_num_eq(al_at(b, al_wrap((i + 1))), 42)):
        if al_num_eq(depth, 0):
            if ((i > 0) and al_num_eq(al_at(b, al_wrap((i - 1))), 32)):
                return al_wrap((i - 1))
            else:
                return i
        else:
            e = string_find(b, "*/", al_wrap((i + 2)))
            if (e < 0):
                return -1
            else:
                return xar_t21_cpp_top_cmt(b, al_wrap((e + 2)), depth)
    elif (al_num_eq(al_at(b, i), 60) or al_num_eq(al_at(b, i), 40)):
        return xar_t21_cpp_top_cmt(b, al_wrap((i + 1)), al_wrap((depth + 1)))
    elif ((al_num_eq(al_at(b, i), 62) and (not ((i > 0) and al_num_eq(al_at(b, al_wrap((i - 1))), 45)))) or
        al_num_eq(al_at(b, i), 41)):
        return xar_t21_cpp_top_cmt(b, al_wrap((i + 1)), al_wrap((depth - 1)))
    else:
        return xar_t21_cpp_top_cmt(b, al_wrap((i + 1)), depth)

# Render a borrowed C++20 parameter type as `const T&`, keeping a trailing top-level block comment outside `&`.
def xar_t21_bor_view_cpp(ty, kw, env, stbl) -> str:
    b = xar_cpp_render_type(xar_t21_bor_erase(ty), kw, env, stbl)
    cpos = xar_t21_cpp_top_cmt(b, 0, 0)
    if (cpos >= 0):
        return ("const " + al_sub(b, 0, cpos) + "&" + al_sub(b, cpos, al_len(b)))
    else:
        return ("const " + b + "&")

# Emit Python `from collections.abc import ...` line when rendered output uses `Sequence[` or `Mapping[`.
def xar_t21_py_bor_imports(body: str) -> str:
    has_seq = xar_str_contains_p(body, "Sequence[")
    has_map = xar_str_contains_p(body, "Mapping[")
    if (al_truthy(has_seq) and al_truthy(has_map)):
        return "from collections.abc import Mapping, Sequence\n"
    elif al_truthy(has_seq):
        return "from collections.abc import Sequence\n"
    elif al_truthy(has_map):
        return "from collections.abc import Mapping\n"
    else:
        return ""

# Collect `"name: &type"` labels for every borrowed parameter of a `def` parameter list.
# local
def xar_t21_bor_param_notes(params, pnames, acc):
    if ((not pairp(params)) or (not pairp(pnames))):
        return reverse(acc)
    elif (symbolp(head(params)) and al_equal(string_downcase(str(head(params))), "&rest")):
        return xar_t21_bor_param_notes(tail(params), pnames, acc)
    else:
        _sym, has_ty, ty, _hp, _pr = xar_split_typed_param(head(params))
        return xar_t21_bor_param_notes(tail(params), tail(pnames), (
            cons((head(pnames) + ": " + format_sexp(ty)), acc)
            if (al_truthy(has_ty) and al_truthy(xar_t21_bor_type_p(ty)))
            else acc
        ))

# Build one comment line naming borrowed parameters for Go (`// &borrow: ...`) or Erlang (`% &borrow: ...`), or `""`.
def xar_t21_bor_comment(params, pnames, pfx: str) -> str:
    notes = xar_t21_bor_param_notes(params, pnames, None)
    if (notes is None):
        return ""
    else:
        return (pfx + xar_sanitize_comment(string_join(notes, ", "), None) + "\n")

# Build the per-parameter boolean list indicating which parameter positions of a `def` are `&` borrows.
# local
def xar_t21_param_bor_flags(ps, acc):
    if (not pairp(ps)):
        return reverse(acc)
    elif (symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        return xar_t21_param_bor_flags(tail(ps), acc)
    else:
        _sym, has_ty, ty, _hp, _pr = xar_split_typed_param(head(ps))
        return xar_t21_param_bor_flags(tail(ps), cons((xar_t21_bor_type_p(ty) if al_truthy(has_ty) else None), acc))

# True when any entry in boolean list `xs` is non-nil.
# local
def xar_t21_any_true_p(xs) -> bool:
    if (xs is None):
        return None
    elif al_truthy(head(xs)):
        return True
    else:
        return xar_t21_any_true_p(tail(xs))

# Prescan all top-level and module definitions to record `__borfn_<key>` borrow-slot flags in `stbl`.
def xar_t21_prescan_borfns(forms, stbl, mod_pfx):
    if (not pairp(forms)):
        return stbl
    else:
        f = head(forms)
        rem = tail(forms)
        if (not (pairp(f) and symbolp(head(f)))):
            return xar_t21_prescan_borfns(rem, stbl, mod_pfx)
        else:
            hn = string_downcase(str(head(f)))
            flen = xar_proper_list_len(f)
            if (al_equal(hn, "module") and (flen >= 2) and symbolp(head(tail(f)))):
                return xar_t21_prescan_borfns(rem, xar_t21_prescan_borfns(tail(tail(f)), stbl, string_downcase(str(head(tail(f))))), mod_pfx)
            elif ((flen >= 3) and
                (al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                al_truthy(xar_fn_hdr_p(head(tail(f)))) and
                pairp(head(tail(tail(f))))):
                _fsym, fraw, _tps = xar_split_fn_hdr(head(tail(f)))
                flags = xar_t21_param_bor_flags(head(tail(tail(f))), None)
                low = string_downcase(fraw)
                key = (low if (mod_pfx is None) else (mod_pfx + "/" + low))
                return xar_t21_prescan_borfns(rem, (map_put(stbl, ("__borfn_" + key), flags) if al_truthy(xar_t21_any_true_p(flags)) else stbl), mod_pfx)
            else:
                return xar_t21_prescan_borfns(rem, stbl, mod_pfx)

# Resolve the `__borfn_<key>` borrow-slot list for callee `raw` in `env`/`stbl`, or `nil` if none or locally shadowed.
def xar_t21_rust_bor_slots(raw: str, env, stbl):
    if ((stbl is None) or
        (not stringp(raw)) or
        ((not (env is None)) and
            al_truthy((
                lambda u:
                    (al_bool((not (u is None))) and al_bool((("__xar_loc_" + raw) in u)))
            )(xar_env_used(env))))):
        return None
    else:
        low = string_downcase(raw)
        sl = xar_last_slash_loop(low, 0, al_len(low), -1)
        if (sl > 0):
            pfx = al_sub(low, 0, sl)
            mem = al_sub(low, al_wrap((sl + 1)), al_len(low))
            al = (None if (env is None) else xar_env_aliases(env))
            tm = (pfx if (al is None) else al_map_get_or(al, pfx, pfx))
            return al_or(stbl.get(("__borfn_" + tm + "/" + mem)), lambda: stbl.get(("__borfn_" + low)))
        else:
            cm = (None if (env is None) else xar_env_curmod(env))
            hcm = (None if (cm is None) else stbl.get(("__borfn_" + cm + "/" + low)))
            if (not (hcm is None)):
                return hcm
            else:
                uq = (None if (env is None) else xar_env_unqual(env))
                tm = (None if (uq is None) else uq.get(low))
                huq = (None if (tm is None) else stbl.get(("__borfn_" + tm + "/" + low)))
                if (not (huq is None)):
                    return huq
                else:
                    return stbl.get(("__borfn_" + low))

# Build the initial `__cur_bor_vars` map (`low-name -> base-head`) from a Rust function's parameters.
# local
def xar_t21_bor_vars_loop(ps, acc):
    if (not pairp(ps)):
        return acc
    elif (symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        return xar_t21_bor_vars_loop(tail(ps), acc)
    else:
        sym_2, has_ty, ty, _hp, _pr = xar_split_typed_param(head(ps))
        nm = string_downcase(str(sym_2))
        return xar_t21_bor_vars_loop(tail(ps), (
            map_put(acc, nm, xar_t21_bor_base_head(ty))
            if (al_truthy(has_ty) and al_truthy(xar_t21_bor_type_p(ty)))
            else acc
        ))

# Attach `__cur_bor_vars` to `stbl` for a Rust function body (clearing any enclosing borrow-var map).
def xar_t21_rust_bor_vars(params, stbl):
    bm = xar_t21_bor_vars_loop(params, {})
    return map_put(({} if (stbl is None) else stbl), "__cur_bor_vars", bm)

# Update `__cur_bor_vars` across a Rust `let` or `par-let` binding list (propagating borrow aliases, clearing shadows).
# local
def xar_t21_bor_let_loop(bnds, outer_bm, acc):
    if (not pairp(bnds)):
        return acc
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, _ht, _ty = xar_split_let_lhs(lhs)
        nm = string_downcase(str(sym_2))
        rtag = (outer_bm.get(string_downcase(str(rhs))) if (symbolp(rhs) and (not (rhs is None))) else None)
        return xar_t21_bor_let_loop(tail(bnds), outer_bm, (map_put(acc, nm, rtag) if stringp(rtag) else map_del(acc, nm)))

# Update `__cur_bor_vars` sequentially across a Rust `let*` binding list.
# local
def xar_t21_bor_letstar_loop(bnds, bm):
    if (not pairp(bnds)):
        return bm
    else:
        b = head(bnds)
        lhs = (head(b) if pairp(b) else b)
        rhs = (head(tail(b)) if (pairp(b) and pairp(tail(b))) else None)
        sym_2, _ht, _ty = xar_split_let_lhs(lhs)
        nm = string_downcase(str(sym_2))
        rtag = (bm.get(string_downcase(str(rhs))) if (symbolp(rhs) and (not (rhs is None))) else None)
        return xar_t21_bor_letstar_loop(tail(bnds), (map_put(bm, nm, rtag) if stringp(rtag) else map_del(bm, nm)))

# Propagate or shadow `__cur_bor_vars` in `stbl` for Rust `let` / `par-let` / `let*` scopes.
def xar_t21_rust_bor_let_vars(stbl, bnds, is_star: bool):
    if ((stbl is None) or (not ("__cur_bor_vars" in stbl))):
        return stbl
    else:
        bm = stbl.get("__cur_bor_vars")
        if ((bm is None) or al_num_eq(al_len(bm), 0)):
            return stbl
        else:
            return map_put(stbl, "__cur_bor_vars", (
                xar_t21_bor_letstar_loop(bnds, bm)
                if al_truthy(is_star)
                else xar_t21_bor_let_loop(bnds, bm, bm)
            ))

# Clear shadowed parameter names from `__cur_bor_vars` inside a Rust `lambda` or `mv-let`.
# local
def xar_t21_bor_del_params(ps, bm):
    if (not pairp(ps)):
        return bm
    elif (symbolp(head(ps)) and al_equal(string_downcase(str(head(ps))), "&rest")):
        return xar_t21_bor_del_params(tail(ps), bm)
    else:
        sym_2, _ht, _ty = xar_split_typed_item(head(ps))
        return xar_t21_bor_del_params(tail(ps), map_del(bm, string_downcase(str(sym_2))))

# Remove shadowed binder names from `__cur_bor_vars` in `stbl`.
def xar_t21_rust_bor_shadow(stbl, ps):
    if ((stbl is None) or (not ("__cur_bor_vars" in stbl))):
        return stbl
    else:
        bm = stbl.get("__cur_bor_vars")
        if ((bm is None) or al_num_eq(al_len(bm), 0)):
            return stbl
        else:
            return map_put(stbl, "__cur_bor_vars", xar_t21_bor_del_params(ps, bm))

# Collect binder variable symbols from a list of match sub-patterns.
# local
def xar_t21_pat_binders_list(ps, acc):
    if (not pairp(ps)):
        return acc
    else:
        return xar_t21_pat_binders_list(tail(ps), xar_t21_pat_binders(head(ps), acc))

# Collect binder variable symbols from `(record ...)` pattern fields (supporting `:k`, `(:k)`, `(:k pat)`, and `:opt`).
# local
def xar_t21_pat_rec_binders(fs, acc):
    if (not pairp(fs)):
        return acc
    else:
        f = head(fs)
        return xar_t21_pat_rec_binders(tail(fs), (acc if al_eq(f, sym("&open")) else (cons(string_to_symbol(al_sub(str(f), 1, al_len(str(f)))), acc) if (symbolp(f) and (al_len(str(f)) > 1) and al_num_eq(al_at(str(f), 0), 58)) else ((
            lambda n:
                (
                    lambda k:
                        (
                            lambda ks:
                                (
                                    lambda opt:
                                        (cons(string_to_symbol(al_sub(ks, 1, al_len(ks))), acc) if (al_num_eq(n, 1) and (al_len(ks) > 1) and al_num_eq(al_at(ks, 0), 58)) else (xar_t21_pat_binders(nth(2, f), acc) if (al_truthy(opt) and pairp(tail(tail(f)))) else (xar_t21_pat_binders(head(tail(f)), acc) if ((not al_truthy(opt)) and pairp(tail(f))) else acc)))
                                )((pairp(tail(f)) and al_eq(head(tail(f)), sym(":opt"))))
                        )((str(k) if symbolp(k) else ""))
                )(head(f))
        )(xar_proper_list_len(f)) if pairp(f) else acc))))

# Collect all binder variable symbols introduced by a `match`/`recv-match` pattern so shadowed Rust borrows are cleared.
def xar_t21_pat_binders(pat, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        s = str(pat)
        if (al_equal(s, "_") or
            al_equal(s, "else") or
            al_equal(s, "nil") or
            al_equal(s, "t") or
            ((al_len(s) > 0) and al_num_eq(al_at(s, 0), 58))):
            return acc
        else:
            return cons(pat, acc)
    elif (pairp(pat) and symbolp(head(pat))):
        hn = string_downcase(str(head(pat)))
        args = tail(pat)
        if (al_equal(hn, "quote") or al_equal(hn, "quasiquote")):
            return acc
        elif al_equal(hn, ":"):
            if pairp(args):
                return xar_t21_pat_binders(head(args), acc)
            else:
                return acc
        elif al_equal(hn, "record"):
            return xar_t21_pat_rec_binders(args, acc)
        else:
            return xar_t21_pat_binders_list(args, acc)
    elif pairp(pat):
        return xar_t21_pat_binders_list(pat, acc)
    else:
        return acc

# True when raw expression `arg` is a borrowed variable in the current Rust function (`__cur_bor_vars`).
def xar_t21_rust_is_bor_var_p(arg, stbl) -> bool:
    return (
        (
            (
                (
                    lambda bm:
                        (al_bool((not (bm is None))) and stringp(bm.get(string_downcase(str(arg)))))
                )(stbl.get("__cur_bor_vars"))
                if (not (stbl is None))
                else None
            )
            if (not (arg is None))
            else None
        )
        if symbolp(arg)
        else None
    )

# Wrap Rust call arguments in `&arg` for `&` borrow slots, leaving re-lent borrowed variables bare.
def xar_t21_rust_bor_call_args(raw_args, vals, slots, stbl, acc):
    if (vals is None):
        return reverse(acc)
    else:
        raw = (head(raw_args) if pairp(raw_args) else None)
        v = head(vals)
        is_bor = (head(slots) if pairp(slots) else None)
        nv = (
            ("&" + xar_wrap_recv(v))
            if (al_truthy(is_bor) and (not al_truthy(xar_t21_rust_is_bor_var_p(raw, stbl))))
            else v
        )
        return xar_t21_rust_bor_call_args((tail(raw_args) if pairp(raw_args) else None), tail(vals), (tail(slots) if pairp(slots) else None), stbl, cons(nv, acc))

