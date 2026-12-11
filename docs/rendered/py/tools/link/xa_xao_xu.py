# [Alien pure view (python) | 52 fns, 0 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Tests whether a lowercase head names a Wave-T18E record.
def xal_xu_head_p(h: str) -> bool:
    return xal_t15_member_p(h, ["__xa_pimpl_meta", "__xa_pimpl_none", "__xa_tdef_meta", "__xa_tdef_none"])

# The z-encoding of the shared naming contract (`xa-tr-zenc`): `z` doubles to `zz`, other lowercase letters and
# digits stay and every other byte becomes `z<hh>`.
def xal_xu_zenc(s: str) -> str:
    low = string_downcase(s)
    return xal_xu_zenc_loop(low, 0, al_len(low), None)

# Byte loop of `xal-xu-zenc`.
def xal_xu_zenc_loop(s: str, i: int, n: int, acc: XalStrlist) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        return xal_xu_zenc_loop(s, al_wrap((i + 1)), n, cons(
            ("zz" if al_num_eq(c, 122) else (al_sub(s, i, al_wrap((i + 1))) if (((c >= 97) and (c <= 122)) or ((c >= 48) and (c <= 57))) else ("z" + (xal_xu_hex((c >> 4)) + xal_xu_hex((c & 15)))))),
            acc
        ))

# Lowercase hex digit of a nibble.
def xal_xu_hex(v: int) -> str:
    return al_sub("0123456789abcdef", v, al_wrap((v + 1)))

# Base name of a possibly module-qualified name.
def xal_xu_base(nm: str) -> str:
    sl = xal_xif_last_slash(nm, 0, al_len(nm), -1)
    if (sl < 0):
        return nm
    else:
        return al_sub(nm, al_wrap((sl + 1)), al_len(nm))

# Name prefix of the method templates of one parameterized impl, `__xat_bimpl_<trait>_<comp>_`.
def xal_xu_bimpl_pfx(tlow: str, comp: str) -> str:
    return ("__xat_bimpl_" + (xal_xu_zenc(tlow) + ("_" + (comp + "_"))))

# Name of the default-method template of one trait method, `__xat_tdef_<trait>_<method>`.
def xal_xu_tdef_name(tlow: str, m: str) -> str:
    return ("__xat_tdef_" + (xal_xu_zenc(tlow) + ("_" + xal_xu_zenc(xal_xu_base(m)))))

# A published trait name: non-empty, lowercase, outside `__xat_`, without spaces, and a plain name or one
# `mod/name` qualifier whose module part is a valid module name (the compiler's `xa-trxu-tname-p`).
def xal_xu_tname_p(s) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            lambda sl:
                                (
                                    True
                                    if (sl < 0)
                                    else (
                                        (
                                            (xal_xu_modname_p(al_sub(s, 0, sl)) if (string_find(s, "/", al_wrap((sl + 1))) < 0) else None)
                                            if (sl < al_wrap((al_len(s) - 1)))
                                            else None
                                        )
                                        if (sl > 0)
                                        else None
                                    )
                                )
                        )(string_find(s, "/", 0))
                        if (string_find(s, " ", 0) < 0)
                        else None
                    )
                    if (string_find(s, "__xat_", 0) < 0)
                    else None
                )
                if al_equal(s, string_downcase(s))
                else None
            )
            if (al_len(s) > 0)
            else None
        )
        if stringp(s)
        else None
    )

# A module name: 1..64 bytes of dot-separated segments, each a letter or `_` followed by letters, digits, `_` or
# `-` (the compiler's `xa-mod-valid-name-p`).
def xal_xu_modname_p(s: str) -> bool:
    return (
        (
            (xal_xu_modname_loop(s, 0, al_len(s), True) if (xal_xu_count_byte(s, 46, 0, 0) <= 7) else None)
            if (al_len(s) <= 64)
            else None
        )
        if (al_len(s) >= 1)
        else None
    )

# Number of bytes `b` in `s` from `i`.
def xal_xu_count_byte(s: str, b: int, i: int, acc: int) -> int:
    if (i >= al_len(s)):
        return acc
    else:
        return xal_xu_count_byte(s, b, al_wrap((i + 1)), (al_wrap((acc + 1)) if al_num_eq(al_at(s, i), b) else acc))

# Byte loop of `xal-xu-modname-p`; `start` is true at the first byte of a segment.
def xal_xu_modname_loop(s: str, i: int, n: int, start: bool) -> bool:
    if (i >= n):
        return al_bool((not al_truthy(start)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            if al_truthy(start):
                return None
            else:
                return xal_xu_modname_loop(s, al_wrap((i + 1)), n, True)
        elif (((c >= 97) and (c <= 122)) or al_num_eq(c, 95)):
            return xal_xu_modname_loop(s, al_wrap((i + 1)), n, None)
        elif ((not al_truthy(start)) and (((c >= 48) and (c <= 57)) or al_num_eq(c, 45))):
            return xal_xu_modname_loop(s, al_wrap((i + 1)), n, None)
        else:
            return None

# Every string of a list is a valid published trait name.
def xal_xu_tnames_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xal_xu_tname_p(head(xs)))):
        return xal_xu_tnames_p(tail(xs))
    else:
        return None

# The mangled component of a target list (the compiler's `xa-trxu-targets-comp`): per position `zv` for an impl
# variable, the z-encoded name of a named type, the z-encoded head of a constructor pattern, joined by `__`; nil
# for any other shape.
def xal_xu_targets_comp(ts, ivs: XalStrlist, acc) -> Any:
    if (not pairp(ts)):
        return acc
    else:
        t0 = head(ts)
        c = ("zv" if (symbolp(t0) and
            (not (t0 is None)) and
            al_truthy(xal_t15_member_p(string_downcase(str(t0)), ivs))) else (xal_xu_zenc(str(t0)) if (symbolp(t0) and (not (t0 is None))) else (xal_xu_zenc(str(head(t0))) if (pairp(t0) and symbolp(head(t0)) and (not (head(t0) is None))) else None)))
        if (c is None):
            return None
        else:
            return xal_xu_targets_comp(tail(ts), ivs, (c if (acc is None) else (acc + ("__" + c))))

# A mangled component: non-empty lowercase letters, digits and `_`.
def xal_xu_comp_p(s) -> bool:
    return ((xal_xu_comp_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None) if stringp(s) else None)

# Byte loop of `xal-xu-comp-p`.
def xal_xu_comp_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((
        lambda c:
            (
                (al_bool((c >= 97)) and al_bool((c <= 122))) or
                ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 95)))
            )
    )(al_at(s, i))):
        return xal_xu_comp_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# A default-method name: a non-empty lowercase base name outside `__xat_`.
def xal_xu_meth_p(s) -> bool:
    return (
        stringp(s) and
        (
            al_bool((al_len(s) > 0)) and
            (
                al_equal(s, string_downcase(s)) and
                (al_bool((string_find(s, "/", 0) < 0)) and al_bool((string_find(s, "__xat_", 0) < 0)))
            )
        )
    )

# An owner slot: "" (a top-level impl) or a lowercase module name.
def xal_xu_owner_p(s) -> bool:
    return (
        (
            True
            if al_equal(s, "")
            else (xal_xu_modname_p(s) if al_equal(s, string_downcase(s)) else None)
        )
        if stringp(s)
        else None
    )

# Impl variable slot: proper lists of non-empty lowercase strings with distinct unqualified variable names, each
# constraint a valid trait name.
def xal_xu_ivars_p(es, seen: XalStrset) -> bool:
    if (es is None):
        return True
    elif (not pairp(es)):
        return None
    elif (pairp(head(es)) and
        al_truthy(xal_xif_proper_list_p(head(es))) and
        al_truthy(xal_xu_lstrs_p(head(es))) and
        (not (head(head(es)) in seen)) and
        al_truthy(xal_xu_meth_p(head(head(es)))) and
        al_truthy(xal_xu_tnames_p(tail(head(es))))):
        return xal_xu_ivars_p(tail(es), map_put(seen, head(head(es)), True))
    else:
        return None

# A proper list of non-empty lowercase strings.
def xal_xu_lstrs_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and
        stringp(head(xs)) and
        (al_len(head(xs)) > 0) and
        al_equal(head(xs), string_downcase(head(xs)))):
        return xal_xu_lstrs_p(tail(xs))
    else:
        return None

# One parameterized-impl method template: a proper definition whose header names a template of this impl over
# valid generic parameters (constrained or not), with proper parameters and a body.
def xal_xu_bdef_p(f, pfx: str) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    xal_tgen_has_body_p(tail(tail(tail(f))))
                                    if al_truthy(xal_xif_proper_list_p(nth(2, f)))
                                    else None
                                )
                                if al_truthy((
                                    lambda hdr:
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                xal_xu_tps_p(tail(hdr))
                                                                if al_truthy((
                                                                    lambda nm:
                                                                        (
                                                                            (
                                                                                xal_xu_comp_p(al_sub(nm, al_len(pfx), al_len(nm)))
                                                                                if al_truthy(string_eq_at(nm, 0, pfx))
                                                                                else None
                                                                            )
                                                                            if (al_len(nm) > al_len(pfx))
                                                                            else None
                                                                        )
                                                                )(string_downcase(str(head(hdr)))))
                                                                else None
                                                            )
                                                            if pairp(tail(hdr))
                                                            else None
                                                        )
                                                        if (not (head(hdr) is None))
                                                        else None
                                                    )
                                                    if symbolp(head(hdr))
                                                    else None
                                                )
                                                if al_truthy(xal_xif_proper_list_p(hdr))
                                                else None
                                            )
                                            if pairp(hdr)
                                            else None
                                        )
                                )(nth(1, f)))
                                else None
                            )
                            if al_truthy(xal_t15_member_p(string_downcase(str(head(f))), ["def", "def-", "defun", "defun-local"]))
                            else None
                        )
                        if (not (head(f) is None))
                        else None
                    )
                    if symbolp(head(f))
                    else None
                )
                if (xal_list_len(f) >= 4)
                else None
            )
            if al_truthy(xal_xif_proper_list_p(f))
            else None
        )
        if pairp(f)
        else None
    )

# Generic parameters of a method template header: bare or constrained entries, or a `:where` tail.
def xal_xu_tps_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and symbolp(head(xs)) and al_equal(string_downcase(str(head(xs))), ":where")):
        return xal_t15_where_p(tail(xs))
    elif (pairp(xs) and al_truthy(xal_tgen_tp_p(head(xs)))):
        return xal_xu_tps_p(tail(xs))
    else:
        return None

# Every template of a group, with distinct names.
def xal_xu_bdefs_p(ds, pfx: str, seen: XalStrset) -> bool:
    if (ds is None):
        return True
    elif (not pairp(ds)):
        return None
    elif (al_truthy(xal_xu_bdef_p(head(ds), pfx)) and
        (not (string_downcase(str(head(nth(1, head(ds))))) in seen))):
        return xal_xu_bdefs_p(tail(ds), pfx, map_put(seen, string_downcase(str(head(nth(1, head(ds))))), True))
    else:
        return None

# A transported group's link list: Wave-T14 entries (`xal-tgen-links-p` per entry, against its own module), and a
# private entry only for a module-qualified function of the owning module.
def xal_xu_links_p(ls, own: str) -> bool:
    if (ls is None):
        return True
    elif (not pairp(ls)):
        return None
    elif (pairp(head(ls)) and
        al_truthy(xal_xif_proper_list_p(head(ls))) and
        al_num_eq(xal_list_len(head(ls)), 6) and
        al_truthy(xal_tgen_name_p(nth(0, head(ls)))) and
        al_truthy(xal_tgen_links_p([head(ls)], xal_tgen_mod_of(nth(0, head(ls))))) and
        (al_eq(nth(4, head(ls)), True) or
            ((al_len(own) > 0) and al_equal(xal_tgen_mod_of(nth(0, head(ls))), own)))):
        return xal_xu_links_p(tail(ls), own)
    else:
        return None

# A non-empty proper list of type expressions.
def xal_xu_targets_p(ts) -> bool:
    return ((xal_t15_tyx_p([ts]) if al_truthy(xal_xif_proper_list_p(ts)) else None) if pairp(ts) else None)

# `xal-xif-valid-meta-p` arm for the Wave-T18E heads (mirrors `xa-trxu-valid-meta-p` in the compiler); every
# record must be spelled in the compiler's lowercase.
def xal_xu_valid_p(h: str, m: str, f) -> bool:
    return (
        (
            ((
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (xal_tgen_frees_p(nth(8, f)) if al_truthy(xal_xu_links_p(nth(7, f), nth(5, f))) else None)
                                                    if al_truthy(xal_xu_bdefs_p(nth(6, f), xal_xu_bimpl_pfx(nth(1, f), nth(2, f)), {}))
                                                    else None
                                                )
                                                if pairp(nth(6, f))
                                                else None
                                            )
                                            if al_equal(xal_xu_targets_comp(nth(3, f), xal_t15_ivar_names(nth(4, f), None), None), nth(2, f))
                                            else None
                                        )
                                        if al_truthy(xal_t15_ivars_used_p(xal_t15_ivar_names(nth(4, f), None), nth(3, f)))
                                        else None
                                    )
                                    if al_truthy(xal_xu_owner_p(nth(5, f)))
                                    else None
                                )
                                if al_truthy(xal_xu_ivars_p(nth(4, f), {}))
                                else None
                            )
                            if al_truthy(xal_xif_proper_list_p(nth(4, f)))
                            else None
                        )
                        if al_truthy(xal_xu_targets_p(nth(3, f)))
                        else None
                    )
                    if al_truthy(xal_xu_comp_p(nth(2, f)))
                    else None
                )
                if al_num_eq(xal_list_len(f), 9)
                else None
            ) if al_equal(h, "__xa_pimpl_meta") else ((
                (
                    (
                        (
                            (
                                (xal_tgen_frees_p(nth(6, f)) if al_truthy(xal_xu_links_p(nth(5, f), nth(3, f))) else None)
                                if al_truthy(xal_tgen_def_p(nth(4, f), xal_xu_tdef_name(nth(1, f), nth(2, f))))
                                else None
                            )
                            if al_equal(nth(3, f), xal_tgen_mod_of(nth(1, f)))
                            else None
                        )
                        if al_truthy(xal_xu_owner_p(nth(3, f)))
                        else None
                    )
                    if al_truthy(xal_xu_meth_p(nth(2, f)))
                    else None
                )
                if al_num_eq(xal_list_len(f), 7)
                else None
            ) if al_equal(h, "__xa_tdef_meta") else ((
                (
                    (stringp(nth(3, f)) and al_bool((al_len(nth(3, f)) > 0)))
                    if al_truthy(xal_xu_comp_p(nth(2, f)))
                    else None
                )
                if al_num_eq(xal_list_len(f), 4)
                else None
            ) if al_equal(h, "__xa_pimpl_none") else ((
                (
                    (stringp(nth(3, f)) and al_bool((al_len(nth(3, f)) > 0)))
                    if al_truthy(xal_xu_meth_p(nth(2, f)))
                    else None
                )
                if al_num_eq(xal_list_len(f), 4)
                else None
            ) if al_equal(h, "__xa_tdef_none") else None))))
            if al_truthy(xal_xu_tname_p(nth(1, f)))
            else None
        )
        if al_truthy(string_eq_at(m, 0, ("(" + (h + " "))))
        else None
    )

# Parses one metadata text into its form, or nil.
def xal_xu_parse(m: str) -> Any:
    r = try_parse_lisp(m)
    if (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1))):
        return head(al_at(r, 1))
    else:
        return None

# The Wave-T14 import shape `(__xa_tgen_meta <name> t <def> <links> <frees>)` of the templates of one Wave-T18E
# record text, prepended to `acc` (refusals carry none), so `xal-tgen-tokens` and `xal-tgen-link-map` see them.
def xal_xu_tgen_forms(m: str, acc: list[Any]) -> list[Any]:
    h = xal_t15_meta_head(m)
    f = (xal_xu_parse(m) if (al_equal(h, "__xa_pimpl_meta") or al_equal(h, "__xa_tdef_meta")) else None)
    if (not pairp(f)):
        return acc
    elif al_equal(h, "__xa_tdef_meta"):
        return cons([sym("__xa_tgen_meta"), "", True, nth(4, f), nth(5, f), nth(6, f)], acc)
    else:
        return cons([sym("__xa_tgen_meta"), "", True, None, nth(7, f), nth(8, f)], acc)

# Duplicate key of a Wave-T18E record: one transport (or refusal) per parameterized impl component and per trait
# default method in the manifest.
def xal_xu_dup_key(m: str):
    h = xal_t15_meta_head(m)
    f = xal_xu_parse(m)
    if (not (pairp(f) and (xal_list_len(f) >= 3) and stringp(nth(1, f)) and stringp(nth(2, f)))):
        return None
    elif (al_equal(h, "__xa_pimpl_meta") or al_equal(h, "__xa_pimpl_none")):
        return cons("pimpl", (nth(1, f) + (" at " + nth(2, f))))
    else:
        return cons("tdef", (nth(1, f) + (" method " + nth(2, f))))

# Mangled method names of the impl records of one trait in one unit's metadata texts.
def xal_xu_impl_names(ms: XalStrlist, tlow: str, acc: XalStrset) -> XalStrset:
    if (ms is None):
        return acc
    else:
        h = xal_t15_meta_head(head(ms))
        f = (
            xal_xu_parse(head(ms))
            if (al_equal(h, "__xa_impl_meta") or al_equal(h, "__xa_impl_meta2"))
            else None
        )
        return xal_xu_impl_names(tail(ms), tlow, (
            xal_xu_mangled(nth(3, f), acc)
            if (pairp(f) and (xal_list_len(f) >= 4) and al_equal(nth(1, f), tlow))
            else acc
        ))

# Adds the mangled names of a `(("<m>" "<mangled>") ...)` list.
def xal_xu_mangled(ps, acc: XalStrset) -> XalStrset:
    if (not pairp(ps)):
        return acc
    elif (pairp(head(ps)) and pairp(tail(head(ps))) and stringp(nth(1, head(ps)))):
        return xal_xu_mangled(tail(ps), map_put(acc, nth(1, head(ps)), True))
    else:
        return xal_xu_mangled(tail(ps), acc)

# Tests whether some template of a group is named by an impl record of the same unit.
def xal_xu_some_named_p(ds, names: XalStrset) -> bool:
    if (not pairp(ds)):
        return None
    elif (string_downcase(str(head(nth(1, head(ds))))) in names):
        return True
    else:
        return xal_xu_some_named_p(tail(ds), names)

# One overlap target `(vec trait patterns display unit-index)` of a parameterized-impl transport record: its
# targets with every declared variable as a pattern variable and every other position a constructor pattern or
# a concrete key, the shape `xal-t15-overlap-p` compares.
def xal_xu_target(f: Any, idx: int):
    return [
        nth(1, f),
        xal_xu_pats(nth(3, f), xal_t15_ivar_names(nth(4, f), None), None),
        xal_t15_pats_show(nth(3, f), None),
        idx
    ]

# Pattern form of a target list.
def xal_xu_pats(ts, ivs: XalStrlist, acc: list[Any]) -> list[Any]:
    if (not pairp(ts)):
        return reverse(acc)
    else:
        t0 = head(ts)
        return xal_xu_pats(tail(ts), ivs, cons(
            (t0 if (symbolp(t0) and
                (not (t0 is None)) and
                al_truthy(xal_t15_member_p(string_downcase(str(t0)), ivs))) else (t0 if (pairp(t0) and symbolp(head(t0))) else (string_downcase(str(t0)) if symbolp(t0) else format_sexp(t0)))),
            acc
        ))

# Checks every Wave-T18E record of one unit against what that unit itself publishes, so no unit can speak for
# another unit's trait, impl or module. A parameterized-impl transport must name only method templates of its
# trait (`xal-xu-tmpl-names-ok-p`), at least one of them listed by an impl record of the same unit, with an owner
# module the unit defines; a parameterized-impl refusal must match an impl record of the unit; a default-method
# record or refusal must come from the unit that publishes the trait, for a method the trait declares (and, for a
# `meta2` trait, lists as defaulted). Returns `(error . targets)` with the transport targets added.
def xal_xu_unit(ms: XalStrlist, all: XalStrlist, idx: int, prev: list[Any], paths: XalStrlist, tm: dict[str, Any], mods: XalStrset, sn: XalStrset):
    if (ms is None):
        return cons(None, prev)
    else:
        h = xal_t15_meta_head(head(ms))
        f = (
            xal_xu_parse(head(ms))
            if (al_truthy(xal_xu_head_p(h)) or al_equal(h, "__xa_tgen_meta"))
            else None
        )
        e = (None if (not pairp(f)) else (xal_xu_tgen_err(f, mods, sn) if al_equal(h, "__xa_tgen_meta") else xal_xu_own_err(h, f, all, idx, tm, mods, sn)))
        if (not pairp(f)):
            return xal_xu_unit(tail(ms), all, idx, prev, paths, tm, mods, sn)
        elif al_truthy(e):
            return cons(
                ("Link error: " + (h + (" record of " + (nth(1, f) + (" in " + (nth(idx, paths) + (": " + e))))))),
                prev
            )
        elif (not al_equal(h, "__xa_pimpl_meta")):
            return xal_xu_unit(tail(ms), all, idx, prev, paths, tm, mods, sn)
        else:
            tg = xal_xu_target(f, idx)
            oe = xal_t15_overlap_one(tg, prev, paths)
            if al_truthy(oe):
                return cons(oe, prev)
            else:
                return xal_xu_unit(tail(ms), all, idx, cons(tg, prev), paths, tm, mods, sn)

# Ownership error of the link list of a template record published by one unit, or nil. Every function a template
# of a unit calls is a function of that unit, so an entry claiming a public function must name one of the unit's
# `S` signatures, and a private entry must name a function of the record's home module `home`, which the unit
# must define: a forged entry can name no other unit's function, public flag or not.
def xal_xu_links_err(ls, home: str, mods: XalStrset, sn: XalStrset) -> Any:
    if (not pairp(ls)):
        return None
    elif al_eq(nth(4, head(ls)), True):
        if (nth(0, head(ls)) in sn):
            return xal_xu_links_err(tail(ls), home, mods, sn)
        else:
            return ("link entry " + (nth(0, head(ls)) + " is not a public function of that unit"))
    elif ((al_len(home) > 0) and (home in mods) and al_equal(xal_tgen_mod_of(nth(0, head(ls))), home)):
        return xal_xu_links_err(tail(ls), home, mods, sn)
    else:
        return ("link entry " + (nth(0, head(ls)) + " is not a function of a module that unit defines"))

# Ownership error of a Wave-T14 `__xa_tgen_meta` record: a module-qualified template must belong to a module its
# unit defines, and its link list obeys `xal-xu-links-err`.
def xal_xu_tgen_err(f, mods: XalStrset, sn: XalStrset) -> Any:
    home = xal_tgen_mod_of(nth(1, f))
    if ((al_len(home) > 0) and (not (home in mods))):
        return "its module is not defined by that unit"
    else:
        return xal_xu_links_err(nth(4, f), home, mods, sn)

# Lowercase names of a unit's `S` signatures.
def xal_xu_sig_names(sigs: XalVeclist, acc: XalStrset) -> XalStrset:
    if (sigs is None):
        return acc
    else:
        return xal_xu_sig_names(tail(sigs), map_put(acc, string_downcase(al_at(head(sigs), 0)), True))

# Ownership error of one parsed Wave-T18E record of unit `idx`, or nil.
def xal_xu_own_err(h: str, f, all: XalStrlist, idx: int, tm: dict[str, Any], mods: XalStrset, sn: XalStrset) -> Any:
    tr = tm.get(nth(1, f))
    if al_equal(h, "__xa_pimpl_meta"):
        if (not (al_equal(nth(5, f), "") or (nth(5, f) in mods))):
            return "its owner module is not defined by that unit"
        elif al_truthy(xal_xu_links_err(nth(7, f), nth(5, f), mods, sn)):
            return xal_xu_links_err(nth(7, f), nth(5, f), mods, sn)
        elif (tr is None):
            return "no unit publishes the trait"
        elif (not al_truthy(xal_xu_tmpl_names_ok_p(nth(6, f), xal_xu_bimpl_pfx(nth(1, f), nth(2, f)), al_at(tr, 1)))):
            return "a template is not a method of the trait at that impl"
        elif (not al_truthy(xal_xu_some_named_p(nth(6, f), xal_xu_impl_names(all, nth(1, f), {})))):
            return "it matches no impl record of that unit"
        else:
            return None
    elif al_equal(h, "__xa_pimpl_none"):
        if al_truthy(xal_xu_pfx_named_p(map_keys(xal_xu_impl_names(all, nth(1, f), {})), xal_xu_bimpl_pfx(nth(1, f), nth(2, f)))):
            return None
        else:
            return "it matches no impl record of that unit"
    elif ((tr is None) or (not al_num_eq(al_at(tr, 0), idx))):
        return "that unit does not publish the trait"
    elif (not al_truthy(xal_t15_member_p(nth(2, f), al_at(tr, 1)))):
        return "the trait declares no such method"
    elif (al_equal(h, "__xa_tdef_meta") and
        (not al_eq(al_at(tr, 2), sym("any"))) and
        (not al_truthy(xal_t15_member_p(nth(2, f), al_at(tr, 2))))):
        return "the trait declares no default for that method"
    elif al_equal(h, "__xa_tdef_meta"):
        return xal_xu_links_err(nth(5, f), nth(3, f), mods, sn)
    else:
        return None

# Tests whether every template of a group is named `<prefix><method>` for a method of the trait.
def xal_xu_tmpl_names_ok_p(ds, pfx: str, ms: XalStrlist) -> bool:
    if (not pairp(ds)):
        return True
    elif al_truthy((
        lambda nm:
            (
                xal_xu_zenc_member_p(al_sub(nm, al_len(pfx), al_len(nm)), ms)
                if al_truthy(string_eq_at(nm, 0, pfx))
                else None
            )
    )(string_downcase(str(head(nth(1, head(ds))))))):
        return xal_xu_tmpl_names_ok_p(tail(ds), pfx, ms)
    else:
        return None

# Tests whether a mangled method component is the z-encoding of a method base name of a list.
def xal_xu_zenc_member_p(c: str, ms: XalStrlist) -> bool:
    if (ms is None):
        return None
    elif al_equal(xal_xu_zenc(head(ms)), c):
        return True
    else:
        return xal_xu_zenc_member_p(c, tail(ms))

# Tests whether some name of a list starts with `pfx`.
def xal_xu_pfx_named_p(ns: XalStrlist, pfx: str) -> bool:
    if (ns is None):
        return None
    elif al_truthy(string_eq_at(head(ns), 0, pfx)):
        return True
    else:
        return xal_xu_pfx_named_p(tail(ns), pfx)

# Every trait record of the manifest, `trait -> (vec unit-index method-base-names defaulted-base-names-or-any)`:
# a `meta2` record lists its defaulted methods, an old-shape record does not (`any`).
def xal_xu_trait_map(i: int, n: int, imap: XalIdxvecmap, acc: dict[str, Any]) -> dict[str, Any]:
    if (i >= n):
        return acc
    else:
        return xal_xu_trait_map(al_wrap((i + 1)), n, imap, xal_xu_unit_traits(al_at(imap.get(i), 1), i, acc))

# Adds one unit's trait records to a trait map.
def xal_xu_unit_traits(ms: XalStrlist, idx: int, acc: dict[str, Any]) -> dict[str, Any]:
    if (ms is None):
        return acc
    else:
        h = xal_t15_meta_head(head(ms))
        f = (
            xal_xu_parse(head(ms))
            if (al_equal(h, "__xa_trait_meta") or al_equal(h, "__xa_trait_meta2"))
            else None
        )
        return xal_xu_unit_traits(tail(ms), idx, (
            map_put(acc, nth(1, f), [
                idx,
                xal_xu_meth_bases(nth(4, f), None),
                (xal_xu_str_bases(nth(7, f), None) if al_equal(h, "__xa_trait_meta2") else sym("any"))
            ])
            if (pairp(f) and (xal_list_len(f) >= 5) and stringp(nth(1, f)))
            else acc
        ))

# Lowercase base names of the method tuples of a trait record.
def xal_xu_meth_bases(ms, acc: XalStrlist) -> XalStrlist:
    if (not pairp(ms)):
        return acc
    elif (pairp(head(ms)) and stringp(head(head(ms)))):
        return xal_xu_meth_bases(tail(ms), cons(string_downcase(xal_xu_base(head(head(ms)))), acc))
    else:
        return xal_xu_meth_bases(tail(ms), acc)

# Lowercase base names of a list of strings.
def xal_xu_str_bases(xs, acc: XalStrlist) -> XalStrlist:
    if (not pairp(xs)):
        return acc
    elif stringp(head(xs)):
        return xal_xu_str_bases(tail(xs), cons(string_downcase(xal_xu_base(head(xs))), acc))
    else:
        return xal_xu_str_bases(tail(xs), acc)

# Names of the modules a unit defines (its `__xa_mod_meta` records).
def xal_xu_unit_mods(ms: XalStrlist, acc: XalStrset) -> XalStrset:
    if (ms is None):
        return acc
    else:
        f = (xal_xu_parse(head(ms)) if al_equal(xal_t15_meta_head(head(ms)), "__xa_mod_meta") else None)
        return xal_xu_unit_mods(tail(ms), (map_put(acc, string_downcase(nth(1, f)), True) if (pairp(f) and stringp(nth(1, f))) else acc))

# Collects the impl targets every unit publishes (`xal-t15-impl-target`) into one list.
def xal_xu_all_targets(i: int, n: int, imap: XalIdxvecmap, acc: list[Any]) -> list[Any]:
    if (i >= n):
        return acc
    else:
        return xal_xu_all_targets(al_wrap((i + 1)), n, imap, xal_xu_unit_targets(al_at(imap.get(i), 1), i, acc))

# Adds one unit's impl targets.
def xal_xu_unit_targets(ms: XalStrlist, idx: int, acc: list[Any]) -> list[Any]:
    if (ms is None):
        return acc
    else:
        tg = xal_t15_impl_target(head(ms), idx)
        return xal_xu_unit_targets(tail(ms), idx, (acc if (tg is None) else cons(tg, acc)))

# Manifest-wide Wave-T18E check, run after the Wave-T15 overlap pass: every Wave-T18E record is owned by the unit
# that publishes it (`xal-xu-own-err`), and every transport's targets overlap no impl target (concrete or pattern,
# transport targets included) of another unit. Returns an error string or nil.
def xal_xu_check(i: int, n: int, imap: XalIdxvecmap, paths: XalStrlist, prev: list[Any], tm: dict[str, Any]):
    if (i >= n):
        return None
    else:
        ms = al_at(imap.get(i), 1)
        r = xal_xu_unit(ms, ms, i, prev, paths, tm, xal_xu_unit_mods(ms, {}), xal_xu_sig_names((al_at(imap.get(i), 2) if (al_len(imap.get(i)) > 2) else None), {}))
        if al_truthy(head(r)):
            return head(r)
        else:
            return xal_xu_check(al_wrap((i + 1)), n, imap, paths, tail(r), tm)

# Wave-T15 overlap pass followed by the Wave-T18E check (`xal-xif-dup-check`).
def xal_xu_coherence(n: int, imap: XalIdxvecmap, paths: XalStrlist):
    e = xal_t15_overlap_check(0, n, imap, paths, None)
    if al_truthy(e):
        return e
    else:
        return xal_xu_check(0, n, imap, paths, xal_xu_all_targets(0, n, imap, None), xal_xu_trait_map(0, n, imap, {}))

# Wave-T18E linker checks: well-formed transport and refusal records accepted and forged ones rejected (slot counts,
# components, template names of another impl or trait, private links outside the owning module, a mismatched owner,
# duplicate variables, a capitalized head); the import shape handing link lists to callers; one transport per key;
# a transport naming no impl record of its unit or overlapping another unit's impl rejected; and COMDAT folding of
# transported instances (equal identities fold, a differing member identity fails the link).
def xal_run_self_test_xu() -> str | None:
    def1 = "(defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a)) (y (list a))) -> i64 (m/count x 0))"
    stub = "(defun (m/count a) ((xs (list a)) (n i64)) -> i64 nil)"
    lk = ("((\"m/count\" 2 0 0 nil " + stub + "))")
    pm = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " (\"null\"))")
    tdef = "(defun (__xat_tdef_mz2ford_gt (a m/ord)) ((x a) (y a)) -> bool (> (m/cmp x y) 0))"
    td = ("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" " + tdef + " () (\">\"))")
    ok = [
        pm,
        td,
        "(__xa_pimpl_none \"m/ord\" \"list\" \"it calls hid\")",
        "(__xa_tdef_none \"m/ord\" \"gt\" \"it calls hid\")"
    ]
    bad = [
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + ")"),
        ("(__xa_pimpl_meta \"m/ord\" \"LIST\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"vec\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/eq\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"q\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\") (\"a\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" () " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" () ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + " " + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" ((defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a))) -> i64)) " + lk + " ())"),
        ("(__XA_PIMPL_META \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_tdef_meta \"m/ord\" \"lt\" \"m\" " + tdef + " () ())"),
        ("(__xa_tdef_meta \"m/ord\" \"gt\" \"\" " + tdef + " () ())"),
        ("(__xa_tdef_meta \"m/ord\" \"m/gt\" \"m\" " + tdef + " () ())"),
        "(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" (defun (__xat_tdef_mz2ford_gt a) ((x a)) -> bool t) () ())",
        ("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" " + tdef + " ((\"q/count\" 2 0 0 nil (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"not a trait\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\") (\"b\")) \"m\" (" + def1 + ") " + lk + " ())"),
        ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m..x\" (" + def1 + ") " + lk + " ())"),
        "(__xa_pimpl_none \"m/ord\" \"list\" \"\")",
        "(__xa_tdef_none \"m/ord\" \"gt\")"
    ]
    fs = xal_tgen_forms([pm, td], None)
    im = "(__xa_impl_meta \"m/ord\" \"list\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))"
    tr = "(__xa_trait_meta \"m/ord\" \"m/ord\" \"a\" ((\"m/cmp\" ((\"x\" a) (\"y\" a)) i64 nil) (\"m/gt\" ((\"x\" a) (\"y\" a)) bool nil)))"
    md = "(__xa_mod_meta \"m\" (\"ord\" \"cmp\" \"gt\") nil nil nil)"
    sq = "(__xa_trait_meta2 \"m/seq\" \"Seq\" (\"c\") ((\"seq-len\" ((\"xs\" c)) i64 nil nil) (\"seq-empty\" ((\"xs\" c)) bool nil nil)) () () (\"seq-empty\"))"
    tdl = "(__xa_tdef_meta \"m/seq\" \"seq-len\" \"m\" (defun (__xat_tdef_mz2fseq_seqz2dlen (c m/seq)) ((xs c)) -> i64 0) () ())"
    rogue = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + " (defun (__xat_bimpl_mz2ford_list_rogue (a m/ord)) ((x (list a))) -> i64 0)) " + lk + " ())")
    u0 = [tr, md, im, pm, td]
    pubq = ("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (" + def1 + ") ((\"q/count\" 2 0 0 t (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())")
    tg = "(__xa_tgen_meta \"q/sort\" t (defun (q/sort (a m/ord)) ((xs (list a))) -> (list a) xs) () ())"
    imv = "(__xa_impl_meta \"m/ord\" \"vec\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))"
    paths = ["a.xao", "b.xao"]
    inst = "xfn:__xat_impl_mz2ford_list_p_cmp"
    gid = map_put({}, "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 41)
    o1 = xal_st_dup_obj("o11111111_", [inst], gid)
    o2 = xal_st_dup_obj("o22222222_", [inst], gid)
    o3 = xal_st_dup_obj("o33333333_", [inst], map_put({}, "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 42))
    if (not (al_equal(xal_xu_zenc("m/ord"), "mz2ford") and al_equal(xal_xu_zenc("zed"), "zzed"))):
        return "Self-test failed: Wave-T18E z-encoding differs from the compiler's naming contract"
    elif (not (al_truthy(xal_xif_valid_meta_p(nth(0, ok))) and
        al_truthy(xal_xif_valid_meta_p(nth(1, ok))) and
        al_truthy(xal_xif_valid_meta_p(nth(2, ok))) and
        al_truthy(xal_xif_valid_meta_p(nth(3, ok))))):
        return "Self-test failed: XIF1 rejected a well-formed Wave-T18E transport or refusal record"
    elif al_truthy(xal_st_any_valid_meta_p(bad)):
        return ("Self-test failed: XIF1 accepted a malformed or forged Wave-T18E record " + xal_xu_first_valid(bad))
    elif (not (al_num_eq(xal_list_len(fs), 2) and
        ("m/count" in xal_tgen_link_map(fs, {})) and
        (">" in xal_tgen_tokens(fs, {}, {})) and
        ("null" in xal_tgen_tokens(fs, {}, {})))):
        return "Self-test failed: Wave-T18E link and free lists do not reach the caller's externs and references"
    elif (not al_equal(xal_xif_meta_dup_key(pm), cons("pimpl", "m/ord at list"))):
        return "Self-test failed: Wave-T18E duplicate key"
    elif (not (xal_xu_coherence(1, map_put({}, 0, [None, u0]), paths) is None)):
        return ("Self-test failed: records owned by their unit were rejected: " + str(xal_xu_coherence(1, map_put({}, 0, [None, u0]), paths)))
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(1, map_put({}, 0, [None, [tr, md, pm]]), paths),
        "matches no impl record"
    ))):
        return "Self-test failed: a transport without an impl record of its unit was accepted"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put({}, 0, [None, [tr, md, imv, pm]]), 1, [None, [im]]), paths),
        "overlapping impls of trait m/ord"
    ))):
        return "Self-test failed: a transport overlapping another unit's impl was accepted"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put({}, 0, [None, [tr, md]]), 1, [None, [im, pm]]), paths),
        "owner module is not defined by that unit"
    ))):
        return "Self-test failed: a transport naming another unit's module as its owner was accepted"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put({}, 0, [None, [tr, md]]), 1, [None, [td]]), paths),
        "does not publish the trait"
    ))):
        return "Self-test failed: a default-method record published by a unit that does not own the trait was accepted"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put({}, 0, [None, [tr, md]]), 1, [None, [nth(3, ok)]]), paths),
        "does not publish the trait"
    ))):
        return "Self-test failed: a default-method refusal published by a unit that does not own the trait was accepted"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put({}, 0, [None, [tr, md, im]]), 1, [None, [nth(2, ok)]]), paths),
        "matches no impl record"
    ))):
        return "Self-test failed: a parameterized-impl refusal published by a unit without that impl was accepted"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(1, map_put({}, 0, [None, [sq, md, tdl]]), paths),
        "declares no default"
    ))):
        return "Self-test failed: a default-method record for a method without a default was accepted"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(1, map_put({}, 0, [None, [tr, md, im, rogue]]), paths),
        "not a method of the trait"
    ))):
        return "Self-test failed: a transport smuggling a template that is no method of the trait was accepted"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(1, map_put({}, 0, [None, [tr, md, im, pubq]]), paths),
        "q/count is not a public function"
    ))):
        return "Self-test failed: a transport link entry claiming another unit's function public was accepted"
    elif (not (xal_xu_coherence(1, map_put({}, 0, [None, [tr, md, im, pubq], [["q/count", 2, ""]]]), paths) is None)):
        return "Self-test failed: a transport link entry naming a public function of its unit was rejected"
    elif (not al_truthy(xal_st_has_p(
        xal_xu_coherence(1, map_put({}, 0, [None, [md, tg]]), paths),
        "its module is not defined by that unit"
    ))):
        return "Self-test failed: a template record of a module its unit does not define was accepted"
    elif (not (xal_check_dup_syms([cons(0, o1), cons(1, o2)]) is None)):
        return "Self-test failed: equal transported impl instances in two units were not folded"
    elif (not al_truthy(xal_st_has_p(xal_check_dup_syms([cons(0, o1), cons(1, o3)]), "differs between"))):
        return "Self-test failed: transported impl instances with different identities were folded"
    else:
        return None

# First metadata text of a list that `xal-xif-valid-meta-p` accepts, or "" (self-test diagnostics).
def xal_xu_first_valid(ms: XalStrlist) -> str:
    if (ms is None):
        return ""
    elif al_truthy(xal_xif_valid_meta_p(head(ms))):
        return head(ms)
    else:
        return xal_xu_first_valid(tail(ms))

