# [Alien pure view (python) | 75 fns, 0 structs | 1 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Unforgeable marker function tagging the base type of a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`.
def xae_t21a_ntbase_tag():
    return None

# True when `x` is a carrier base wrapper `(<xae-t21a-ntbase-tag> Base)`.
def xae_t21a_ntbase_p(x) -> bool:
    return (
        pairp(x) and
        (al_eq(head(x), xae_t21a_ntbase_tag) and (pairp(tail(x)) and al_bool((tail(tail(x)) is None))))
    )

# True when a struct field-spec list `r2` is a single newtype carrier field `((field (<tag> Base)))`.
def xae_t21a_carrier_r2_p(r2) -> bool:
    return (
        (
            (
                lambda f0:
                    (
                        (
                            (
                                (
                                    (xae_t21a_ntbase_p(head(tail(f0))) if (tail(tail(f0)) is None) else None)
                                    if pairp(tail(f0))
                                    else None
                                )
                                if (not (head(f0) is None))
                                else None
                            )
                            if symbolp(head(f0))
                            else None
                        )
                        if pairp(f0)
                        else None
                    )
            )(head(r2))
            if (tail(r2) is None)
            else None
        )
        if pairp(r2)
        else None
    )

# True when `args` of a `(struct ...)` form is a desugared newtype carrier `(Hdr (field (<tag> Base)))`.
def xae_t21a_carrier_args_p(args) -> bool:
    return (xae_t21a_carrier_r2_p(tail(args)) if pairp(args) else None)

# True when top-level form `f` is a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`.
def xae_t21a_carrier_p(f) -> bool:
    return (
        (
            (
                (
                    xae_t21a_carrier_args_p(tail(f))
                    if al_equal(string_downcase(str(head(f))), "struct")
                    else None
                )
                if (not (head(f) is None))
                else None
            )
            if symbolp(head(f))
            else None
        )
        if pairp(f)
        else None
    )

# Unwrap a carrier field list `((field (<tag> Base)))` to `((field Base))` for generic struct field readers.
def xae_t21a_unwrap_carrier_r2(r2):
    f0 = head(r2)
    return [[head(f0), head(tail(head(tail(f0))))]]

# Record newtype base metadata into `smap` during type prescanning when `f` is a desugared newtype carrier.
def xae_t21a_prescan_carrier(f, nm: str, tps, smap):
    if (not al_truthy(xae_t21a_carrier_p(f))):
        return smap
    else:
        f0 = nth(2, f)
        field = head(f0)
        base = head(tail(head(tail(f0))))
        prev = al_map_get_or(smap, sym("__nt_names"), None)
        return map_put(map_put(smap, string_to_symbol(("__nt_base:" + nm)), [tps, base, field]), sym("__nt_names"), cons(nm, prev))

# Rejects non-symbols, booleans, keywords, `!`-prefixed names, reader forms, and internal prefixes.
# local
def xae_t21a_valid_sym_p(s) -> bool:
    if ((symbolp(s) is None) or (s is None) or al_eq(s, True)):
        return None
    else:
        low = string_downcase(str(s))
        n = al_len(low)
        if al_num_eq(n, 0):
            return None
        elif (al_equal(low, "nil") or al_equal(low, "t")):
            return None
        elif (al_num_eq(al_at(low, 0), 58) or al_num_eq(al_at(low, 0), 33)):
            return None
        elif (al_equal(low, "&rest") or
            al_equal(low, "quote") or
            al_equal(low, "quasiquote") or
            al_equal(low, "unquote") or
            al_equal(low, "unquote-splicing")):
            return None
        elif (al_truthy(xae_str_pfx_p(low, "__xa_")) or
            al_truthy(xae_str_pfx_p(low, "__xam_")) or
            al_truthy(xae_str_pfx_p(low, "xa-std-"))):
            return None
        else:
            return True

# Restricts `xae-t21a-valid-sym-p` to unqualified local binder names (no `/`).
# local
def xae_t21a_valid_binder_p(s) -> bool:
    return (al_bool((string_find(str(s), "/", 0) < 0)) if al_truthy(xae_t21a_valid_sym_p(s)) else None)

# Legal user type or type-parameter identifier: excludes builtins, `_`, and declaration keywords.
# local
def xae_t21a_valid_type_ident_p(s) -> bool:
    return (
        (
            lambda low:
                (
                    al_bool((string_find(low, "|", 0) >= 0)) or
                    al_bool((string_find(
                        "|any|t|nil|_|?|or|tuple|future|i64|int|num|number|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|strbuf|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|defstruct|data|type|newtype|trait|impl|record|dyn|pack-dyn|module|import|export|",
                        ("|" + low + "|"),
                        0
                    ) < 0))
                )
        )(string_downcase(str(s)))
        if al_truthy(xae_t21a_valid_binder_p(s))
        else None
    )

# Legal `!e` effect parameter in a newtype header (excludes capabilities, `!pure`, `!unique`, and FBIP bases).
# local
def xae_t21a_valid_eff_param_p(s) -> bool:
    return (
        (
            (
                (
                    lambda low:
                        (
                            lambda n:
                                (
                                    (
                                        (
                                            (
                                                lambda tail_2:
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            xae_t21a_valid_binder_p(string_to_symbol(tail_2))
                                                                            if (not al_equal(tail_2, "strbuf"))
                                                                            else None
                                                                        )
                                                                        if (not al_equal(tail_2, "record"))
                                                                        else None
                                                                    )
                                                                    if (not al_truthy(xae_type_fbip_base_p(tail_2)))
                                                                    else None
                                                                )
                                                                if (not al_truthy(xae_cap_name_valid_p(tail_2)))
                                                                else None
                                                            )
                                                            if (not al_equal(tail_2, "unique"))
                                                            else None
                                                        )
                                                        if (not al_equal(tail_2, "pure"))
                                                        else None
                                                    )
                                            )(al_sub(low, 1, n))
                                            if (string_find(low, "/", 0) < 0)
                                            else None
                                        )
                                        if al_num_eq(al_at(low, 0), 33)
                                        else None
                                    )
                                    if (n > 1)
                                    else None
                                )
                        )(al_len(low))
                )(string_downcase(str(s)))
                if (not al_eq(s, True))
                else None
            )
            if (not (s is None))
            else None
        )
        if symbolp(s)
        else None
    )

# Legal base-type symbol: plain or qualified non-reserved symbols, or `!`-prefixed valid symbols (rejecting `!nil`, `!123`).
# local
def xae_t21a_valid_type_sym_p(s) -> bool:
    return (
        (
            (
                (
                    lambda low:
                        (
                            lambda n:
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            lambda base:
                                                                (
                                                                    lambda p:
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        xae_t21a_valid_sym_p(string_to_symbol(base))
                                                                                        if al_equal(al_at(p, 1), [string_to_symbol(base)])
                                                                                        else None
                                                                                    )
                                                                                    if al_eq(al_at(p, 0), sym("ok"))
                                                                                    else None
                                                                                )
                                                                                if (not al_num_eq(al_at(base, 0), 47))
                                                                                else None
                                                                            )
                                                                            if (not al_equal(base, "_"))
                                                                            else None
                                                                        )
                                                                )(try_parse_lisp(base))
                                                        )(al_sub(low, 1, n))
                                                        if (n > 1)
                                                        else None
                                                    )
                                                    if al_num_eq(al_at(low, 0), 33)
                                                    else xae_t21a_valid_sym_p(s)
                                                )
                                                if (not al_num_eq(al_at(low, al_wrap((n - 1))), 47))
                                                else None
                                            )
                                            if (not al_num_eq(al_at(low, 0), 47))
                                            else None
                                        )
                                        if (not al_equal(low, "_"))
                                        else None
                                    )
                                    if (n > 0)
                                    else None
                                )
                        )(al_len(low))
                )(string_downcase(str(s)))
                if (not al_eq(s, True))
                else None
            )
            if (not (s is None))
            else None
        )
        if symbolp(s)
        else None
    )

# Validates newtype header parameters and rejects duplicates (case-insensitively, including the type name).
# local
def xae_t21a_check_tparams(ps, seen, acc):
    if (ps is None):
        return reverse(acc)
    else:
        tp = head(ps)
        ok = al_or(xae_t21a_valid_type_ident_p(tp), lambda: xae_t21a_valid_eff_param_p(tp))
        low = (
            string_downcase(str(tp))
            if al_truthy(ok)
            else xae_raise(("newtype: invalid type parameter " + xae_format_sexp(tp)))
        )
        if (low in seen):
            return xae_raise(("newtype: duplicate type parameter " + xae_format_sexp(tp)))
        else:
            return xae_t21a_check_tparams(tail(ps), map_put(seen, low, True), cons(low, acc))

# Validates a newtype header (`Name` or `(Name tp1 ...)`), returning the list of lowercased parameter names.
# local
def xae_t21a_check_hdr(hdr):
    if (symbolp(hdr) and (not (hdr is None))):
        if al_truthy(xae_t21a_valid_type_ident_p(hdr)):
            return None
        else:
            return xae_raise(("newtype: invalid type name " + xae_format_sexp(hdr)))
    elif (pairp(hdr) and
        al_truthy(xae_proper_list_p(hdr)) and
        al_truthy(xae_t21a_valid_type_ident_p(head(hdr)))):
        if pairp(tail(hdr)):
            return xae_t21a_check_tparams(tail(hdr), map_put({}, string_downcase(str(head(hdr))), True), None)
        else:
            return xae_raise(("newtype: generic type header expects at least 1 type parameter " + xae_format_sexp(hdr)))
    else:
        return xae_raise(("newtype: invalid type header " + xae_format_sexp(hdr)))

# Raises message 17 if any symbol inside a vector length expression names a header type parameter in `tpset`.
# local
def xae_t21a_chk_len_expr(e, tpset) -> bool:
    if (symbolp(e) and (not (e is None))):
        low = string_downcase(str(e))
        if (low in tpset):
            return xae_raise(("newtype: length parameter " + low + " is not supported in a newtype header"))
        else:
            return True
    elif pairp(e):
        xae_t21a_chk_len_expr(head(e), tpset)
        return xae_t21a_chk_len_expr(tail(e), tpset)
    else:
        return True

# Recursively scans a newtype base type for any header type parameter used as a vector length index (message 17).
# local
def xae_t21a_chk_no_len_param(ty, tpset) -> bool:
    if (not (pairp(ty) and
        al_truthy(xae_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (head(ty) is None)))):
        return True
    else:
        hs = xae_unbang_type_str(head(ty))
        args = tail(ty)
        n = xae_proper_list_len_loop(args, 0)
        if ((al_equal(hs, "vec") or al_equal(hs, "vector")) and al_num_eq(n, 2)):
            xae_t21a_chk_no_len_param(head(args), tpset)
            return xae_t21a_chk_len_expr(head(tail(args)), tpset)
        elif (al_truthy(xae_typed_vec_head_p(hs)) and al_num_eq(n, 1)):
            return xae_t21a_chk_len_expr(head(args), tpset)
        else:
            return xae_t21a_chk_no_len_list(args, tpset)

# Helper walking child type expressions for `xae-t21a-chk-no-len-param`.
# local
def xae_t21a_chk_no_len_list(xs, tpset) -> bool:
    if (not pairp(xs)):
        return True
    else:
        xae_t21a_chk_no_len_param(head(xs), tpset)
        return xae_t21a_chk_no_len_list(tail(xs), tpset)

# Validates a `(newtype Hdr Base [field])` form (messages 1-8 and 17) and emits `(struct Hdr (field (<tag> Base)))`.
# local
def xae_t21a_desugar_one(f):
    if ((not al_truthy(xae_proper_list_p(f))) or (not pairp(tail(f))) or (not pairp(tail(tail(f))))):
        return xae_raise("newtype: expected (newtype Name BaseType [field-name])")
    else:
        hdr = head(tail(f))
        base = nth(2, f)
        rest = tail(tail(tail(f)))
        tps = xae_t21a_check_hdr(hdr)
        _bt = (
            True
            if (al_truthy(xae_t21a_valid_type_sym_p(base)) or
                (pairp(base) and
                    al_truthy(xae_proper_list_p(base)) and
                    al_truthy(xae_t21a_valid_type_sym_p(head(base))) and
                    pairp(tail(base))))
            else xae_raise(("newtype: invalid base type " + xae_format_sexp(base)))
        )
        field = (sym("val") if (rest is None) else ((
            lambda fn:
                (
                    fn
                    if (al_truthy(xae_t21a_valid_binder_p(fn)) and
                        (not al_equal(str(fn), "_")) and
                        (not al_equal(string_downcase(str(fn)), "p")))
                    else xae_raise(("newtype: invalid field name " + xae_format_sexp(fn)))
                )
        )(head(rest)) if (pairp(rest) and (tail(rest) is None)) else xae_raise("newtype: expected (newtype Name BaseType [field-name])")))
        _nl = (True if (tps is None) else xae_t21a_chk_no_len_param(base, xae_tparam_set(tps, {})))
        return [sym("struct"), hdr, [field, [xae_t21a_ntbase_tag, base]]]

# True when `hd` names `newtype`, `macros/newtype`, or `<alias>/newtype` for an active `macros` alias in `maliases`.
# local
def xae_t21a_newtype_head_p(hd, maliases) -> bool:
    return (
        (
            (
                lambda s:
                    (
                        al_equal(s, "newtype") or
                        (
                            al_bool((al_len(s) > 8)) and
                            (
                                al_equal(al_sub(s, al_wrap((al_len(s) - 8)), al_len(s)), "/newtype") and
                                al_bool((al_sub(s, 0, al_wrap((al_len(s) - 8))) in maliases))
                            )
                        )
                    )
            )(string_downcase(str(hd)))
            if (not (hd is None))
            else None
        )
        if symbolp(hd)
        else None
    )

# True when `forms` defines an explicit `(module macros ...)` declaration.
# local
def xae_t21a_has_macros_mod_p(forms) -> bool:
    if (not pairp(forms)):
        return None
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (not (head(f) is None)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            symbolp(head(tail(f))) and
            (not (head(tail(f)) is None)) and
            al_equal(string_downcase(str(head(tail(f)))), "macros")):
            return True
        else:
            return xae_t21a_has_macros_mod_p(tail(forms))

# Extract the `:as` alias from an `(import macros ...)` form, returning `(is-macros-import . alias-or-nil)`.
# local
def xae_t21a_parse_macros_import(f):
    if (pairp(f) and
        symbolp(head(f)) and
        (not (head(f) is None)) and
        al_equal(string_downcase(str(head(f))), "import") and
        pairp(tail(f)) and
        symbolp(head(tail(f))) and
        (not (head(tail(f)) is None)) and
        al_equal(string_downcase(str(head(tail(f)))), "macros") and
        al_truthy(xae_proper_list_p(f))):
        return cons(True, xae_t21a_find_as_alias(tail(tail(f))))
    else:
        return cons(None, None)

# Scan import option list for `:as <sym>` and return the lowercased alias string or nil.
# local
def xae_t21a_find_as_alias(opts):
    if (not pairp(opts)):
        return None
    elif (symbolp(head(opts)) and
        (not (head(opts) is None)) and
        al_equal(string_downcase(str(head(opts))), ":as") and
        pairp(tail(opts)) and
        symbolp(head(tail(opts))) and
        (not (head(tail(opts)) is None))):
        return string_downcase(str(head(tail(opts))))
    else:
        return xae_t21a_find_as_alias(tail(opts))

# Walk `let`/`let*`/`par-let` binding initializers (skipping binding pair heads like `(newtype 5)`) for `xae-t21a-chk-nested`.
# local
def xae_t21a_chk_nested_bnds(bnds, maliases) -> bool:
    if (not pairp(bnds)):
        return True
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            xae_t21a_chk_nested_list(tail(b), maliases)
        else:
            True
        return xae_t21a_chk_nested_bnds(tail(bnds), maliases)

# Reject any nested `(newtype Name Base ...)` declaration (2+ args) in expression position (message 9),
# while allowing binders, parameters, and 1-arg forms named `newtype`.
# local
def xae_t21a_chk_nested(e, maliases) -> bool:
    if (not pairp(e)):
        return True
    else:
        hd = head(e)
        if (symbolp(hd) and (not (hd is None))):
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or
                al_equal(hn, "quasiquote") or
                al_equal(hn, "__xa_vec_lit") or
                al_equal(hn, "defmacro") or
                al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data") or
                al_equal(hn, "type")):
                return True
            elif ((al_equal(hn, "def") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "defun-local")) and
                pairp(tail(e)) and
                pairp(tail(tail(e)))):
                return xae_t21a_chk_nested_list(tail(tail(tail(e))), maliases)
            elif (al_equal(hn, "lambda") and pairp(tail(e))):
                return xae_t21a_chk_nested_list(tail(tail(e)), maliases)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and pairp(tail(e))):
                xae_t21a_chk_nested_bnds(head(tail(e)), maliases)
                return xae_t21a_chk_nested_list(tail(tail(e)), maliases)
            elif (al_truthy(xae_t21a_newtype_head_p(hd, maliases)) and pairp(tail(e)) and pairp(tail(tail(e)))):
                return xae_raise("newtype: a newtype declaration is only allowed at top level or directly inside a module")
            else:
                return xae_t21a_chk_nested_list(tail(e), maliases)
        else:
            xae_t21a_chk_nested(hd, maliases)
            return xae_t21a_chk_nested_list(tail(e), maliases)

# Walk a list of sub-expressions for `xae-t21a-chk-nested`.
# local
def xae_t21a_chk_nested_list(xs, maliases) -> bool:
    if (not pairp(xs)):
        return True
    else:
        xae_t21a_chk_nested(head(xs), maliases)
        return xae_t21a_chk_nested_list(tail(xs), maliases)

# Desugar one scope's forms (top level or module body), returning `(values out-forms found-newtype-p)`.
# local
def xae_t21a_desugar_scope(forms, maliases, has_mm: bool, in_mod: bool, acc, found: bool):
    if (not pairp(forms)):
        return (reverse(acc), found)
    else:
        f = head(forms)
        if (not pairp(f)):
            return xae_t21a_desugar_scope(tail(forms), maliases, has_mm, in_mod, cons(f, acc), found)
        elif al_truthy(xae_t21a_newtype_head_p(head(f), maliases)):
            return xae_t21a_desugar_scope(tail(forms), maliases, has_mm, in_mod, cons(xae_t21a_desugar_one(f), acc), True)
        elif ((not al_truthy(in_mod)) and
            symbolp(head(f)) and
            (not (head(f) is None)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            al_truthy(xae_proper_list_p(f))):
            mbody, mfound = xae_t21a_desugar_scope(tail(tail(f)), map_put({}, "macros", True), has_mm, True, None, None)
            mbody2 = (
                xae_t21a_strip_macros_imports(mbody, None)
                if (al_truthy(mfound) and (not al_truthy(has_mm)))
                else mbody
            )
            return xae_t21a_desugar_scope(tail(forms), maliases, has_mm, in_mod, cons(cons(head(f), cons(head(tail(f)), mbody2)), acc), (found if al_truthy(found) else mfound))
        else:
            mi = xae_t21a_parse_macros_import(f)
            if al_truthy(head(mi)):
                ma2 = (maliases if (tail(mi) is None) else map_put(maliases, tail(mi), True))
                return xae_t21a_desugar_scope(tail(forms), ma2, has_mm, in_mod, cons(f, acc), found)
            else:
                xae_t21a_chk_nested(f, maliases)
                return xae_t21a_desugar_scope(tail(forms), maliases, has_mm, in_mod, cons(f, acc), found)

# Drop synthetic `(import macros ...)` directives when no `(module macros ...)` is defined and newtype was used.
# local
def xae_t21a_strip_macros_imports(forms, acc):
    if (not pairp(forms)):
        return reverse(acc)
    else:
        mi = xae_t21a_parse_macros_import(head(forms))
        return xae_t21a_strip_macros_imports(tail(forms), (acc if al_truthy(head(mi)) else cons(head(forms), acc)))

# Entry point called by `xae-eval-program` to desugar compiler-native `newtype` declarations across top level and modules.
def xae_t21a_desugar_forms(forms):
    has_mm = xae_t21a_has_macros_mod_p(forms)
    out, found = xae_t21a_desugar_scope(forms, map_put({}, "macros", True), has_mm, None, None, None)
    if (al_truthy(found) and (not al_truthy(has_mm))):
        return xae_t21a_strip_macros_imports(out, None)
    else:
        return out

# Extract the base target newtype name of `ty` (unwrapping refinements, `!`, and type aliases), or nil if non-newtype.
# local
def xae_t21a_base_target(ty, tpset, smap, depth: int):
    if (depth > 32):
        return None
    elif (symbolp(ty) and (not (ty is None))):
        s = xae_unbang_type_str(ty)
        if (s in tpset):
            return None
        elif (string_to_symbol(("__nt_base:" + s)) in smap):
            return s
        elif (not (xae_lookup_alias(s, smap) is None)):
            ar = xae_lookup_alias(s, smap)
            if (al_at(ar, 0) is None):
                return xae_t21a_base_target(al_at(ar, 1), {}, smap, al_wrap((depth + 1)))
            else:
                return None
        else:
            return None
    elif (pairp(ty) and symbolp(head(ty)) and (not (head(ty) is None))):
        hs = xae_unbang_type_str(head(ty))
        if (string_to_symbol(("__nt_base:" + hs)) in smap):
            return hs
        elif al_truthy(xae_t12_refine_p(ty, smap, tpset)):
            return xae_t21a_base_target(head(ty), tpset, smap, al_wrap((depth + 1)))
        elif (not (xae_lookup_alias(hs, smap) is None)):
            ar = xae_lookup_alias(hs, smap)
            return xae_t21a_base_target(al_at(ar, 1), xae_tparam_set(al_at(ar, 0), {}), smap, al_wrap((depth + 1)))
        else:
            return None
    else:
        return None

# Slice an ordered cycle path starting at `target`, returning `("a" "b" ... "a")`.
# local
def xae_t21a_cycle_slice(path: XaeStrList, target: str) -> XaeStrList:
    if (not pairp(path)):
        return [target]
    elif al_equal(head(path), target):
        return append(path, [target])
    else:
        return xae_t21a_cycle_slice(tail(path), target)

# True when `target` already appears in `path`.
# local
def xae_t21a_in_path_p(path: XaeStrList, target: str) -> bool:
    return (
        (True if al_equal(head(path), target) else xae_t21a_in_path_p(tail(path), target))
        if pairp(path)
        else None
    )

# Follow newtype base links from `nm`, raising message 16 on any cycle.
# local
def xae_t21a_check_one_cycle(nm: str, path: XaeStrList, smap) -> bool:
    rec = smap.get(string_to_symbol(("__nt_base:" + nm)))
    if (rec is None):
        return True
    else:
        tpset = xae_tparam_set(al_at(rec, 0), {})
        nxt = xae_t21a_base_target(al_at(rec, 1), tpset, smap, 0)
        if (nxt is None):
            return True
        elif al_truthy(xae_t21a_in_path_p(path, nxt)):
            return xae_raise(("newtype: cyclic newtype definition " + string_join(xae_t21a_cycle_slice(path, nxt), " -> ")))
        else:
            return xae_t21a_check_one_cycle(nxt, append(path, [nxt]), smap)

# True when a newtype's raw base (or chain target) is `!`-prefixed (affine newtype), following newtype chains with the
# type aliases of each base expanded as the compiler expands them before it collects newtype bases.
# local
def xae_t21a_base_affine_p(ty, tpset, smap, depth: int) -> bool:
    if (depth > 32):
        return None
    else:
        ex = xae_t21a_unwrap_nt(xae_t21a_ta_exp(ty, tpset, {}, None, smap, 0), tpset, smap)
        hd = (ex if (symbolp(ex) and (not (ex is None))) else (head(ex) if (pairp(ex) and symbolp(head(ex)) and (not (head(ex) is None))) else None))
        s = ("" if (hd is None) else string_downcase(str(hd)))
        if (hd is None):
            return None
        elif al_truthy(xae_sym_bang_p(hd)):
            return True
        elif (symbolp(ex) and (s in tpset)):
            return None
        elif (string_to_symbol(("__nt_base:" + s)) in smap):
            rec = smap.get(string_to_symbol(("__nt_base:" + s)))
            return xae_t21a_base_affine_p(al_at(rec, 1), xae_tparam_set(al_at(rec, 0), {}), smap, al_wrap((depth + 1)))
        else:
            return None

# The nominal `N` for a `(struct N)` the alias expansion wrote for newtype `N`, unless the header parameters `tpset`
# shadow `N`, as the compiler's `xa-ta-unwrap-nt` gives it back at every use site; any other type is unchanged.
# local
def xae_t21a_unwrap_nt(ty, tpset, smap):
    if (pairp(ty) and
        symbolp(head(ty)) and
        al_equal(string_downcase(str(head(ty))), "struct") and
        pairp(tail(ty)) and
        (tail(tail(ty)) is None) and
        symbolp(head(tail(ty))) and
        (not (head(tail(ty)) is None))):
        s = string_downcase(str(head(tail(ty))))
        if ((string_to_symbol(("__nt_base:" + s)) in smap) and (not (s in tpset))):
            return head(tail(ty))
        else:
            return ty
    else:
        return ty

# Type `ty` with its aliases expanded like the compiler's `xa-ta-exp-eval`: an alias becomes its target with the
# (already expanded) arguments substituted (`sub`), the header parameters `tpset` shadow aliases, and inside an alias
# body (`inbody`) a bare name of a 0-arity struct, ADT or newtype becomes the capture-free `(struct Name)`, which
# `xae-t21a-unwrap-nt` turns back into a newtype, so an alias that names a newtype stands for that newtype.
# local
def xae_t21a_ta_exp(ty, tpset, sub, inbody: bool, smap, depth: int):
    if (depth > 32):
        return ty
    elif (symbolp(ty) and (not (ty is None))):
        s = string_downcase(str(ty))
        ar = (None if ((s in sub) or (s in tpset)) else xae_lookup_alias(s, smap))
        if (s in sub):
            return sub.get(s)
        elif (s in tpset):
            return ty
        elif ((not (ar is None)) and (al_at(ar, 0) is None)):
            return xae_t21a_ta_exp(al_at(ar, 1), {}, {}, True, smap, al_wrap((depth + 1)))
        elif (al_truthy(inbody) and (ar is None) and al_equal(xae_lookup_tdecl_arity(s, smap), 0)):
            return [sym("struct"), ty]
        else:
            return ty
    elif (pairp(ty) and
        al_truthy(xae_proper_list_p(ty)) and
        symbolp(head(ty)) and
        (not (head(ty) is None))):
        hs = string_downcase(str(head(ty)))
        if (al_equal(hs, "struct") or al_equal(hs, "quote")):
            return ty
        else:
            ar = xae_lookup_alias(hs, smap)
            args = xae_t21a_ta_exp_list(tail(ty), tpset, sub, inbody, smap, depth, None)
            if ((not (ar is None)) and
                al_num_eq(xae_proper_list_len_loop(al_at(ar, 0), 0), xae_proper_list_len_loop(args, 0))):
                return xae_t21a_ta_exp(al_at(ar, 1), {}, xae_t15r_zip_map(al_at(ar, 0), args, {}), True, smap, al_wrap((depth + 1)))
            else:
                return cons(head(ty), args)
    else:
        return ty

# Each element of type list `ts` expanded by `xae-t21a-ta-exp`, in order.
# local
def xae_t21a_ta_exp_list(ts, tpset, sub, inbody: bool, smap, depth: int, acc):
    if (not pairp(ts)):
        return reverse(acc)
    else:
        return xae_t21a_ta_exp_list(tail(ts), tpset, sub, inbody, smap, depth, cons(xae_t21a_ta_exp(head(ts), tpset, sub, inbody, smap, al_wrap((depth + 1))), acc))

# Compute and memoize the erased runtime descriptor `__nt_erased:<nm>` for one newtype (after cycle checks).
# local
def xae_t21a_erase_one(nm: str, smap):
    ek = string_to_symbol(("__nt_erased:" + nm))
    if (ek in smap):
        return smap
    else:
        rec = smap.get(string_to_symbol(("__nt_base:" + nm)))
        if (rec is None):
            return smap
        else:
            tpset = xae_tparam_set(al_at(rec, 0), {})
            base = al_at(rec, 1)
            nxt = xae_t21a_base_target(base, tpset, smap, 0)
            sm1 = (smap if (nxt is None) else xae_t21a_erase_one(nxt, smap))
            pt = xae_norm_type(base, tpset, sm1)
            aff = xae_t21a_base_affine_p(base, tpset, sm1, 0)
            return map_put(map_put(sm1, ek, pt), string_to_symbol(("__nt_affine:" + nm)), aff)

# Check all prescanned newtypes for cycles (message 16) and populate `__nt_erased:<n>` and `__nt_affine:<n>`.
def xae_t21a_finalize_prescan(nt_names, smap):
    if (nt_names is None):
        return smap
    else:
        _chk = xae_t21a_check_cycles_all(nt_names, smap)
        return xae_t21a_erase_all(nt_names, smap)

# Helper running cycle detection over all prescanned newtype names.
# local
def xae_t21a_check_cycles_all(nms, smap) -> bool:
    if (not pairp(nms)):
        return True
    else:
        xae_t21a_check_one_cycle(head(nms), [head(nms)], smap)
        return xae_t21a_check_cycles_all(tail(nms), smap)

# Helper computing erased runtime descriptors for all prescanned newtype names.
# local
def xae_t21a_erase_all(nms, smap):
    if (not pairp(nms)):
        return smap
    else:
        return xae_t21a_erase_all(tail(nms), xae_t21a_erase_one(head(nms), smap))

# True when `x` is a `&`-prefixed borrow type symbol (`&Buf`, `&Ids`), excluding `&rest` and `&open`.
def xae_t21a_sym_amp_p(x) -> bool:
    return (
        (
            (
                lambda s:
                    (
                        al_bool((al_len(s) > 1)) and
                        (
                            al_bool(al_num_eq(al_at(s, 0), 38)) and
                            (al_bool((not al_equal(s, "&rest"))) and al_bool((not al_equal(s, "&open"))))
                        )
                    )
            )(string_downcase(str(x)))
            if (not (x is None))
            else None
        )
        if symbolp(x)
        else None
    )

# True when `hd` is a `!`- or `&`-prefixed symbol whose tail names a declared newtype in `smap`.
def xae_t21a_qual_nt_head_p(hd, smap) -> bool:
    return (
        (
            lambda s:
                (
                    al_bool((al_len(s) > 1)) and
                    al_bool((string_to_symbol(("__nt_erased:" + al_sub(s, 1, al_len(s)))) in smap))
                )
        )(string_downcase(str(hd)))
        if al_truthy(al_or(xae_sym_bang_p(hd), lambda: xae_t21a_sym_amp_p(hd)))
        else None
    )

# Human-readable erased base name of declared newtype `nm` in `smap` for diagnostics 14 and 15.
def xae_t21a_erased_name(nm: str, smap) -> str:
    pt = smap.get(string_to_symbol(("__nt_erased:" + nm)))
    if al_equal(pt, 1):
        return "i64"
    elif al_equal(pt, 0):
        return "any"
    elif pairp(pt):
        if al_truthy(xae_or_pt_p(pt)):
            return "or"
        elif al_truthy(xae_opt_pt_p(pt)):
            return "?"
        else:
            return str(head(pt))
    elif stringp(pt):
        if al_truthy(xae_str_pfx_p(pt, "opt:")):
            return ("(? " + al_sub(pt, 4, al_len(pt)) + ")")
        elif al_truthy(xae_str_pfx_p(pt, "tup:")):
            return "tuple"
        elif al_truthy(xae_str_pfx_p(pt, "sym:")):
            return ("'" + al_sub(pt, 4, al_len(pt)))
        else:
            return pt
    else:
        return "any"

# Raise diagnostic 14 (`!N`) or 15 (`&N`) when newtype `tail` does not erase to an FBIP container base.
# local
def xae_t21a_raise_bad_qual(is_amp: bool, tail_2: str, smap):
    bn = xae_t21a_erased_name(tail_2, smap)
    if al_truthy(is_amp):
        return xae_raise(("Type error: &" + tail_2 + " is not a borrow type: newtype " + tail_2 + " erases to " + bn + ", which has no borrowed form"))
    else:
        return xae_raise(("Type error: !" + tail_2 + " is not a unique type: newtype " + tail_2 + " erases to " + bn + ", which has no unique form"))

# Validate a bare `!N` or `&N` newtype annotation, enforcing FBIP base eligibility, top-level placement, and 0-arity.
def xae_t21a_validate_qual_sym(is_amp: bool, tail_2: str, smap, intarg) -> bool:
    if ((not al_truthy(is_amp)) and al_truthy(intarg)):
        return xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
    elif (al_truthy(is_amp) and al_truthy(intarg)):
        return xae_raise(("Type error: unknown type &" + tail_2))
    elif (not al_truthy(xae_t21a_qual_nt_ok_p(is_amp, tail_2, smap))):
        return xae_t21a_raise_bad_qual(is_amp, tail_2, smap)
    else:
        ar = xae_lookup_tdecl_arity(tail_2, smap)
        if ((not (ar is None)) and al_num_eq(ar, 0)):
            return True
        else:
            return xae_raise(("Type error: type " + tail_2 + " expects " + str(ar) + (" type argument, got 0" if al_num_eq(ar, 1) else " type arguments, got 0")))

# Validate a parameterized `(!N a ...)` or `(&N a ...)` newtype annotation, enforcing FBIP base, arity, and args.
def xae_t21a_validate_qual_app(is_amp: bool, tail_2: str, args, smap, tpset, effset, intarg) -> bool:
    if ((not al_truthy(is_amp)) and al_truthy(intarg)):
        return xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
    elif (al_truthy(is_amp) and al_truthy(intarg)):
        return xae_raise(("Type error: unknown parameterized type &" + tail_2))
    elif (not al_truthy(xae_t21a_qual_nt_ok_p(is_amp, tail_2, smap))):
        return xae_t21a_raise_bad_qual(is_amp, tail_2, smap)
    else:
        ar = xae_lookup_tdecl_arity(tail_2, smap)
        n = xae_proper_list_len_loop(args, 0)
        if ((ar is None) or (not al_num_eq(n, ar))):
            return xae_raise(("Type error: type " + tail_2 + " expects " + str(ar) + (" type argument, got " if al_num_eq(ar, 1) else " type arguments, got ") + str(n)))
        else:
            return xae_validate_targ_list_pos(
                args,
                xae_lookup_tdecl_params(tail_2, smap),
                None,
                tail_2,
                smap,
                tpset,
                effset
            )

# Rewrite a `!`- or `&`-prefixed type symbol inside a module, qualifying non-builtin user newtype names.
def xae_t21a_mod_rw_qual_sym(texpr, tpset, env):
    s = str(texpr)
    low = string_downcase(s)
    n = al_len(s)
    if ((n <= 1) or (low in tpset)):
        return texpr
    else:
        pfx = al_sub(s, 0, 1)
        tail_2 = al_sub(s, 1, n)
        tlow = al_sub(low, 1, n)
        if (al_truthy(xae_type_fbip_base_p(tlow)) or
            al_equal(tlow, "record") or
            al_equal(tlow, "strbuf") or
            al_equal(tlow, "rest") or
            al_equal(tlow, "open") or
            al_equal(tlow, "pure") or
            al_truthy(xae_cap_name_valid_p(tlow))):
            return texpr
        else:
            rw = xae_mod_rw_sym(string_to_symbol(tail_2), tpset, True, env)
            if al_equal(string_downcase(str(rw)), tlow):
                return texpr
            else:
                return string_to_symbol((pfx + str(rw)))

# Extract a let/let* typed binding variable while permitting `!N` / `(!N ...)` newtypes validated by `smap`.
def xae_t21a_extract_bind_lhs(lhs, smap):
    if symbolp(lhs):
        return lhs
    elif (pairp(lhs) and symbolp(head(lhs)) and pairp(tail(lhs)) and (tail(tail(lhs)) is None)):
        ty = head(tail(lhs))
        if ((symbolp(ty) and al_truthy(xae_t21a_qual_nt_head_p(ty, smap))) or
            (pairp(ty) and symbolp(head(ty)) and al_truthy(xae_t21a_qual_nt_head_p(head(ty), smap)))):
            return head(lhs)
        else:
            return xae_extract_bind_lhs(lhs)
    else:
        return None

# True when `s` (without leading `!`) names a declared newtype whose erased base is an FBIP container type.
def xae_t21a_bang_nt_ok_p(s: str, smap) -> bool:
    if (not (string_to_symbol(("__nt_erased:" + s)) in smap)):
        return None
    else:
        pt = smap.get(string_to_symbol(("__nt_erased:" + s)))
        return (
            al_or(
                xae_type_fbip_base_p(pt),
                lambda: (
                    True
                    if al_equal(pt, "strbuf")
                    else al_or(
                        xae_str_pfx_p(pt, "rec:"),
                        lambda: al_or(
                            xae_str_pfx_p(pt, "vecn:"),
                            lambda: al_or(
                                xae_str_pfx_p(pt, "i64vn:"),
                                lambda: al_or(
                                    xae_str_pfx_p(pt, "f64vn:"),
                                    lambda: al_or(
                                        xae_str_pfx_p(pt, "f32vn:"),
                                        lambda: al_or(xae_str_pfx_p(pt, "i32vn:"), lambda: xae_str_pfx_p(pt, "u8vn:"))
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if stringp(pt)
            else None
        )

# True when `!N` (an affine container base) or `&N` (any container base with a borrowed form, affine or plain)
# is admissible for newtype `s`, matching the compiler's messages 14 and 15.
def xae_t21a_qual_nt_ok_p(is_amp: bool, s: str, smap) -> bool:
    return (
        (
            is_amp
            if al_truthy(is_amp)
            else al_bool((not (al_map_get_or(smap, string_to_symbol(("__nt_affine:" + s)), None) is None)))
        )
        if al_truthy(xae_t21a_bang_nt_ok_p(s, smap))
        else None
    )

# True when lowercase name `low` is a declared newtype in `smap`.
def xae_t21a_is_newtype_p(low: str, smap) -> bool:
    return al_bool((string_to_symbol(("__nt_erased:" + low)) in smap))

# Evaluates a type-pattern runtime test `(: p N)` for declared newtype `low` using its erased base representation
# (strict `bool` matching `xae-t18-leaf-test`, `t` when base erases to `any`, else `xae-type-ok-p`).
def xae_t21a_type_pat_test(low: str, val, smap) -> bool:
    pt = smap.get(string_to_symbol(("__nt_erased:" + low)))
    if (al_equal(pt, "bool") or al_equal(pt, "opt:bool")):
        return (al_eq(val, True) or al_bool((val is None)))
    else:
        return xae_type_ok_p(pt, val, smap)

# Internal evaluator form `(__xae_b_nt_ok_p base-pt expr)` implementing `<n>-p` as the base representation test.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_t21a_eval_nt_ok_p(args, lenv, genv, d: int):
    v, ng1 = xae_eval_nt_d(head(tail(args)), lenv, genv, d)
    return (xae_type_ok_p(head(args), v, xae_genv_structs(ng1)), ng1)

# Evaluates a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`, binding erased guarded identity helpers.
def xae_t21a_eval_newtype(args, genv):
    hinfo = xae_parse_type_hdr(head(args), "Struct error")
    nstr = al_at(hinfo, 0)
    _dchk = xae_chk_struct_redecl(nstr, xae_genv_structs(genv))
    ntparams = al_at(hinfo, 1)
    tparams = al_at(hinfo, 2)
    tpset = xae_tparam_set(tparams, {})
    sname = string_to_symbol(nstr)
    f0 = head(tail(args))
    field_sym = head(f0)
    fstr = string_downcase(str(field_sym))
    base = head(tail(head(tail(f0))))
    smap = xae_genv_structs(genv)
    smap0 = xae_smap_add_all_tparams(
        map_put(map_put(map_put(smap, string_to_symbol(("__typ_decl:" + nstr)), ntparams), string_to_symbol(("__typ_params:" + nstr)), tparams), string_to_symbol(("__stype:" + nstr)), True),
        tparams
    )
    raw_fields = [[field_sym, base]]
    _vbase = xae_strip_param_types(raw_fields, "newtype", smap0, tpset)
    base_pt = (
        smap0.get(string_to_symbol(("__nt_erased:" + nstr)))
        if (string_to_symbol(("__nt_erased:" + nstr)) in smap0)
        else xae_norm_type(base, tpset, smap0)
    )
    is_aff = al_map_get_or(smap0, string_to_symbol(("__nt_affine:" + nstr)), xae_t21a_base_affine_p(base, tpset, smap0, 0))
    freqs = xae_t12_field_reqs(raw_fields, [field_sym], smap0, tpset)
    fupds = xae_t12_field_upd_reqs(raw_fields, smap0, tpset)
    fens = xae_t12_preds_for(base, smap0, tpset, sym("result"))
    tsc = xae_t12_tscope(tpset)
    mp = xae_split_mod_prefix(nstr)
    mksym = string_to_symbol((head(mp) + "make-" + tail(mp)))
    accsym = string_to_symbol((nstr + "-" + fstr))
    updsym = string_to_symbol((nstr + "-with-" + fstr))
    predsym = string_to_symbol((nstr + "-p"))
    _rm = xae_chk_reserved_name(mksym)
    _ra = xae_chk_reserved_name(accsym)
    _ru = xae_chk_reserved_name(updsym)
    _rp = xae_chk_reserved_name(predsym)
    g1 = xae_genv_with_structs(genv, smap0)
    g2 = xae_env_define_global(
        mksym,
        xae_make_clo_t(
            [field_sym],
            [field_sym],
            tsc,
            g1,
            str(mksym),
            freqs,
            None,
            None,
            xae_opt_pts([base_pt]),
            None
        ),
        g1
    )
    g3 = xae_env_define_global(
        accsym,
        xae_make_clo_t(
            [sym("__xa_sv")],
            [sym("__xa_sv")],
            tsc,
            g2,
            str(accsym),
            None,
            fens,
            None,
            xae_opt_pts([base_pt]),
            None
        ),
        g2
    )
    g4 = xae_env_define_global(
        updsym,
        xae_make_clo_t(
            [sym("__xa_sv"), sym("__xa_snv")],
            [sym("__xa_snv")],
            tsc,
            g3,
            str(updsym),
            (head(fupds) if pairp(fupds) else None),
            None,
            None,
            xae_opt_pts([base_pt, base_pt]),
            None
        ),
        g3
    )
    g5 = (
        g4
        if al_truthy(is_aff)
        else xae_env_define_global(
            predsym,
            xae_make_clo([sym("v")], [[sym("__xae_b_nt_ok_p"), base_pt, sym("v")]], None, g4, str(predsym)),
            g4
        )
    )
    return (sname, g5)

# Generated helper names of newtype `nm` in the finalized prescan `smap`: `make-<n>`, `<n>-p` (not for an affine
# newtype), `<n>-<field>` and `<n>-with-<field>`, exactly the globals `xae-t21a-eval-newtype` binds.
# local
def xae_t21a_helper_names(nm: str, smap):
    rec = smap.get(string_to_symbol(("__nt_base:" + nm)))
    if (rec is None):
        return None
    else:
        fstr = string_downcase(str(al_at(rec, 2)))
        mp = xae_split_mod_prefix(nm)
        tl = [(nm + "-" + fstr), (nm + "-with-" + fstr)]
        return cons(
            (head(mp) + "make-" + tail(mp)),
            (tl if al_truthy(smap.get(string_to_symbol(("__nt_affine:" + nm)))) else cons((nm + "-p"), tl))
        )

# Raises the helper collision diagnostic the compiler raises for generated name `h` of newtype `nm`.
# local
def xae_t21a_helper_clash(h: str, nm: str):
    return xae_raise(("newtype: helper " + h + " of newtype " + nm + " collides with another definition of " + h + " in this unit"))

# Adds helper names `hs` of newtype `nm` to map `hm` (`helper -> newtype`); a name another newtype or an earlier helper
# of `nm` itself generates raises (`(newtype Make i64 make)` names its constructor and accessor `make-make`).
# local
def xae_t21a_helper_put(hs, nm: str, hm):
    if (not pairp(hs)):
        return hm
    elif (head(hs) in hm):
        return xae_t21a_helper_clash(head(hs), nm)
    else:
        return xae_t21a_helper_put(tail(hs), nm, map_put(hm, head(hs), nm))

# Helper map of the newtype names `nms` in declaration order; a repeated name (`seen`) is skipped, so a redeclared
# newtype is the duplicate type evaluation reports.
# local
def xae_t21a_helper_map(nms, smap, hm, seen):
    if (not pairp(nms)):
        return hm
    elif (head(nms) in seen):
        return xae_t21a_helper_map(tail(nms), smap, hm, seen)
    else:
        return xae_t21a_helper_map(tail(nms), smap, xae_t21a_helper_put(xae_t21a_helper_names(head(nms), smap), head(nms), hm), map_put(seen, head(nms), True))

# Lowercase name of a field or variant spec (a symbol, or the head of a list spec), or "" when it has none.
# local
def xae_t21a_spec_name(spec) -> str:
    x = (head(spec) if pairp(spec) else spec)
    if (symbolp(x) and (not (x is None))):
        return string_downcase(str(x))
    else:
        return ""

# Accessor `<s>-<f>` and updater `<s>-with-<f>` names of struct fields `fields`, newest first onto `acc`.
# local
def xae_t21a_field_names(s: str, fields, acc):
    if (not pairp(fields)):
        return acc
    else:
        fnm = xae_t21a_spec_name(head(fields))
        return xae_t21a_field_names(s, tail(fields), (acc if al_equal(fnm, "") else cons((s + "-with-" + fnm), cons((s + "-" + fnm), acc))))

# Constructor `<v>`, predicate `<v>-p` and accessor `<v>-<field>` names of ADT variants `vars`, newest first onto `acc`.
# local
def xae_t21a_variant_names(vars, acc):
    if (not pairp(vars)):
        return acc
    else:
        v = head(vars)
        vn = xae_t21a_spec_name(v)
        return xae_t21a_variant_names(tail(vars), (
            acc
            if al_equal(vn, "")
            else xae_t21a_vfield_names(vn, (tail(v) if pairp(v) else None), cons((vn + "-p"), cons(vn, acc)))
        ))

# Accessor names `<v>-<field>` of one variant's fields, newest first onto `acc`.
# local
def xae_t21a_vfield_names(v: str, fields, acc):
    if (not pairp(fields)):
        return acc
    else:
        fnm = xae_t21a_spec_name(head(fields))
        return xae_t21a_vfield_names(v, tail(fields), (acc if al_equal(fnm, "") else cons((v + "-" + fnm), acc)))

# Helper names a struct or data declaration `f` (head `hn`) binds, in the compiler's emission order (struct: `make-<s>`,
# `<s>-p`, then each field's accessor and updater; data: `<t>-p`, then each variant's constructor, predicate and
# accessors), its fields read as `xae-eval-defstruct` reads them (`xae-defstruct-raw-fields` under the header's type
# parameters); nil for a malformed header or a type named like a newtype, whose redeclaration evaluation reports.
# local
def xae_t21a_decl_names(hn: str, f, smap):
    hdr = head(tail(f))
    h = xae_def_hdr_name(hdr)
    nm = ("" if (h is None) else string_downcase(str(h)))
    if (al_equal(nm, "") or (not (smap.get(string_to_symbol(("__nt_base:" + nm))) is None))):
        return None
    elif al_equal(hn, "data"):
        return reverse(xae_t21a_variant_names(tail(tail(f)), [(nm + "-p")]))
    else:
        mp = xae_split_mod_prefix(nm)
        tps = (xae_collect_sym_strs(tail(hdr), None) if pairp(hdr) else None)
        return reverse(xae_t21a_field_names(nm, xae_defstruct_raw_fields(tail(tail(f)), xae_tparam_set(tps, {}), smap), [(nm + "-p"), (head(mp) + "make-" + tail(mp))]))

# Global names top-level form `f` (head `hn`) binds other than newtype helpers: a `def` family name, or the helpers
# of a struct or ADT declaration.
# local
def xae_t21a_form_names(hn: str, f, smap):
    if (al_equal(hn, "def") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun") or
        al_equal(hn, "defun-local")):
        nm = xae_def_hdr_name(head(tail(f)))
        if (nm is None):
            return None
        else:
            return [string_downcase(str(nm))]
    elif al_truthy(xae_t21a_carrier_p(f)):
        return None
    elif (al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")):
        return xae_t21a_decl_names(hn, f, smap)
    else:
        return None

# Raises when one of `names` is a generated helper of map `hm`.
# local
def xae_t21a_chk_names(names, hm) -> bool:
    if (not pairp(names)):
        return True
    elif (head(names) in hm):
        return xae_t21a_helper_clash(head(names), hm.get(head(names)))
    else:
        return xae_t21a_chk_names(tail(names), hm)

# Checks every top-level form of `forms` (module wrappers removed, `progn` bodies spliced) against helper map `hm`.
# local
def xae_t21a_chk_defs(forms, hm, smap) -> bool:
    if (not pairp(forms)):
        return True
    else:
        f = head(forms)
        hn = (
            string_downcase(str(head(f)))
            if (pairp(f) and symbolp(head(f)) and (not (head(f) is None)) and pairp(tail(f)))
            else ""
        )
        if (al_equal(hn, "__xa_mod_top") and pairp(tail(tail(f)))):
            return xae_t21a_chk_defs(cons(nth(2, f), tail(forms)), hm, smap)
        elif (al_equal(hn, "progn") and al_truthy(xae_proper_list_p(f))):
            return xae_t21a_chk_defs(append(tail(f), tail(forms)), hm, smap)
        else:
            _c = xae_t21a_chk_names(xae_t21a_form_names(hn, f, smap), hm)
            return xae_t21a_chk_defs(tail(forms), hm, smap)

# Rejects a program in which a generated newtype helper shares its name with another top-level definition (a `def`,
# a struct or ADT helper, or another newtype's helper), like the compiler: compiled code erases every call of such a
# name to the helper while its checker would type the call with the other definition. Every extern-c binding is then
# checked against all defined functions (`xae-t21a-chk-externs`). `smap` is the finalized prescan.
def xae_t21a_chk_helper_redefs(forms, smap) -> bool:
    nms = al_map_get_or(smap, sym("__nt_names"), None)
    hm = ({} if (nms is None) else xae_t21a_helper_map(reverse(nms), smap, {}, {}))
    _h = (True if (nms is None) else xae_t21a_chk_defs(forms, hm, smap))
    return xae_t21a_chk_externs(forms, hm, smap)

# Raises the compiler's `--out-obj` diagnostic for the first extern-c binding (source order) whose name a top-level
# definition also takes, as FFI validation finds it among the defined functions: a `def`, a struct, ADT or newtype
# helper (`hm`), or a public function of the embedded stdlib.
# local
def xae_t21a_chk_externs(forms, hm, smap) -> bool:
    ext = al_at(xae_t21a_top_names(forms, smap, [None, hm], None), 0)
    if (ext is None):
        return True
    else:
        return xae_t21a_chk_extern_hits(reverse(ext), al_at(xae_t21a_top_names(forms, smap, [None, hm], True), 1))

# Folds top-level `forms` (module wrappers removed, `progn` bodies spliced) into `#(externs defined)`: the extern-c
# binding names, newest first, and (only when `defs-p`) the set of every other defined function name.
# local
def xae_t21a_top_names(forms, smap, acc, defs_p: bool):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        hn = (
            string_downcase(str(head(f)))
            if (pairp(f) and symbolp(head(f)) and (not (head(f) is None)) and pairp(tail(f)))
            else ""
        )
        if (al_equal(hn, "__xa_mod_top") and pairp(tail(tail(f)))):
            return xae_t21a_top_names(cons(nth(2, f), tail(forms)), smap, acc, defs_p)
        elif (al_equal(hn, "progn") and al_truthy(xae_proper_list_p(f))):
            return xae_t21a_top_names(append(tail(f), tail(forms)), smap, acc, defs_p)
        elif (al_equal(hn, "extern-c") and symbolp(head(tail(f))) and (not (head(tail(f)) is None))):
            return xae_t21a_top_names(tail(forms), smap, [cons(head(tail(f)), al_at(acc, 0)), al_at(acc, 1)], defs_p)
        elif (not al_truthy(defs_p)):
            return xae_t21a_top_names(tail(forms), smap, acc, defs_p)
        else:
            return xae_t21a_top_names(tail(forms), smap, [al_at(acc, 0), xae_t21a_put_names(xae_t21a_form_names(hn, f, smap), al_at(acc, 1))], defs_p)

# Adds each name of `names` to set `m`.
# local
def xae_t21a_put_names(names, m):
    if (not pairp(names)):
        return m
    else:
        return xae_t21a_put_names(tail(names), map_put(m, head(names), True))

# Raises for the first extern-c binding of `exts` named like a member of `defs` or a public stdlib function.
# local
def xae_t21a_chk_extern_hits(exts, defs) -> bool:
    if (not pairp(exts)):
        return True
    elif al_truthy((
        lambda low:
            (True if (low in defs) else xae_t21a_std_fn_p(low))
    )(string_downcase(str(head(exts))))):
        return xae_raise(("FFI error: extern-c binding " + str(head(exts)) + " collides with a defined function"))
    else:
        return xae_t21a_chk_extern_hits(tail(exts), defs)

# True for a public function the compiler's embedded stdlib defines in every unit (the `src/xa_stdlib_embed.aln`
# defuns without an `xa-` prefix), which FFI validation counts among the defined functions.
# local
def xae_t21a_std_fn_p(low: str) -> bool:
    return xae_t21a_str_in_p(low, [
        "pvec-empty",
        "pvecp",
        "pvec-len",
        "pvec-ref",
        "pvec-set",
        "pvec-push",
        "map-get-or",
        "get-or",
        "vec-get-or",
        "pvec-get-or",
        "list-head-or",
        "try-parse-lisp"
    ])

# Raises the compiler's `--out-obj` diagnostic when extern-c binding `aname` takes the name of a generated newtype
# helper of the program (FFI validation finds every helper among the defined functions); returns t otherwise.
def xae_t21a_chk_extern_name(aname, smap) -> bool:
    if al_truthy(xae_t21a_helper_of_p(string_downcase(str(aname)), al_map_get_or(smap, sym("__nt_names"), None), smap)):
        return xae_raise(("FFI error: extern-c binding " + str(aname) + " collides with a defined function"))
    else:
        return True

# True when lowercase name `h` is a generated helper of one of the newtype names `nms`.
# local
def xae_t21a_helper_of_p(h: str, nms, smap) -> bool:
    return (
        al_or(
            xae_t21a_str_in_p(h, xae_t21a_helper_names(head(nms), smap)),
            lambda: xae_t21a_helper_of_p(h, tail(nms), smap)
        )
        if pairp(nms)
        else None
    )

# True when string `s` is an element of list `xs`.
# local
def xae_t21a_str_in_p(s: str, xs) -> bool:
    return ((True if al_equal(head(xs), s) else xae_t21a_str_in_p(s, tail(xs))) if pairp(xs) else None)

