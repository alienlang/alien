# [Alien pure view (python) | 6 fns, 0 structs | 0 effectful]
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

# Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`), or nil if invalid.
def xao_t21a_field_name(f):
    n = xao_proper_list_len(f)
    if al_num_eq(n, 3):
        return "val"
    elif (al_num_eq(n, 4) and al_truthy(xao_non_nil_sym_p(nth(3, f)))):
        fn = string_downcase(str(nth(3, f)))
        if (al_num_eq(al_len(fn), 0) or
            al_equal(fn, "_") or
            al_equal(fn, "p") or
            al_truthy(xao_str_has_slash(fn))):
            return None
        else:
            return fn
    else:
        return None

# Validate the syntactic shape of a `(newtype Hdr Base [field])` declaration and return `#(ok name entry)`.
def xao_t21a_collect_entry(f, seen) -> list[Any]:
    fn = xao_t21a_field_name(f)
    if ((fn is None) or (not al_truthy(xao_type_hdr_valid_p(head(tail(f)))))):
        return [None, "", None]
    else:
        hdr = head(tail(f))
        name = string_downcase(str(xao_type_hdr_name(hdr)))
        aps = xao_lower_syms_loop(xao_type_hdr_params(hdr), None)
        ent = [sym("nominal"), aps, nth(2, f), sym("newtype")]
        if (al_truthy(xao_reserved_type_alias_name_p(name)) or
            al_truthy(xao_str_has_slash(name)) or
            (name in seen)):
            return [None, "", None]
        else:
            return [True, name, ent]

# True when `s` is `!<name>` naming a declared 0-arity newtype in `cur-al` (for affine newtype params like `!Buf`).
def xao_t21a_bang_newtype_p(s: str, cur_al) -> bool:
    return (
        (
            (
                (
                    lambda tail_2:
                        (
                            (
                                lambda ent:
                                    (
                                        vecp(ent) and
                                        (
                                            al_bool((al_len(ent) >= 4)) and
                                            (
                                                al_eq(al_at(ent, 0), sym("nominal")) and
                                                (al_eq(al_at(ent, 3), sym("newtype")) and al_bool((al_at(ent, 1) is None)))
                                            )
                                        )
                                    )
                            )(cur_al.get(tail_2))
                            if (tail_2 in cur_al)
                            else None
                        )
                )(al_sub(s, 1, al_len(s)))
                if al_num_eq(al_at(s, 0), 33)
                else None
            )
            if (al_len(s) > 1)
            else None
        )
        if (not (cur_al is None))
        else None
    )

# Validate a newtype's base type expression under its header's `(tpset, epset)` and `aliases` scope.
def xao_t21a_validate_base(base, tpset, epset, aliases) -> bool:
    return xao_type_expr_loop_eff_ctx([[base, None, None, {}, 0, None]], tpset, epset, True, aliases)

# Record the type name and generated helpers (`make-<n>`, `<n>-p`, `<n>-<field>`, `<n>-with-<field>`) in the shadow set.
def xao_t21a_shadow_newtype(f, acc: XaoUniqShadowSet) -> XaoUniqShadowSet:
    sn_sym = xao_type_hdr_name(head(tail(f)))
    fn = xao_t21a_field_name(f)
    if ((sn_sym is None) or (fn is None)):
        return acc
    else:
        sn = str(sn_sym)
        m1: XaoUniqShadowSet = xao_put_sym_type(acc, sn_sym)
        m2: XaoUniqShadowSet = xao_put_sym_both(m1, string_to_symbol(("make-" + sn)))
        m3: XaoUniqShadowSet = xao_put_sym_both(m2, string_to_symbol((sn + "-p")))
        m4: XaoUniqShadowSet = xao_put_sym_both(m3, string_to_symbol((sn + "-" + fn)))
        return xao_put_sym_both(m4, string_to_symbol((sn + "-with-" + fn)))

# Record fail-closed taint on `<n>-<field>` when a newtype's base resolves to `int` or `num`.
def xao_t21a_taint_newtype(f, acc: XaoSymAnyMap, aliases) -> XaoSymAnyMap:
    sn_sym = xao_type_hdr_name(head(tail(f)))
    fn = xao_t21a_field_name(f)
    if ((sn_sym is None) or (fn is None)):
        return acc
    else:
        sn = string_downcase(str(sn_sym))
        kind = xao_decl_result_taint_kind_al(nth(2, f), aliases)
        if (kind is None):
            return acc
        else:
            return xao_taints_put_sym(acc, string_to_symbol((sn + "-" + fn)), kind)

