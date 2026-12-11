# [Alien pure view (python) | 236 fns, 0 structs | 1 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Construct a normalized extern-c declaration record: (extern-c alien-name c-sym params-typed ret-type).
def xa_ffi_mk_extern(alien_name, c_sym, params_typed, ret_type):
    return [sym("extern-c"), alien_name, c_sym, params_typed, ret_type]

# Construct a normalized export-c declaration record: (export-c c-sym alien-fn params-typed ret-type [on-error]).
def xa_ffi_mk_export(c_sym, alien_fn, params_typed, ret_type):
    return [sym("export-c"), c_sym, alien_fn, params_typed, ret_type]

# Construct a normalized export-c declaration record with an optional non-zero integer error sentinel at slot 5.
def xa_ffi_mk_export_err(c_sym, alien_fn, params_typed, ret_type, on_error):
    if ((on_error is None) or al_equal(on_error, 0)):
        return [sym("export-c"), c_sym, alien_fn, params_typed, ret_type]
    else:
        return [sym("export-c"), c_sym, alien_fn, params_typed, ret_type, on_error]

# Return the Alien-side binding name of an extern-c declaration.
def xa_ffi_ext_alien_name(d):
    return nth(1, d)

# Return the logical C linker symbol name of an extern-c declaration.
def xa_ffi_ext_c_sym(d):
    return nth(2, d)

# Return the typed parameter list ((name . ffi-ty) ...) of an extern-c declaration.
def xa_ffi_ext_params(d):
    return nth(3, d)

# Return the FFI return type string of an extern-c declaration.
def xa_ffi_ext_ret(d):
    return nth(4, d)

# Return the logical C linker symbol name of an export-c declaration.
def xa_ffi_exp_c_sym(d):
    return nth(1, d)

# Return the target Alien function name of an export-c declaration.
def xa_ffi_exp_alien_fn(d):
    return nth(2, d)

# Return the typed parameter list ((name . ffi-ty) ...) of an export-c declaration.
def xa_ffi_exp_params(d):
    return nth(3, d)

# Return the FFI return type string of an export-c declaration.
def xa_ffi_exp_ret(d):
    return nth(4, d)

# Return the compile-time integer error sentinel of an export-c declaration (default 0).
def xa_ffi_exp_on_error(d):
    t5 = tail(tail(tail(tail(tail(d)))))
    if pairp(t5):
        return head(t5)
    else:
        return 0

# Check whether an ASCII byte code is a valid C identifier leading character (`A-Z`, `a-z`, `_`).
def xa_ffi_c_ident_start_p(c):
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95)))
    )

# Check whether an ASCII byte code is a valid C identifier continuation character (`A-Z`, `a-z`, `0-9`, `_`).
def xa_ffi_c_ident_cont_p(c):
    return al_or(xa_ffi_c_ident_start_p(c), lambda: (al_bool((c >= 48)) and al_bool((c <= 57))))

# Tail-recursively verify every character in `s` from index `i` to `n` is a valid C identifier continuation.
def xa_ffi_c_ident_loop(s, i, n):
    if (i >= n):
        return True
    elif al_truthy(xa_ffi_c_ident_cont_p(al_at(s, i))):
        return xa_ffi_c_ident_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Return true when `s` is a non-empty string matching `^[A-Za-z_][A-Za-z0-9_]*$`.
def xa_ffi_c_ident_p(s):
    if ((stringp(s) is None) or al_num_eq(al_len(s), 0)):
        return None
    elif al_truthy(xa_ffi_c_ident_start_p(al_at(s, 0))):
        return xa_ffi_c_ident_loop(s, 1, al_len(s))
    else:
        return None

# Return the first internal linker namespace matched by a C symbol spelling, or nil.
def xa_ffi_internal_sym_prefix(s, prefixes):
    if (prefixes is None):
        return None
    else:
        p = head(prefixes)
        if ((al_len(s) >= al_len(p)) and al_equal(al_sub(s, 0, al_len(p)), p)):
            return p
        else:
            return xa_ffi_internal_sym_prefix(s, tail(prefixes))

# Keep foreign declarations distinct from backend/runtime symbols, including after target mangling; a symbol in the
# rt_/xa_/acr_ runtime namespaces also names that namespace in the diagnostic.
def xa_ffi_check_c_symbol_namespace(s):
    p = xa_ffi_internal_sym_prefix(s, [
        "__alien_",
        "__xa_",
        "rt_",
        "xfn_",
        "xclo_",
        "xstr_",
        "xsym_",
        "xsymn_",
        "xbig_",
        "xbign_",
        "xen_",
        "xq_"
    ])
    ip = xa_ffi_internal_prefix(s)
    if (p is None):
        return True
    elif (ip is None):
        raise RuntimeError(("FFI error: C symbol uses reserved internal prefix " + (p + (": " + s))))
    else:
        raise RuntimeError(("FFI error: C symbol uses reserved internal prefix " + (p + (": " + (s + (" (the internal runtime namespace " + (ip + ")")))))))

# Return true when `--lib-prefix` is empty or a valid C identifier.
def xa_ffi_lib_prefix_valid_p(pfx):
    return ((True if al_num_eq(al_len(pfx), 0) else xa_ffi_c_ident_p(pfx)) if stringp(pfx) else None)

# Tail-recursively compute the length of a proper list, returning -1 for improper lists.
def xa_ffi_list_len_loop(xs, n):
    if (xs is None):
        return n
    elif pairp(xs):
        return xa_ffi_list_len_loop(tail(xs), al_wrap((n + 1)))
    else:
        return -1

# Return the length of proper list `xs`, or -1 if `xs` is improper.
def xa_ffi_list_len(xs):
    return xa_ffi_list_len_loop(xs, 0)

# Test whether string `s` appears in string list `xs`.
def xa_ffi_str_in_p(s, xs):
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_ffi_str_in_p(s, tail(xs))

# Normalize an FFI type token to its ABI spelling, including `int` as an alias for `i64`.
def xa_ffi_type_tok(x):
    ty = (string_downcase(str(x)) if symbolp(x) else (string_downcase(x) if stringp(x) else None))
    if al_equal(ty, "int"):
        return "i64"
    else:
        return ty

# Return true when `ty` is in the closed atomic FFI parameter type subset (excludes `void` and `c-fn`).
def xa_ffi_atomic_param_type_valid_p(ty):
    return (
        stringp(ty) and
        (
            al_equal(ty, "i64") or
            (
                al_equal(ty, "u64") or
                (
                    al_equal(ty, "i32") or
                    (
                        al_equal(ty, "u32") or
                        (
                            al_equal(ty, "f64") or
                            (
                                al_equal(ty, "f32") or
                                (
                                    al_equal(ty, "bool") or
                                    (al_equal(ty, "c-ptr") or (al_equal(ty, "c-str") or al_equal(ty, "c-bytes")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Return true when `ty` is a valid FFI parameter type (atomic or structured `c-fn` callback).
def xa_ffi_param_type_valid_p(ty):
    return al_or(xa_ffi_atomic_param_type_valid_p(ty), lambda: xa_ffi_c_fn_ty_p(ty))

# Return true when `ty` is in the closed FFI return type subset (excludes `c-str` and `c-fn`).
def xa_ffi_ret_type_valid_p(ty):
    return (
        stringp(ty) and
        (
            al_equal(ty, "i64") or
            (
                al_equal(ty, "u64") or
                (
                    al_equal(ty, "i32") or
                    (
                        al_equal(ty, "u32") or
                        (
                            al_equal(ty, "f64") or
                            (
                                al_equal(ty, "f32") or
                                (al_equal(ty, "bool") or (al_equal(ty, "c-ptr") or al_equal(ty, "void")))
                            )
                        )
                    )
                )
            )
        )
    )

# Return the parameter list `((name . ffi-ty) ...)` of a structured `(c-fn ...)` type AST.
def xa_ffi_c_fn_params(fty):
    return nth(1, fty)

# Return the return type string of a structured `(c-fn ...)` type AST.
def xa_ffi_c_fn_ret(fty):
    return nth(2, fty)

# Return true when raw S-expression `x` has head symbol `c-fn` (case-insensitive).
def xa_ffi_raw_c_fn_form_p(x):
    return (pairp(x) and (symbolp(head(x)) and al_equal(string_downcase(str(head(x))), "c-fn")))

# Return true when FFI type `ty` is passed/returned in a floating-point register (`f64` or `f32`).
def xa_ffi_type_is_fpr_p(ty):
    return (stringp(ty) and (al_equal(ty, "f64") or al_equal(ty, "f32")))

# Map an FFI boundary type (atomic string or `c-fn`) to its gradual-type normal form. Only `i32`/`u32` values always
# fit the 61-bit fixnum `1` (int/i64); `i64`, `u64`, `c-ptr` and `c-fn` words marshal to a BigInt outside
# [-2^60, 2^60-1], so they normalize to `0` (any) and never get a fixnum guard; else `"f64"`, `"bool"`, `"str"`.
def xa_ffi_type_to_alien_norm(ty):
    if al_truthy(xa_ffi_c_fn_ty_p(ty)):
        return 0
    elif (al_equal(ty, "i32") or al_equal(ty, "u32")):
        return 1
    elif (al_equal(ty, "f64") or al_equal(ty, "f32")):
        return "f64"
    elif al_equal(ty, "bool"):
        return "bool"
    elif (al_equal(ty, "c-str") or al_equal(ty, "c-bytes")):
        return "str"
    else:
        return 0

# Extract the lowercased atomic raw type symbol string from `raw-ty`, or nil if absent/compound.
def xa_ffi_raw_type_atom(raw_ty):
    if (raw_ty is None):
        return None
    elif symbolp(raw_ty):
        return string_downcase(str(raw_ty))
    elif stringp(raw_ty):
        return string_downcase(raw_ty)
    else:
        return None

# Check exact §3.2 Alien type compatibility between an FFI boundary type and an Alien param/return annotation. `any`,
# unannotated, and exact `int` (`norm-ty = "int"`) targets carry the full 64-bit range of `i64`/`u64`/`c-ptr` (BigInt
# outside the fixnum range); `i64` and `fixnum` (`norm-ty = 1`) are the 61-bit checked form, rejected for `u64`/`c-ptr`.
def xa_ffi_alien_type_compat_p(ffi_ty, norm_ty, raw_ty, is_ret_p):
    ratom = xa_ffi_raw_type_atom(raw_ty)
    if (al_truthy(is_ret_p) and al_equal(ffi_ty, "void")):
        return True
    elif (al_equal(norm_ty, 0) and ((ratom is None) or al_equal(ratom, "any"))):
        return True
    elif al_equal(ffi_ty, "i64"):
        return (
            (al_equal(norm_ty, 1) or al_equal(norm_ty, "int")) and
            (
                al_bool((ratom is None)) or
                (al_equal(ratom, "int") or (al_equal(ratom, "i64") or al_equal(ratom, "fixnum")))
            )
        )
    elif (al_equal(ffi_ty, "u64") or al_equal(ffi_ty, "c-ptr")):
        return (al_equal(norm_ty, "int") and (al_bool((ratom is None)) or al_equal(ratom, "int")))
    elif (al_equal(ffi_ty, "i32") or al_equal(ffi_ty, "u32")):
        return (
            (al_equal(norm_ty, 1) or al_equal(norm_ty, "int")) and
            (
                al_bool((ratom is None)) or
                (al_equal(ratom, "i64") or (al_equal(ratom, "int") or al_equal(ratom, "fixnum")))
            )
        )
    elif (al_equal(ffi_ty, "f64") or al_equal(ffi_ty, "f32")):
        return al_equal(norm_ty, "f64")
    elif al_equal(ffi_ty, "bool"):
        return al_equal(norm_ty, "bool")
    elif (al_equal(ffi_ty, "c-str") or al_equal(ffi_ty, "c-bytes")):
        return al_equal(norm_ty, "str")
    else:
        return None

# Parse and validate a structured `(c-fn ((p0 ty0) ...) -> ret-ty)` callback type (non-nested atomic members only in v2.0).
def xa_ffi_parse_c_fn_type(raw, ctx):
    if ((pairp(raw) is None) or (not al_num_eq(xa_ffi_list_len(raw), 4))):
        raise RuntimeError(("FFI error in " + (ctx + ": c-fn type requires (c-fn ((p0 ty0) ...) -> ret-ty)")))
    else:
        raw_ps = nth(1, raw)
        arrow = nth(2, raw)
        raw_ret = nth(3, raw)
        if (xa_ffi_list_len(raw_ps) < 0):
            raise RuntimeError(("FFI error in " + (ctx + ": c-fn parameter list must be a proper list")))
        elif (xa_ffi_list_len(raw_ps) > 16):
            raise RuntimeError(("FFI error in " + (ctx + ": c-fn has too many parameters (max 16)")))
        elif ((symbolp(arrow) is None) or (not al_equal(str(arrow), "->"))):
            raise RuntimeError(("FFI error in " + (ctx + ": c-fn expected -> before return type")))
        elif al_truthy(xa_ffi_raw_c_fn_form_p(raw_ret)):
            raise RuntimeError(("FFI error in " + (ctx + ": nested c-fn return types are not supported in v2.0")))
        else:
            ps = xa_ffi_parse_params_loop_opts(raw_ps, None, None, (ctx + " c-fn"), None, True)
            rty = xa_ffi_type_tok(raw_ret)
            if (al_equal(rty, "c-str") or al_equal(rty, "c-bytes")):
                raise RuntimeError(("FFI error in " + (ctx + (": " + (rty + " is param-only and disallowed as c-fn return type")))))
            elif (xa_ffi_ret_type_valid_p(rty) is None):
                raise RuntimeError(("FFI error in " + (ctx + (": invalid c-fn return type " + str(raw_ret)))))
            else:
                return [sym("c-fn"), ps, rty]

# Parse and validate a typed FFI parameter list `((p0 ty0) ...)` into `((name . ffi-ty) ...)`, optionally allowing `c-fn`.
def xa_ffi_parse_params_loop_opts(ps, seen, acc, ctx, allow_cfn, in_cfn):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if ((pairp(p) is None) or (not al_num_eq(xa_ffi_list_len(p), 2)) or (symbolp(head(p)) is None)):
            raise RuntimeError(("FFI error in " + (ctx + ": parameter must be (name type)")))
        else:
            pnm = str(head(p))
            raw_ty = nth(1, p)
            if al_truthy(xa_ffi_str_in_p(pnm, seen)):
                raise RuntimeError(("FFI error in " + (ctx + (": duplicate parameter name " + pnm))))
            elif al_truthy(xa_ffi_raw_c_fn_form_p(raw_ty)):
                if al_truthy(in_cfn):
                    raise RuntimeError(("FFI error in " + (ctx + ": nested c-fn callback types are not supported in v2.0")))
                elif (allow_cfn is None):
                    raise RuntimeError(("FFI error in " + (ctx + ": c-fn callback types are only allowed in extern-c parameters in v2.0")))
                else:
                    cfn = xa_ffi_parse_c_fn_type(raw_ty, ctx)
                    return xa_ffi_parse_params_loop_opts(tail(ps), cons(pnm, seen), cons(cons(pnm, cfn), acc), ctx, allow_cfn, in_cfn)
            else:
                ty = xa_ffi_type_tok(raw_ty)
                if al_equal(ty, "void"):
                    raise RuntimeError(("FFI error in " + (ctx + ": void is only allowed as a return type")))
                elif (al_equal(ty, "c-bytes") and (al_truthy(allow_cfn) or al_truthy(in_cfn))):
                    raise RuntimeError(("FFI error in " + (ctx + ": c-bytes is only supported in export-c parameters in v1")))
                elif (xa_ffi_atomic_param_type_valid_p(ty) is None):
                    raise RuntimeError(("FFI error in " + (ctx + (": invalid FFI parameter type " + str(raw_ty)))))
                else:
                    return xa_ffi_parse_params_loop_opts(tail(ps), cons(pnm, seen), cons(cons(pnm, ty), acc), ctx, allow_cfn, in_cfn)

# Parse and validate a typed FFI parameter list `((p0 ty0) ...)` into `((name . ffi-ty) ...)` (atomic types only).
def xa_ffi_parse_params_loop(ps, seen, acc, ctx):
    return xa_ffi_parse_params_loop_opts(ps, seen, acc, ctx, None, None)

# Return true when downcased name `low` is a special form, a definition or reader form, or a reserved keyword (`if`,
# `let`, `quote`, `lambda`, `setq`, `while`, `def`, `defmacro`, `match`, `fn`, ...): such a form is dispatched before
# any call, so an extern-c binding of that name could never be called.
def xa_ffi_special_form_name_p(low):
    return xa_ffi_str_in_p(low, [
        "quote",
        "quasiquote",
        "unquote",
        "unquote-splicing",
        "if",
        "cond",
        "case",
        "match",
        "recv-match",
        "let",
        "let*",
        "par-let",
        "mv-let",
        "bind",
        "lambda",
        "fn",
        "progn",
        "and",
        "or",
        "def",
        "def-",
        "defun",
        "defun-local",
        "defmacro",
        "struct",
        "defstruct",
        "data",
        "module",
        "import",
        "export",
        "setq",
        "defvar",
        "while",
        "with-arena",
        "catch-return",
        "return-val",
        "values",
        "future",
        "->>",
        "extern-c",
        "export-c",
        "ffi-callback"
    ])

# Parse and validate a top-level `(extern-c alien-name "c_sym" ((p0 ty0) ...) -> ret-ty)` form.
def xa_ffi_parse_extern(form):
    if ((pairp(form) is None) or (not al_num_eq(xa_ffi_list_len(form), 6))):
        raise RuntimeError("FFI error: extern-c requires (extern-c alien-name \"c_sym\" ((p0 ty0) ...) -> ret-ty)")
    else:
        aname_sym = nth(1, form)
        c_sym = nth(2, form)
        raw_ps = nth(3, form)
        arrow = nth(4, form)
        raw_ret = nth(5, form)
        if ((symbolp(aname_sym) is None) or (aname_sym is None) or al_eq(aname_sym, True)):
            raise RuntimeError("FFI error: extern-c alien-name must be a non-reserved symbol")
        elif al_equal(string_downcase(str(aname_sym)), "ffi-callback"):
            raise RuntimeError("FFI error: extern-c alien-name ffi-callback is a reserved form")
        elif al_truthy(xa_ffi_special_form_name_p(string_downcase(str(aname_sym)))):
            raise RuntimeError(("FFI error: extern-c alien-name " + (str(aname_sym) + " is a special form or reserved keyword (the form would shadow every call)")))
        elif al_truthy((
            lambda low:
                (al_bool((al_len(low) >= 5)) and al_equal(al_sub(low, 0, 5), "__xa_"))
        )(string_downcase(str(aname_sym)))):
            raise RuntimeError(("FFI error: extern-c alien-name cannot start with __xa_: " + str(aname_sym)))
        elif (xa_ffi_c_ident_p(c_sym) is None):
            raise RuntimeError(("FFI error: extern-c C symbol must be a valid C identifier: " + str(c_sym)))
        elif (xa_ffi_list_len(raw_ps) < 0):
            raise RuntimeError(("FFI error in extern-c " + (str(aname_sym) + ": parameter list must be a proper list")))
        elif (xa_ffi_list_len(raw_ps) > 16):
            raise RuntimeError(("FFI error in extern-c " + (str(aname_sym) + (": too many parameters (" + (str(xa_ffi_list_len(raw_ps)) + ", max 16)")))))
        elif ((symbolp(arrow) is None) or (not al_equal(str(arrow), "->"))):
            raise RuntimeError(("FFI error in extern-c " + (str(aname_sym) + ": expected -> before return type")))
        elif al_truthy(xa_ffi_raw_c_fn_form_p(raw_ret)):
            raise RuntimeError(("FFI error in extern-c " + (str(aname_sym) + ": c-fn is not allowed as a return type in v2.0")))
        else:
            _ns = xa_ffi_check_c_symbol_namespace(c_sym)
            ctx = ("extern-c " + str(aname_sym))
            params = xa_ffi_parse_params_loop_opts(raw_ps, None, None, ctx, True, None)
            rty = xa_ffi_type_tok(raw_ret)
            if (al_equal(rty, "c-str") or al_equal(rty, "c-bytes")):
                raise RuntimeError(("FFI error in " + (ctx + (": " + (rty + " is param-only and disallowed as return type in v1")))))
            elif (xa_ffi_ret_type_valid_p(rty) is None):
                raise RuntimeError(("FFI error in " + (ctx + (": invalid FFI return type " + str(raw_ret)))))
            else:
                return xa_ffi_mk_extern(str(aname_sym), c_sym, params, rty)

# Return true when FFI return type `rty` supports a custom integer/pointer `:on-error` sentinel.
def xa_ffi_on_error_ret_valid_p(rty):
    return (
        stringp(rty) and
        (
            al_equal(rty, "i64") or
            (
                al_equal(rty, "u64") or
                (al_equal(rty, "i32") or (al_equal(rty, "u32") or al_equal(rty, "c-ptr")))
            )
        )
    )

# Return true when integer `v` fits in the exact signed or unsigned range of FFI return type `rty`.
def xa_ffi_on_error_in_range_p(rty, v):
    if al_equal(rty, "i32"):
        return (al_bool((v >= -2147483648)) and al_bool((v <= 2147483647)))
    elif al_equal(rty, "u32"):
        return (al_bool((v >= 0)) and al_bool((v <= 4294967295)))
    elif al_equal(rty, "i64"):
        return (al_bool((v >= -9223372036854775808)) and al_bool((v <= 9223372036854775807)))
    elif (al_equal(rty, "u64") or al_equal(rty, "c-ptr")):
        return (al_bool((v >= 0)) and al_bool((v <= 18446744073709551615)))
    else:
        return None

# Validate the optional trailing `:on-error <const-int>` clause of an 8-element `export-c` form.
def xa_ffi_parse_export_on_error(form, ctx, rty):
    kw = nth(6, form)
    val = nth(7, form)
    if ((symbolp(kw) is None) or (not al_equal(string_downcase(str(kw)), ":on-error"))):
        raise RuntimeError(("FFI error in " + (ctx + (": unknown export-c option " + (str(kw) + " (expected :on-error <const-int>)")))))
    elif (xa_ffi_on_error_ret_valid_p(rty) is None):
        raise RuntimeError(("FFI error in " + (ctx + (": :on-error is only allowed on integer/pointer return types (i64, int, u64, i32, u32, c-ptr), not " + rty))))
    elif ((numberp(val) is None) or f64p(val)):
        raise RuntimeError(("FFI error in " + (ctx + (": :on-error value must be a compile-time integer literal, got " + str(val)))))
    elif (xa_ffi_on_error_in_range_p(rty, val) is None):
        raise RuntimeError(("FFI error in " + (ctx + (": :on-error value " + (str(val) + (" is out of range for return type " + rty))))))
    else:
        return val

# Parse and validate a top-level `(export-c "c_sym" alien-fn ((p0 ty0) ...) -> ret-ty [:on-error <const-int>])` form.
def xa_ffi_parse_export(form):
    flen = (xa_ffi_list_len(form) if pairp(form) else -1)
    if (not (al_num_eq(flen, 6) or al_num_eq(flen, 8))):
        raise RuntimeError("FFI error: export-c requires (export-c \"c_sym\" alien-fn ((p0 ty0) ...) -> ret-ty [:on-error <const-int>])")
    else:
        c_sym = nth(1, form)
        afn_sym = nth(2, form)
        raw_ps = nth(3, form)
        arrow = nth(4, form)
        raw_ret = nth(5, form)
        if (xa_ffi_c_ident_p(c_sym) is None):
            raise RuntimeError(("FFI error: export-c C symbol must be a valid C identifier: " + str(c_sym)))
        elif ((symbolp(afn_sym) is None) or (afn_sym is None) or al_eq(afn_sym, True)):
            raise RuntimeError("FFI error: export-c target function must be a non-reserved symbol")
        elif (xa_ffi_list_len(raw_ps) < 0):
            raise RuntimeError(("FFI error in export-c " + (c_sym + ": parameter list must be a proper list")))
        elif (xa_ffi_list_len(raw_ps) > 16):
            raise RuntimeError(("FFI error in export-c " + (c_sym + (": too many parameters (" + (str(xa_ffi_list_len(raw_ps)) + ", max 16)")))))
        elif ((symbolp(arrow) is None) or (not al_equal(str(arrow), "->"))):
            raise RuntimeError(("FFI error in export-c " + (c_sym + ": expected -> before return type")))
        elif al_truthy(xa_ffi_raw_c_fn_form_p(raw_ret)):
            raise RuntimeError(("FFI error in export-c " + (c_sym + ": c-fn is not allowed as a return type in v2.0")))
        else:
            _ns = xa_ffi_check_c_symbol_namespace(c_sym)
            ctx = ("export-c " + c_sym)
            params = xa_ffi_parse_params_loop_opts(raw_ps, None, None, ctx, None, None)
            rty = xa_ffi_type_tok(raw_ret)
            if (al_equal(rty, "c-str") or al_equal(rty, "c-bytes")):
                raise RuntimeError(("FFI error in " + (ctx + (": " + (rty + " is param-only and disallowed as return type in v1")))))
            elif (xa_ffi_ret_type_valid_p(rty) is None):
                raise RuntimeError(("FFI error in " + (ctx + (": invalid FFI return type " + str(raw_ret)))))
            else:
                on_err = (xa_ffi_parse_export_on_error(form, ctx, rty) if al_num_eq(flen, 8) else 0)
                return xa_ffi_mk_export_err(c_sym, str(afn_sym), params, rty, on_err)

# Parse and validate a compile-time `(ffi-callback alien-fn ((p0 ty0) ...) -> ret-ty)` expression form.
def xa_ffi_parse_callback(form):
    if ((pairp(form) is None) or (not al_num_eq(xa_ffi_list_len(form), 5))):
        raise RuntimeError("FFI error: ffi-callback requires (ffi-callback alien-fn ((p0 ty0) ...) -> ret-ty)")
    else:
        afn_sym = nth(1, form)
        raw_ps = nth(2, form)
        arrow = nth(3, form)
        raw_ret = nth(4, form)
        if (pairp(afn_sym) and
            symbolp(head(afn_sym)) and
            al_equal(string_downcase(str(head(afn_sym))), "lambda")):
            raise RuntimeError("FFI error: ffi-callback target must be a top-level def function (lambdas/closures are not allowed)")
        elif ((symbolp(afn_sym) is None) or (afn_sym is None) or al_eq(afn_sym, True)):
            raise RuntimeError("FFI error: ffi-callback target must be a top-level def function symbol")
        elif (xa_ffi_list_len(raw_ps) < 0):
            raise RuntimeError(("FFI error in ffi-callback " + (str(afn_sym) + ": parameter list must be a proper list")))
        elif (xa_ffi_list_len(raw_ps) > 16):
            raise RuntimeError(("FFI error in ffi-callback " + (str(afn_sym) + (": too many parameters (" + (str(xa_ffi_list_len(raw_ps)) + ", max 16)")))))
        elif ((symbolp(arrow) is None) or (not al_equal(str(arrow), "->"))):
            raise RuntimeError(("FFI error in ffi-callback " + (str(afn_sym) + ": expected -> before return type")))
        elif al_truthy(xa_ffi_raw_c_fn_form_p(raw_ret)):
            raise RuntimeError(("FFI error in ffi-callback " + (str(afn_sym) + ": c-fn is not allowed as a return type in v2.0")))
        else:
            ctx = ("ffi-callback " + str(afn_sym))
            params = xa_ffi_parse_params_loop_opts(raw_ps, None, None, ctx, None, True)
            rty = xa_ffi_type_tok(raw_ret)
            if (al_equal(rty, "c-str") or al_equal(rty, "c-bytes")):
                raise RuntimeError(("FFI error in " + (ctx + (": " + (rty + " is param-only and disallowed as return type in v1")))))
            elif (xa_ffi_ret_type_valid_p(rty) is None):
                raise RuntimeError(("FFI error in " + (ctx + (": invalid FFI return type " + str(raw_ret)))))
            else:
                return [sym("ffi-callback"), str(afn_sym), params, rty]

# Tail-recursively count GPR and FPR arguments in a typed FFI parameter list.
def xa_ffi_count_regs_loop(params, gpr, fpr):
    if (params is None):
        return cons(gpr, fpr)
    else:
        ty = tail(head(params))
        if al_truthy(xa_ffi_type_is_fpr_p(ty)):
            return xa_ffi_count_regs_loop(tail(params), gpr, al_wrap((fpr + 1)))
        else:
            return xa_ffi_count_regs_loop(tail(params), al_wrap((gpr + 1)), fpr)

# Enforce FFI v2 C ABI parameter limits (0..16 parameters on all targets).
def xa_ffi_check_abi_regs(params, isa, ctx):
    n = xa_ffi_list_len(params)
    if (n > 16):
        raise RuntimeError(("FFI error in " + (ctx + (": too many parameters (" + (str(n) + ", max 16)")))))
    else:
        return True

# Return the 5 core C lifecycle export names with `--lib-prefix` applied (used on Win64 and Wasm32).
def xa_ffi_lifecycle_names_core(lib_pfx):
    return [
        (lib_pfx + "alien_abi_version"),
        (lib_pfx + "alien_lib_init"),
        (lib_pfx + "alien_lib_thread_detach"),
        (lib_pfx + "alien_lib_shutdown"),
        (lib_pfx + "alien_last_error")
    ]

# Return the 13 R2 ext-bytes runtime routine names rooted by POSIX `--lib` lifecycle wrappers.
def xa_ffi_eb_rt_roots():
    return [
        "rt_lib_ext_bytes_registry_init",
        "rt_lib_ext_bytes_bind_registry",
        "rt_lib_ext_bytes_disable_host_reg",
        "rt_lib_ext_bytes_set_va_cap",
        "rt_lib_ext_bytes_va_reserve",
        "rt_lib_ext_bytes_va_release",
        "rt_lib_ext_bytes_va_quarantine_raw",
        "rt_lib_ext_bytes_register",
        "rt_lib_ext_bytes_pin",
        "rt_lib_ext_bytes_unpin",
        "rt_lib_ext_bytes_revoke",
        "rt_lib_ext_bytes_force_revoke_tag",
        "rt_lib_ext_bytes_force_revoke_thread"
    ]

# Return true when `tgt-desc` supports the 13 POSIX native R2 ext-bytes host-mapping lifecycle exports.
def xa_ffi_tgt_has_eb_host_p(tgt_desc):
    return (
        al_bool((tgt_desc is None)) or
        (
            al_bool((not al_truthy(xa_tgt_wasm_p(tgt_desc)))) and
            al_bool((not al_truthy(xa_tgt_win64_abi_p(tgt_desc))))
        )
    )

# Return the 18 logical C lifecycle export names (5 core + 13 R2 ext-bytes) with `--lib-prefix` applied.
def xa_ffi_lifecycle_names(lib_pfx):
    return xa_append_fast(
        xa_ffi_lifecycle_names_core(lib_pfx),
        [
            (lib_pfx + "alien_ext_bytes_registry_init"),
            (lib_pfx + "alien_ext_bytes_bind_registry"),
            (lib_pfx + "alien_ext_bytes_disable_host_reg"),
            (lib_pfx + "alien_ext_bytes_set_va_cap"),
            (lib_pfx + "alien_ext_bytes_va_reserve"),
            (lib_pfx + "alien_ext_bytes_va_release"),
            (lib_pfx + "alien_ext_bytes_va_quarantine_raw"),
            (lib_pfx + "alien_ext_bytes_register"),
            (lib_pfx + "alien_ext_bytes_pin"),
            (lib_pfx + "alien_ext_bytes_unpin"),
            (lib_pfx + "alien_ext_bytes_revoke"),
            (lib_pfx + "alien_ext_bytes_force_revoke_tag"),
            (lib_pfx + "alien_ext_bytes_force_revoke_thread")
        ]
    )

# Target-aware lifecycle export list: 18 names on POSIX native targets, 5 core names on Win64 and Wasm32.
def xa_ffi_lifecycle_names_for_tgt(lib_pfx, tgt_desc):
    if al_truthy(xa_ffi_tgt_has_eb_host_p(tgt_desc)):
        return xa_ffi_lifecycle_names(lib_pfx)
    else:
        return xa_ffi_lifecycle_names_core(lib_pfx)

# Normalize a logical C symbol name to its target linker symbol name by prepending `sym-pfx`.
def xa_ffi_norm_sym(sym_pfx, c_name):
    return (sym_pfx + c_name)

# Compare two FFI types (atomic strings or structured `c-fn` ASTs) for structural equality (ignoring param names).
def xa_ffi_type_eq_p(t1, t2):
    if (al_truthy(xa_ffi_c_fn_ty_p(t1)) and al_truthy(xa_ffi_c_fn_ty_p(t2))):
        return xa_ffi_sigs_equal_p(xa_ffi_c_fn_params(t1), xa_ffi_c_fn_ret(t1), xa_ffi_c_fn_params(t2), xa_ffi_c_fn_ret(t2))
    else:
        return al_equal(t1, t2)

# Compare two FFI parameter lists for structurally identical boundary type sequences.
def xa_ffi_param_types_eq_p(p1, p2):
    if ((p1 is None) and (p2 is None)):
        return True
    elif ((p1 is None) or (p2 is None)):
        return None
    elif al_truthy(xa_ffi_type_eq_p(tail(head(p1)), tail(head(p2)))):
        return xa_ffi_param_types_eq_p(tail(p1), tail(p2))
    else:
        return None

# Return true when two FFI declarations have structurally identical C parameter types and return type.
def xa_ffi_sigs_equal_p(p1, r1, p2, r2):
    return (xa_ffi_param_types_eq_p(p1, p2) if al_truthy(xa_ffi_type_eq_p(r1, r2)) else None)

# Return the internal runtime namespace prefix ("rt_", "xa_" or "acr_") that C symbol s starts with, or nil:
# the compiled object defines its runtime routines, trampolines and globals under these prefixes.
def xa_ffi_internal_prefix(s):
    if ((al_len(s) >= 3) and al_equal(al_sub(s, 0, 3), "rt_")):
        return "rt_"
    elif ((al_len(s) >= 3) and al_equal(al_sub(s, 0, 3), "xa_")):
        return "xa_"
    elif ((al_len(s) >= 4) and al_equal(al_sub(s, 0, 4), "acr_")):
        return "acr_"
    else:
        return None

# Test whether s is a core libc/libm/loader symbol that a library export must never interpose process-wide.
def xa_ffi_libc_reserved_p(s):
    return xa_ffi_str_in_p(s, [
        "malloc",
        "free",
        "calloc",
        "realloc",
        "reallocarray",
        "posix_memalign",
        "aligned_alloc",
        "memalign",
        "valloc",
        "pvalloc",
        "malloc_usable_size",
        "memcpy",
        "memmove",
        "memset",
        "memcmp",
        "memchr",
        "strlen",
        "strnlen",
        "strcmp",
        "strncmp",
        "strcpy",
        "strncpy",
        "strcat",
        "strdup",
        "strndup",
        "strchr",
        "strrchr",
        "strstr",
        "abort",
        "exit",
        "_exit",
        "_Exit",
        "atexit",
        "at_quick_exit",
        "quick_exit",
        "errno",
        "environ",
        "getauxval",
        "dlopen",
        "dlsym",
        "dlclose",
        "dlerror",
        "dladdr",
        "signal",
        "sigaction",
        "sigprocmask",
        "raise",
        "fork",
        "vfork",
        "execve",
        "execvp",
        "system",
        "getpid",
        "gettid",
        "syscall",
        "setjmp",
        "longjmp",
        "sigsetjmp",
        "siglongjmp",
        "printf",
        "fprintf",
        "sprintf",
        "snprintf",
        "puts",
        "fputs",
        "fwrite",
        "fread",
        "fflush",
        "fopen",
        "fclose",
        "stdin",
        "stdout",
        "stderr",
        "_init",
        "_fini"
    ])

# Explain why an export-c C symbol is reserved (internal runtime namespace, C-reserved identifier, the pthread or
# runtime-import namespace, or a core libc name whose global definition would interpose the host process), or nil.
def xa_ffi_export_reserved_why(s, pal_imports):
    ip = xa_ffi_internal_prefix(s)
    if (not (ip is None)):
        return ("the internal runtime namespace " + ip)
    elif ((al_len(s) >= 2) and al_equal(al_sub(s, 0, 2), "__")):
        return "a reserved C identifier (leading __)"
    elif ((al_len(s) >= 2) and
        al_num_eq(al_at(s, 0), 95) and
        (al_at(s, 1) >= 65) and
        (al_at(s, 1) <= 90)):
        return "a reserved C identifier (leading _ and an uppercase letter)"
    elif ((al_len(s) >= 8) and al_equal(al_sub(s, 0, 8), "pthread_")):
        return "the pthread namespace the runtime imports"
    elif al_truthy(xa_ffi_str_in_p(s, pal_imports)):
        return "a libc/libSystem symbol the Alien runtime imports"
    elif al_truthy(xa_ffi_libc_reserved_p(s)):
        return "a core libc/loader symbol (a global definition would interpose it)"
    elif ((al_len(s) >= 1) and al_num_eq(al_at(s, 0), 95) and (not al_equal(s, "_start"))):
        return "a reserved C file-scope identifier (leading _)"
    else:
        return None

# Return the first reserved-name explanation (`<symbol> is reserved: <why>`) among the generated lifecycle symbol
# names, or nil.
def xa_ffi_lifecycle_reserved_loop(names):
    if (names is None):
        return None
    else:
        why = xa_ffi_export_reserved_why(head(names), None)
        if (why is None):
            return xa_ffi_lifecycle_reserved_loop(tail(names))
        else:
            return (head(names) + (" is reserved: " + why))

# Explain why `--lib-prefix` pfx is reserved, or nil: a leading underscore is reserved for C file-scope identifiers
# (and turns into a double underscore in Apple Mach-O names), and every generated lifecycle symbol (pfx +
# alien_lib_init, ...) must pass the export-c reserved-name rules (runtime rt_/xa_/acr_ namespaces, __, _[A-Z],
# pthread_).
def xa_ffi_lib_prefix_reserved_why(pfx):
    if ((not stringp(pfx)) or al_num_eq(al_len(pfx), 0)):
        return None
    elif al_num_eq(al_at(pfx, 0), 95):
        return "a leading underscore is reserved for C file-scope identifiers"
    else:
        return xa_ffi_lifecycle_reserved_loop(xa_ffi_lifecycle_names(pfx))

# Seed a symbol collision map with a list of normalized reserved/lifecycle symbol names.
def xa_ffi_seed_sym_map(names, sym_pfx, tag, tbl):
    if (names is None):
        return tbl
    else:
        nsym = xa_ffi_norm_sym(sym_pfx, head(names))
        hit = xa_sb_get_val(nsym, tbl)
        if (not (hit is None)):
            raise RuntimeError(("FFI error: linker symbol collision on " + nsym))
        else:
            return xa_ffi_seed_sym_map(tail(names), sym_pfx, tag, xa_sb_put(nsym, cons(tag, head(names)), tbl))

# Validate all `(extern-c ...)` declarations for ABI limits, internal runtime namespaces (an rt_/xa_/acr_ import
# would bind to the object's own routine with the C ABI), duplicate or function-shadowing Alien bindings, and linker
# symbol collisions.
def xa_ffi_validate_externs_loop(exts, isa, sym_pfx, funs, tbl):
    if (exts is None):
        return tbl
    else:
        d = head(exts)
        anm = xa_ffi_ext_alien_name(d)
        csym = xa_ffi_ext_c_sym(d)
        ps = xa_ffi_ext_params(d)
        rty = xa_ffi_ext_ret(d)
        nsym = xa_ffi_norm_sym(sym_pfx, csym)
        akey = (" ?extern-c-binding:" + string_downcase(anm))
        ahit = xa_sb_get_val(akey, tbl)
        ip = xa_ffi_internal_prefix(csym)
        _ns = (xa_ffi_check_c_symbol_namespace(nsym) if (ip is None) else True)
        _rok = xa_ffi_check_abi_regs(ps, isa, ("extern-c " + anm))
        hit = xa_sb_get_val(nsym, tbl)
        if (not (ip is None)):
            raise RuntimeError(("FFI error: extern-c symbol " + (csym + (" uses the internal runtime namespace " + ip))))
        elif ((not (ahit is None)) and
            (not (al_equal(head(ahit), csym) and
                al_truthy(xa_ffi_sigs_equal_p(ps, rty, nth(1, ahit), nth(2, ahit)))))):
            raise RuntimeError(("FFI error: duplicate extern-c binding " + (anm + " with a different C symbol or signature")))
        elif ((not (funs is None)) and (not (xa_sb_get_val(string_downcase(anm), funs) is None))):
            raise RuntimeError(("FFI error: extern-c binding " + (anm + " collides with a defined function")))
        elif (hit is None):
            return xa_ffi_validate_externs_loop(tail(exts), isa, sym_pfx, funs, xa_sb_put(akey, [csym, ps, rty], xa_sb_put(nsym, [sym("extern-c"), ps, rty, anm], tbl)))
        elif al_eq(head(hit), sym("extern-c")):
            if al_truthy(xa_ffi_sigs_equal_p(ps, rty, nth(1, hit), nth(2, hit))):
                return xa_ffi_validate_externs_loop(tail(exts), isa, sym_pfx, funs, xa_sb_put(akey, [csym, ps, rty], tbl))
            else:
                raise RuntimeError(("FFI error: conflicting extern-c signatures for C symbol " + csym))
        else:
            raise RuntimeError(("FFI error: extern-c symbol collides with " + (str(head(hit)) + (" symbol " + nsym))))

# Return true when object-CLI flag `a` consumes a following value argument after `--`.
def xa_ffi_cli_obj_val_flag_p(a):
    return xa_ffi_str_in_p(a, [
        "--target",
        "--out-obj",
        "--gc-size",
        "--lib-prefix",
        "--emit-header",
        "--emit-modulemap",
        "--minos",
        "--sdk-version",
        "--caps",
        "--file",
        "--aln-manifest",
        "--wasm-min-pages",
        "--wasm-max-pages",
        "--wasm-stack-size",
        "--debug-comp-dir",
        "--debug-src",
        "--debug-rt",
        "--debug-rt-root"
    ])

# Scan compiler argv after `--` for `--strict-c-abi`, skipping values of value-taking object flags.
def xa_ffi_cli_strict_c_abi_after_dd_p(argv, seen_dd):
    if (not pairp(argv)):
        return None
    else:
        a = head(argv)
        rest = tail(argv)
        if (not al_truthy(seen_dd)):
            return xa_ffi_cli_strict_c_abi_after_dd_p(rest, al_equal(a, "--"))
        elif al_equal(a, "--strict-c-abi"):
            return True
        elif al_truthy(xa_ffi_cli_obj_val_flag_p(a)):
            if pairp(rest):
                return xa_ffi_cli_strict_c_abi_after_dd_p(tail(rest), True)
            else:
                return None
        else:
            return xa_ffi_cli_strict_c_abi_after_dd_p(rest, True)

# Return true when `--strict-c-abi` was passed after `--` in the compiler process argv (nil under Stage-0 VM).
# !caps: (!io !try)
def xa_ffi_cli_strict_c_abi_p():
    r = xa_try((lambda : sys_argv()))
    if (al_eq(r[0], sym("ok")) and pairp(r[1])):
        return xa_ffi_cli_strict_c_abi_after_dd_p(tail(r[1]), None)
    else:
        return None

# Return true when C FFI parameter type `fty` is `i64` (int64_t) targeting a narrow 61-bit Alien `i64`/`fixnum` param.
def xa_ffi_strict_i64_narrow_p(fty, nty, raw_ty):
    return (
        (
            True
            if al_equal(nty, 1)
            else (
                lambda ratom:
                    (al_equal(ratom, "i64") or al_equal(ratom, "fixnum"))
            )(xa_ffi_raw_type_atom(raw_ty))
        )
        if al_equal(fty, "i64")
        else None
    )

# Raise an actionable `--strict-c-abi` diagnostic for a narrow 61-bit Alien parameter paired with C `i64`.
def xa_ffi_strict_i64_err(ctx, idx, afn, raw_ty):
    ratom = xa_ffi_raw_type_atom(raw_ty)
    disp = (ratom if (al_equal(ratom, "i64") or al_equal(ratom, "fixnum")) else "i64")
    raise RuntimeError(("FFI error in " + (ctx + (": --strict-c-abi rejects narrow 61-bit Alien parameter " + (str(idx) + (" (" + (disp + (") of " + (afn + " for C i64 (int64_t); declare the Alien parameter as full 64-bit int (or narrow the C ABI type to i32/u32)")))))))))

# Check every `(export-c ...)` parameter type against the target Alien function's normalized and raw types, enforcing
# `--strict-c-abi` 64-bit integer soundness when `strict-p` is non-nil.
def xa_ffi_check_exp_params_loop_opts(ffi_ps, norm_ps, raw_ps, idx, csym, afn, strict_p):
    if (ffi_ps is None):
        return True
    else:
        fty = tail(head(ffi_ps))
        nty = (head(norm_ps) if pairp(norm_ps) else 0)
        rty = (head(raw_ps) if pairp(raw_ps) else None)
        if (al_truthy(strict_p) and al_truthy(xa_ffi_strict_i64_narrow_p(fty, nty, rty))):
            return xa_ffi_strict_i64_err(("export-c " + csym), idx, afn, rty)
        elif al_truthy(xa_ffi_alien_type_compat_p(fty, nty, rty, None)):
            return xa_ffi_check_exp_params_loop_opts(tail(ffi_ps), (tail(norm_ps) if pairp(norm_ps) else None), (tail(raw_ps) if pairp(raw_ps) else None), al_wrap((idx + 1)), csym, afn, strict_p)
        else:
            raise RuntimeError(("FFI error in export-c " + (csym + (": parameter " + (str(idx) + (" of " + (afn + (" is incompatible with FFI type " + fty))))))))

# Check every `(export-c ...)` parameter type against the target Alien function's normalized and raw types.
def xa_ffi_check_exp_params_loop(ffi_ps, norm_ps, raw_ps, idx, csym, afn):
    return xa_ffi_check_exp_params_loop_opts(ffi_ps, norm_ps, raw_ps, idx, csym, afn, None)

# Detect optional-arity markers even when parsed as ordinary parameter names.
def xa_ffi_optional_param_p(ps):
    return (
        (
            True
            if al_equal(string_downcase(str(head(ps))), "&optional")
            else xa_ffi_optional_param_p(tail(ps))
        )
        if pairp(ps)
        else None
    )

# Use scanner metadata to detect variadic functions even after &rest was normalized to a list parameter.
def xa_ffi_fixed_target_p(afn, frec, stypes):
    return (
        al_bool((xa_sb_get((" ?rest:" + afn), stypes) is None)) and
        al_bool((not al_truthy(xa_ffi_optional_param_p(nth(2, frec)))))
    )

# Validate all `(export-c ...)` declarations against target functions, ABI limits, reserved names (internal runtime
# namespaces, C-reserved identifiers, pthread/runtime imports and core libc symbols), and linker symbol uniqueness.
def xa_ffi_validate_exports_loop(exps, mod, isa, sym_pfx, funs, ftypes, stypes, utbl, pal_imports, tbl):
    if (exps is None):
        return tbl
    else:
        d = head(exps)
        csym = xa_ffi_exp_c_sym(d)
        afn = xa_ffi_exp_alien_fn(d)
        ps = xa_ffi_exp_params(d)
        rty = xa_ffi_exp_ret(d)
        on_err = xa_ffi_exp_on_error(d)
        strict_p = xa_cmod_strict_c_abi_p(mod)
        nsym = xa_ffi_norm_sym(sym_pfx, csym)
        _ns = (xa_ffi_check_c_symbol_namespace(nsym) if (xa_ffi_internal_prefix(csym) is None) else True)
        why = xa_ffi_export_reserved_why(csym, pal_imports)
        _why = (
            True
            if (why is None)
            else raise_err(("FFI error: export-c symbol " + (csym + (" is reserved: " + why))))
        )
        _rok = xa_ffi_check_abi_regs(ps, isa, ("export-c " + csym))
        _werr = (
            raise_err(("FFI error in export-c " + (csym + ": :on-error value for wasm32 c-ptr must fit in u32 [0, 4294967295]")))
            if (al_equal(isa, "wasm32") and al_equal(rty, "c-ptr") and (on_err > 4294967295))
            else True
        )
        hit = xa_sb_get_val(nsym, tbl)
        if (not (hit is None)):
            raise RuntimeError(("FFI error: export-c symbol collides with " + (str(head(hit)) + (" symbol " + nsym))))
        else:
            frec = xa_sb_get_val(afn, funs)
            if (frec is None):
                raise RuntimeError(("FFI error in export-c " + (csym + (": undefined target function " + afn))))
            elif (not al_truthy(xa_ffi_fixed_target_p(afn, frec, stypes))):
                raise RuntimeError(("FFI error in export-c " + (csym + (": target must have fixed arity (no &rest or &optional): " + afn))))
            elif ((not (xa_sb_get_val((" ?gfntp:" + afn), stypes) is None)) or
                (not (xa_sb_get_val((" ?gfneff:" + afn), stypes) is None))):
                raise RuntimeError(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot be generic")))))
            elif al_truthy((
                lambda rc:
                    (numberp(rc) and al_bool((not al_num_eq(rc, 1))))
            )(xa_cmod_declared_retcnt(afn, mod))):
                raise RuntimeError(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot return multiple values")))))
            elif (not al_num_eq(nth(1, frec), xa_ffi_list_len(ps))):
                raise RuntimeError(("FFI error in export-c " + (csym + (": arity mismatch for " + (afn + (" (expected " + (str(nth(1, frec)) + (", got " + (str(xa_ffi_list_len(ps)) + ")")))))))))
            elif (not (xa_sb_get_val(afn, utbl) is None)):
                raise RuntimeError(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot use affine !T types")))))
            else:
                ft = (None if (ftypes is None) else xa_sb_get_val(afn, ftypes))
                norm_ps = (head(ft) if pairp(ft) else None)
                norm_ret = (tail(ft) if pairp(ft) else 0)
                raw_rec = (None if (stypes is None) else xa_sb_get_val((" ?ffi_raw:" + afn), stypes))
                raw_ps = (head(raw_rec) if pairp(raw_rec) else None)
                raw_ret = (tail(raw_rec) if pairp(raw_rec) else None)
                _pok = xa_ffi_check_exp_params_loop_opts(ps, norm_ps, raw_ps, 0, csym, afn, strict_p)
                if (xa_ffi_alien_type_compat_p(rty, norm_ret, raw_ret, True) is None):
                    raise RuntimeError(("FFI error in export-c " + (csym + (": return type of " + (afn + (" is incompatible with FFI type " + rty))))))
                else:
                    return xa_ffi_validate_exports_loop(tail(exps), mod, isa, sym_pfx, funs, ftypes, stypes, utbl, pal_imports, xa_sb_put(nsym, [sym("export-c"), ps, rty, afn], tbl))

# Reject any function whose declared capabilities intersect deny-mask (the target's denied set, plus ffi on builds
# that are not --out-obj); sound because functions are pure by default (declared caps cover every inferred use).
def xa_ffi_check_denied_caps_loop(names, fncaps, deny_mask):
    if (names is None):
        return True
    else:
        fn = head(names)
        cs = xa_sb_get_val(fn, fncaps)
        caps = (head(cs) if pairp(cs) else None)
        cmask = xa_caps_to_mask(caps)
        bad = (cmask & deny_mask)
        if (not al_num_eq(bad, 0)):
            raise RuntimeError(("Target error in " + (fn + (": capability not supported on target: " + head(xa_mask_to_caps(bad))))))
        else:
            return xa_ffi_check_denied_caps_loop(tail(names), fncaps, deny_mask)

# Build a canonical structural type key string for an FFI parameter list (ignoring parameter names).
def xa_ffi_param_types_key_loop(ps, acc):
    if (ps is None):
        return acc
    else:
        ty = tail(head(ps))
        ts = (
            ("cfn(" + (xa_ffi_sig_type_key(xa_ffi_c_fn_params(ty), xa_ffi_c_fn_ret(ty)) + ")"))
            if al_truthy(xa_ffi_c_fn_ty_p(ty))
            else str(ty)
        )
        nacc = (ts if al_num_eq(al_len(acc), 0) else (acc + ("," + ts)))
        return xa_ffi_param_types_key_loop(tail(ps), nacc)

# Build a canonical structural signature key string for `(params -> ret)` (ignoring parameter names).
def xa_ffi_sig_type_key(params, rty):
    return (xa_ffi_param_types_key_loop(params, "") + ("->" + str(rty)))

# Build a deterministic deduplication key for a `(ffi-callback afn params -> ret)` descriptor.
def xa_ffi_cb_sig_key(afn, params, rty):
    return (afn + ("|" + xa_ffi_sig_type_key(params, rty)))

# Sanitize an Alien function name into a lowercase C/assembler symbol suffix for callback labels.
def xa_ffi_cb_sanitize_fn(s):
    if (stringp(s) and (al_len(s) > 0)):
        return string_downcase(xa_ffi_sanitize_param_loop(s, 0, al_len(s), ""))
    else:
        return "fn"

# Return true when `e` is a pair whose head is the (reader-downcased) symbol `nm`.
def xa_ffi_head_is_p(e, nm):
    return (pairp(e) and al_eq(head(e), nm))

# Join sanitized C parameter names of `ps` with commas (the canonical `__xa_ffi_cb` name field).
def xa_ffi_cb_names_loop(ps, idx, acc):
    if (ps is None):
        return acc
    else:
        nm = xa_ffi_c_param_name(head(head(ps)), idx)
        nacc = (nm if al_num_eq(idx, 0) else (acc + ("," + nm)))
        return xa_ffi_cb_names_loop(tail(ps), al_wrap((idx + 1)), nacc)

# Encode a parsed `(ffi-callback afn params rty)` into the opaque canonical `(__xa_ffi_cb "afn" "names" "sig")` form.
def xa_ffi_cb_encode(cb):
    return [
        sym("__xa_ffi_cb"),
        nth(1, cb),
        xa_ffi_cb_names_loop(nth(2, cb), 0, ""),
        xa_ffi_sig_type_key(nth(2, cb), nth(3, cb))
    ]

# Return true when `e` is a canonical `(__xa_ffi_cb "afn" "names" "sig")` form with three string operands.
def xa_ffi_cb_canon_p(e):
    return (
        (
            al_bool(al_num_eq(xa_ffi_list_len(e), 4)) and
            (stringp(nth(1, e)) and (stringp(nth(2, e)) and stringp(nth(3, e))))
        )
        if al_truthy(xa_ffi_head_is_p(e, sym("__xa_ffi_cb")))
        else None
    )

# Split string `s` on byte `sep` from index `i`, collecting the reversed field list into `acc`.
def xa_ffi_split_loop(s, sep, i, start, n, acc):
    if (i >= n):
        return reverse(cons(al_sub(s, start, n), acc))
    elif al_num_eq(al_at(s, i), sep):
        return xa_ffi_split_loop(s, sep, al_wrap((i + 1)), al_wrap((i + 1)), n, cons(al_sub(s, start, i), acc))
    else:
        return xa_ffi_split_loop(s, sep, al_wrap((i + 1)), start, n, acc)

# Split string `s` on byte `sep`, returning nil for the empty string.
def xa_ffi_split(s, sep):
    if al_num_eq(al_len(s), 0):
        return None
    else:
        return xa_ffi_split_loop(s, sep, 0, 0, al_len(s), None)

# Zip callback parameter names and atomic type strings into `((name . ty) ...)`, failing closed on mismatch.
def xa_ffi_cb_zip_loop(names, tys, acc):
    if ((names is None) and (tys is None)):
        return reverse(acc)
    elif ((names is None) or (tys is None)):
        raise RuntimeError("FFI error: malformed internal ffi-callback descriptor")
    elif (xa_ffi_atomic_param_type_valid_p(head(tys)) is None):
        raise RuntimeError(("FFI error: invalid ffi-callback parameter type " + head(tys)))
    else:
        return xa_ffi_cb_zip_loop(tail(names), tail(tys), cons(cons(head(names), head(tys)), acc))

# Decode a canonical `(__xa_ffi_cb ...)` form back into the parsed `(ffi-callback afn params rty)` shape.
def xa_ffi_cb_decode(e):
    afn = nth(1, e)
    sig = nth(3, e)
    ai = string_find(sig, "->", 0)
    if ((ai is None) or (ai < 0)):
        raise RuntimeError("FFI error: malformed internal ffi-callback signature")
    else:
        tys = xa_ffi_split(al_sub(sig, 0, ai), 44)
        rty = al_sub(sig, al_wrap((ai + 2)), al_len(sig))
        ps = xa_ffi_cb_zip_loop(xa_ffi_split(nth(2, e), 44), tys, None)
        if (xa_ffi_ret_type_valid_p(rty) is None):
            raise RuntimeError(("FFI error: invalid ffi-callback return type " + rty))
        else:
            return [sym("ffi-callback"), afn, ps, rty]

# Push elements of proper list `xs` onto worklist `stk` in left-to-right evaluation order.
def xa_ffi_push_list_ltr(xs, stk):
    if (xs is None):
        return stk
    else:
        return xa_ffi_push_list_ltr(tail(xs), cons(head(xs), stk))

# Push every element (including an improper dotted tail) of `xs` onto worklist `stk`.
def xa_ffi_push_any(xs, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xa_ffi_push_any(tail(xs), cons(head(xs), stk))
    else:
        return cons(xs, stk)

# Iteratively test whether any raw `(ffi-callback ...)` form occurs outside quoted data in worklist `stk`.
def xa_ffi_cb_has_p(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_ffi_cb_has_p(rem)
        elif (al_truthy(xa_ffi_head_is_p(e, sym("quote"))) or
            al_truthy(xa_ffi_head_is_p(e, sym("__xa_vec_lit")))):
            return xa_ffi_cb_has_p(rem)
        elif al_truthy(xa_ffi_head_is_p(e, sym("ffi-callback"))):
            return True
        else:
            return xa_ffi_cb_has_p(xa_ffi_push_any(e, rem))

# Rewrite one expression, replacing raw `(ffi-callback ...)` forms in expression positions by canonical `__xa_ffi_cb`
# forms (binders, `case` keys and quoted data are never rewritten); returns `(expr . afns)`.
def xa_ffi_cb_rw_expr(e, afns):
    if (pairp(e) is None):
        return cons(e, afns)
    elif (al_truthy(xa_ffi_head_is_p(e, sym("quote"))) or
        al_truthy(xa_ffi_head_is_p(e, sym("__xa_vec_lit")))):
        return cons(e, afns)
    elif al_truthy(xa_ffi_head_is_p(e, sym("ffi-callback"))):
        cb = xa_ffi_parse_callback(e)
        return cons(xa_ffi_cb_encode(cb), cons(nth(1, cb), afns))
    elif ((al_truthy(xa_ffi_head_is_p(e, sym("let"))) or al_truthy(xa_ffi_head_is_p(e, sym("let*")))) and
        pairp(tail(e))):
        rb = xa_ffi_cb_rw_bnds(nth(1, e), None, afns)
        rr = xa_ffi_cb_rw_list(tail(tail(e)), None, tail(rb))
        return cons(cons(head(e), cons(head(rb), head(rr))), tail(rr))
    elif ((al_truthy(xa_ffi_head_is_p(e, sym("lambda"))) or
            al_truthy(xa_ffi_head_is_p(e, sym("mv-let"))) or
            al_truthy(xa_ffi_head_is_p(e, sym("__xa_setq")))) and
        pairp(tail(e))):
        rr = xa_ffi_cb_rw_list(tail(tail(e)), None, afns)
        return cons(cons(head(e), cons(nth(1, e), head(rr))), tail(rr))
    elif (al_truthy(xa_ffi_head_is_p(e, sym("case"))) and pairp(tail(e))):
        rk = xa_ffi_cb_rw_list([nth(1, e)], None, afns)
        rc = xa_ffi_cb_rw_clauses(tail(tail(e)), True, None, tail(rk))
        return cons(cons(head(e), cons(head(head(rk)), head(rc))), tail(rc))
    elif al_truthy(xa_ffi_head_is_p(e, sym("cond"))):
        rc = xa_ffi_cb_rw_clauses(tail(e), None, None, afns)
        return cons(cons(head(e), head(rc)), tail(rc))
    else:
        return xa_ffi_cb_rw_list(e, None, afns)

# Rewrite `let`/`let*` bindings: binder names and type annotations are kept, only each binding's RHS is rewritten.
def xa_ffi_cb_rw_bnds(bnds, out, afns):
    if (bnds is None):
        return cons(reverse(out), afns)
    elif (pairp(bnds) is None):
        return cons(xa_ffi_append_tail(reverse(out), bnds), afns)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and (xa_ffi_list_len(b) >= 2)):
            rb = reverse(b)
            rr = xa_ffi_cb_rw_expr(head(rb), afns)
            return xa_ffi_cb_rw_bnds(tail(bnds), cons(reverse(cons(head(rr), tail(rb))), out), tail(rr))
        else:
            return xa_ffi_cb_rw_bnds(tail(bnds), cons(b, out), afns)

# Rewrite `case` (`keep-head` t: clause keys kept) or `cond` (every clause element is an expression) clauses.
def xa_ffi_cb_rw_clauses(cls, keep_head, out, afns):
    if (cls is None):
        return cons(reverse(out), afns)
    elif (pairp(cls) is None):
        return cons(xa_ffi_append_tail(reverse(out), cls), afns)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_ffi_cb_rw_clauses(tail(cls), keep_head, cons(cl, out), afns)
        elif al_truthy(keep_head):
            rr = xa_ffi_cb_rw_list(tail(cl), None, afns)
            return xa_ffi_cb_rw_clauses(tail(cls), keep_head, cons(cons(head(cl), head(rr)), out), tail(rr))
        else:
            rr = xa_ffi_cb_rw_list(cl, None, afns)
            return xa_ffi_cb_rw_clauses(tail(cls), keep_head, cons(head(rr), out), tail(rr))

# Rewrite each element of (possibly improper) list `xs` via `xa-ffi-cb-rw-expr`, accumulating reversed output.
def xa_ffi_cb_rw_list(xs, out, afns):
    if (xs is None):
        return cons(reverse(out), afns)
    elif pairp(xs):
        r = xa_ffi_cb_rw_expr(head(xs), afns)
        return xa_ffi_cb_rw_list(tail(xs), cons(head(r), out), tail(r))
    else:
        r = xa_ffi_cb_rw_expr(xs, afns)
        return cons(xa_ffi_append_tail(reverse(out), head(r)), tail(r))

# Rebuild proper list `xs` with improper dotted tail `tl` (used for dotted forms during callback rewriting).
def xa_ffi_append_tail(xs, tl):
    if (xs is None):
        return tl
    else:
        return xa_ffi_append_tail_loop(reverse(xs), tl)

# Tail-recursively cons reversed elements `rxs` onto tail `acc`.
def xa_ffi_append_tail_loop(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_ffi_append_tail_loop(tail(rxs), cons(head(rxs), acc))

# Rewrite all raw `(ffi-callback ...)` forms in expression list `body`; returns `(new-body . target-fn-names)`.
def xa_ffi_cb_rewrite_body(body):
    if (xa_ffi_cb_has_p(xa_ffi_push_any(body, None)) is None):
        return cons(body, None)
    else:
        return xa_ffi_cb_rw_list(body, None, None)

# Iteratively walk expression worklist `stk` to collect and deduplicate callback descriptors `(lbl afn ps rty)`.
def xa_ffi_collect_cbs_loop(stk, seen, idx, acc):
    if (stk is None):
        return cons(reverse(acc), seen)
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_ffi_collect_cbs_loop(rem, seen, idx, acc)
        elif (al_truthy(xa_ffi_head_is_p(e, sym("quote"))) or
            al_truthy(xa_ffi_head_is_p(e, sym("__xa_vec_lit")))):
            return xa_ffi_collect_cbs_loop(rem, seen, idx, acc)
        elif al_truthy(xa_ffi_cb_canon_p(e)):
            cb = xa_ffi_cb_decode(e)
            afn = nth(1, cb)
            ps = nth(2, cb)
            rty = nth(3, cb)
            key = xa_ffi_cb_sig_key(afn, ps, rty)
            if (key in seen):
                return xa_ffi_collect_cbs_loop(rem, seen, idx, acc)
            else:
                lbl = ("__alien_cb_" + (str(idx) + ("_" + xa_ffi_cb_sanitize_fn(afn))))
                desc = [lbl, afn, ps, rty]
                return xa_ffi_collect_cbs_loop(rem, map_put(seen, key, lbl), al_wrap((idx + 1)), cons(desc, acc))
        else:
            return xa_ffi_collect_cbs_loop(xa_ffi_push_any_ltr(e, rem), seen, idx, acc)

# Push all elements (and any dotted tail) of `xs` onto `stk` so they pop in left-to-right order.
def xa_ffi_push_any_ltr(xs, stk):
    return xa_ffi_push_list_ltr(xa_ffi_push_any(xs, None), stk)

# Collect expression roots from all compiled functions in `funord` followed by top-level forms `tops`.
def xa_ffi_cmod_all_exprs_loop(names, funs, acc):
    if (names is None):
        return acc
    else:
        hit = xa_sb_get(head(names), funs)
        if (hit is None):
            return xa_ffi_cmod_all_exprs_loop(tail(names), funs, acc)
        else:
            return xa_ffi_cmod_all_exprs_loop(tail(names), funs, xa_ffi_push_list_ltr(nth(3, tail(hit)), acc))

# Collect `(descs . key-to-label-map)` deterministically across all functions and top-level forms in `cmod`.
def xa_ffi_collect_callbacks_full(cmod):
    if ((cmod is None) or (xa_ffi_cmod_cb_used_p(cmod) is None)):
        return cons(None, {})
    else:
        fexprs = xa_ffi_cmod_all_exprs_loop(xa_cmod_xcmfunord(cmod), xa_cmod_xcmfuns(cmod), None)
        all_rev = xa_ffi_push_list_ltr(xa_cmod_xcmtops(cmod), fexprs)
        stk0 = reverse(all_rev)
        return xa_ffi_collect_cbs_loop(stk0, {}, 0, None)

# Return true when the scanner recorded at least one `ffi-callback` in `cmod` (the `" ?ffi_cb_used"` stypes marker).
def xa_ffi_cmod_cb_used_p(cmod):
    tt = xa_cmod_typtbl(cmod)
    return (
        pairp(tt) and
        (pairp(tail(tt)) and al_bool((not (xa_sb_get_val(" ?ffi_cb_used", head(tail(tt))) is None))))
    )

# Collect `(descs . key-to-label-map)` deterministically from a raw top-level form list (AIR forms-lowering path).
def xa_ffi_collect_callbacks_forms(forms):
    return xa_ffi_collect_cbs_loop(forms, {}, 0, None)

# Build a map from `(xa-ffi-cb-sig-key afn params rty)` to `"__alien_cb_<N>_<fn>"` for `cmod`.
def xa_ffi_collect_callback_map(cmod):
    return tail(xa_ffi_collect_callbacks_full(cmod))

# Return the callback label for parsed callback `cb` from key map `cb-map`, or nil when unregistered.
def xa_ffi_cb_label_of(cb, cb_map):
    if (cb_map is None):
        return None
    else:
        return cb_map.get(xa_ffi_cb_sig_key(nth(1, cb), nth(2, cb), nth(3, cb)))

# Convert internal `((name . ty) ...)` callback params into the frozen `((name ty) ...)` descriptor format.
def xa_ffi_cb_params_2list(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_ffi_cb_params_2list(tail(ps), cons([head(head(ps)), tail(head(ps))], acc))

# Convert internal callback descriptors into the frozen `(cb-label alien-fn-name ((name ty) ...) ret-ty)` format.
def xa_ffi_cb_descs_frozen(ds, acc):
    if (ds is None):
        return reverse(acc)
    else:
        d = head(ds)
        return xa_ffi_cb_descs_frozen(tail(ds), cons([nth(0, d), nth(1, d), xa_ffi_cb_params_2list(nth(2, d), None), nth(3, d)], acc))

# Check every callback parameter type against the target Alien function's normalized and raw parameter types,
# enforcing `--strict-c-abi` 64-bit integer soundness when `strict-p` is non-nil.
def xa_ffi_check_cb_params_loop_opts(ffi_ps, norm_ps, raw_ps, idx, afn, strict_p):
    if (ffi_ps is None):
        return True
    else:
        fty = tail(head(ffi_ps))
        nty = (head(norm_ps) if pairp(norm_ps) else 0)
        rty = (head(raw_ps) if pairp(raw_ps) else None)
        if (al_truthy(strict_p) and al_truthy(xa_ffi_strict_i64_narrow_p(fty, nty, rty))):
            return xa_ffi_strict_i64_err(("ffi-callback " + afn), idx, afn, rty)
        elif al_truthy(xa_ffi_alien_type_compat_p(fty, nty, rty, None)):
            return xa_ffi_check_cb_params_loop_opts(tail(ffi_ps), (tail(norm_ps) if pairp(norm_ps) else None), (tail(raw_ps) if pairp(raw_ps) else None), al_wrap((idx + 1)), afn, strict_p)
        else:
            raise RuntimeError(("FFI error in ffi-callback " + (afn + (": parameter " + (str(idx) + (" of " + (afn + (" is incompatible with FFI type " + fty))))))))

# Check every callback parameter type against the target Alien function's normalized and raw parameter types.
def xa_ffi_check_cb_params_loop(ffi_ps, norm_ps, raw_ps, idx, afn):
    return xa_ffi_check_cb_params_loop_opts(ffi_ps, norm_ps, raw_ps, idx, afn, None)

# Validate all collected callback descriptors against their target top-level Alien `def` functions.
def xa_ffi_validate_callbacks_loop(cbs, mod, isa, funs, ftypes, stypes, utbl):
    if (cbs is None):
        return True
    else:
        d = head(cbs)
        afn = nth(1, d)
        ps = nth(2, d)
        rty = nth(3, d)
        _rok = xa_ffi_check_abi_regs(ps, isa, ("ffi-callback " + afn))
        frec = xa_sb_get_val(afn, funs)
        if (frec is None):
            raise RuntimeError(("FFI error in ffi-callback: target must be a defined top-level def function: " + afn))
        elif (not al_truthy(xa_ffi_fixed_target_p(afn, frec, stypes))):
            raise RuntimeError(("FFI error in ffi-callback: target must have fixed arity (no &rest or &optional): " + afn))
        elif ((not (xa_sb_get_val((" ?gfntp:" + afn), stypes) is None)) or
            (not (xa_sb_get_val((" ?gfneff:" + afn), stypes) is None))):
            raise RuntimeError(("FFI error in ffi-callback: target function " + (afn + " cannot be generic")))
        elif al_truthy((
            lambda rc:
                (numberp(rc) and al_bool((not al_num_eq(rc, 1))))
        )(xa_cmod_declared_retcnt(afn, mod))):
            raise RuntimeError(("FFI error in ffi-callback: target function " + (afn + " cannot return multiple values")))
        elif (not al_num_eq(nth(1, frec), xa_ffi_list_len(ps))):
            raise RuntimeError(("FFI error in ffi-callback: arity mismatch for " + (afn + (" (expected " + (str(nth(1, frec)) + (", got " + (str(xa_ffi_list_len(ps)) + ")")))))))
        elif (not (xa_sb_get_val(afn, utbl) is None)):
            raise RuntimeError(("FFI error in ffi-callback: target function " + (afn + " cannot use affine !T types")))
        else:
            ft = (None if (ftypes is None) else xa_sb_get_val(afn, ftypes))
            norm_ps = (head(ft) if pairp(ft) else None)
            norm_ret = (tail(ft) if pairp(ft) else 0)
            raw_rec = (None if (stypes is None) else xa_sb_get_val((" ?ffi_raw:" + afn), stypes))
            raw_ps = (head(raw_rec) if pairp(raw_rec) else None)
            raw_ret = (tail(raw_rec) if pairp(raw_rec) else None)
            _pok = xa_ffi_check_cb_params_loop_opts(ps, norm_ps, raw_ps, 0, afn, xa_cmod_strict_c_abi_p(mod))
            if (xa_ffi_alien_type_compat_p(rty, norm_ret, raw_ret, True) is None):
                raise RuntimeError(("FFI error in ffi-callback " + (afn + (": return type of " + (afn + (" is incompatible with FFI type " + rty))))))
            else:
                return xa_ffi_validate_callbacks_loop(tail(cbs), mod, isa, funs, ftypes, stypes, utbl)

# Find callback-typed parameters that require static call-site verification.
def xa_ffi_has_c_fn_param_p(ps):
    return (
        al_or(xa_ffi_c_fn_ty_p(tail(head(ps))), lambda: xa_ffi_has_c_fn_param_p(tail(ps)))
        if pairp(ps)
        else None
    )

# Map every extern-c Alien name to its complete parameter list: the call-site checker verifies c-fn arguments of direct
# calls and rejects any extern-c binding used as a first-class value.
def xa_ffi_extern_params_map_loop(exts, tbl):
    if (exts is None):
        return tbl
    else:
        d = head(exts)
        return xa_ffi_extern_params_map_loop(tail(exts), map_put(tbl, xa_ffi_ext_alien_name(d), xa_ffi_ext_params(d)))

# Reject extern-c binding nm used as a value: it names a C symbol with no closure object, so it can only be called
# directly (a direct call is also what lets the checker verify c-fn callback arguments).
def xa_ffi_first_class_extern_err(nm, ps):
    if al_truthy(xa_ffi_has_c_fn_param_p(ps)):
        raise RuntimeError(("FFI error: extern-c with c-fn parameters requires a direct call: " + nm))
    else:
        raise RuntimeError(("FFI error: extern-c " + (nm + " is not a first-class function value; call it directly (wrap the call in a lambda or def to pass it as a function)")))

# Raise the standard callback signature mismatch error for parameter `idx` of extern-c `ext-name`.
def xa_ffi_cb_mismatch_err(ext_name, idx, cb, exp_ps, exp_rty):
    raise RuntimeError(("FFI error in call to extern-c " + (ext_name + (" parameter " + (str(idx) + (": ffi-callback signature mismatch (got " + (xa_ffi_sig_type_key(nth(2, cb), nth(3, cb)) + (", expected " + (xa_ffi_sig_type_key(exp_ps, exp_rty) + ")")))))))))

# Collect the possible result expressions of a cond with an unshadowed final `t` clause.
def xa_ffi_cb_cond_results(cls, env, acc):
    if ((cls is None) or (not pairp(head(cls)))):
        return None
    else:
        cl = head(cls)
        res = xa_ffi_last_elem(cl)
        out = cons(res, acc)
        if (tail(cls) is None):
            if (al_eq(head(cl), True) and (not ("t" in env))):
                return out
            else:
                return None
        else:
            return xa_ffi_cb_cond_results(tail(cls), env, out)

# Prove every possible result has one known callback ABI; nil means this flow cannot be checked.
def xa_ffi_cb_prove_loop(stk, env, proven):
    if (stk is None):
        return proven
    else:
        e = head(stk)
        rem = tail(stk)
        cb = (xa_ffi_cb_decode(e) if al_truthy(xa_ffi_cb_canon_p(e)) else (env.get(str(e)) if (symbolp(e) and (not (e is None)) and (str(e) in env)) else None))
        if pairp(cb):
            if ((proven is None) or
                al_truthy(xa_ffi_sigs_equal_p(nth(2, cb), nth(3, cb), nth(2, proven), nth(3, proven)))):
                return xa_ffi_cb_prove_loop(rem, env, cb)
            else:
                return None
        elif (pairp(e) and al_eq(head(e), sym("if")) and al_num_eq(xa_ffi_list_len(e), 4)):
            return xa_ffi_cb_prove_loop(cons(nth(2, e), cons(nth(3, e), rem)), env, proven)
        elif (pairp(e) and al_eq(head(e), sym("cond"))):
            rs = xa_ffi_cb_cond_results(tail(e), env, None)
            if al_truthy(rs):
                return xa_ffi_cb_prove_loop(xa_rev_prepend(rs, rem), env, proven)
            else:
                return None
        else:
            return None

# Require a proven callback ABI at each c-fn parameter, not merely an integer address.
def xa_ffi_check_ext_call_args(ext_name, args, params, idx, cb_env):
    if ((args is None) or (params is None)):
        return True
    else:
        arg = head(args)
        fty = tail(head(params))
        if al_truthy(xa_ffi_c_fn_ty_p(fty)):
            exp_ps = xa_ffi_c_fn_params(fty)
            exp_rty = xa_ffi_c_fn_ret(fty)
            cb = xa_ffi_cb_prove_loop([arg], cb_env, None)
            if (al_truthy(xa_ffi_head_is_p(arg, sym("lambda"))) or al_truthy(xa_ffi_head_is_p(arg, sym("fn")))):
                raise RuntimeError(("FFI error in call to extern-c " + (ext_name + (" parameter " + (str(idx) + ": lambda/closure cannot be passed as c-fn callback; use (ffi-callback top-level-fn ...)")))))
            elif (cb is None):
                raise RuntimeError(("FFI error in call to extern-c " + (ext_name + (" parameter " + (str(idx) + ": ffi-callback passed to c-fn parameter must be statically known on every path")))))
            elif (not al_truthy(xa_ffi_sigs_equal_p(nth(2, cb), nth(3, cb), exp_ps, exp_rty))):
                return xa_ffi_cb_mismatch_err(ext_name, idx, cb, exp_ps, exp_rty)
            else:
                return xa_ffi_check_ext_call_args(ext_name, tail(args), tail(params), al_wrap((idx + 1)), cb_env)
        else:
            return xa_ffi_check_ext_call_args(ext_name, tail(args), tail(params), al_wrap((idx + 1)), cb_env)

# Pair each initializer with its actual lexical scope and record proven, immutable callback aliases.
def xa_ffi_cb_env_bind_loop(bnds, cur_env, orig_env, seq_p, stk):
    if (pairp(bnds) is None):
        return cons(cur_env, stk)
    else:
        b = head(bnds)
        if (pairp(b) and symbolp(head(b)) and (not (head(b) is None)) and pairp(tail(b))):
            vn = str(head(b))
            rhs = xa_ffi_last_elem(b)
            lookup_env = (cur_env if al_truthy(seq_p) else orig_env)
            mutated = cur_env.get(sym("ffi-mutated"))
            cb = (None if al_truthy(xa_avl_get(vn, mutated)) else xa_ffi_cb_prove_loop([rhs], lookup_env, None))
            nenv = map_put(cur_env, vn, (cb if al_truthy(cb) else True))
            return xa_ffi_cb_env_bind_loop(tail(bnds), nenv, orig_env, seq_p, cons(cons(rhs, lookup_env), stk))
        elif (symbolp(b) and (not (b is None))):
            return xa_ffi_cb_env_bind_loop(tail(bnds), map_put(cur_env, str(b), True), orig_env, seq_p, stk)
        else:
            return xa_ffi_cb_env_bind_loop(tail(bnds), cur_env, orig_env, seq_p, stk)

# Mark every symbol bound by a lambda/def/mv-let parameter list as a plain (non-callback) local in `env`.
def xa_ffi_cb_env_unbind_params(ps, env):
    if (ps is None):
        return env
    elif symbolp(ps):
        return map_put(env, str(ps), True)
    elif pairp(ps):
        p = head(ps)
        nm = (p if symbolp(p) else (head(p) if (pairp(p) and symbolp(head(p))) else None))
        return xa_ffi_cb_env_unbind_params(tail(ps), (env if (nm is None) else map_put(env, str(nm), True)))
    else:
        return env

# Push `(expr . cb-env)` items for a list of expressions onto the call-site checker worklist.
def xa_ffi_push_env_exprs(xs, cb_env, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xa_ffi_push_env_exprs(tail(xs), cb_env, cons(cons(head(xs), cb_env), stk))
    else:
        return cons(cons(xs, cb_env), stk)

# Reject a callback form whose target name is shadowed by a local binding (closures can never be C callbacks).
def xa_ffi_check_cb_target_local(e, cb_env):
    cb = xa_ffi_cb_decode(e)
    if (nth(1, cb) in cb_env):
        raise RuntimeError(("FFI error in ffi-callback: target " + (nth(1, cb) + " is a local binding (lambdas/closures are not allowed); it must name a top-level def function")))
    else:
        return True

# Iteratively verify all call sites in `stk` (the scanner has already expanded `->>` into direct calls): `c-fn`
# callback signatures at `extern-c` calls, callback targets, and that every extern-c binding is only called directly.
def xa_ffi_check_cb_calls_loop(stk, ext_map):
    if (stk is None):
        return True
    else:
        item = head(stk)
        e = head(item)
        cb_env = tail(item)
        rem = tail(stk)
        if (pairp(e) is None):
            if (symbolp(e) and (not (e is None)) and (str(e) in ext_map) and (not (str(e) in cb_env))):
                return xa_ffi_first_class_extern_err(str(e), ext_map.get(str(e)))
            else:
                return xa_ffi_check_cb_calls_loop(rem, ext_map)
        else:
            hd = head(e)
            args = tail(e)
            if ((symbolp(hd) is None) or (hd is None)):
                return xa_ffi_check_cb_calls_loop(xa_ffi_push_env_exprs(e, cb_env, rem), ext_map)
            else:
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_ffi_check_cb_calls_loop(rem, ext_map)
                elif al_truthy(xa_ffi_cb_canon_p(e)):
                    _ok = xa_ffi_check_cb_target_local(e, cb_env)
                    return xa_ffi_check_cb_calls_loop(rem, ext_map)
                elif (al_equal(hn, "case") and pairp(args)):
                    return xa_ffi_check_cb_calls_loop(cons(cons(head(args), cb_env), xa_ffi_push_case_bodies(tail(args), cb_env, rem)), ext_map)
                elif al_equal(hn, "cond"):
                    return xa_ffi_check_cb_calls_loop(xa_ffi_push_env_exprs(xa_leaf_cond_push(args, None), cb_env, rem), ext_map)
                elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                    pairp(args) and
                    al_truthy(xa_ffi_list_len_ok_p(head(args)))):
                    bound = xa_ffi_cb_env_bind_loop(head(args), cb_env, cb_env, al_equal(hn, "let*"), rem)
                    return xa_ffi_check_cb_calls_loop(xa_ffi_push_env_exprs(tail(args), head(bound), tail(bound)), ext_map)
                elif (al_equal(hn, "lambda") and pairp(args)):
                    return xa_ffi_check_cb_calls_loop(xa_ffi_push_env_exprs(tail(args), xa_ffi_cb_env_unbind_params(head(args), cb_env), rem), ext_map)
                elif (al_equal(hn, "mv-let") and pairp(args) and pairp(tail(args))):
                    return xa_ffi_check_cb_calls_loop(cons(
                        cons(nth(1, args), cb_env),
                        xa_ffi_push_env_exprs(tail(tail(args)), xa_ffi_cb_env_unbind_params(head(args), cb_env), rem)
                    ), ext_map)
                elif ((str(hd) in ext_map) and (not (str(hd) in cb_env))):
                    _ok = xa_ffi_check_ext_call_args(str(hd), args, ext_map.get(str(hd)), 0, cb_env)
                    return xa_ffi_check_cb_calls_loop(xa_ffi_push_env_exprs(args, cb_env, rem), ext_map)
                else:
                    return xa_ffi_check_cb_calls_loop(xa_ffi_push_env_exprs(args, cb_env, rem), ext_map)

# Push the body expressions (never the keys) of every `case` clause onto the checker worklist.
def xa_ffi_push_case_bodies(cls, cb_env, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        return xa_ffi_push_case_bodies(tail(cls), cb_env, (xa_ffi_push_env_exprs(tail(cl), cb_env, stk) if pairp(cl) else stk))

# Return true when `xs` is a proper (possibly empty) list.
def xa_ffi_list_len_ok_p(xs):
    return al_bool((xa_ffi_list_len(xs) >= 0))

# Collect the top-level function bodies of `mod` into checker worklist items paired with an empty callback env.
def xa_ffi_cmod_env_items_loop(names, funs, acc):
    if (names is None):
        return acc
    else:
        hit = xa_sb_get(head(names), funs)
        if (hit is None):
            return xa_ffi_cmod_env_items_loop(tail(names), funs, acc)
        else:
            frec = tail(hit)
            body = nth(3, frec)
            env0 = xa_ffi_cb_env_unbind_params(nth(2, frec), xa_ffi_cb_body_env(body))
            return xa_ffi_cmod_env_items_loop(tail(names), funs, xa_ffi_push_env_exprs(body, env0, acc))

# Conservatively forget aliases of any names assigned within the same function or top-level body.
def xa_ffi_cb_body_env(body):
    return map_put({}, sym("ffi-mutated"), xa_typ_scan_mset_loop(body, None))

# Check all functions and top-level expressions of a module with callbacks or extern-c declarations.
def xa_ffi_check_callback_call_sites(mod, exts, cbs):
    ext_map = xa_ffi_extern_params_map_loop(exts, {})
    if ((cbs is None) and al_num_eq(al_len(ext_map), 0)):
        return True
    else:
        tops = xa_cmod_xcmtops(mod)
        fitems = xa_ffi_cmod_env_items_loop(xa_cmod_xcmfunord(mod), xa_cmod_xcmfuns(mod), None)
        return xa_ffi_check_cb_calls_loop(xa_ffi_push_env_exprs(tops, xa_ffi_cb_body_env(tops), fitems), ext_map)

# Return the last element of non-empty proper list `xs` (the RHS of a plain or typed `let` binding).
def xa_ffi_last_elem(xs):
    if (pairp(tail(xs)) is None):
        return head(xs)
    else:
        return xa_ffi_last_elem(tail(xs))

# Reject callbacks outside object mode and check targets and call sites before dead code can be removed.
def xa_ffi_check_callbacks_early(mod):
    cbs = head(xa_ffi_collect_callbacks_full(mod))
    ffi = xa_cmod_ffi(mod)
    exts = (head(ffi) if pairp(ffi) else None)
    if (cbs is None):
        if (exts is None):
            return True
        else:
            return xa_ffi_check_callback_call_sites(mod, exts, None)
    elif (not al_truthy(xa_cmod_out_obj_p(mod))):
        raise RuntimeError("FFI error: ffi-callback requires --out-obj <path.o>")
    else:
        td = xa_cmod_target_desc(mod)
        isa = (None if (td is None) else xa_tgt_isa(td))
        tt = xa_cmod_typtbl(mod)
        ftypes = (None if (tt is None) else head(tt))
        stypes = (None if (tt is None) else head(tail(tt)))
        _v = xa_ffi_validate_callbacks_loop(cbs, mod, isa, xa_cmod_xcmfuns(mod), ftypes, stypes, None)
        return xa_ffi_check_callback_call_sites(mod, exts, cbs)

# Run full §2.1, §3.3, and §6 static validation for FFI declarations, callbacks, `--lib-prefix`, target-denied caps, and `--out-elf` gates.
def xa_ffi_validate_mod(mod):
    td = xa_cmod_target_desc(mod)
    isa = xa_tgt_isa(td)
    sym_pfx = xa_tgt_sym_pfx(td)
    out_obj_p = xa_cmod_out_obj_p(mod)
    lib_p = xa_cmod_lib_mode_p(mod)
    lib_pfx = xa_cmod_lib_prefix(mod)
    ffi = xa_cmod_ffi(mod)
    exts = (head(ffi) if pairp(ffi) else None)
    exps = (tail(ffi) if pairp(ffi) else None)
    cbs = head(xa_ffi_collect_callbacks_full(mod))
    if (xa_ffi_lib_prefix_valid_p(lib_pfx) is None):
        raise RuntimeError(("FFI error: invalid --lib-prefix identifier: " + str(lib_pfx)))
    elif (al_truthy(lib_p) and (not (xa_ffi_lib_prefix_reserved_why(lib_pfx) is None))):
        raise RuntimeError(("FFI error: --lib-prefix " + (lib_pfx + (" is reserved: " + xa_ffi_lib_prefix_reserved_why(lib_pfx)))))
    elif (al_truthy(lib_p) and (not al_truthy(out_obj_p))):
        raise RuntimeError("Target error: --lib requires --out-obj <path.o>")
    elif (al_truthy(lib_p) and (not (xa_cmod_xcmglobord(mod) is None))):
        raise RuntimeError("FFI error: --lib mode forbids mutable defvar globals")
    elif ((not al_truthy(out_obj_p)) and (not (exts is None))):
        raise RuntimeError("FFI error: extern-c requires --out-obj <path.o> (not supported in static --out-elf mode)")
    elif ((not al_truthy(out_obj_p)) and (not (exps is None))):
        raise RuntimeError("FFI error: export-c requires --out-obj <path.o> (not supported in static --out-elf mode)")
    elif ((not al_truthy(out_obj_p)) and (not (cbs is None))):
        raise RuntimeError("FFI error: ffi-callback requires --out-obj <path.o> (not supported in static --out-elf mode)")
    else:
        eff_deny = xa_caps_eff_deny_mask(mod)
        _dok = (
            True
            if al_num_eq(eff_deny, 0)
            else xa_ffi_check_denied_caps_loop(xa_cmod_xcmfunord(mod), xa_cmod_fncaps(mod), eff_deny)
        )
        has_ffi = (
            True
            if (not (exts is None))
            else (True if (not (exps is None)) else (True if (not (cbs is None)) else lib_p))
        )
        if (has_ffi is None):
            return mod
        else:
            t0 = xa_ffi_seed_sym_map(["main", "_start"], sym_pfx, sym("reserved"), {})
            t1 = xa_ffi_seed_sym_map(xa_ffi_lifecycle_names(lib_pfx), sym_pfx, sym("lifecycle"), t0)
            t2 = xa_ffi_validate_externs_loop(exts, isa, sym_pfx, xa_cmod_xcmfuns(mod), t1)
            tt = xa_cmod_typtbl(mod)
            ftypes = (None if (tt is None) else head(tt))
            stypes = (None if (tt is None) else head(tail(tt)))
            pal_imports = (None if (exps is None) else xa_air_rt_pal_import_names())
            _t3 = xa_ffi_validate_exports_loop(exps, mod, isa, sym_pfx, xa_cmod_xcmfuns(mod), ftypes, stypes, xa_cmod_utbl(mod), pal_imports, t2)
            _t4 = xa_ffi_validate_callbacks_loop(cbs, mod, isa, xa_cmod_xcmfuns(mod), ftypes, stypes, xa_cmod_utbl(mod))
            _t5 = (
                True
                if ((exts is None) and (cbs is None))
                else xa_ffi_check_callback_call_sites(mod, exts, cbs)
            )
            return mod

# Tail-recursively collect and parse `(extern-c ...)` and `(export-c ...)` forms from a top-level form list.
def xa_ffi_collect_decls_loop(forms, exts, exps):
    if (forms is None):
        return cons(reverse(exts), reverse(exps))
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "extern-c"):
                return xa_ffi_collect_decls_loop(rem, cons(xa_ffi_parse_extern(f), exts), exps)
            elif al_equal(hn, "export-c"):
                return xa_ffi_collect_decls_loop(rem, exts, cons(xa_ffi_parse_export(f), exps))
            else:
                return xa_ffi_collect_decls_loop(rem, exts, exps)
        else:
            return xa_ffi_collect_decls_loop(rem, exts, exps)

# Collect and parse all `(extern-c ...)` and `(export-c ...)` declarations from `forms`, returning `(externs . exports)`.
def xa_ffi_collect_decls(forms):
    return xa_ffi_collect_decls_loop(forms, None, None)

# Convert an ASCII string to uppercase for deterministic C header include guards.
def xa_ffi_upper_ascii_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        ch = (
            al_sub("ABCDEFGHIJKLMNOPQRSTUVWXYZ", al_wrap((c - 97)), al_wrap((c - 96)))
            if ((c >= 97) and (c <= 122))
            else al_sub(s, i, al_wrap((i + 1)))
        )
        return xa_ffi_upper_ascii_loop(s, al_wrap((i + 1)), n, (acc + ch))

# Return the uppercase ASCII version of string `s`.
def xa_ffi_upper_ascii(s):
    return xa_ffi_upper_ascii_loop(s, 0, al_len(s), "")

# Map an FFI boundary type string to its C99 type spelling for `--emit-header`.
def xa_ffi_type_to_c99(ty):
    if al_equal(ty, "i64"):
        return "int64_t"
    elif al_equal(ty, "u64"):
        return "uint64_t"
    elif al_equal(ty, "i32"):
        return "int32_t"
    elif al_equal(ty, "u32"):
        return "uint32_t"
    elif al_equal(ty, "f64"):
        return "double"
    elif al_equal(ty, "f32"):
        return "float"
    elif al_equal(ty, "bool"):
        return "bool"
    elif al_equal(ty, "c-ptr"):
        return "void *"
    elif al_equal(ty, "c-str"):
        return "const char *"
    elif al_equal(ty, "c-bytes"):
        return "const uint8_t *"
    elif al_equal(ty, "void"):
        return "void"
    else:
        raise RuntimeError(("FFI error: unknown FFI type for C99 header: " + str(ty)))

# Recognize C/C++ keywords, predefined tokens and names supplied by the header's standard includes.
def xa_ffi_c_keyword_p(s):
    return xa_ffi_str_in_p(s, [
        "auto",
        "break",
        "case",
        "char",
        "const",
        "continue",
        "default",
        "do",
        "double",
        "else",
        "enum",
        "extern",
        "float",
        "for",
        "goto",
        "if",
        "inline",
        "int",
        "long",
        "register",
        "restrict",
        "return",
        "short",
        "signed",
        "sizeof",
        "static",
        "struct",
        "switch",
        "typedef",
        "union",
        "unsigned",
        "void",
        "volatile",
        "while",
        "bool",
        "true",
        "false",
        "class",
        "namespace",
        "template",
        "typename",
        "new",
        "delete",
        "operator",
        "private",
        "protected",
        "public",
        "virtual",
        "this",
        "try",
        "catch",
        "throw",
        "using",
        "nullptr",
        "alignas",
        "alignof",
        "and",
        "and_eq",
        "asm",
        "bitand",
        "bitor",
        "char8_t",
        "char16_t",
        "char32_t",
        "compl",
        "concept",
        "consteval",
        "constexpr",
        "constinit",
        "const_cast",
        "co_await",
        "co_return",
        "co_yield",
        "decltype",
        "dynamic_cast",
        "explicit",
        "export",
        "friend",
        "mutable",
        "noexcept",
        "not",
        "not_eq",
        "or",
        "or_eq",
        "reinterpret_cast",
        "requires",
        "static_assert",
        "static_cast",
        "thread_local",
        "typeid",
        "wchar_t",
        "xor",
        "xor_eq",
        "NULL",
        "offsetof",
        "max_align_t",
        "ptrdiff_t",
        "size_t",
        "nullptr_t",
        "intptr_t",
        "uintptr_t",
        "intmax_t",
        "uintmax_t",
        "rsize_t"
    ])

# Recognize stdint typedef families without blocking unrelated private identifiers ending in `_t`.
def xa_ffi_c_stdint_name_p(s):
    p = xa_ffi_internal_sym_prefix(s, ["uint_fast", "int_fast", "uint_least", "int_least", "uint", "int"])
    return (
        xa_ffi_str_in_p(al_sub(s, al_len(p), al_len(s)), ["8_t", "16_t", "32_t", "64_t"])
        if al_truthy(p)
        else None
    )

# Reject implementation-reserved names and standard header macros that could change a declaration.
def xa_ffi_c_header_reserved_p(s):
    return (
        True
        if al_num_eq(al_at(s, 0), 95)
        else al_or(
            xa_ffi_c_keyword_p(s),
            lambda: al_or(
                xa_ffi_c_stdint_name_p(s),
                lambda: xa_ffi_internal_sym_prefix(s, [
                    "ALIEN_FFI_",
                    "INT8_",
                    "INT16_",
                    "INT32_",
                    "INT64_",
                    "UINT8_",
                    "UINT16_",
                    "UINT32_",
                    "UINT64_",
                    "INT_LEAST",
                    "UINT_LEAST",
                    "INT_FAST",
                    "UINT_FAST",
                    "INTPTR_",
                    "UINTPTR_",
                    "INTMAX_",
                    "UINTMAX_",
                    "PTRDIFF_",
                    "SIG_ATOMIC_",
                    "SIZE_",
                    "RSIZE_",
                    "WCHAR_",
                    "WINT_"
                ])
            )
        )
    )

# Replace non-C-identifier characters in parameter name `s` with `_` for clean C99/C++ prototypes.
def xa_ffi_sanitize_param_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        ch = (al_sub(s, i, al_wrap((i + 1))) if al_truthy(xa_ffi_c_ident_cont_p(c)) else "_")
        return xa_ffi_sanitize_param_loop(s, al_wrap((i + 1)), n, (acc + ch))

# Produce a valid, non-keyword C99/C++ parameter identifier from an Alien parameter name and index.
def xa_ffi_c_param_name(raw, idx):
    s0 = (
        xa_ffi_sanitize_param_loop(raw, 0, al_len(raw), "")
        if (stringp(raw) and (al_len(raw) > 0))
        else ("arg" + str(idx))
    )
    s1 = (s0 if al_truthy(xa_ffi_c_ident_start_p(al_at(s0, 0))) else ("p_" + s0))
    if al_truthy(xa_ffi_c_header_reserved_p(s1)):
        return ("p_" + s1)
    else:
        return s1

# Format a C99 declaration pair (`type` + `name`) without a redundant space after `*`.
def xa_ffi_c99_decl(cty, name):
    n = al_len(cty)
    if ((n > 0) and al_num_eq(al_at(cty, al_wrap((n - 1))), 42)):
        return (cty + name)
    else:
        return (cty + (" " + name))

# Suffix a colliding C99 parameter candidate with _<k> until unique in seen.
def xa_ffi_c99_dedup_param_k(cand, k, seen):
    nm = (cand + ("_" + str(k)))
    if (not (nm in seen)):
        return nm
    else:
        return xa_ffi_c99_dedup_param_k(cand, al_wrap((k + 1)), seen)

# Resolve a sanitized C99 parameter name against seen names, appending _<idx> on collision.
def xa_ffi_c99_dedup_param(base, idx, seen):
    if (not (base in seen)):
        return base
    else:
        cand = (base + ("_" + str(idx)))
        if (not (cand in seen)):
            return cand
        else:
            return xa_ffi_c99_dedup_param_k(cand, 1, seen)

# Map an FFI boundary type (atomic or `c-fn` looked up in `cb-map`) to its C99 type spelling.
def xa_ffi_type_to_c99_with_cb(ty, cb_map):
    if al_truthy(xa_ffi_c_fn_ty_p(ty)):
        key = xa_ffi_sig_type_key(xa_ffi_c_fn_params(ty), xa_ffi_c_fn_ret(ty))
        if ((not (cb_map is None)) and (key in cb_map)):
            return cb_map.get(key)
        else:
            return "void *"
    else:
        return xa_ffi_type_to_c99(ty)

# Format a typed FFI parameter list into a C99 parameter list string (emitting `"void"` when empty), resolving `c-fn` via `cb-map`.
def xa_ffi_c99_params_loop_cb(ps, idx, seen, cb_map, acc):
    if (ps is None):
        if al_num_eq(idx, 0):
            return "void"
        else:
            return acc
    else:
        p = head(ps)
        pnm0 = xa_ffi_c_param_name(head(p), idx)
        pnm = xa_ffi_c99_dedup_param(pnm0, idx, seen)
        nseen0 = map_put(seen, pnm, True)
        is_cb = al_equal(tail(p), "c-bytes")
        lnm = (xa_ffi_c99_dedup_param((pnm + "_len"), idx, nseen0) if al_truthy(is_cb) else "")
        nseen = (map_put(nseen0, lnm, True) if al_truthy(is_cb) else nseen0)
        cty = xa_ffi_type_to_c99_with_cb(tail(p), cb_map)
        decl = (
            (xa_ffi_c99_decl("const uint8_t *", pnm) + (", " + xa_ffi_c99_decl("size_t", lnm)))
            if al_truthy(is_cb)
            else xa_ffi_c99_decl(cty, pnm)
        )
        nacc = (decl if al_num_eq(idx, 0) else (acc + (", " + decl)))
        return xa_ffi_c99_params_loop_cb(tail(ps), al_wrap((idx + 1)), nseen, cb_map, nacc)

# Format a typed FFI parameter list into a C99 parameter list string (emitting `"void"` when empty).
def xa_ffi_c99_params_loop(ps, idx, seen, acc):
    return xa_ffi_c99_params_loop_cb(ps, idx, seen, None, acc)

# Generate a numbered callback typedef identifier, leaving user-exported names available unchanged.
def xa_ffi_next_cb_typedef(pfx, idx, exports):
    nm = (pfx + ("cb_" + (str(idx) + "_t")))
    if (nm in exports):
        return xa_ffi_next_cb_typedef(pfx, al_wrap((idx + 1)), exports)
    else:
        return cons(nm, al_wrap((idx + 1)))

# Collect structurally deduplicated C99 callback `typedef`s from one parameter list into `(cb-map idx lines-rev)`.
def xa_ffi_collect_cb_typedefs_params(ps, pfx, cb_map, idx, lines_rev, exports):
    if (ps is None):
        return [cb_map, idx, lines_rev]
    else:
        ty = tail(head(ps))
        if al_truthy(xa_ffi_c_fn_ty_p(ty)):
            cps = xa_ffi_c_fn_params(ty)
            crty = xa_ffi_c_fn_ret(ty)
            key = xa_ffi_sig_type_key(cps, crty)
            if (key in cb_map):
                return xa_ffi_collect_cb_typedefs_params(tail(ps), pfx, cb_map, idx, lines_rev, exports)
            else:
                td = xa_ffi_next_cb_typedef(pfx, idx, exports)
                td_name = head(td)
                ret_c = xa_ffi_type_to_c99(crty)
                ps_c = xa_ffi_c99_params_loop(cps, 0, {}, "")
                sep = (
                    ""
                    if ((al_len(ret_c) > 0) and al_num_eq(al_at(ret_c, al_wrap((al_len(ret_c) - 1))), 42))
                    else " "
                )
                line = ("typedef " + (ret_c + (sep + ("(*" + (td_name + (")(" + (ps_c + ");\n")))))))
                return xa_ffi_collect_cb_typedefs_params(tail(ps), pfx, map_put(cb_map, key, td_name), tail(td), cons(line, lines_rev), exports)
        else:
            return xa_ffi_collect_cb_typedefs_params(tail(ps), pfx, cb_map, idx, lines_rev, exports)

# Collect structurally deduplicated C99 callback `typedef`s across a list of `extern-c` or `export-c` declarations.
def xa_ffi_collect_cb_typedefs_decls(decls, pfx, cb_map, idx, lines_rev, exports):
    if (decls is None):
        return [cb_map, idx, lines_rev]
    else:
        d = head(decls)
        ps = nth(3, d)
        res = xa_ffi_collect_cb_typedefs_params(ps, pfx, cb_map, idx, lines_rev, exports)
        return xa_ffi_collect_cb_typedefs_decls(tail(decls), pfx, nth(0, res), nth(1, res), nth(2, res), exports)

# Format all `(export-c ...)` entries into C99 function prototype lines, using `cb-map` for callback typedefs and
# annotating non-zero `:on-error` sentinels with `<pfx>alien_last_error()`.
def xa_ffi_emit_exports_loop_cb_pfx(exps, cb_map, pfx, acc):
    if (exps is None):
        return acc
    else:
        d = head(exps)
        csym = xa_ffi_exp_c_sym(d)
        ps = xa_ffi_exp_params(d)
        rty = xa_ffi_exp_ret(d)
        on_err = xa_ffi_exp_on_error(d)
        ret_c = xa_ffi_type_to_c99(rty)
        ps_c = xa_ffi_c99_params_loop_cb(ps, 0, {}, cb_map, "")
        note = (
            ""
            if al_equal(on_err, 0)
            else (" /* returns " + (str(on_err) + (" on runtime/lifecycle error; inspect " + (pfx + "alien_last_error() */"))))
        )
        line = (xa_ffi_c99_decl(ret_c, csym) + ("(" + (ps_c + (");" + (note + "\n")))))
        return xa_ffi_emit_exports_loop_cb_pfx(tail(exps), cb_map, pfx, (acc + line))

# Format all `(export-c ...)` entries into C99 function prototype lines, using `cb-map` for any callback typedefs.
def xa_ffi_emit_exports_loop_cb(exps, cb_map, acc):
    return xa_ffi_emit_exports_loop_cb_pfx(exps, cb_map, "", acc)

# Format all `(export-c ...)` entries into C99 function prototype lines.
def xa_ffi_emit_exports_loop(exps, acc):
    return xa_ffi_emit_exports_loop_cb(exps, None, acc)

# Concatenate a list of strings in order into a single string.
def xa_ffi_join_strs(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_ffi_join_strs(tail(xs), (acc + head(xs)))

# Record public C export names and reject names that cannot be spelled unchanged in a portable header.
def xa_ffi_header_export_names(exports, seen):
    if (exports is None):
        return seen
    else:
        nm = xa_ffi_exp_c_sym(head(exports))
        if al_truthy(xa_ffi_c_header_reserved_p(nm)):
            raise RuntimeError(("FFI error: cannot emit header for reserved C/C++ export name: " + nm))
        else:
            return xa_ffi_header_export_names(tail(exports), map_put(seen, nm, True))

# Hex-encode ASCII prefix bytes so case-distinct prefixes (e.g. `db_` vs `DB_`) get collision-free header guards.
# local
def xa_ffi_hex_nibble(n):
    return al_sub("0123456789ABCDEF", n, al_wrap((n + 1)))

# Tail-recursively hex-encode `s` from index `i` to `n`.
# local
def xa_ffi_hex_encode_loop(s, i, n, acc):
    if (i >= n):
        return xa_ffi_join_strs(reverse(acc), "")
    else:
        b = al_at(s, i)
        hi = xa_ffi_hex_nibble(((b >> 4) & 15))
        lo = xa_ffi_hex_nibble((b & 15))
        return xa_ffi_hex_encode_loop(s, al_wrap((i + 1)), n, cons((hi + lo), acc))

# Emit the shared versioned ExtBytesRegistry v1 typedef and constants wrapped in ALIEN_EXT_BYTES_REGISTRY_V1_DEFINED.
# local
def xa_ffi_emit_eb_registry_block():
    return xa_ffi_join_strs([
        "#ifndef ALIEN_EXT_BYTES_REGISTRY_V1_DEFINED\n",
        "#define ALIEN_EXT_BYTES_REGISTRY_V1_DEFINED 1\n",
        "#define EXT_BYTES_REGISTRY_MAGIC 0x5232455854425954ULL\n",
        "#define ALIEN_EXT_BYTES_REGISTRY_MAGIC 0x5232455854425954ULL\n",
        "#define EXT_BYTES_REGISTRY_ABI_V1 1U\n",
        "#define EXT_BYTES_UNMAP_NONE 0U\n",
        "#define EXT_BYTES_UNMAP_MUNMAP 1U\n",
        "#define EXT_BYTES_REVOKE_RETRYABLE 0U\n",
        "#define EXT_BYTES_REVOKE_QUARANTINE 1U\n",
        "#define EXT_BYTES_OK 0\n",
        "#define EXT_BYTES_ERR_INVAL (-1)\n",
        "#define EXT_BYTES_ERR_BUSY (-2)\n",
        "#define EXT_BYTES_ERR_NOMEM (-3)\n",
        "#define EXT_BYTES_ERR_VA_CAP (-4)\n",
        "#define EXT_BYTES_ERR_RANGE (-5)\n",
        "#define EXT_BYTES_ERR_ALIGN (-6)\n",
        "#define EXT_BYTES_ERR_OVERLAP (-7)\n",
        "#define EXT_BYTES_ERR_OWNER_EXHAUSTED (-8)\n",
        "#define EXT_BYTES_ERR_GEN_EXHAUSTED (-9)\n",
        "#define EXT_BYTES_ERR_ACTIVE_FRAME (-10)\n",
        "#define EXT_BYTES_ERR_PINNED (-11)\n",
        "#define EXT_BYTES_ERR_INVALID_SLOT (-12)\n",
        "#define EXT_BYTES_ERR_UNMAP_FAILED (-13)\n",
        "#define EXT_BYTES_ERR_TABLE_FULL (-14)\n",
        "typedef struct ExtBytesRegistry {\n",
        "    uint64_t magic;\n",
        "    uint32_t abi_version;\n",
        "    uint32_t reg_size;\n",
        "    uint64_t va_lock;\n",
        "    uint64_t next_owner_id;\n",
        "    uint64_t next_gen;\n",
        "    uint64_t va_cap;\n",
        "    uint64_t va_reserved;\n",
        "    uint64_t r_ptr;\n",
        "    uint64_t r_len;\n",
        "    uint64_t r_cap;\n",
        "    uint64_t next_res_id;\n",
        "    uint64_t f_ptr;\n",
        "    uint64_t f_len;\n",
        "    uint64_t f_cap;\n",
        "    uint64_t reserved0;\n",
        "    uint64_t reserved1;\n",
        "} ExtBytesRegistry;\n",
        "#endif /* ALIEN_EXT_BYTES_REGISTRY_V1_DEFINED */\n\n"
    ], "")

# Target-aware C99/C++-compatible header emitter: omits the 13 POSIX R2 host-mapping exports on Win64 and Wasm32.
def xa_ffi_emit_header_for_tgt(exports, externs, lib_pfx, tgt_desc):
    pfx = ("" if (lib_pfx is None) else lib_pfx)
    if (xa_ffi_lib_prefix_valid_p(pfx) is None):
        raise RuntimeError(("FFI error: invalid --lib-prefix identifier: " + str(pfx)))
    else:
        has_eb = xa_ffi_tgt_has_eb_host_p(tgt_desc)
        guard = (
            ("ALIEN_FFI_HDR_" + (xa_ffi_hex_encode_loop(pfx, 0, al_len(pfx), None) + "_H"))
            if (al_len(pfx) > 0)
            else "ALIEN_FFI_EXPORTS_H"
        )
        export_names = xa_ffi_header_export_names(exports, {})
        cb_r1 = xa_ffi_collect_cb_typedefs_decls(externs, pfx, {}, 0, None, export_names)
        cb_r2 = xa_ffi_collect_cb_typedefs_decls(exports, pfx, nth(0, cb_r1), nth(1, cb_r1), nth(2, cb_r1), export_names)
        cb_map = nth(0, cb_r2)
        cb_lines = reverse(nth(2, cb_r2))
        cb_sec = (
            ""
            if (cb_lines is None)
            else ("/* Callback function-pointer typedefs */\n" + (xa_ffi_join_strs(cb_lines, "") + "\n"))
        )
        hdr = xa_ffi_join_strs([
            "/* Auto-generated by Alien (--emit-header). Do not edit by hand.\n",
            " *\n",
            " * Safety and ABI Contract (v1):\n",
            " * - c-str is param-only in v1 (disallowed as return values).\n",
            " * - ",
            pfx,
            "alien_last_error() returns a thread-local NUL-terminated UTF-8\n",
            " *   error string (or NULL) valid until the next Alien call or thread\n",
            " *   detach on the same thread.\n",
            " * - Throwing C++ exceptions, calling longjmp(), or POSIX thread\n",
            " *   cancellation across active Alien frames is Undefined Behavior.\n",
            " * - The host must quiesce all concurrent calls into this library and\n",
            " *   detach or join all worker threads before calling\n",
            " *   ",
            pfx,
            "alien_lib_shutdown() or dlclose().\n",
            " */\n#ifndef ",
            guard,
            "\n#define ",
            guard,
            "\n\n"
        ], "")
        incs = ("#include <stdint.h>\n#include <stddef.h>\n#include <stdbool.h>\n\n" + "#ifdef __cplusplus\nextern \"C\" {\n#endif\n\n")
        eb_reg = (xa_ffi_emit_eb_registry_block() if al_truthy(has_eb) else "")
        eb_life = (
            xa_ffi_join_strs([
                "/* Runtime Request R2 ext-bytes host mapping lifecycle exports */\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_registry_init(ExtBytesRegistry *reg, size_t reg_size, uint32_t abi_version);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_bind_registry(ExtBytesRegistry *reg);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_disable_host_reg(void);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_set_va_cap(uint64_t cap_bytes);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_va_reserve(uint64_t byte_len, uint64_t *out_res_id);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_va_release(uint64_t res_id);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_va_quarantine_raw(uint64_t res_id, uint64_t foot_lo, uint64_t foot_hi);\n",
                "int64_t ",
                pfx,
                "alien_ext_bytes_register(const void *base, size_t len, uint64_t owner_tag, uint32_t unmap_mode, uint64_t res_id);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_pin(int64_t slot_tok);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_unpin(int64_t slot_tok);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_revoke(int64_t slot_tok);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_force_revoke_tag(uint64_t owner_tag, uint32_t flags);\n",
                "int32_t ",
                pfx,
                "alien_ext_bytes_force_revoke_thread(uint32_t flags);\n\n"
            ], "")
            if al_truthy(has_eb)
            else "\n"
        )
        life = xa_ffi_join_strs([
            "/* Alien library lifecycle and error-reporting exports */\n",
            "uint32_t ",
            pfx,
            "alien_abi_version(void);\n",
            "int32_t ",
            pfx,
            "alien_lib_init(void);\n",
            "int32_t ",
            pfx,
            "alien_lib_thread_detach(void);\n",
            "int32_t ",
            pfx,
            "alien_lib_shutdown(void);\n",
            "const char *",
            pfx,
            "alien_last_error(void);\n",
            eb_life
        ], "")
        body = (
            ""
            if (exports is None)
            else ("/* User-exported Alien functions (export-c) */\n" + (xa_ffi_emit_exports_loop_cb_pfx(exports, cb_map, pfx, "") + "\n"))
        )
        ftr = ("#ifdef __cplusplus\n}\n#endif\n\n#endif /* " + (guard + " */\n"))
        return xa_ffi_join_strs([hdr, incs, eb_reg, cb_sec, life, body, ftr], "")

# Emit a deterministic, C99/C++-compatible header with deduplicated callback typedefs, lifecycle exports, and user exports.
def xa_ffi_emit_header_ext(exports, externs, lib_pfx):
    return xa_ffi_emit_header_for_tgt(exports, externs, lib_pfx, None)

# Emit a deterministic, C99/C++-compatible header declaring the 5 lifecycle exports and every `(export-c ...)` entry.
def xa_ffi_emit_header(exports, lib_pfx):
    return xa_ffi_emit_header_ext(exports, None, lib_pfx)

# Report whether an FFI type AST represents a structured `(c-fn ...)` callback type.
def xa_ffi_c_fn_ty_p(fty):
    return (pairp(fty) and al_equal(head(fty), sym("c-fn")))

# Extract the FFI type from a parameter entry of the form `(name . ty)`, `(name ty)`, or bare `ty`.
def xa_ffi_param_ty_of(p):
    if al_truthy(xa_ffi_c_fn_ty_p(p)):
        return p
    elif stringp(p):
        return p
    elif pairp(p):
        d = tail(p)
        ty = (head(d) if (pairp(d) and (tail(d) is None) and (xa_ffi_c_fn_ty_p(d) is None)) else d)
        if symbolp(ty):
            return str(ty)
        else:
            return ty
    else:
        return str(p)

# Return the natural C ABI scalar byte size for an FFI boundary type (`bool`=1, `i32`/`u32`/`f32`=4, 64-bit/ptr/`c-fn`=8).
def xa_ffi_type_size(ty):
    if al_truthy(xa_ffi_c_fn_ty_p(ty)):
        return 8
    elif al_equal(ty, "bool"):
        return 1
    elif (al_equal(ty, "i32") or al_equal(ty, "u32") or al_equal(ty, "f32")):
        return 4
    else:
        return 8

# Round non-negative byte offset `off` up to the next multiple of power-of-two `align`.
def xa_ffi_align_up(off, align):
    if (align <= 1):
        return off
    else:
        rem = (off & al_wrap((align - 1)))
        if al_num_eq(rem, 0):
            return off
        else:
            return al_wrap((off + al_wrap((align - rem))))

# Classify Win64 x86-64 arguments: single positional slot 0..3 in regs, 4..15 at `[rsp + 32 + (slot - 4)*8]`.
def xa_ffi_classify_win64_loop(ps, idx, acc):
    if (ps is None):
        return reverse(acc)
    else:
        ty = xa_ffi_param_ty_of(head(ps))
        sz = xa_ffi_type_size(ty)
        cls = (("fpr" if al_truthy(xa_ffi_type_is_fpr_p(ty)) else "gpr") if (idx < 4) else "stack")
        slot = (idx if (idx < 4) else al_wrap((32 + al_wrap((al_wrap((idx - 4)) * 8)))))
        return xa_ffi_classify_win64_loop(tail(ps), al_wrap((idx + 1)), cons([idx, cls, slot, sz], acc))

# Classify independent-counter 8-byte-stack ABI arguments (SysV x86-64 with max-gpr=6; Linux AAPCS64 with max-gpr=8).
def xa_ffi_classify_indep8_loop(ps, idx, gpr, fpr, stk_off, max_gpr, acc):
    if (ps is None):
        return reverse(acc)
    else:
        ty = xa_ffi_param_ty_of(head(ps))
        sz = xa_ffi_type_size(ty)
        is_fpr = xa_ffi_type_is_fpr_p(ty)
        if al_equal(ty, "c-bytes"):
            p_cls = ("gpr" if (gpr < max_gpr) else "stack")
            p_slot = (gpr if (gpr < max_gpr) else stk_off)
            g1 = (al_wrap((gpr + 1)) if (gpr < max_gpr) else gpr)
            s1 = (stk_off if (gpr < max_gpr) else al_wrap((stk_off + 8)))
            l_cls = ("gpr" if (g1 < max_gpr) else "stack")
            l_slot = (g1 if (g1 < max_gpr) else s1)
            g2 = (al_wrap((g1 + 1)) if (g1 < max_gpr) else g1)
            s2 = (s1 if (g1 < max_gpr) else al_wrap((s1 + 8)))
            return xa_ffi_classify_indep8_loop(tail(ps), al_wrap((idx + 1)), g2, fpr, s2, max_gpr, cons([idx, "cbytes", cons(p_cls, p_slot), cons(l_cls, l_slot)], acc))
        elif (al_truthy(is_fpr) and (fpr < 8)):
            return xa_ffi_classify_indep8_loop(tail(ps), al_wrap((idx + 1)), gpr, al_wrap((fpr + 1)), stk_off, max_gpr, cons([idx, "fpr", fpr, sz], acc))
        elif ((is_fpr is None) and (gpr < max_gpr)):
            return xa_ffi_classify_indep8_loop(tail(ps), al_wrap((idx + 1)), al_wrap((gpr + 1)), fpr, stk_off, max_gpr, cons([idx, "gpr", gpr, sz], acc))
        else:
            return xa_ffi_classify_indep8_loop(tail(ps), al_wrap((idx + 1)), gpr, fpr, al_wrap((stk_off + 8)), max_gpr, cons([idx, "stack", stk_off, sz], acc))

# Classify Apple arm64 (AAPCS64-Darwin) arguments: packed naturally-aligned fixed stack args, 8-byte variadic stack slots.
def xa_ffi_classify_apple_a64_loop(ps, idx, gpr, fpr, stk_off, nfixed, acc):
    if (ps is None):
        return reverse(acc)
    else:
        ty = xa_ffi_param_ty_of(head(ps))
        sz = xa_ffi_type_size(ty)
        is_fpr = xa_ffi_type_is_fpr_p(ty)
        is_var = (al_bool((nfixed > 0)) and al_bool((idx >= nfixed)))
        if al_equal(ty, "c-bytes"):
            p_cls = ("gpr" if (gpr < 8) else "stack")
            p_off = (gpr if (gpr < 8) else xa_ffi_align_up(stk_off, 8))
            g1 = (al_wrap((gpr + 1)) if (gpr < 8) else gpr)
            s1 = (stk_off if (gpr < 8) else al_wrap((p_off + 8)))
            l_cls = ("gpr" if (g1 < 8) else "stack")
            l_off = (g1 if (g1 < 8) else xa_ffi_align_up(s1, 8))
            g2 = (al_wrap((g1 + 1)) if (g1 < 8) else g1)
            s2 = (s1 if (g1 < 8) else al_wrap((l_off + 8)))
            return xa_ffi_classify_apple_a64_loop(tail(ps), al_wrap((idx + 1)), g2, fpr, s2, nfixed, cons([idx, "cbytes", cons(p_cls, p_off), cons(l_cls, l_off)], acc))
        elif al_truthy(is_var):
            off = xa_ffi_align_up(stk_off, 8)
            return xa_ffi_classify_apple_a64_loop(tail(ps), al_wrap((idx + 1)), gpr, fpr, al_wrap((off + 8)), nfixed, cons([idx, "stack", off, 8], acc))
        elif (al_truthy(is_fpr) and (fpr < 8)):
            return xa_ffi_classify_apple_a64_loop(tail(ps), al_wrap((idx + 1)), gpr, al_wrap((fpr + 1)), stk_off, nfixed, cons([idx, "fpr", fpr, sz], acc))
        elif ((is_fpr is None) and (gpr < 8)):
            return xa_ffi_classify_apple_a64_loop(tail(ps), al_wrap((idx + 1)), al_wrap((gpr + 1)), fpr, stk_off, nfixed, cons([idx, "gpr", gpr, sz], acc))
        else:
            off = xa_ffi_align_up(stk_off, sz)
            return xa_ffi_classify_apple_a64_loop(tail(ps), al_wrap((idx + 1)), gpr, fpr, al_wrap((off + sz)), nfixed, cons([idx, "stack", off, sz], acc))

# Classify FFI parameter list into `(list param-index class slot size)` entries for target descriptor `td` and `nfixed`.
def xa_ffi_classify_args(params, td, nfixed):
    nf = (nfixed if (numberp(nfixed) and (nfixed > 0)) else 0)
    if al_truthy(xa_tgt_win64_abi_p(td)):
        return xa_ffi_classify_win64_loop(params, 0, None)
    elif al_truthy(xa_tgt_x64_p(td)):
        return xa_ffi_classify_indep8_loop(params, 0, 0, 0, 0, 6, None)
    elif (al_truthy(xa_tgt_a64_p(td)) and al_truthy(xa_tgt_apple_p(td))):
        return xa_ffi_classify_apple_a64_loop(params, 0, 0, 0, 0, nf, None)
    else:
        return xa_ffi_classify_indep8_loop(params, 0, 0, 0, 0, 8, None)

# Clang's modulemap lexer retains escapes in header names; reject ambiguous path bytes rather than changing the lookup path.
def xa_ffi_modulemap_path_safe_p(path, i, n):
    if (i >= n):
        return True
    else:
        c = al_at(path, i)
        return (
            (
                (
                    (xa_ffi_modulemap_path_safe_p(path, al_wrap((i + 1)), n) if (not al_num_eq(c, 92)) else None)
                    if (not al_num_eq(c, 34))
                    else None
                )
                if (not al_num_eq(c, 127))
                else None
            )
            if (c >= 32)
            else None
        )

# Emit a validated Clang/Swift `module.modulemap` referencing `hdr-file` for module `mod-name`.
def xa_ffi_emit_modulemap(mod_name, hdr_file):
    if ((not al_truthy(xa_ffi_c_ident_p(mod_name))) or
        al_truthy(xa_ffi_str_in_p(mod_name, [
            "module",
            "explicit",
            "framework",
            "extern",
            "export",
            "export_as",
            "use",
            "requires",
            "header",
            "umbrella",
            "textual",
            "private",
            "exclude",
            "link",
            "config_macros",
            "conflict"
        ]))):
        raise RuntimeError(("FFI error: invalid modulemap module name: " + str(mod_name)))
    elif ((stringp(hdr_file) is None) or al_num_eq(al_len(hdr_file), 0)):
        raise RuntimeError("FFI error: modulemap header path must be a non-empty string")
    elif (not al_truthy(xa_ffi_modulemap_path_safe_p(hdr_file, 0, al_len(hdr_file)))):
        raise RuntimeError("FFI error: modulemap header path cannot contain quotes, backslashes, or control bytes")
    else:
        return ("module " + (mod_name + (" {\n  header \"" + (hdr_file + "\"\n  export *\n}\n"))))

# Collect static `ffi-callback` descriptors `(list cb-label alien-fn-name ((name ty) ...) ret-ty)` recorded in `cmod`.
def xa_ffi_collect_callbacks(cmod):
    return xa_ffi_cb_descs_frozen(head(xa_ffi_collect_callbacks_full(cmod)), None)

# Map a whitelisted read-only string runtime builtin to its `no-tc` borrowed-descriptor-aware helper, or nil.
def xa_ffi_cstr_rt_map(nm):
    if al_equal(nm, "rt_b_string_find"):
        return "rt_lib_cstr_find"
    elif al_equal(nm, "rt_b_bytes_find_byte"):
        return "rt_lib_cstr_find_byte"
    elif al_equal(nm, "rt_b_bytes_find_byte_in"):
        return "rt_lib_cstr_find_byte_in"
    elif al_equal(nm, "rt_b_string_eq_at"):
        return "rt_lib_cstr_eq_at"
    elif al_equal(nm, "rt_b_bytes_skip_ws"):
        return "rt_lib_cstr_skip_ws"
    elif al_equal(nm, "rt_b_bytes_find_json_special"):
        return "rt_lib_cstr_find_json_special"
    elif al_equal(nm, "rt_b_bytes_find_html_special"):
        return "rt_lib_cstr_find_html_special"
    else:
        return None

# Report whether a whitelisted `rt_b_*` string builtin always returns a tagged fixnum (not a boolean).
def xa_ffi_cstr_rt_fix_p(nm):
    return xa_be_x64_leaf_in_p(
        nm,
        [
            "rt_b_string_find",
            "rt_b_bytes_find_byte",
            "rt_b_bytes_find_byte_in",
            "rt_b_bytes_skip_ws",
            "rt_b_bytes_find_json_special",
            "rt_b_bytes_find_html_special"
        ]
    )

# Report whether runtime routine `nm` is a cold trap or arithmetic overflow fallback safe to convert into leaf bailout.
def xa_ffi_cstr_rt_bail_p(nm):
    return (
        al_or(
            (string_eq_at(nm, 0, "rt_err_") if (al_len(nm) >= 7) else None),
            lambda: al_or(
                (string_eq_at(nm, 0, "rt_w1d_err_") if (al_len(nm) >= 11) else None),
                lambda: xa_be_x64_leaf_in_p(
                    nm,
                    [
                        "rt_prim_oob",
                        "rt_prim_oob_val",
                        "rt_div_zero",
                        "rt_b_error",
                        "rt_sb_stack_err",
                        "rt_b_char_code_at",
                        "rt_b_string_length",
                        "rt_add2",
                        "rt_sub2",
                        "rt_mul2",
                        "rt_div2",
                        "rt_mod2",
                        "rt_b_lt",
                        "rt_b_le",
                        "rt_b_gt",
                        "rt_b_ge",
                        "rt_b_num_eq"
                    ]
                )
            )
        )
        if stringp(nm)
        else None
    )

# Report whether an AIR-L fact list carries `(kind string)`.
# local
def xa_ffi_cstr_facts_str_p(facts):
    if (facts is None):
        return None
    elif (pairp(head(facts)) and
        al_equal(str(head(head(facts))), "kind") and
        pairp(tail(head(facts))) and
        al_equal(str(nth(1, head(facts))), "string")):
        return True
    else:
        return xa_ffi_cstr_facts_str_p(tail(facts))

# Extract SSA variable name from operand `o`, or nil.
# local
def xa_ffi_cstr_op_var(o):
    if (pairp(o) and al_eq(head(o), sym("var"))):
        return nth(1, o)
    else:
        return None

# Extract integer immediate value from operand `o`, or nil.
# local
def xa_ffi_cstr_op_immi(o):
    if (pairp(o) and al_eq(head(o), sym("imm-i")) and numberp(nth(1, o))):
        return nth(1, o)
    else:
        return None

# Extract symbol string from an `imm-sym` operand, or nil.
# local
def xa_ffi_cstr_op_sym(o):
    if (pairp(o) and al_eq(head(o), sym("imm-sym"))):
        return str(nth(1, o))
    else:
        return None

# Report whether an AIR-L opcode is an allowed pure scalar instruction for `c-str` leaf closures.
# local
def xa_ffi_cstr_air_op_ok_p(op):
    return al_or(
        xa_be_x64_leaf_air_op_ok_p(op),
        lambda: xa_be_x64_leaf_in_p(op, ["l.add.ovf", "l.sub.ovf", "l.mul.ovf"])
    )

# Classify a string `l.load` / `l.loadx` instruction: returns `(cons kind base-op)` or nil if disallowed.
# local
def xa_ffi_cstr_load_check(op, args):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else "")
    rem = (tail(args) if al_truthy(has_ty) else args)
    nrem = xa_list_len(rem)
    if ((al_equal(op, "l.load") or al_equal(op, "l.load.zext")) and al_num_eq(nrem, 2)):
        b = nth(0, rem)
        d = xa_ffi_cstr_op_immi(nth(1, rem))
        if (al_equal(op, "l.load") and
            al_equal(mty, "i64") and
            al_equal(d, 6) and
            (not (xa_ffi_cstr_op_var(b) is None))):
            return cons(sym("len"), b)
        elif (al_equal(mty, "i8") and numberp(d) and (d >= 14) and (not (xa_ffi_cstr_op_var(b) is None))):
            return cons(sym("byte"), b)
        else:
            return None
    elif ((al_equal(op, "l.loadx") or al_equal(op, "l.loadx.zext")) and al_num_eq(nrem, 4)):
        b = nth(0, rem)
        sc = xa_ffi_cstr_op_immi(nth(2, rem))
        d = xa_ffi_cstr_op_immi(nth(3, rem))
        if (al_equal(mty, "i8") and
            al_equal(sc, 1) and
            numberp(d) and
            (d >= 14) and
            (not (xa_ffi_cstr_op_var(b) is None))):
            return cons(sym("bytex"), b)
        else:
            return None
    else:
        return None

# Record fixnum, string, and borrowed-propagation rules for one pure instruction onto `st`.
# `st` is `(defs fix-rules str-rules bs-rules lit-p load-bases ucalls has-bail)`.
# local
def xa_ffi_cstr_add_inst_rules(op, args, facts, d0, fn_lbl_map, idx, st):
    defs = nth(0, st)
    fr = nth(1, st)
    sr = nth(2, st)
    br = nth(3, st)
    lit = nth(4, st)
    lbs = nth(5, st)
    ucs = nth(6, st)
    hb = nth(7, st)
    a0 = (head(args) if pairp(args) else None)
    if al_equal(op, "h.const"):
        if (pairp(a0) and
            (al_eq(head(a0), sym("imm-i")) or
                al_eq(head(a0), sym("imm-nil")) or
                al_eq(head(a0), sym("imm-t")))):
            return [defs, xa_be_x64_leaf_inst_rule(op, args, d0, fr), sr, br, lit, lbs, ucs, hb]
        elif (pairp(a0) and
            al_eq(head(a0), sym("imm-data")) and
            al_truthy(xa_ffi_cstr_facts_str_p(facts)) and
            (not (d0 is None))):
            return [defs, fr, cons(cons(d0, None), sr), br, True, lbs, ucs, hb]
        else:
            return sym("fail")
    elif al_truthy(xa_ffi_cstr_air_op_ok_p(op)):
        fr1 = xa_be_x64_leaf_inst_rule(op, args, d0, fr)
        sr1 = (sr if (d0 is None) else (cons(cons(d0, [a0]), sr) if (al_equal(op, "h.refine") and pairp(a0)) else (cons(cons(d0, tail(args)), sr) if (al_equal(op, "l.select") and al_num_eq(xa_list_len(args), 3)) else sr)))
        br1 = (br if (d0 is None) else (cons(cons(d0, [a0]), br) if (al_equal(op, "h.refine") and pairp(a0)) else (cons(cons(d0, tail(args)), br) if (al_equal(op, "l.select") and al_num_eq(xa_list_len(args), 3)) else br)))
        return [defs, fr1, sr1, br1, lit, lbs, ucs, hb]
    elif (al_equal(op, "l.load") or
        al_equal(op, "l.load.zext") or
        al_equal(op, "l.loadx") or
        al_equal(op, "l.loadx.zext")):
        lc = xa_ffi_cstr_load_check(op, args)
        if (lc is None):
            return sym("fail")
        else:
            return [defs, fr, sr, br, lit, cons(tail(lc), lbs), ucs, hb]
    elif al_equal(op, "call.rt"):
        rt = xa_ffi_cstr_op_sym(a0)
        if (rt is None):
            return sym("fail")
        elif (not (xa_ffi_cstr_rt_map(rt) is None)):
            fr1 = (
                cons(cons(d0, None), fr)
                if ((not (d0 is None)) and al_truthy(xa_ffi_cstr_rt_fix_p(rt)))
                else fr
            )
            return [defs, fr1, sr, br, lit, lbs, ucs, hb]
        elif al_truthy(xa_ffi_cstr_rt_bail_p(rt)):
            return [defs, fr, sr, br, lit, lbs, ucs, True]
        else:
            return sym("fail")
    elif al_equal(op, "call"):
        cnm = xa_ffi_cstr_op_sym(a0)
        clbl = (None if (cnm is None) else xa_obj_resolve_fn_lbl(cnm, fn_lbl_map))
        hit = (None if (clbl is None) else idx.get(clbl))
        cargs = (tail(args) if pairp(args) else None)
        if ((hit is None) or (not al_num_eq(xa_list_len(cargs), xa_list_len(xa_air_fn_params(head(hit)))))):
            return sym("fail")
        else:
            fr1 = (fr if (d0 is None) else cons(cons(d0, [[sym("fn-ret"), clbl]]), fr))
            return [defs, fr1, sr, br, lit, lbs, cons([clbl, cargs, d0, None], ucs), hb]
    else:
        return sym("fail")

# Scan instructions `i..n-1` of one AIR-L block, returning updated block state or `'fail`.
# local
def xa_ffi_cstr_scan_insts(insts, i, n, fn_lbl_map, idx, st):
    if (i >= n):
        return st
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        facts = xa_air_inst_facts(ins)
        ndefs = xa_be_x64_leaf_add_defs(dsts, nth(0, st))
        if al_eq(ndefs, sym("fail")):
            return sym("fail")
        else:
            d0 = (xa_air_v_dst_name(head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
            st1 = [ndefs, nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st), nth(6, st), nth(7, st)]
            st2 = xa_ffi_cstr_add_inst_rules(op, args, facts, d0, fn_lbl_map, idx, st1)
            if al_eq(st2, sym("fail")):
                return sym("fail")
            else:
                return xa_ffi_cstr_scan_insts(insts, al_wrap((i + 1)), n, fn_lbl_map, idx, st2)

# Scan all blocks of an AIR-L function into a summary record, omitting outgoing edges from unconditional bailout blocks.
# `acc` is `(defs fr sr br lit lbs ucalls edges rets bpm pns bail-blks)`.
# local
def xa_ffi_cstr_scan_blks(blks, b, nb, entry, fn_lbl_map, idx, acc):
    if (b >= nb):
        return acc
    else:
        blk = xa_air_v_blk_at(blks, b)
        bname = xa_air_blk_name(blk)
        bpm0 = nth(9, acc)
        dup = (al_bool((b > 0)) and (al_bool((bname in bpm0)) or al_equal(bname, entry)))
        bps = (None if al_num_eq(b, 0) else xa_air_blk_params(blk))
        bnames = xa_be_x64_leaf_names(bps, None)
        defs1 = xa_be_x64_leaf_add_defs(bps, nth(0, acc))
        insts = xa_air_blk_insts(blk)
        bst = (
            sym("fail")
            if (al_truthy(dup) or al_eq(defs1, sym("fail")))
            else xa_ffi_cstr_scan_insts(insts, 0, xa_air_v_ninsts(insts), fn_lbl_map, idx, [defs1, nth(1, acc), nth(2, acc), nth(3, acc), nth(4, acc), None, None, None])
        )
        tm = xa_air_blk_term(blk)
        top = xa_air_term_op(tm)
        targs = xa_air_term_args(tm)
        if al_eq(bst, sym("fail")):
            return sym("fail")
        else:
            hb = nth(7, bst)
            is_trap = (al_equal(top, "trap") or al_equal(top, "unreachable"))
            is_bail = (hb if al_truthy(hb) else is_trap)
            bpm = (bpm0 if al_num_eq(b, 0) else map_put(bpm0, bname, bnames))
            pns = xa_rev_prepend(bnames, nth(10, acc))
            lbs = (nth(5, acc) if al_truthy(is_bail) else xa_rev_prepend(nth(5, bst), nth(5, acc)))
            ucs = xa_rev_prepend(nth(6, bst), nth(6, acc))
            bblks = (map_put(nth(11, acc), bname, True) if al_truthy(is_bail) else nth(11, acc))
            edges = nth(7, acc)
            rets = nth(8, acc)
            if (al_num_eq(b, 0) and al_truthy(is_bail)):
                return sym("fail")
            elif al_truthy(is_bail):
                return xa_ffi_cstr_scan_blks(blks, al_wrap((b + 1)), nb, entry, fn_lbl_map, idx, [
                    nth(0, bst),
                    nth(1, bst),
                    nth(2, bst),
                    nth(3, bst),
                    nth(4, bst),
                    lbs,
                    ucs,
                    edges,
                    rets,
                    bpm,
                    pns,
                    bblks
                ])
            elif (al_equal(top, "ret") and al_num_eq(xa_list_len(targs), 1)):
                return xa_ffi_cstr_scan_blks(blks, al_wrap((b + 1)), nb, entry, fn_lbl_map, idx, [
                    nth(0, bst),
                    nth(1, bst),
                    nth(2, bst),
                    nth(3, bst),
                    nth(4, bst),
                    lbs,
                    ucs,
                    edges,
                    cons(head(targs), rets),
                    bpm,
                    pns,
                    bblks
                ])
            elif (al_equal(top, "jump") and
                al_num_eq(xa_list_len(targs), 1) and
                al_truthy(xa_be_x64_leaf_bref_p(head(targs))) and
                (not al_equal(nth(1, head(targs)), entry))):
                return xa_ffi_cstr_scan_blks(blks, al_wrap((b + 1)), nb, entry, fn_lbl_map, idx, [
                    nth(0, bst),
                    nth(1, bst),
                    nth(2, bst),
                    nth(3, bst),
                    nth(4, bst),
                    lbs,
                    ucs,
                    cons(cons(nth(1, head(targs)), nth(2, head(targs))), edges),
                    rets,
                    bpm,
                    pns,
                    bblks
                ])
            elif (al_equal(top, "br") and
                al_num_eq(xa_list_len(targs), 3) and
                al_truthy(xa_be_x64_leaf_bref_p(nth(1, targs))) and
                al_truthy(xa_be_x64_leaf_bref_p(nth(2, targs))) and
                (not al_equal(nth(1, nth(1, targs)), entry)) and
                (not al_equal(nth(1, nth(2, targs)), entry))):
                return xa_ffi_cstr_scan_blks(blks, al_wrap((b + 1)), nb, entry, fn_lbl_map, idx, [
                    nth(0, bst),
                    nth(1, bst),
                    nth(2, bst),
                    nth(3, bst),
                    nth(4, bst),
                    lbs,
                    ucs,
                    cons(
                        cons(nth(1, nth(1, targs)), nth(2, nth(1, targs))),
                        cons(cons(nth(1, nth(2, targs)), nth(2, nth(2, targs))), edges)
                    ),
                    rets,
                    bpm,
                    pns,
                    bblks
                ])
            elif (al_equal(top, "tailcall.rt") and pairp(targs)):
                rt = xa_ffi_cstr_op_sym(head(targs))
                if (rt is None):
                    return sym("fail")
                elif (not (xa_ffi_cstr_rt_map(rt) is None)):
                    rets1 = (rets if al_truthy(xa_ffi_cstr_rt_fix_p(rt)) else cons([sym("non-fix")], rets))
                    return xa_ffi_cstr_scan_blks(blks, al_wrap((b + 1)), nb, entry, fn_lbl_map, idx, [
                        nth(0, bst),
                        nth(1, bst),
                        nth(2, bst),
                        nth(3, bst),
                        nth(4, bst),
                        lbs,
                        ucs,
                        edges,
                        rets1,
                        bpm,
                        pns,
                        bblks
                    ])
                elif al_truthy(xa_ffi_cstr_rt_bail_p(rt)):
                    if al_num_eq(b, 0):
                        return sym("fail")
                    else:
                        return xa_ffi_cstr_scan_blks(blks, al_wrap((b + 1)), nb, entry, fn_lbl_map, idx, [
                            nth(0, bst),
                            nth(1, bst),
                            nth(2, bst),
                            nth(3, bst),
                            nth(4, bst),
                            nth(5, acc),
                            ucs,
                            edges,
                            rets,
                            bpm,
                            pns,
                            map_put(nth(11, acc), bname, True)
                        ])
                else:
                    return sym("fail")
            elif (al_equal(top, "tailcall") and pairp(targs)):
                cnm = xa_ffi_cstr_op_sym(head(targs))
                clbl = (None if (cnm is None) else xa_obj_resolve_fn_lbl(cnm, fn_lbl_map))
                hit = (None if (clbl is None) else idx.get(clbl))
                cargs = tail(targs)
                if ((hit is None) or (not al_num_eq(xa_list_len(cargs), xa_list_len(xa_air_fn_params(head(hit)))))):
                    return sym("fail")
                else:
                    return xa_ffi_cstr_scan_blks(blks, al_wrap((b + 1)), nb, entry, fn_lbl_map, idx, [
                        nth(0, bst),
                        nth(1, bst),
                        nth(2, bst),
                        nth(3, bst),
                        nth(4, bst),
                        lbs,
                        cons([clbl, cargs, None, True], ucs),
                        edges,
                        cons([sym("fn-ret"), clbl], rets),
                        bpm,
                        pns,
                        bblks
                    ])
            else:
                return sym("fail")

# Seed parameter rules for boolean mask `mask` (`t` adds `(param-name)` to `rules`).
# local
def xa_ffi_cstr_mask_rules(fps, mask, rules):
    if ((fps is None) or (mask is None)):
        return rules
    else:
        return xa_ffi_cstr_mask_rules(tail(fps), tail(mask), (cons(cons(xa_air_v_param_name(head(fps)), None), rules) if al_truthy(head(mask)) else rules))

# Report whether any operand in `os` is a variable marked in map `m`.
# local
def xa_ffi_cstr_any_in_p(os, m):
    if (os is None):
        return None
    elif al_truthy((lambda v: (m.get(v) if (not (v is None)) else None))(xa_ffi_cstr_op_var(head(os)))):
        return True
    else:
        return xa_ffi_cstr_any_in_p(tail(os), m)

# One least-fixpoint sweep for borrowed-string membership `bsm` (union across all incoming sources).
# local
def xa_ffi_cstr_bs_sweep(rules, bsm, changed):
    if (rules is None):
        return cons(bsm, changed)
    else:
        r = head(rules)
        if ((not al_truthy(bsm.get(head(r)))) and
            ((tail(r) is None) or al_truthy(xa_ffi_cstr_any_in_p(tail(r), bsm)))):
            return xa_ffi_cstr_bs_sweep(tail(rules), map_put(bsm, head(r), True), True)
        else:
            return xa_ffi_cstr_bs_sweep(tail(rules), bsm, changed)

# Compute least fixpoint of `bsm` (every SSA name that may hold a borrowed `c-str` descriptor), or `'fail`.
# local
def xa_ffi_cstr_bs_fix(rules, bsm, fuel):
    r = xa_ffi_cstr_bs_sweep(rules, bsm, None)
    if (not al_truthy(tail(r))):
        return head(r)
    elif (fuel <= 0):
        return sym("fail")
    else:
        return xa_ffi_cstr_bs_fix(rules, head(r), al_wrap((fuel - 1)))

# Check whether `(op a b)` is `(op v imm)` or `(op imm v)` with `v` in `m` and immediate equal to `k`.
# local
def xa_ffi_cstr_bin_imm_p(args, m, k):
    if (not al_num_eq(xa_list_len(args), 2)):
        return None
    else:
        v0 = xa_ffi_cstr_op_var(nth(0, args))
        v1 = xa_ffi_cstr_op_var(nth(1, args))
        i0 = xa_ffi_cstr_op_immi(nth(0, args))
        i1 = xa_ffi_cstr_op_immi(nth(1, args))
        return al_or(
            ((al_equal(i1, k) if al_truthy(m.get(v0)) else None) if (not (v0 is None)) else None),
            lambda: ((al_equal(i0, k) if al_truthy(m.get(v1)) else None) if (not (v1 is None)) else None)
        )

# Collect `bs-bits` (`l.val.bits` of borrowed `c-str`) and `bs-sub` (`(l.sub bits 2)`) sets across non-bailout blocks.
# local
def xa_ffi_cstr_collect_bs_bits(insts, i, n, bsm, bb, bs):
    if (i >= n):
        return cons(bb, bs)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        d0 = (xa_air_v_dst_name(head(dsts)) if (pairp(dsts) and (tail(dsts) is None)) else None)
        if (al_equal(op, "l.val.bits") and
            (not (d0 is None)) and
            pairp(args) and
            al_truthy((lambda v: (bsm.get(v) if (not (v is None)) else None))(xa_ffi_cstr_op_var(head(args))))):
            return xa_ffi_cstr_collect_bs_bits(insts, al_wrap((i + 1)), n, bsm, map_put(bb, d0, True), bs)
        elif (al_equal(op, "l.sub") and
            (not (d0 is None)) and
            al_num_eq(xa_list_len(args), 2) and
            al_truthy((lambda v: (bb.get(v) if (not (v is None)) else None))(xa_ffi_cstr_op_var(nth(0, args)))) and
            al_equal(xa_ffi_cstr_op_immi(nth(1, args)), 2)):
            return xa_ffi_cstr_collect_bs_bits(insts, al_wrap((i + 1)), n, bsm, bb, map_put(bs, d0, True))
        else:
            return xa_ffi_cstr_collect_bs_bits(insts, al_wrap((i + 1)), n, bsm, bb, bs)

# Verify every instruction in a non-bailout block uses `bsm`, `bb`, and `bs` only in non-escaping, pointer-oblivious ops.
# local
def xa_ffi_cstr_check_inst_uses(insts, i, n, bsm, bb, bs):
    if (i >= n):
        return True
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        args = xa_air_inst_args(ins)
        uses_bsm = xa_ffi_cstr_any_in_p(args, bsm)
        uses_bb = xa_ffi_cstr_any_in_p(args, bb)
        uses_bs = xa_ffi_cstr_any_in_p(args, bs)
        if (al_truthy(uses_bsm) and
            (not (al_equal(op, "h.refine") or
                al_equal(op, "l.val.bits") or
                al_equal(op, "l.select") or
                al_equal(op, "l.load") or
                al_equal(op, "l.load.zext") or
                al_equal(op, "l.loadx") or
                al_equal(op, "l.loadx.zext") or
                al_equal(op, "call.rt") or
                al_equal(op, "call")))):
            return None
        elif (al_truthy(uses_bsm) and
            al_equal(op, "l.select") and
            al_truthy((lambda cv: (bsm.get(cv) if (not (cv is None)) else None))(xa_ffi_cstr_op_var(head(args))))):
            return None
        elif (al_truthy(uses_bsm) and
            (al_equal(op, "l.loadx") or al_equal(op, "l.loadx.zext")) and
            al_truthy((
                lambda rem:
                    (lambda iv: (bsm.get(iv) if (not (iv is None)) else None))(xa_ffi_cstr_op_var(nth(1, rem)))
            )((tail(args) if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) else args)))):
            return None
        elif (al_truthy(uses_bb) and
            (not ((al_equal(op, "l.and") and al_truthy(xa_ffi_cstr_bin_imm_p(args, bb, 7))) or
                ((al_equal(op, "l.eq") or al_equal(op, "l.ne")) and
                    al_truthy(xa_ffi_cstr_bin_imm_p(args, bb, 7))) or
                (al_equal(op, "l.sub") and
                    al_num_eq(xa_list_len(args), 2) and
                    al_truthy((lambda v0: (bb.get(v0) if (not (v0 is None)) else None))(xa_ffi_cstr_op_var(nth(0, args)))) and
                    al_equal(xa_ffi_cstr_op_immi(nth(1, args)), 2))))):
            return None
        elif (al_truthy(uses_bs) and
            (not (al_equal(op, "l.and") and al_truthy(xa_ffi_cstr_bin_imm_p(args, bs, 7))))):
            return None
        else:
            return xa_ffi_cstr_check_inst_uses(insts, al_wrap((i + 1)), n, bsm, bb, bs)

# Verify non-escape and pointer-identity obliviousness across all non-bailout blocks of `blks`.
# local
def xa_ffi_cstr_check_blks_uses(blks, b, nb, bblks, bsm, bb, bs):
    if (b >= nb):
        return True
    else:
        blk = xa_air_v_blk_at(blks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        tm = xa_air_blk_term(blk)
        top = xa_air_term_op(tm)
        targs = xa_air_term_args(tm)
        if al_truthy(bblks.get(bname)):
            return xa_ffi_cstr_check_blks_uses(blks, al_wrap((b + 1)), nb, bblks, bsm, bb, bs)
        elif (not al_truthy(xa_ffi_cstr_check_inst_uses(insts, 0, ni, bsm, bb, bs))):
            return None
        elif (al_equal(top, "ret") and
            (al_truthy(xa_ffi_cstr_any_in_p(targs, bsm)) or
                al_truthy(xa_ffi_cstr_any_in_p(targs, bb)) or
                al_truthy(xa_ffi_cstr_any_in_p(targs, bs)))):
            return None
        elif (al_equal(top, "br") and
            al_truthy((
                lambda cv:
                    (
                        al_or(bsm.get(cv), lambda: al_or(bb.get(cv), lambda: bs.get(cv)))
                        if (not (cv is None))
                        else None
                    )
            )(xa_ffi_cstr_op_var(head(targs))))):
            return None
        elif ((al_equal(top, "jump") or al_equal(top, "br")) and
            al_truthy((
                lambda ea:
                    al_or(xa_ffi_cstr_any_in_p(ea, bb), lambda: xa_ffi_cstr_any_in_p(ea, bs))
            )((
                    nth(2, head(targs))
                    if al_equal(top, "jump")
                    else xa_append_fast(nth(2, nth(1, targs)), nth(2, nth(2, targs)))
                )))):
            return None
        elif ((al_equal(top, "tailcall") or al_equal(top, "tailcall.rt")) and
            (al_truthy(xa_ffi_cstr_any_in_p(tail(targs), bb)) or
                al_truthy(xa_ffi_cstr_any_in_p(tail(targs), bs)))):
            return None
        else:
            return xa_ffi_cstr_check_blks_uses(blks, al_wrap((b + 1)), nb, bblks, bsm, bb, bs)

# Collect `bs-bits` and `bs-sub` maps over all non-bailout blocks in two passes (ensuring `bb` is complete before `bs`).
# local
def xa_ffi_cstr_blks_bs_bits(blks, b, nb, bblks, bsm, bb, bs):
    if (b >= nb):
        return cons(bb, bs)
    else:
        blk = xa_air_v_blk_at(blks, b)
        insts = xa_air_blk_insts(blk)
        r = (
            cons(bb, bs)
            if al_truthy(bblks.get(xa_air_blk_name(blk)))
            else xa_ffi_cstr_collect_bs_bits(insts, 0, xa_air_v_ninsts(insts), bsm, bb, bs)
        )
        return xa_ffi_cstr_blks_bs_bits(blks, al_wrap((b + 1)), nb, bblks, bsm, head(r), tail(r))

# Build a boolean parameter mask indicating which call arguments are marked in map `m`.
# local
def xa_ffi_cstr_args_mask(args, m, acc):
    if (args is None):
        return reverse(acc)
    else:
        v = xa_ffi_cstr_op_var(head(args))
        return xa_ffi_cstr_args_mask(tail(args), m, cons((al_bool((not (v is None))) and al_bool((not (m.get(v) is None)))), acc))

# Build initial `(list bs-mask str-mask fix-mask)` for root export `params`.
# local
def xa_ffi_cstr_root_masks(params, bacc, facc):
    if (params is None):
        bm = reverse(bacc)
        return [bm, bm, reverse(facc)]
    else:
        fty = xa_be_x64_param_fty(head(params))
        return xa_ffi_cstr_root_masks(tail(params), cons(al_equal(fty, "c-str"), bacc), cons(xa_be_x64_leaf_int_fty_p(fty), facc))

# Merge two boolean masks componentwise: logical OR when `or-p` is true, logical AND otherwise.
# local
def xa_ffi_cstr_merge_mask(a, b, or_p, acc):
    if ((a is None) or (b is None)):
        return reverse(acc)
    else:
        return xa_ffi_cstr_merge_mask(tail(a), tail(b), or_p, cons(
            (
                al_or(head(a), lambda: head(b))
                if al_truthy(or_p)
                else (head(b) if al_truthy(head(a)) else None)
            ),
            acc
        ))

# Verify one AIR-L function under `(bs-mask str-mask fix-mask)`, returning `(fr rets has-lit ucalls bsm sm fm-loc)` or `'fail`.
# local
def xa_ffi_cstr_verify_one(fn, bs_mask, str_mask, fix_mask, fn_lbl_map, idx):
    fps = xa_air_fn_params(fn)
    rets = xa_air_fn_rets(fn)
    blks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blks)
    b0 = (xa_air_v_blk_at(blks, 0) if (nb > 0) else None)
    defs0 = xa_be_x64_leaf_add_defs(fps, {})
    st = (
        sym("fail")
        if ((b0 is None) or
            al_eq(defs0, sym("fail")) or
            (not al_truthy(xa_be_x64_leaf_all_val_p(fps))) or
            (not (pairp(rets) and (tail(rets) is None) and al_truthy(xa_air_v_type_is_p(head(rets), "val")))) or
            (not al_num_eq(xa_list_len(fps), xa_list_len(bs_mask))) or
            (not al_equal(xa_be_x64_leaf_names(xa_air_blk_params(b0), None), xa_be_x64_leaf_names(fps, None))))
        else xa_ffi_cstr_scan_blks(blks, 0, nb, xa_air_blk_name(b0), fn_lbl_map, idx, [
            defs0,
            xa_ffi_cstr_mask_rules(fps, fix_mask, None),
            xa_ffi_cstr_mask_rules(fps, str_mask, None),
            xa_ffi_cstr_mask_rules(fps, bs_mask, None),
            None,
            None,
            None,
            None,
            None,
            {},
            None,
            {}
        ])
    )
    srcs = (
        sym("fail")
        if al_eq(st, sym("fail"))
        else xa_be_x64_leaf_edge_srcs(nth(7, st), nth(9, st), {})
    )
    fr = (
        None
        if al_eq(srcs, sym("fail"))
        else xa_be_x64_leaf_bparam_rules(nth(10, st), srcs, nth(1, st))
    )
    sr = (
        None
        if al_eq(srcs, sym("fail"))
        else xa_be_x64_leaf_bparam_rules(nth(10, st), srcs, nth(2, st))
    )
    br = (
        None
        if al_eq(srcs, sym("fail"))
        else xa_be_x64_leaf_bparam_rules(nth(10, st), srcs, nth(3, st))
    )
    sm = (
        sym("fail")
        if al_eq(srcs, sym("fail"))
        else xa_be_x64_leaf_fm_fix(sr, xa_be_x64_leaf_fm_init(sr, {}), al_wrap((xa_list_len(sr) + 1)))
    )
    bsm = (
        sym("fail")
        if al_eq(sm, sym("fail"))
        else xa_ffi_cstr_bs_fix(br, {}, al_wrap((xa_list_len(br) + 2)))
    )
    fm_local = (
        sym("fail")
        if al_eq(bsm, sym("fail"))
        else xa_be_x64_leaf_fm_fix(fr, xa_be_x64_leaf_fm_init(fr, {}), al_wrap((xa_list_len(fr) + 1)))
    )
    if (al_eq(sm, sym("fail")) or
        al_eq(bsm, sym("fail")) or
        al_eq(fm_local, sym("fail")) or
        (not al_truthy(xa_be_x64_leaf_all_fix_p(nth(5, st), sm)))):
        return sym("fail")
    else:
        bblks = nth(11, st)
        p1 = xa_ffi_cstr_blks_bs_bits(blks, 0, nb, bblks, bsm, {}, {})
        p2 = xa_ffi_cstr_blks_bs_bits(blks, 0, nb, bblks, bsm, head(p1), tail(p1))
        if (not al_truthy(xa_ffi_cstr_check_blks_uses(blks, 0, nb, bblks, bsm, head(p2), tail(p2)))):
            return sym("fail")
        else:
            return [fr, nth(8, st), nth(4, st), nth(6, st), bsm, sm, fm_local]

# Enqueue call-site targets from `ucalls` onto `wl`, merging `(bs-mask str-mask fix-mask)` when a callee is revisited.
# local
def xa_ffi_cstr_enq_calls(ucalls, bsm, sm, fm_loc, masks, wl, order):
    if (ucalls is None):
        return [masks, wl, order]
    else:
        uc = head(ucalls)
        clbl = nth(0, uc)
        cargs = nth(1, uc)
        nbm = xa_ffi_cstr_args_mask(cargs, bsm, None)
        nsm = xa_ffi_cstr_args_mask(cargs, sm, None)
        nfm = xa_ffi_cstr_args_mask(cargs, fm_loc, None)
        prev = masks.get(clbl)
        if (prev is None):
            return xa_ffi_cstr_enq_calls(tail(ucalls), bsm, sm, fm_loc, map_put(masks, clbl, [nbm, nsm, nfm]), cons(clbl, wl), cons(clbl, order))
        else:
            mbm = xa_ffi_cstr_merge_mask(nth(0, prev), nbm, True, None)
            msm = xa_ffi_cstr_merge_mask(nth(1, prev), nsm, None, None)
            mfm = xa_ffi_cstr_merge_mask(nth(2, prev), nfm, None, None)
            if (al_equal(mbm, nth(0, prev)) and al_equal(msm, nth(1, prev)) and al_equal(mfm, nth(2, prev))):
                return xa_ffi_cstr_enq_calls(tail(ucalls), bsm, sm, fm_loc, masks, wl, order)
            else:
                return xa_ffi_cstr_enq_calls(tail(ucalls), bsm, sm, fm_loc, map_put(masks, clbl, [mbm, msm, mfm]), cons(clbl, wl), order)

# Check operand `o` under fixnum map `fm` and closure return-fixnum map `fn-fm`.
# local
def xa_ffi_cstr_op_fix_p(o, fm, fn_fm):
    if al_truthy(xa_be_x64_leaf_fix_opnd_p(o, fm)):
        return True
    elif (pairp(o) and al_eq(head(o), sym("fn-ret"))):
        return al_bool((not (fn_fm.get(nth(1, o)) is None)))
    else:
        return None

# Report whether every operand in `os` holds a tagged fixnum under `fm` and `fn-fm`.
# local
def xa_ffi_cstr_all_op_fix_p(os, fm, fn_fm):
    if (os is None):
        return True
    elif al_truthy(xa_ffi_cstr_op_fix_p(head(os), fm, fn_fm)):
        return xa_ffi_cstr_all_op_fix_p(tail(os), fm, fn_fm)
    else:
        return None

# One sweep of `xa-ffi-cstr-fm-fix` with `fn-ret` dependencies.
# local
def xa_ffi_cstr_fm_sweep(rules, fm, fn_fm, changed):
    if (rules is None):
        return cons(fm, changed)
    else:
        r = head(rules)
        if (al_truthy(fm.get(head(r))) and (not al_truthy(xa_ffi_cstr_all_op_fix_p(tail(r), fm, fn_fm)))):
            return xa_ffi_cstr_fm_sweep(tail(rules), map_put(fm, head(r), None), fn_fm, True)
        else:
            return xa_ffi_cstr_fm_sweep(tail(rules), fm, fn_fm, changed)

# Greatest fixpoint for one function's fixnum map given closure `fn-fm`.
# local
def xa_ffi_cstr_fm_fix(rules, fm, fn_fm, fuel):
    r = xa_ffi_cstr_fm_sweep(rules, fm, fn_fm, None)
    if (not al_truthy(tail(r))):
        return head(r)
    elif (fuel <= 0):
        return sym("fail")
    else:
        return xa_ffi_cstr_fm_fix(rules, head(r), fn_fm, al_wrap((fuel - 1)))

# One greatest-fixpoint sweep across all verified functions in `order` for closure return-fixnum proof.
# local
def xa_ffi_cstr_fn_fix_sweep(order, summaries, fn_fm, changed):
    if (order is None):
        return cons(fn_fm, changed)
    else:
        lbl = head(order)
        if (not al_truthy(fn_fm.get(lbl))):
            return xa_ffi_cstr_fn_fix_sweep(tail(order), summaries, fn_fm, changed)
        else:
            sum_2 = summaries.get(lbl)
            fr = nth(0, sum_2)
            rets = nth(1, sum_2)
            fm = xa_ffi_cstr_fm_fix(fr, xa_be_x64_leaf_fm_init(fr, {}), fn_fm, al_wrap((xa_list_len(fr) + 1)))
            if ((not al_eq(fm, sym("fail"))) and al_truthy(xa_ffi_cstr_all_op_fix_p(rets, fm, fn_fm))):
                return xa_ffi_cstr_fn_fix_sweep(tail(order), summaries, fn_fm, changed)
            else:
                return xa_ffi_cstr_fn_fix_sweep(tail(order), summaries, map_put(fn_fm, lbl, None), True)

# Run closure return-fixnum greatest fixpoint over `order`.
# local
def xa_ffi_cstr_fn_fix_all(order, summaries, fn_fm, fuel):
    r = xa_ffi_cstr_fn_fix_sweep(order, summaries, fn_fm, None)
    if (not al_truthy(tail(r))):
        return head(r)
    elif (fuel <= 0):
        return {}
    else:
        return xa_ffi_cstr_fn_fix_all(order, summaries, head(r), al_wrap((fuel - 1)))

# Seed `fn-fm` with `t` for every function label in `order`.
# local
def xa_ffi_cstr_init_fn_fm(order, m):
    if (order is None):
        return m
    else:
        return xa_ffi_cstr_init_fn_fm(tail(order), map_put(m, head(order), True))

# Collect direct callee labels from call-site list `ucalls`.
# local
def xa_ffi_cstr_uc_lbls(ucalls, acc):
    if (ucalls is None):
        return acc
    else:
        return xa_ffi_cstr_uc_lbls(tail(ucalls), cons(nth(0, head(ucalls)), acc))

# Report whether `target` is reachable from `wl` along call graph `cg` (all tail and non-tail edges).
# local
def xa_ffi_cstr_cg_reaches_p(wl, target, cg, seen):
    if (wl is None):
        return None
    elif al_equal(head(wl), target):
        return True
    elif al_truthy(seen.get(head(wl))):
        return xa_ffi_cstr_cg_reaches_p(tail(wl), target, cg, seen)
    else:
        return xa_ffi_cstr_cg_reaches_p(xa_ffi_cstr_uc_lbls(cg.get(head(wl)), tail(wl)), target, cg, map_put(seen, head(wl), True))

# Verify no non-tail call edge of `u` lies on a cycle in `cg` (bounds total stack depth to O(|order|)).
# local
def xa_ffi_cstr_u_acyclic_p(u, ucalls, cg):
    if (ucalls is None):
        return True
    elif al_truthy(nth(3, head(ucalls))):
        return xa_ffi_cstr_u_acyclic_p(u, tail(ucalls), cg)
    elif al_truthy(xa_ffi_cstr_cg_reaches_p([nth(0, head(ucalls))], u, cg, {})):
        return None
    else:
        return xa_ffi_cstr_u_acyclic_p(u, tail(ucalls), cg)

# Verify the closure call graph has no cycle containing any stack-growing non-tail call.
# local
def xa_ffi_cstr_cg_acyclic_p(order, cg):
    if (order is None):
        return True
    elif al_truthy(xa_ffi_cstr_u_acyclic_p(head(order), cg.get(head(order)), cg)):
        return xa_ffi_cstr_cg_acyclic_p(tail(order), cg)
    else:
        return None

# Verify transitive closure of pure user functions from `flbl`; returns `(order summaries has-lit cg)` or nil.
# local
def xa_ffi_cstr_verify_closure_wl(wl, fn_lbl_map, idx, masks, summaries, order, has_lit, cg, fuel):
    if (wl is None):
        return [reverse(order), summaries, has_lit, cg]
    elif ((fuel <= 0) or (xa_list_len(order) > 16)):
        return None
    else:
        lbl = head(wl)
        hit = idx.get(lbl)
        ms = masks.get(lbl)
        res = (
            sym("fail")
            if (hit is None)
            else xa_ffi_cstr_verify_one(head(hit), nth(0, ms), nth(1, ms), nth(2, ms), fn_lbl_map, idx)
        )
        if al_eq(res, sym("fail")):
            return None
        else:
            enq = xa_ffi_cstr_enq_calls(nth(3, res), nth(4, res), nth(5, res), nth(6, res), masks, tail(wl), order)
            lit1 = (has_lit if al_truthy(has_lit) else nth(2, res))
            return xa_ffi_cstr_verify_closure_wl(nth(1, enq), fn_lbl_map, idx, nth(0, enq), map_put(summaries, lbl, [nth(0, res), nth(1, res)]), nth(2, enq), lit1, map_put(cg, lbl, nth(3, res)), al_wrap((fuel - 1)))

# Run full AIR-L closure verification for export root `(flbl, params, ret-ty)`; returns `(order has-lit root-called)` or nil.
def xa_ffi_cstr_air_closure_ok(flbl, params, ret_ty, fn_lbl_map, idx):
    rm = xa_ffi_cstr_root_masks(params, None, None)
    r = xa_ffi_cstr_verify_closure_wl([flbl], fn_lbl_map, idx, map_put({}, flbl, rm), {}, [flbl], None, {}, 64)
    if (r is None):
        return None
    else:
        order = nth(0, r)
        sums = nth(1, r)
        has_lit = nth(2, r)
        cg = nth(3, r)
        rcalled = xa_ffi_cstr_cg_reaches_p(xa_ffi_cstr_uc_lbls(cg.get(flbl), None), flbl, cg, {})
        if (not al_truthy(xa_ffi_cstr_cg_acyclic_p(order, cg))):
            return None
        elif (not al_truthy(xa_ffi_cstr_ret_fix_p(ret_ty))):
            return [order, has_lit, rcalled]
        else:
            fn_fm = xa_ffi_cstr_fn_fix_all(order, sums, xa_ffi_cstr_init_fn_fm(order, {}), al_wrap((xa_list_len(order) + 2)))
            if al_truthy(fn_fm.get(flbl)):
                return [order, has_lit, rcalled]
            else:
                return None

# Report whether GPR `r` is a SysV callee-saved register allowed in a framed prologue save list (excluding rbp/rsp).
# local
def xa_ffi_cstr_csave_reg_p(r):
    return (xa_be_x64_leaf_in_p(r, [3, 12, 13, 14, 15]) if numberp(r) else None)

# Report whether GPR `r` is volatile or saved by the function's own prologue.
# local
def xa_ffi_cstr_reg_ok_p(r, allowed):
    return (
        al_or(xa_be_x64_leaf_reg_ok_p(r), lambda: xa_be_x64_leaf_in_p(r, allowed))
        if numberp(r)
        else None
    )

# Parse optional counted/NHR frame prologue right after entry label & stripped stack guard.
# Returns `(list framed-p saved-pairs pro-ir rest)` or `'fail`.
# local
def xa_ffi_cstr_parse_pro_push(xs, slot_off, saved, pro):
    if (pairp(xs) and
        pairp(head(xs)) and
        al_equal(head(head(xs)), 18) and
        al_truthy(xa_ffi_cstr_csave_reg_p(nth(1, head(xs))))):
        return xa_ffi_cstr_parse_pro_push(tail(xs), al_wrap((slot_off - 8)), cons(cons(nth(1, head(xs)), slot_off), saved), cons(head(xs), pro))
    elif (pairp(xs) and pairp(head(xs)) and al_equal(head(head(xs)), 20) and numberp(nth(1, head(xs)))):
        return xa_ffi_cstr_parse_pro_push(tail(xs), al_wrap((slot_off - 8)), saved, cons(head(xs), pro))
    else:
        return [xs, saved, pro]

# Parse optional `sub rsp, imm` and raw callee-saved saves `mov [rbp + neg], reg` at end of prologue.
# local
def xa_ffi_cstr_parse_pro_raw(xs, saved, pro):
    if (pairp(xs) and
        pairp(head(xs)) and
        al_equal(head(head(xs)), 3) and
        al_equal(nth(1, head(xs)), 5) and
        numberp(nth(2, head(xs))) and
        (nth(2, head(xs)) < 0) and
        al_truthy(xa_ffi_cstr_csave_reg_p(nth(3, head(xs))))):
        return xa_ffi_cstr_parse_pro_raw(tail(xs), cons(cons(nth(3, head(xs)), nth(2, head(xs))), saved), cons(head(xs), pro))
    elif (pairp(xs) and
        pairp(head(xs)) and
        al_equal(head(head(xs)), 142) and
        al_equal(nth(1, head(xs)), 5) and
        numberp(nth(2, head(xs))) and
        (nth(2, head(xs)) < 0)):
        return xa_ffi_cstr_parse_pro_raw(tail(xs), saved, cons(head(xs), pro))
    else:
        return [xs, saved, pro]

# Parse optional standard Alien frame prologue from `xs`; returns `(list framed-p saved-pairs pro-ir rest)` or `'fail`.
# local
def xa_ffi_cstr_parse_prologue(xs):
    if (not (pairp(xs) and al_equal(head(xs), [18, 5]))):
        return [None, None, None, xs]
    elif (not (pairp(tail(xs)) and
        al_equal(nth(1, xs), [1, 5, 4]) and
        pairp(tail(tail(xs))) and
        pairp(nth(2, xs)) and
        al_equal(head(nth(2, xs)), 20))):
        return sym("fail")
    else:
        p0 = [nth(2, xs), nth(1, xs), nth(0, xs)]
        p1 = xa_ffi_cstr_parse_pro_push(tail(tail(tail(xs))), -16, None, p0)
        r1 = nth(0, p1)
        has_sub = (
            pairp(r1) and
            (
                pairp(head(r1)) and
                (
                    al_equal(head(head(r1)), 12) and
                    (
                        al_equal(nth(1, head(r1)), 4) and
                        (
                            numberp(nth(2, head(r1))) and
                            (al_bool((nth(2, head(r1)) > 0)) and al_bool((nth(2, head(r1)) <= 2048)))
                        )
                    )
                )
            )
        )
        r2 = (tail(r1) if al_truthy(has_sub) else r1)
        pro2 = (cons(head(r1), nth(2, p1)) if al_truthy(has_sub) else nth(2, p1))
        p2 = xa_ffi_cstr_parse_pro_raw(r2, nth(1, p1), pro2)
        return [True, reverse(nth(1, p2)), reverse(nth(2, p2)), nth(0, p2)]

# Extract just the register numbers from `saved-pairs` `((reg . off) ...)`.
# local
def xa_ffi_cstr_saved_regs(pairs, acc):
    if (pairs is None):
        return acc
    else:
        return xa_ffi_cstr_saved_regs(tail(pairs), cons(head(head(pairs)), acc))

# Check whether a non-entry MIR block unconditionally executes a cold bailout `call`/`jmp` before any other exit.
# local
def xa_ffi_cstr_mir_bail_blk_p(xs):
    if (xs is None):
        return None
    elif al_truthy(xa_be_x64_leaf_stack_chk_p(xs)):
        return xa_ffi_cstr_mir_bail_blk_p(tail(tail(tail(xs))))
    elif (not pairp(head(xs))):
        return None
    else:
        op = head(head(xs))
        if (al_equal(op, 9) or al_equal(op, 7)):
            return xa_ffi_cstr_rt_bail_p(nth(1, head(xs)))
        elif (al_equal(op, 5) or al_equal(op, 6) or al_equal(op, 8) or al_equal(op, 21)):
            return None
        else:
            return xa_ffi_cstr_mir_bail_blk_p(tail(xs))

# Map MIR call/tail-jump target `tgt` to either a whitelisted `rt_lib_cstr_*` helper or a cloned user label in `cl-map`.
# local
def xa_ffi_cstr_map_callee(tgt, cl_map):
    rt = xa_ffi_cstr_rt_map(tgt)
    if (not (rt is None)):
        return rt
    else:
        return cl_map.get(tgt)

# Report whether flags in `live` are dead starting at `xs` (supporting frame/string loads and calls).
# local
def xa_ffi_cstr_flags_dead_p(xs, live, tails, seen):
    if (live is None):
        return True
    elif ((xs is None) or (not pairp(head(xs)))):
        return None
    elif (al_equal(head(head(xs)), 21) or al_equal(head(head(xs)), 9)):
        return True
    elif al_equal(head(head(xs)), 0):
        if (nth(1, head(xs)) in seen):
            return None
        else:
            return xa_ffi_cstr_flags_dead_p(tail(xs), live, tails, map_put(seen, nth(1, head(xs)), True))
    elif al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [7, 8])):
        tg = nth(1, head(xs))
        if (tg in seen):
            return None
        elif (tg in tails):
            return xa_ffi_cstr_flags_dead_p(tails.get(tg), live, tails, map_put(seen, tg, True))
        else:
            return True
    elif al_truthy(xa_be_x64_leaf_flags_use_p(head(xs))):
        return None
    elif al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [2, 3, 15, 18, 19, 20, 38, 40, 142])):
        return xa_ffi_cstr_flags_dead_p(tail(xs), live, tails, seen)
    elif al_truthy(xa_be_x64_leaf_in_p(
        head(head(xs)),
        [
            1,
            4,
            10,
            11,
            12,
            13,
            14,
            16,
            22,
            23,
            24,
            25,
            26,
            27,
            28,
            31,
            32,
            33,
            34,
            35,
            36,
            37,
            51,
            191,
            56,
            57,
            58,
            61,
            62,
            67,
            69,
            77,
            78,
            79,
            80,
            83,
            86,
            87,
            88,
            89,
            90,
            91,
            92,
            94,
            152,
            168,
            184,
            185,
            189,
            195,
            137,
            183,
            138,
            207,
            139,
            141,
            145,
            148,
            163
        ]
    )):
        return xa_ffi_cstr_flags_dead_p(tail(xs), xa_be_x64_leaf_minus(live, xa_be_x64_leaf_flags_def(head(xs)), None), tails, seen)
    else:
        return None

# Report whether MIR instruction `ins` may read GPR `r` (supporting memory loads/stores, calls, and frame ops).
# local
def xa_ffi_cstr_reads_reg_p(ins, r):
    op = head(ins)
    if al_truthy(xa_be_x64_leaf_in_p(
        op,
        [
            0,
            4,
            5,
            6,
            7,
            8,
            15,
            16,
            19,
            20,
            21,
            51,
            80,
            83,
            86,
            87,
            88,
            89,
            90,
            91,
            94,
            152,
            168,
            184,
            185,
            191,
            195
        ]
    )):
        return None
    elif al_equal(op, 9):
        return xa_be_x64_leaf_reg_ok_p(r)
    elif (al_equal(op, 2) or al_equal(op, 38)):
        return al_equal(nth(2, ins), r)
    elif al_equal(op, 3):
        return (al_equal(nth(1, ins), r) or al_equal(nth(3, ins), r))
    elif (al_equal(op, 142) or al_equal(op, 18)):
        return al_equal(nth(1, ins), r)
    elif al_equal(op, 40):
        return (al_equal(nth(2, ins), r) or al_equal(nth(3, ins), r))
    else:
        return xa_be_x64_leaf_reads_reg_p(ins, r)

# Report whether MIR instruction `ins` may write GPR `r`.
# local
def xa_ffi_cstr_writes_reg_p(ins, r):
    op = head(ins)
    if al_truthy(xa_be_x64_leaf_in_p(
        op,
        [
            0,
            3,
            5,
            6,
            7,
            8,
            10,
            13,
            18,
            20,
            21,
            22,
            28,
            51,
            79,
            83,
            86,
            87,
            88,
            89,
            90,
            91,
            92,
            94,
            142,
            152,
            168,
            184,
            185,
            191,
            195
        ]
    )):
        return None
    elif al_equal(op, 9):
        return xa_be_x64_leaf_reg_ok_p(r)
    elif al_truthy(xa_be_x64_leaf_in_p(op, [76, 140, 145])):
        return al_equal(nth(2, ins), r)
    elif al_truthy(xa_be_x64_leaf_in_p(
        op,
        [
            1,
            2,
            4,
            11,
            12,
            14,
            15,
            16,
            19,
            23,
            24,
            25,
            26,
            27,
            29,
            30,
            31,
            32,
            33,
            34,
            35,
            36,
            37,
            38,
            40,
            56,
            57,
            58,
            61,
            62,
            67,
            69,
            77,
            78,
            80,
            137,
            138,
            139,
            141,
            148,
            163,
            183,
            189,
            207
        ]
    )):
        return al_equal(nth(1, ins), r)
    else:
        return True

# Report whether MIR instruction `ins` unconditionally overwrites GPR `r` without reading `r`.
# local
def xa_ffi_cstr_defs_reg_p(ins, r):
    op = head(ins)
    if al_equal(op, 9):
        return (
            (
                al_bool((not al_equal(r, 7))) and
                (
                    al_bool((not al_equal(r, 6))) and
                    (
                        al_bool((not al_equal(r, 2))) and
                        (
                            al_bool((not al_equal(r, 1))) and
                            (al_bool((not al_equal(r, 8))) and al_bool((not al_equal(r, 9))))
                        )
                    )
                )
            )
            if al_truthy(xa_be_x64_leaf_reg_ok_p(r))
            else None
        )
    elif al_equal(op, 15):
        return al_equal(nth(1, ins), r)
    elif (al_equal(op, 2) or al_equal(op, 38)):
        return (al_equal(nth(1, ins), r) and al_bool((not al_equal(nth(2, ins), r))))
    elif al_equal(op, 40):
        return (
            al_equal(nth(1, ins), r) and
            (al_bool((not al_equal(nth(2, ins), r))) and al_bool((not al_equal(nth(3, ins), r))))
        )
    else:
        return xa_be_x64_leaf_pure_def_p(ins, r)

# Worklist check proving GPR `r` is dead on every path in `wl`.
# local
def xa_ffi_cstr_reg_dead_wl(wl, r, tails, seen):
    if (wl is None):
        return True
    else:
        xs = head(wl)
        rest = tail(wl)
        if (xs is None):
            return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
        elif (not pairp(head(xs))):
            return None
        elif al_equal(head(head(xs)), 21):
            if al_equal(r, 0):
                return None
            else:
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
        elif al_equal(head(head(xs)), 9):
            if (al_equal(r, 10) or al_equal(r, 11) or al_equal(r, 0)):
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
            else:
                return None
        elif al_equal(head(head(xs)), 0):
            l = nth(1, head(xs))
            if (l in seen):
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
            else:
                return xa_ffi_cstr_reg_dead_wl(cons(tail(xs), rest), r, tails, map_put(seen, l, True))
        elif al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [7, 8])):
            tg = nth(1, head(xs))
            if (tg in seen):
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
            elif (tg in tails):
                return xa_ffi_cstr_reg_dead_wl(cons(tails.get(tg), rest), r, tails, map_put(seen, tg, True))
            elif (al_equal(r, 0) or al_equal(r, 10) or al_equal(r, 11)):
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
            else:
                return None
        elif al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [5, 6])):
            tg = nth(2, head(xs))
            wl1 = cons(tail(xs), rest)
            if (tg in seen):
                return xa_ffi_cstr_reg_dead_wl(wl1, r, tails, seen)
            elif (tg in tails):
                return xa_ffi_cstr_reg_dead_wl(cons(tails.get(tg), wl1), r, tails, map_put(seen, tg, True))
            else:
                return None
        elif al_truthy(xa_ffi_cstr_reads_reg_p(head(xs), r)):
            return None
        elif al_truthy(xa_ffi_cstr_defs_reg_p(head(xs), r)):
            return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
        else:
            return xa_ffi_cstr_reg_dead_wl(cons(tail(xs), rest), r, tails, seen)

# Prune redundant tag-2 checks (`lea tmp, [reg - 2]; test tmp, 7; jne trap`) at entry for proven `c-str` arg regs.
# local
def xa_ffi_cstr_strip_tag2(xs, cregs, tails, acc):
    if ((cregs is None) or (xs is None) or (not pairp(head(xs)))):
        return xa_rev_prepend(acc, xs)
    elif (pairp(tail(xs)) and
        pairp(tail(tail(xs))) and
        pairp(nth(1, xs)) and
        pairp(nth(2, xs)) and
        al_equal(head(head(xs)), 14) and
        al_truthy(xa_be_x64_leaf_in_p(nth(2, head(xs)), cregs)) and
        al_equal(nth(3, head(xs)), -2) and
        al_equal(head(nth(1, xs)), 13) and
        al_equal(nth(1, nth(1, xs)), nth(1, head(xs))) and
        al_equal(nth(2, nth(1, xs)), 7) and
        al_truthy(xa_be_x64_leaf_in_p(head(nth(2, xs)), [5, 6])) and
        al_equal(nth(1, nth(2, xs)), "ne")):
        tmp = nth(1, head(xs))
        rest = tail(tail(tail(xs)))
        if ((not al_truthy(xa_be_x64_leaf_in_p(tmp, cregs))) and
            al_truthy(xa_ffi_cstr_flags_dead_p(rest, xa_be_x64_leaf_all_flags(), tails, {})) and
            al_truthy(xa_ffi_cstr_reg_dead_wl([rest], tmp, tails, {}))):
            return xa_ffi_cstr_strip_tag2(rest, cregs, tails, acc)
        else:
            return xa_rev_prepend(acc, xs)
    elif al_equal(head(head(xs)), 1):
        dst = nth(1, head(xs))
        src = nth(2, head(xs))
        cr1 = xa_be_x64_leaf_drop_reg(dst, cregs, None)
        cr2 = (cons(dst, cr1) if al_truthy(xa_be_x64_leaf_in_p(src, cregs)) else cr1)
        return xa_ffi_cstr_strip_tag2(tail(xs), cr2, tails, cons(head(xs), acc))
    else:
        return xa_rev_prepend(acc, xs)

# Check whether a single reachable non-bailout block permits dropping an empty `rbp` frame (no rbp spills, tail calls only).
# local
def xa_ffi_cstr_ef_insts_ok_p(xs, cl_map):
    if (xs is None):
        return True
    else:
        ins = head(xs)
        rest = tail(xs)
        op = (head(ins) if pairp(ins) else None)
        if (al_equal(op, 9) and
            (not (xa_ffi_cstr_map_callee(nth(1, ins), cl_map) is None)) and
            pairp(rest) and
            al_equal(head(rest), [1, 4, 5]) and
            pairp(tail(rest)) and
            al_equal(nth(1, rest), [19, 5]) and
            pairp(tail(tail(rest))) and
            al_equal(nth(2, rest), [21])):
            return True
        elif al_equal(op, 9):
            return None
        elif (al_equal(ins, [1, 4, 5]) and pairp(rest) and al_equal(head(rest), [19, 5])):
            return True
        elif ((al_equal(op, 2) and al_equal(nth(2, ins), 5)) or
            ((al_equal(op, 3) or al_equal(op, 142)) and al_equal(nth(1, ins), 5))):
            return None
        else:
            return xa_ffi_cstr_ef_insts_ok_p(rest, cl_map)

# Check whether all reachable non-bailout blocks of a zero-callee-save framed function allow empty-frame elimination.
# local
def xa_ffi_cstr_empty_frame_ok_p(blks, seen, bail_bm, cl_map):
    if (blks is None):
        return True
    elif ((seen.get(head(head(blks))) is None) or al_truthy(bail_bm.get(head(head(blks))))):
        return xa_ffi_cstr_empty_frame_ok_p(tail(blks), seen, bail_bm, cl_map)
    elif al_truthy(xa_ffi_cstr_ef_insts_ok_p(tail(head(blks)), cl_map)):
        return xa_ffi_cstr_empty_frame_ok_p(tail(blks), seen, bail_bm, cl_map)
    else:
        return None

# Split entry instructions into `(pre . post)` where `pre` ends at the last straight-line `(2 dst r 6)` before any branch/38/40/write-r.
# local
def xa_ffi_cstr_hoist_split(xs, r, cur, last_pre, last_post):
    if (xs is None):
        return cons(last_pre, last_post)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        if ((not numberp(op)) or
            al_truthy(xa_be_x64_leaf_in_p(op, [5, 6, 7, 8, 9, 21, 38, 40])) or
            al_truthy(xa_ffi_cstr_writes_reg_p(ins, r))):
            return cons(last_pre, last_post)
        elif (al_equal(op, 2) and al_equal(nth(2, ins), r) and al_equal(nth(3, ins), 6)):
            cur1 = cons(ins, cur)
            return xa_ffi_cstr_hoist_split(tail(xs), r, cur1, reverse(cur1), tail(xs))
        else:
            return xa_ffi_cstr_hoist_split(tail(xs), r, cons(ins, cur), last_pre, last_post)

# Check whether instructions `xs` use `r` strictly as `base` of `38`/`40` (`disp >= 14`, never written, no calls/ext-tails).
# Returns `(cons ok-p saw-byte-ld-p)`.
# local
def xa_ffi_cstr_hoist_tail_ok(xs, r, lm, saw):
    if (xs is None):
        return cons(True, saw)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        if al_equal(op, 9):
            return cons(None, None)
        elif ((al_equal(op, 7) or al_equal(op, 8)) and (not (nth(1, ins) in lm))):
            return cons(None, None)
        elif al_truthy(xa_ffi_cstr_writes_reg_p(ins, r)):
            return cons(None, None)
        elif (al_equal(op, 38) and al_equal(nth(2, ins), r)):
            if (numberp(nth(3, ins)) and (nth(3, ins) >= 14)):
                return xa_ffi_cstr_hoist_tail_ok(tail(xs), r, lm, True)
            else:
                return cons(None, None)
        elif (al_equal(op, 40) and al_equal(nth(2, ins), r)):
            disp = (nth(4, ins) if pairp(tail(tail(tail(tail(ins))))) else 0)
            if ((not al_equal(nth(3, ins), r)) and numberp(disp) and (disp >= 14)):
                return xa_ffi_cstr_hoist_tail_ok(tail(xs), r, lm, True)
            else:
                return cons(None, None)
        elif al_truthy(xa_ffi_cstr_reads_reg_p(ins, r)):
            return cons(None, None)
        else:
            return xa_ffi_cstr_hoist_tail_ok(tail(xs), r, lm, saw)

# Verify `r` satisfies loop-invariant `c_ptr` hoisting across `post` and every other reachable non-bailout block.
# local
def xa_ffi_cstr_hoist_blks_ok(blks, seen, bail_bm, entry, r, lm, saw):
    if (blks is None):
        return saw
    elif al_truthy((
        lambda lbl:
            (True if al_equal(lbl, entry) else (True if (seen.get(lbl) is None) else bail_bm.get(lbl)))
    )(head(head(blks)))):
        return xa_ffi_cstr_hoist_blks_ok(tail(blks), seen, bail_bm, entry, r, lm, saw)
    else:
        hr = xa_ffi_cstr_hoist_tail_ok(tail(head(blks)), r, lm, saw)
        if (not al_truthy(head(hr))):
            return None
        else:
            return xa_ffi_cstr_hoist_blks_ok(tail(blks), seen, bail_bm, entry, r, lm, tail(hr))

# Find the first arg GPR in `regs` eligible for `mov r, [r + 14]` entry hoisting; returns `(r pre post)` or nil.
# local
def xa_ffi_cstr_find_hoist(regs, entry_xs, blks, seen, bail_bm, entry, lm):
    if (regs is None):
        return None
    else:
        r = head(regs)
        sp = xa_ffi_cstr_hoist_split(entry_xs, r, None, None, entry_xs)
        pr = xa_ffi_cstr_hoist_tail_ok(tail(sp), r, lm, None)
        if (al_truthy(head(pr)) and
            al_truthy(xa_ffi_cstr_hoist_blks_ok(blks, seen, bail_bm, entry, r, lm, tail(pr)))):
            return [r, head(sp), tail(sp)]
        else:
            return xa_ffi_cstr_find_hoist(tail(regs), entry_xs, blks, seen, bail_bm, entry, lm)

# Check one register-only scalar ALU/compare/shift/cmov/setcc instruction against `allowed` GPRs.
# local
def xa_ffi_cstr_alu_ok_p(ins, allowed):
    op = (head(ins) if pairp(ins) else None)
    if (not numberp(op)):
        return None
    elif (al_num_eq(op, 51) or al_num_eq(op, 191)):
        return True
    elif al_truthy(xa_be_x64_leaf_in_p(
        op,
        [1, 14, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 77, 78, 189, 139, 163]
    )):
        return (
            xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed)
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))
            else None
        )
    elif al_truthy(xa_be_x64_leaf_in_p(
        op,
        [4, 10, 11, 12, 13, 31, 32, 33, 34, 35, 36, 57, 58, 61, 62, 67, 137, 183, 138, 207, 141]
    )):
        return xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed)
    elif al_num_eq(op, 148):
        return (
            (
                xa_ffi_cstr_reg_ok_p(nth(3, ins), allowed)
                if al_truthy(xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed))
                else None
            )
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))
            else None
        )
    elif al_num_eq(op, 76):
        return (
            xa_ffi_cstr_reg_ok_p(nth(3, ins), allowed)
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed))
            else None
        )
    elif al_num_eq(op, 140):
        return xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed)
    elif al_num_eq(op, 145):
        return (
            (
                xa_ffi_cstr_reg_ok_p(nth(3, ins), allowed)
                if al_truthy(xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed))
                else None
            )
            if al_truthy(xa_be_x64_leaf_in_p(nth(1, ins), [8, 16, 32]))
            else None
        )
    elif al_num_eq(op, 16):
        return (
            al_equal(nth(2, ins), "rt_val_t")
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))
            else None
        )
    elif al_num_eq(op, 15):
        return (
            (
                al_or(
                    (string_eq_at(nth(2, ins), 0, "xstr_") if (al_len(nth(2, ins)) >= 5) else None),
                    lambda: (string_eq_at(nth(2, ins), 0, "xbx_db_") if (al_len(nth(2, ins)) >= 7) else None)
                )
                if stringp(nth(2, ins))
                else None
            )
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))
            else None
        )
    else:
        return None

# Scan one non-bailout MIR block for reachable successor labels; external tail-jumps and cold bail tails are allowed.
# local
def xa_ffi_cstr_mir_succs(xs, lm, cl_map, acc):
    if (xs is None):
        return cons(acc, True)
    elif al_truthy(xa_ffi_cstr_mir_bail_blk_p(xs)):
        return cons(acc, None)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        if al_equal(op, 21):
            return cons(acc, None)
        elif (al_equal(op, 7) or al_equal(op, 8)):
            tg = nth(1, ins)
            if (tg in lm):
                return cons(cons(tg, acc), None)
            elif (not (xa_ffi_cstr_map_callee(tg, cl_map) is None)):
                return cons(acc, None)
            else:
                return sym("fail")
        elif (al_equal(op, 5) or al_equal(op, 6)):
            if (nth(2, ins) in lm):
                return xa_ffi_cstr_mir_succs(tail(xs), lm, cl_map, cons(nth(2, ins), acc))
            else:
                return sym("fail")
        else:
            return xa_ffi_cstr_mir_succs(tail(xs), lm, cl_map, acc)

# Reachability walk over MIR blocks, treating bailout blocks as terminal leaves.
# local
def xa_ffi_cstr_mir_reach(wl, bm, nxt, lm, cl_map, bail_bm, seen):
    if (wl is None):
        return seen
    elif al_truthy(seen.get(head(wl))):
        return xa_ffi_cstr_mir_reach(tail(wl), bm, nxt, lm, cl_map, bail_bm, seen)
    elif al_truthy(bail_bm.get(head(wl))):
        return xa_ffi_cstr_mir_reach(tail(wl), bm, nxt, lm, cl_map, bail_bm, map_put(seen, head(wl), True))
    else:
        sr = xa_ffi_cstr_mir_succs(bm.get(head(wl)), lm, cl_map, None)
        if al_eq(sr, sym("fail")):
            return sym("fail")
        elif (al_truthy(tail(sr)) and (not (head(wl) in nxt))):
            return sym("fail")
        else:
            return xa_ffi_cstr_mir_reach(xa_rev_prepend(head(sr), (cons(nxt.get(head(wl)), tail(wl)) if al_truthy(tail(sr)) else tail(wl))), bm, nxt, lm, cl_map, bail_bm, map_put(seen, head(wl), True))

# Mark every non-entry MIR block that unconditionally calls/jumps to a bailout routine.
# local
def xa_ffi_cstr_mark_bail_blks(blks, entry, bm):
    if (blks is None):
        return bm
    else:
        b = head(blks)
        lbl = head(b)
        return xa_ffi_cstr_mark_bail_blks(tail(blks), entry, (
            map_put(bm, lbl, True)
            if ((not al_equal(lbl, entry)) and al_truthy(xa_ffi_cstr_mir_bail_blk_p(tail(b))))
            else bm
        ))

# Emit rewritten byte load (`movzx-rm8` when `idx` is nil, `movzx-rx8` when `idx` is a GPR) onto reversed `acc`.
# local
def xa_ffi_cstr_emit_byte_ld(dst, base, idx, disp, only_bor, hreg, pfx, cnt, rest, tails, acc):
    nd = al_wrap((disp - 14))
    if (numberp(hreg) and al_equal(base, hreg)):
        ld = ([38, dst, base, nd] if (idx is None) else ([40, dst, base, idx] if al_num_eq(nd, 0) else [40, dst, base, idx, nd]))
        return cons(cnt, cons(ld, acc))
    else:
        ld = ([38, dst, 11, nd] if (idx is None) else ([40, dst, 11, idx] if al_num_eq(nd, 0) else [40, dst, 11, idx, nd]))
        r11_ok = (True if al_equal(dst, 11) else xa_ffi_cstr_reg_dead_wl([rest], 11, tails, {}))
        if (not al_truthy(r11_ok)):
            return sym("fail")
        elif al_truthy(only_bor):
            return cons(al_wrap((cnt + 1)), cons(ld, cons([2, 11, base, 14], acc)))
        elif (not al_truthy(xa_ffi_cstr_flags_dead_p(rest, xa_be_x64_leaf_all_flags(), tails, {}))):
            return sym("fail")
        else:
            l_dn = (pfx + ("bd_" + str(cnt)))
            return cons(
                al_wrap((cnt + 1)),
                xa_rev_prepend(
                    [
                        [2, 11, base, -2],
                        [28, 11, 11],
                        [2, 11, base, 14],
                        [5, "s", l_dn],
                        [14, 11, base, 14],
                        [0, l_dn],
                        ld
                    ],
                    acc
                )
            )

# Emit one reachable non-bailout MIR block's verified/rewritten instructions onto reversed `acc`.
# `cfg` is `(lm cl-map allowed framed-p drop-frame only-bor hreg l-bail pfx tails)`. Returns `(acc cnt ub)` or `'fail`.
# local
def xa_ffi_cstr_emit_insts(xs, cfg, cnt, ub, dead, acc):
    if (xs is None):
        return [acc, cnt, ub]
    else:
        lm = nth(0, cfg)
        cl_map = nth(1, cfg)
        allowed = nth(2, cfg)
        framed_p = nth(3, cfg)
        drop_fr = nth(4, cfg)
        only_bor = nth(5, cfg)
        hreg = nth(6, cfg)
        l_bail = nth(7, cfg)
        pfx = nth(8, cfg)
        tails = nth(9, cfg)
        ins = head(xs)
        rest = tail(xs)
        op = (head(ins) if pairp(ins) else None)
        if al_truthy(dead):
            return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, True, (cons(ins, acc) if (al_equal(ins, [51]) or al_equal(ins, [191])) else acc))
        elif al_truthy(xa_ffi_cstr_mir_bail_blk_p(xs)):
            return [cons([7, l_bail], acc), cnt, True]
        elif (al_truthy(drop_fr) and
            al_equal(op, 9) and
            pairp(rest) and
            al_equal(head(rest), [1, 4, 5]) and
            pairp(tail(rest)) and
            al_equal(nth(1, rest), [19, 5]) and
            pairp(tail(tail(rest))) and
            al_equal(nth(2, rest), [21])):
            mp = xa_ffi_cstr_map_callee(nth(1, ins), cl_map)
            if (mp is None):
                return sym("fail")
            else:
                return xa_ffi_cstr_emit_insts(tail(tail(tail(rest))), cfg, cnt, ub, True, cons([7, mp], acc))
        elif (al_truthy(framed_p) and
            al_equal(ins, [1, 4, 5]) and
            pairp(rest) and
            al_equal(head(rest), [19, 5]) and
            pairp(tail(rest))):
            ex = nth(1, rest)
            eop = (head(ex) if pairp(ex) else None)
            acc1 = (acc if al_truthy(drop_fr) else cons([19, 5], cons([1, 4, 5], acc)))
            if al_equal(eop, 21):
                return xa_ffi_cstr_emit_insts(tail(tail(rest)), cfg, cnt, ub, True, cons(ex, acc1))
            elif al_equal(eop, 7):
                mp = xa_ffi_cstr_map_callee(nth(1, ex), cl_map)
                if (mp is None):
                    return sym("fail")
                else:
                    return xa_ffi_cstr_emit_insts(tail(tail(rest)), cfg, cnt, ub, True, cons([7, mp], acc1))
            else:
                return sym("fail")
        elif ((not al_truthy(framed_p)) and al_equal(op, 21)):
            return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, True, cons(ins, acc))
        elif (al_equal(op, 7) or al_equal(op, 8)):
            tg = nth(1, ins)
            if (tg in lm):
                return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, True, cons([7, lm.get(tg)], acc))
            elif ((not al_truthy(framed_p)) and (not (xa_ffi_cstr_map_callee(tg, cl_map) is None))):
                return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, True, cons([7, xa_ffi_cstr_map_callee(tg, cl_map)], acc))
            else:
                return sym("fail")
        elif (al_equal(op, 5) or al_equal(op, 6)):
            if (stringp(nth(1, ins)) and (nth(2, ins) in lm)):
                return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, None, cons([5, nth(1, ins), lm.get(nth(2, ins))], acc))
            else:
                return sym("fail")
        elif al_equal(op, 9):
            mp = xa_ffi_cstr_map_callee(nth(1, ins), cl_map)
            if (mp is None):
                return sym("fail")
            else:
                return xa_ffi_cstr_emit_insts(rest, cfg, cnt, True, None, cons([5, "e", l_bail], cons([10, 0, 15], cons([9, mp], acc))))
        elif al_equal(op, 2):
            d = nth(1, ins)
            b = nth(2, ins)
            disp = nth(3, ins)
            if (al_truthy(xa_ffi_cstr_reg_ok_p(d, allowed)) and
                numberp(disp) and
                ((al_truthy(framed_p) and (not al_truthy(drop_fr)) and al_equal(b, 5) and (disp < 0)) or
                    (al_truthy(xa_ffi_cstr_reg_ok_p(b, allowed)) and
                        (al_equal(disp, 6) or (al_equal(d, b) and al_equal(b, hreg) and al_equal(disp, 14)))))):
                return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, None, cons(ins, acc))
            else:
                return sym("fail")
        elif al_equal(op, 3):
            if (al_truthy(framed_p) and
                (not al_truthy(drop_fr)) and
                al_equal(nth(1, ins), 5) and
                numberp(nth(2, ins)) and
                (nth(2, ins) < 0) and
                al_truthy(xa_ffi_cstr_reg_ok_p(nth(3, ins), allowed))):
                return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, None, cons(ins, acc))
            else:
                return sym("fail")
        elif al_equal(op, 142):
            if (al_truthy(framed_p) and
                (not al_truthy(drop_fr)) and
                al_equal(nth(1, ins), 5) and
                numberp(nth(2, ins)) and
                (nth(2, ins) < 0) and
                numberp(nth(3, ins))):
                return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, None, cons(ins, acc))
            else:
                return sym("fail")
        elif al_equal(op, 38):
            d = nth(1, ins)
            b = nth(2, ins)
            disp = nth(3, ins)
            if (al_truthy(xa_ffi_cstr_reg_ok_p(d, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(b, allowed)) and
                (not al_equal(b, 11)) and
                numberp(disp) and
                (disp >= 14)):
                br = xa_ffi_cstr_emit_byte_ld(d, b, None, disp, only_bor, hreg, pfx, cnt, rest, tails, acc)
                if al_eq(br, sym("fail")):
                    return sym("fail")
                else:
                    return xa_ffi_cstr_emit_insts(rest, cfg, head(br), ub, None, tail(br))
            else:
                return sym("fail")
        elif al_equal(op, 40):
            d = nth(1, ins)
            b = nth(2, ins)
            ix = nth(3, ins)
            disp = (nth(4, ins) if pairp(tail(tail(tail(tail(ins))))) else 0)
            if (al_truthy(xa_ffi_cstr_reg_ok_p(d, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(b, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(ix, allowed)) and
                (not al_equal(b, 11)) and
                (not al_equal(ix, 11)) and
                numberp(disp) and
                (disp >= 14)):
                br = xa_ffi_cstr_emit_byte_ld(d, b, ix, disp, only_bor, hreg, pfx, cnt, rest, tails, acc)
                if al_eq(br, sym("fail")):
                    return sym("fail")
                else:
                    return xa_ffi_cstr_emit_insts(rest, cfg, head(br), ub, None, tail(br))
            else:
                return sym("fail")
        elif al_truthy(xa_ffi_cstr_alu_ok_p(ins, allowed)):
            return xa_ffi_cstr_emit_insts(rest, cfg, cnt, ub, None, cons(ins, acc))
        else:
            return sym("fail")

# Emit all reachable blocks of one cloned MIR function onto reversed `acc`, replacing bailout blocks with `jmp l-bail`.
# local
def xa_ffi_cstr_emit_blks(blks, seen, bail_bm, cfg, pro_ir, entry, cnt, ub, acc):
    if (blks is None):
        return [acc, ub]
    elif (seen.get(head(head(blks))) is None):
        return xa_ffi_cstr_emit_blks(tail(blks), seen, bail_bm, cfg, pro_ir, entry, cnt, ub, acc)
    else:
        b = head(blks)
        lbl = head(b)
        lm = nth(0, cfg)
        l_bail = nth(7, cfg)
        acc0 = cons([0, lm.get(lbl)], acc)
        acc1 = (xa_rev_prepend(pro_ir, acc0) if al_equal(lbl, entry) else acc0)
        if al_truthy(bail_bm.get(lbl)):
            return xa_ffi_cstr_emit_blks(tail(blks), seen, bail_bm, cfg, pro_ir, entry, cnt, True, cons([7, l_bail], acc1))
        else:
            r = xa_ffi_cstr_emit_insts(tail(b), cfg, cnt, ub, None, acc1)
            if al_eq(r, sym("fail")):
                return sym("fail")
            else:
                return xa_ffi_cstr_emit_blks(tail(blks), seen, bail_bm, cfg, pro_ir, entry, nth(1, r), nth(2, r), nth(0, r))

# Append callee-saved restores `(mov r, [rbp + off])` onto reversed `acc`.
# local
def xa_ffi_cstr_restore_csaves(pairs, acc):
    if (pairs is None):
        return acc
    else:
        return xa_ffi_cstr_restore_csaves(tail(pairs), cons([2, head(head(pairs)), 5, tail(head(pairs))], acc))

# Verify and clone one x86-64 MIR function for the zero-copy `c-str` leaf closure; returns IR list or nil.
def xa_ffi_cstr_clone_one(hlbl, u_ir, cl_map, only_bor, cregs, l_cl, pfx):
    ir = xa_norm_insts(u_ir)
    body0 = (
        xa_be_x64_leaf_strip_gs224(xa_be_x64_leaf_strip_dbg(tail(ir), None), None)
        if (pairp(ir) and al_equal(head(ir), [0, hlbl]))
        else sym("fail")
    )
    lm = (
        sym("fail")
        if al_eq(body0, sym("fail"))
        else xa_be_x64_leaf_label_map(body0, hlbl, pfx, {}, {})
    )
    sd = (xa_be_x64_leaf_stack_chk_p(body0) if (not al_eq(lm, sym("fail"))) else None)
    body1 = (sym("fail") if al_eq(lm, sym("fail")) else (tail(tail(tail(body0))) if al_truthy(sd) else body0))
    tails0 = (None if al_eq(body1, sym("fail")) else xa_be_x64_leaf_label_tails(body1, {}))
    sg_ok = (
        True
        if (not al_truthy(sd))
        else (
            xa_ffi_cstr_reg_dead_wl([body1], 11, tails0, {})
            if al_truthy(xa_ffi_cstr_flags_dead_p(body1, xa_be_x64_leaf_all_flags(), tails0, {}))
            else None
        )
    )
    pro = (
        sym("fail")
        if (al_eq(body1, sym("fail")) or
            (not al_truthy(sg_ok)) or
            al_truthy(xa_be_x64_leaf_refs_p(body1, hlbl)))
        else xa_ffi_cstr_parse_prologue(body1)
    )
    if al_eq(pro, sym("fail")):
        return None
    else:
        framed_p = nth(0, pro)
        saved = nth(1, pro)
        pro_ir0 = nth(2, pro)
        rest0 = nth(3, pro)
        tails1 = xa_be_x64_leaf_label_tails(rest0, {})
        rest = (rest0 if (cregs is None) else xa_ffi_cstr_strip_tag2(rest0, cregs, tails1, None))
        allowed = xa_ffi_cstr_saved_regs(saved, None)
        blks0 = xa_be_x64_leaf_split(rest, hlbl, None, None)
        bm0 = xa_be_x64_leaf_blk_map(blks0, {})
        nxt0 = xa_be_x64_leaf_next_map(blks0, {})
        bail_bm = xa_ffi_cstr_mark_bail_blks(blks0, hlbl, {})
        seen = xa_ffi_cstr_mir_reach([hlbl], bm0, nxt0, lm, cl_map, bail_bm, {})
        drop_fr = (
            (
                (
                    xa_ffi_cstr_empty_frame_ok_p(blks0, seen, bail_bm, cl_map)
                    if (not al_eq(seen, sym("fail")))
                    else None
                )
                if (saved is None)
                else None
            )
            if al_truthy(framed_p)
            else None
        )
        pro_ir = (None if al_truthy(drop_fr) else pro_ir0)
        hoist = (
            xa_ffi_cstr_find_hoist([7, 6, 2, 1, 8, 9], tail(head(blks0)), blks0, seen, bail_bm, hlbl, lm)
            if (al_truthy(only_bor) and (not al_eq(seen, sym("fail"))))
            else None
        )
        hreg = (None if (hoist is None) else nth(0, hoist))
        blks = (
            blks0
            if (hoist is None)
            else cons(
                cons(hlbl, xa_append_fast(nth(1, hoist), cons([2, hreg, hreg, 14], nth(2, hoist)))),
                tail(blks0)
            )
        )
        l_bail = (pfx + "bail")
        tails = xa_be_x64_leaf_label_tails(rest, {})
        cfg = [map_put(lm, hlbl, l_cl), cl_map, allowed, framed_p, drop_fr, only_bor, hreg, l_bail, pfx, tails]
        er = (
            sym("fail")
            if al_eq(seen, sym("fail"))
            else xa_ffi_cstr_emit_blks(blks, seen, bail_bm, cfg, pro_ir, hlbl, 0, None, None)
        )
        if al_eq(er, sym("fail")):
            return None
        else:
            racc0 = nth(0, er)
            ub = nth(1, er)
            racc = (
                racc0
                if (not al_truthy(ub))
                else (
                    lambda b0:
                        (
                            cons([21], cons([19, 5], cons([1, 4, 5], xa_ffi_cstr_restore_csaves(saved, b0))))
                            if (al_truthy(framed_p) and (not al_truthy(drop_fr)))
                            else cons([21], b0)
                        )
                )(cons([4, 0, 15], cons([0, l_bail], racc0)))
            )
            if al_truthy(xa_be_x64_leaf_ends_p(racc)):
                return reverse(racc)
            else:
                return None

