# [Alien pure view (python) | 43 fns, 0 structs | 4 effectful]
# effects: pmap=2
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
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True when every entry of a `__xa_newtype_meta` type-parameter list is a non-empty lowercase string.
# local
def xal_t21a_tparams_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif (al_truthy(xal_t15_name_p(head(xs))) and al_equal(head(xs), string_downcase(head(xs)))):
        return xal_t21a_tparams_p(tail(xs))
    else:
        return None

# True when a raw base type slot is a non-boolean symbol or a non-empty proper list.
# local
def xal_t21a_raw_type_p(x) -> bool:
    return (
        True
        if (symbolp(x) and (not (x is None)) and (not al_eq(x, True)))
        else (xal_xif_proper_list_p(x) if pairp(x) else None)
    )

# Explicit-stack check that a serialized predicate list has no improper tails, no `__xa_` symbols, and <= 4096 nodes.
# local
def xal_t21a_clean_p(stk: list[Any], n: int) -> bool:
    if (stk is None):
        return True
    elif (n > 4096):
        return None
    elif pairp(head(stk)):
        if al_truthy(xal_xif_proper_list_p(head(stk))):
            return xal_t21a_clean_p(append(head(stk), tail(stk)), al_wrap((n + 1)))
        else:
            return None
    elif (symbolp(head(stk)) and
        (not (head(stk) is None)) and
        al_truthy((
            lambda s:
                (al_bool((al_len(s) >= 5)) and al_equal(al_sub(s, 0, 5), "__xa_"))
        )(string_downcase(str(head(stk)))))):
        return None
    else:
        return xal_t21a_clean_p(tail(stk), al_wrap((n + 1)))

# Validates a 7-element `(__xa_newtype_meta name ntparams tparams base-raw field preds)` XIF1 record.
def xal_t21a_meta_p(m: str, f) -> bool:
    return (
        (
            (
                lambda nm, ntp, tps, base, fld, preds:
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    True
                                                                    if (preds is None)
                                                                    else (
                                                                        (xal_t21a_clean_p([preds], 0) if al_truthy(xal_xif_proper_list_p(preds)) else None)
                                                                        if pairp(preds)
                                                                        else None
                                                                    )
                                                                )
                                                                if al_truthy(xal_t15_name_p(fld))
                                                                else None
                                                            )
                                                            if al_truthy(xal_t21a_clean_p([base], 0))
                                                            else None
                                                        )
                                                        if al_truthy(xal_t21a_raw_type_p(base))
                                                        else None
                                                    )
                                                    if al_truthy(xal_t21a_tparams_p(tps))
                                                    else None
                                                )
                                                if al_num_eq(xal_list_len(tps), ntp)
                                                else None
                                            )
                                            if al_truthy(xal_xif_proper_list_p(tps))
                                            else None
                                        )
                                        if (ntp >= 0)
                                        else None
                                    )
                                    if (not f64p(ntp))
                                    else None
                                )
                                if numberp(ntp)
                                else None
                            )
                            if al_equal(nm, string_downcase(nm))
                            else None
                        )
                        if al_truthy(xal_t15_name_p(nm))
                        else None
                    )
            )(nth(1, f), nth(2, f), nth(3, f), nth(4, f), nth(5, f), nth(6, f))
            if al_num_eq(xal_list_len(f), 7)
            else None
        )
        if al_truthy(string_eq_at(m, 0, "(__xa_newtype_meta "))
        else None
    )

# Duplicate-detection key `(cons "nt" <name>)` for a `__xa_newtype_meta` record, or nil if unparseable.
def xal_t21a_dup_key(m: str):
    nm = xal_xif_meta_name(m)
    if (nm is None):
        return None
    else:
        return cons("nt", nm)

# Duplicate-walker step handling both newtype full-payload comparison and legacy unique-owner checks.
# Identical `__xa_newtype_meta` payloads for one name merge across units; different payloads fail with
# `cross-unit newtype mismatch: <n>`. Collisions between a newtype and a struct/data/type fail as duplicates.
def xal_t21a_dup_step(m: str, kn, idx: int, paths: XalStrlist, seen: dict[str, Any]) -> tuple[Any, dict[str, Any]]:
    kind = head(kn)
    nm = tail(kn)
    key = (kind + ":" + nm)
    prev = seen.get(key)
    if al_equal(kind, "nt"):
        tprev = seen.get(("typ:" + nm))
        if ((not (tprev is None)) and (not al_num_eq(tprev, idx))):
            return cons(
                ("Link error: cross-unit newtype mismatch: " + nm + " (conflicts with type in " + nth(tprev, paths) + " and " + nth(idx, paths) + ")"),
                seen
            )
        elif (prev is None):
            return cons(None, map_put(seen, key, cons(idx, m)))
        elif al_equal(tail(prev), m):
            return cons(None, seen)
        else:
            return cons(
                ("Link error: cross-unit newtype mismatch: " + nm + " (defined differently in " + nth(head(prev), paths) + " and " + nth(idx, paths) + ")"),
                seen
            )
    elif (al_equal(kind, "typ") and (("nt:" + nm) in seen)):
        nprev = seen.get(("nt:" + nm))
        if (not al_num_eq(head(nprev), idx)):
            return cons(
                ("Link error: cross-unit newtype mismatch: " + nm + " (conflicts with type in " + nth(head(nprev), paths) + " and " + nth(idx, paths) + ")"),
                seen
            )
        else:
            return cons(None, map_put(seen, key, idx))
    elif ((not (prev is None)) and (not al_num_eq(prev, idx))):
        return cons(
            (xal_xif_dup_kind_msg(kind) + nm + " defined in both " + nth(prev, paths) + " and " + nth(idx, paths)),
            seen
        )
    else:
        return cons(None, map_put(seen, key, idx))

# Strips a single leading `!` or `&` sigil from a lowercased type name token.
# local
def xal_t21a_strip_sigil(s: str) -> str:
    if ((al_len(s) > 1) and (al_num_eq(al_at(s, 0), 33) or al_num_eq(al_at(s, 0), 38))):
        return al_sub(s, 1, al_len(s))
    else:
        return s

# True for the five packed vector family base names (after sigil stripping).
# local
def xal_t21a_packed_vec_p(s: str) -> bool:
    return (
        al_equal(s, "i64-vec") or
        (
            al_equal(s, "f64-vec") or
            (al_equal(s, "f32-vec") or (al_equal(s, "i32-vec") or al_equal(s, "u8-vec")))
        )
    )

# Collects the set of all lowercase newtype names declared by `__xa_newtype_meta` across all units in `imap`.
# local
def xal_t21a_collect_nt_metas(ms: XalStrlist, acc: XalStrset) -> XalStrset:
    if (ms is None):
        return acc
    else:
        m = head(ms)
        nm = (xal_xif_meta_name(m) if al_equal(xal_t15_meta_head(m), "__xa_newtype_meta") else None)
        return xal_t21a_collect_nt_metas(tail(ms), (map_put(acc, string_downcase(nm), True) if al_truthy(nm) else acc))

# Walks every unit index in `ks` to union all declared newtype names in `imap`.
# local
def xal_t21a_nt_names_loop(ks: XalIntlist, imap: XalIdxvecmap, acc: XalStrset) -> XalStrset:
    if (ks is None):
        return acc
    else:
        rec = imap.get(head(ks))
        return xal_t21a_nt_names_loop(tail(ks), imap, (acc if (rec is None) else xal_t21a_collect_nt_metas(al_at(rec, 1), acc)))

# Set of all lowercase newtype names declared anywhere in `imap`.
def xal_t21a_nt_names(imap: XalIdxvecmap) -> XalStrset:
    return xal_t21a_nt_names_loop(map_keys(imap), imap, {})

# Explicit-stack check whether any parsed type expression in `stk` mentions a known newtype or a compound vector length.
# local
def xal_t21a_type_needs_t21_p(stk: list[Any], nt_names: XalStrset, n: int) -> bool:
    if ((stk is None) or (n > 100000)):
        return None
    elif (symbolp(head(stk)) and (not (head(stk) is None))):
        low = xal_t21a_strip_sigil(string_downcase(str(head(stk))))
        if (low in nt_names):
            return True
        else:
            return xal_t21a_type_needs_t21_p(tail(stk), nt_names, al_wrap((n + 1)))
    elif pairp(head(stk)):
        x = head(stk)
        if (al_truthy(xal_xif_proper_list_p(x)) and symbolp(head(x)) and (not (head(x) is None))):
            hlow = xal_t21a_strip_sigil(string_downcase(str(head(x))))
            ln = xal_list_len(x)
            if (hlow in nt_names):
                return True
            elif (al_equal(hlow, "vec") and al_num_eq(ln, 3) and pairp(nth(2, x))):
                return True
            elif (al_truthy(xal_t21a_packed_vec_p(hlow)) and al_num_eq(ln, 2) and pairp(nth(1, x))):
                return True
            else:
                return xal_t21a_type_needs_t21_p(xal_xif_push_elems(tail(x), tail(stk)), nt_names, al_wrap((n + 1)))
        else:
            return xal_t21a_type_needs_t21_p(xal_xif_push_elems(x, tail(stk)), nt_names, al_wrap((n + 1)))
    else:
        return xal_t21a_type_needs_t21_p(tail(stk), nt_names, al_wrap((n + 1)))

# True when one XIF1 `M` metadata record requires the `t21` feature marker.
def xal_t21a_meta_needs_t21_p(m: str, nt_names: XalStrset) -> bool:
    h = xal_t15_meta_head(m)
    if al_equal(h, "__xa_newtype_meta"):
        return True
    elif (al_equal(h, "__xa_xif_feat") or
        al_equal(h, "__xa_mod_meta") or
        al_equal(h, "__xa_data_base") or
        al_equal(h, "__xa_tgen_retry") or
        al_equal(h, "__xa_tgen_none")):
        return None
    else:
        r = try_parse_lisp(m)
        if (not (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and pairp(head(al_at(r, 1))))):
            return None
        else:
            f = head(al_at(r, 1))
            if (al_equal(h, "__xa_struct_meta") and (xal_list_len(f) >= 6)):
                return xal_t21a_type_needs_t21_p([nth(5, f)], nt_names, 0)
            elif (al_equal(h, "__xa_data_meta") and (xal_list_len(f) >= 7)):
                return xal_t21a_type_needs_t21_p([nth(6, f)], nt_names, 0)
            elif (al_equal(h, "__xa_type_meta") and (xal_list_len(f) >= 5)):
                return xal_t21a_type_needs_t21_p([nth(4, f)], nt_names, 0)
            elif (al_equal(h, "__xa_trait_meta") or
                al_equal(h, "__xa_trait_meta2") or
                al_equal(h, "__xa_impl_meta") or
                al_equal(h, "__xa_impl_meta2") or
                al_equal(h, "__xa_tgen_meta")):
                return xal_t21a_type_needs_t21_p([tail(f)], nt_names, 0)
            else:
                return None

# True when any metadata entry of a unit requires the `t21` feature marker.
# local
def xal_t21a_metas_need_t21_p(ms: XalStrlist, nt_names: XalStrset) -> bool:
    if (ms is None):
        return None
    elif al_truthy(xal_t21a_meta_needs_t21_p(head(ms), nt_names)):
        return True
    else:
        return xal_t21a_metas_need_t21_p(tail(ms), nt_names)

# True when one XIF1 `S` signature stub mentions a known newtype or a compound vector length in type positions.
def xal_t21a_sig_needs_t21_p(stub: str, nt_names: XalStrset) -> bool:
    r = try_parse_lisp(stub)
    if (not (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and pairp(head(al_at(r, 1))))):
        return None
    else:
        f = head(al_at(r, 1))
        if (pairp(tail(f)) and pairp(tail(tail(f))) and pairp(tail(tail(tail(f))))):
            return xal_t21a_type_needs_t21_p(xal_xif_stub_param_types(nth(2, f), [tail(tail(tail(f)))]), nt_names, 0)
        else:
            return None

# True when any signature record of a unit requires the `t21` feature marker.
# local
def xal_t21a_sigs_need_t21_p(sigs: XalVeclist, nt_names: XalStrset) -> bool:
    if (sigs is None):
        return None
    elif al_truthy(xal_t21a_sig_needs_t21_p(al_at(head(sigs), 2), nt_names)):
        return True
    else:
        return xal_t21a_sigs_need_t21_p(tail(sigs), nt_names)

# Precomputes per-producer Wave-T21 status `(vec has-t21-marker needs-t21 err-or-nil)` for every unit in `imap`;
# `needs-t21` covers Pillar A newtype records and mentions and the Pillar C compound-length and `#L:` scans.
# local
def xal_t21a_build_pmap(ks: XalIntlist, imap: XalIdxvecmap, nt_names: XalStrset, acc: XalIdxvecmap) -> XalIdxvecmap:
    if (ks is None):
        return acc
    else:
        u = head(ks)
        rec = imap.get(u)
        metas = (None if (rec is None) else al_at(rec, 1))
        sigs = (None if (rec is None) else al_at(rec, 2))
        has_mk = xal_t15_member_p("(__xa_xif_feat \"t21\")", metas)
        needs = al_or(
            xal_t21a_metas_need_t21_p(metas, nt_names),
            lambda: al_or(
                xal_t21a_sigs_need_t21_p(sigs, nt_names),
                lambda: al_or(xal_t21_metas_need_marker_p(metas), lambda: xal_t21_sigs_need_marker_p(sigs))
            )
        )
        err = (
            ("cross-unit interface of " + str(u) + " uses Wave-T21 records without the t21 marker")
            if (al_truthy(needs) and (not al_truthy(has_mk)))
            else None
        )
        return xal_t21a_build_pmap(tail(ks), imap, nt_names, map_put(acc, u, [has_mk, needs, err]))

# Builds cached Wave-T21 context `(vec nt-names pmap)` stored at slot 6 of `ictx`.
def xal_t21a_build_info(imap: XalIdxvecmap) -> list[Any]:
    nt_names = xal_t21a_nt_names(imap)
    return [nt_names, xal_t21a_build_pmap(map_keys(imap), imap, nt_names, {})]

# Retrieves cached Wave-T21 info from `ictx` slot 6, building on demand for contexts without slot 6.
def xal_t21a_info_of(ictx: list[Any]) -> list[Any]:
    cached = al_vec_get_or(ictx, 6, None)
    if (cached is None):
        return xal_t21a_build_info(al_at(ictx, 0))
    else:
        return cached

# Runs an incremental build pipeline thunk under `xa-try`, turning a Wave-T21 producer-check trap into a pipeline error.
# !caps: (!io !fs !exec !actors !try)
def xal_t21a_run_pipe(thunk: Callable[[], list[Any]]) -> list[Any]:
    r = xa_try(thunk)
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return [None, None, 0, 0, str(al_at(r, 1)), None]

# Validates producer unit `pidx` against its own `(__xa_xif_feat "t21")` marker; traps with the exact Section 7.1
# diagnostic if its metadata or signatures use Wave-T21 records without the marker.
def xal_t21a_chk_producer(pidx: int, ictx: list[Any]) -> bool:
    pmap = al_at(xal_t21a_info_of(ictx), 1)
    pinfo = pmap.get(pidx)
    if (al_truthy(pinfo) and al_truthy(al_at(pinfo, 2))):
        raise RuntimeError(al_at(pinfo, 2))
    else:
        return True

# True when a producer in `pids` publishes Wave-T21 records without the `t21` marker (its producer check would trap).
# local
def xal_t21a_pids_pending_p(pids: XalIntlist, pmap: XalIdxvecmap) -> bool:
    if (pids is None):
        return None
    else:
        pinfo = pmap.get(head(pids))
        if (al_truthy(pinfo) and al_truthy(al_at(pinfo, 2))):
            return True
        else:
            return xal_t21a_pids_pending_p(tail(pids), pmap)

# True when some unit's isolated interface names a sibling newtype without the `t21` marker it gains only from its
# own phase-2 re-derivation.
def xal_t21a_any_pending_p(ictx: list[Any]) -> bool:
    pmap = al_at(xal_t21a_info_of(ictx), 1)
    return xal_t21a_pids_pending_p(map_keys(pmap), pmap)

# Marks every pending producer of `pmap` as carrying the marker (status `(vec t needs nil)`).
# local
def xal_t21a_relax_pmap(ks: XalIntlist, pmap: XalIdxvecmap) -> XalIdxvecmap:
    if (ks is None):
        return pmap
    else:
        pinfo = pmap.get(head(ks))
        return xal_t21a_relax_pmap(tail(ks), (
            map_put(pmap, head(ks), [True, al_at(pinfo, 1), None])
            if (al_truthy(pinfo) and al_truthy(al_at(pinfo, 2)))
            else pmap
        ))

# Phase-2-only interface context in which pending producers' groups count as marked: every unit of the build comes
# from the same compiler, and the strict context is still used for the final interfaces and every object compile.
def xal_t21a_relax_pending(ictx: list[Any]) -> list[Any]:
    info = xal_t21a_info_of(ictx)
    return [
        al_at(ictx, 0),
        al_at(ictx, 1),
        al_at(ictx, 2),
        al_at(ictx, 3),
        al_vec_get_or(ictx, 4, None),
        al_vec_get_or(ictx, 5, None),
        [al_at(info, 0), xal_t21a_relax_pmap(map_keys(al_at(info, 1)), al_at(info, 1))]
    ]

# True when producer `pidx` carries `(__xa_xif_feat "t21")`.
# local
def xal_t21a_prod_has_marker_p(pidx: int, ictx: list[Any]) -> bool:
    pinfo = (al_at(xal_t21a_info_of(ictx), 1)).get(pidx)
    if (pinfo is None):
        return None
    else:
        return al_at(pinfo, 0)

# True when any producer in `pids` has either Wave-T21 records or the `t21` feature marker.
def xal_t21a_any_t21_producer_p(pids: XalIntlist, ictx: list[Any]) -> bool:
    if (pids is None):
        return None
    else:
        pinfo = (al_at(xal_t21a_info_of(ictx), 1)).get(head(pids))
        if (al_truthy(pinfo) and (al_truthy(al_at(pinfo, 0)) or al_truthy(al_at(pinfo, 1)))):
            return True
        else:
            return xal_t21a_any_t21_producer_p(tail(pids), ictx)

# True when a `__xa_newtype_meta` record's base type mentions a sibling trigger outside its own type parameters.
# local
def xal_t21a_nt_meta_needs_p(m: str, self: int, tmap: dict[str, XalIntlist]) -> bool:
    r = try_parse_lisp(m)
    if (not (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and pairp(head(al_at(r, 1))))):
        return None
    else:
        f = head(al_at(r, 1))
        if al_num_eq(xal_list_len(f), 7):
            return xal_xif_syms_hit_sib(xal_xif_syms_loop([nth(4, f)], None), nth(3, f), self, tmap)
        else:
            return None

# Checks whether any `__xa_newtype_meta` in `metas` depends on a sibling trigger.
# local
def xal_t21a_nt_metas_refine_p(metas: XalStrlist, self: int, tmap: dict[str, XalIntlist]) -> bool:
    if (metas is None):
        return None
    elif (al_truthy(string_eq_at(head(metas), 0, "(__xa_newtype_meta ")) and
        al_truthy(xal_t21a_nt_meta_needs_p(head(metas), self, tmap))):
        return True
    else:
        return xal_t21a_nt_metas_refine_p(tail(metas), self, tmap)

# Checks whether any signature of unit `self` mentions a newtype declared by a sibling unit (triggering phase-2 refinement).
# local
def xal_t21a_sigs_refine_p(sigs: XalVeclist, self: int, nt_names: XalStrset, tmap: dict[str, XalIntlist]) -> bool:
    if (sigs is None):
        return None
    elif al_truthy((
        lambda stub:
            (
                xal_xif_syms_hit_sib(xal_xif_meta_trig_syms(stub), None, self, tmap)
                if al_truthy(xal_t21a_sig_needs_t21_p(stub, nt_names))
                else None
            )
    )(al_at(head(sigs), 2))):
        return True
    else:
        return xal_t21a_sigs_refine_p(tail(sigs), self, nt_names, tmap)

# Phase-2 refinement gate for Wave-T21: re-derive unit `self` when its newtypes or signatures reference sibling newtypes.
def xal_t21a_needs_refine_p(self: int, rec: list[Any], ictx: list[Any]) -> bool:
    nt_names = al_at(xal_t21a_info_of(ictx), 0)
    tmap = al_at(ictx, 1)
    return al_or(
        xal_t21a_nt_metas_refine_p(al_at(rec, 1), self, tmap),
        lambda: (
            xal_t21a_sigs_refine_p(al_at(rec, 2), self, nt_names, tmap)
            if (al_len(nt_names) > 0)
            else None
        )
    )

# Adds every signature's producer index `(at (get smap nm) 0)` to producer set `acc`.
# local
def xal_t21a_sig_prods(snames: XalStrlist, smap: XalVecmap, acc: XalIdxset) -> XalIdxset:
    if (snames is None):
        return acc
    else:
        rec = smap.get(head(snames))
        return xal_t21a_sig_prods(tail(snames), smap, (map_put(acc, al_at(rec, 0), True) if al_truthy(rec) else acc))

# Filters sorted signature names `snames` to those produced by unit `pidx`, preserving sorted order.
# local
def xal_t21a_sigs_for_prod(snames: XalStrlist, pidx: int, smap: XalVecmap, acc: XalStrlist) -> XalStrlist:
    if (snames is None):
        return reverse(acc)
    else:
        rec = smap.get(head(snames))
        return xal_t21a_sigs_for_prod(tail(snames), pidx, smap, (cons(head(snames), acc) if (al_truthy(rec) and al_num_eq(al_at(rec, 0), pidx)) else acc))

# Prepends `xs` onto `acc` in reverse order (so reversing `acc` yields `xs` in original order).
# local
def xal_t21a_push_rev(xs: XalStrlist, acc: XalStrlist) -> XalStrlist:
    if (xs is None):
        return acc
    else:
        return xal_t21a_push_rev(tail(xs), cons(head(xs), acc))

# Emits per-producer `(xif-unit <idx> <t21-p>)` boundary, that producer's metadata (if in `mods`), and its signatures
# in sorted name order, accumulating items in reverse order into `acc`.
# local
def xal_t21a_group_items_loop(pids: XalIntlist, mods: XalIdxset, snames: XalStrlist, ictx: list[Any], acc: XalStrlist) -> XalStrlist:
    if (pids is None):
        return acc
    else:
        p = head(pids)
        _chk = xal_t21a_chk_producer(p, ictx)
        m_rev = (xal_xif_meta_items_one(al_at((al_at(ictx, 0)).get(p), 1), None) if (p in mods) else None)
        psigs = xal_t21a_sigs_for_prod(snames, p, al_at(ictx, 2), None)
        s_rev = xal_xif_sig_items(psigs, al_at(ictx, 2), None)
        if ((m_rev is None) and (s_rev is None)):
            return xal_t21a_group_items_loop(tail(pids), mods, snames, ictx, acc)
        else:
            bnd = ("(xif-unit " + str(p) + " " + ("t" if al_truthy(xal_t21a_prod_has_marker_p(p, ictx)) else "nil") + ")\n")
            __th_1 = acc
            __th_2 = cons(bnd, __th_1)
            __th_3 = xal_t21a_push_rev(reverse(m_rev), __th_2)
            __th_4 = xal_t21a_push_rev(reverse(s_rev), __th_3)
            return xal_t21a_group_items_loop(tail(pids), mods, snames, ictx, __th_4)

# Formats `xal-xif-meta-text-for` output: uses `(xif-unit <idx> <t21-p>)` groups when any selected producer carries
# Wave-T21 records or the `t21` marker, and keeps byte-identical flat output otherwise.
def xal_t21a_meta_text_for(mods: XalIdxset, ictx: list[Any]) -> str:
    midx = xal_xif_sort_fx(map_keys(mods))
    if (midx is None):
        return ""
    elif al_truthy(xal_t21a_any_t21_producer_p(midx, ictx)):
        items = xal_t21a_group_items_loop(midx, mods, None, ictx, None)
        if (items is None):
            return ""
        else:
            return bytes_concat(cons("(", append(reverse(items), [")\n"])))
    else:
        m_items = xal_xif_meta_items(midx, ictx, None)
        if (m_items is None):
            return ""
        else:
            return bytes_concat(cons("(", append(reverse(m_items), [")\n"])))

# Formats `xal-xif-text-of` output: groups metadata and signatures per producer behind `(xif-unit <idx> <t21-p>)`
# when any selected producer carries Wave-T21 records or `t21`, with `(xif-ustd ...)` outside all groups after the last.
def xal_t21a_text_of(mods: XalIdxset, snames: XalStrlist, ustd: XalStrset, ictx: list[Any]) -> str:
    p_all = xal_t21a_sig_prods(snames, al_at(ictx, 2), mods)
    pids = xal_xif_sort_fx(map_keys(p_all))
    u_items = xal_xif_ustd_items(xal_sort_str_list(map_keys(ustd)), None)
    if al_truthy(xal_t21a_any_t21_producer_p(pids, ictx)):
        g_items = xal_t21a_group_items_loop(pids, mods, snames, ictx, None)
        if ((g_items is None) and (u_items is None)):
            return ""
        else:
            return bytes_concat(cons("(", append(reverse(g_items), append(reverse(u_items), [")\n"]))))
    else:
        midx = xal_xif_sort_fx(map_keys(mods))
        m_items = xal_xif_meta_items(midx, ictx, None)
        s_items = xal_xif_sig_items(snames, al_at(ictx, 2), None)
        if ((m_items is None) and (s_items is None) and (u_items is None)):
            return ""
        else:
            return bytes_concat(cons("(", append(reverse(m_items), append(reverse(s_items), append(reverse(u_items), [")\n"])))))

# Runs a thunk under `xa-try` and verifies it traps with a message containing `needle`; returns nil on match or failure text.
# local
# !caps: !try
def xal_t21a_st_expect_err(label: str, needle: str, thunk: Callable[[], Any]) -> str | None:
    r = xa_try(thunk)
    if al_eq(al_at(r, 0), sym("ok")):
        return ("Self-test failed: t21a " + label + ": expected error containing " + needle + ", got ok")
    elif (string_find(str(al_at(r, 1)), needle, 0) >= 0):
        return None
    else:
        return ("Self-test failed: t21a " + label + ": expected " + needle + ", got " + str(al_at(r, 1)))

# Checks feature marker validation, 7-element `__xa_newtype_meta` validation, scanner version, header key, and `&` triggers.
# local
def xal_t21a_st_records() -> str | None:
    nt1 = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)"
    nt2 = "(__xa_newtype_meta \"id\" 1 (\"a\") i64 \"val\" nil)"
    nt3 = "(__xa_newtype_meta \"cb\" 1 (\"!e\") (fn (i64) i64 !e) \"val\" nil)"
    nt4 = "(__xa_newtype_meta \"port\" 0 () i64 \"val\" ((and (>= p 1) (<= p 65535))))"
    nt5 = "(__xa_newtype_meta \"acct/userid\" 0 () i64 \"val\" nil)"
    bad = [
        "(__xa_xif_feat \"t99\")",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\")",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil extra)",
        "(__XA_NEWTYPE_META \"userid\" 0 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"UserId\" 0 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" -1 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 () i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (123) i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (\"A\") i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 1 (a) i64 \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () nil \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () __xa_evil \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () (vec __xa_evil) \"val\" nil)",
        "(__xa_newtype_meta \"userid\" 0 () i64 42 nil)",
        "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" ((__xa_bad 1)))"
    ]
    dh1 = al_at(xal_scan_sigs("(newtype UserId i64)\n"), 7)
    dh2 = al_at(xal_scan_sigs("(newtype UserId f64)\n"), 7)
    tmap = map_put({}, "buf", [0])
    hk1, may1 = xal_iface_header_key("(newtype UserId i64)\n", "0123456789abcdef")
    hk2, may2 = xal_iface_header_key("(newtype UserId f64)\n", "fedcba9876543210")
    if (not al_equal(xal_sig_scanner_ver(), "xsg8-scan-v10")):
        return "Self-test failed: t21a xal-sig-scanner-ver is not xsg8-scan-v10"
    elif (not al_num_eq(al_map_get_or(al_at(xal_scan_sigs("(def f-rec ((r (!record (:x i64)))) -> i64 1)"), 8), "f-rec", 0), 1)):
        return "Self-test failed: xal-scan-sigs missed !record uniqueness bit"
    elif (not (al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t21\")")) and
        (xal_xif_meta_dup_key("(__xa_xif_feat \"t21\")") is None))):
        return "Self-test failed: t21a feature marker validation or dup key"
    elif (not (al_truthy(xal_xif_valid_meta_p(nt1)) and
        al_truthy(xal_xif_valid_meta_p(nt2)) and
        al_truthy(xal_xif_valid_meta_p(nt3)) and
        al_truthy(xal_xif_valid_meta_p(nt4)) and
        al_truthy(xal_xif_valid_meta_p(nt5)))):
        return "Self-test failed: t21a rejected a valid 7-element __xa_newtype_meta"
    elif al_truthy(xal_st_any_valid_meta_p(bad)):
        return "Self-test failed: t21a accepted a malformed __xa_newtype_meta or t99 marker"
    elif ((not al_truthy(may1)) or
        (not al_truthy(may2)) or
        al_num_eq(al_len(hk1), 0) or
        al_equal(hk1, hk2)):
        return "Self-test failed: t21a xal-iface-header-key missed declaration-only newtype"
    elif (al_num_eq(al_len(dh1), 0) or al_equal(dh1, dh2)):
        return "Self-test failed: t21a xal-scan-sigs did not hash newtype declaration"
    elif (not (al_equal(xal_xif_trig_idxs("&buf", tmap), [0]) and
        al_equal(xal_xif_trig_idxs("!buf", tmap), [0]))):
        return "Self-test failed: t21a xal-xif-trig-idxs did not strip leading &"
    else:
        return None

# Checks duplicate walker payload comparison: identical merge, conflicting payload rejection, and struct collision.
# local
def xal_t21a_st_dups() -> str | None:
    nt_i = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)"
    nt_f = "(__xa_newtype_meta \"userid\" 0 () f64 \"val\" nil)"
    st_u = "(__xa_struct_meta \"userid\" 1 (1) 0 (i64) nil)"
    paths = ["a.aln", "b.aln"]
    imap_same = map_put(map_put({}, 0, [None, [nt_i], None]), 1, [None, [nt_i], None])
    imap_diff = map_put(map_put({}, 0, [None, [nt_i], None]), 1, [None, [nt_f], None])
    imap_coll = map_put(map_put({}, 0, [None, [st_u], None]), 1, [None, [nt_i], None])
    err_same = xal_xif_dup_check(0, 2, imap_same, paths, {})
    err_diff = xal_xif_dup_check(0, 2, imap_diff, paths, {})
    err_coll = xal_xif_dup_check(0, 2, imap_coll, paths, {})
    if (not (err_same is None)):
        return ("Self-test failed: t21a identical newtype metas did not merge: " + str(err_same))
    elif ((err_diff is None) or (string_find(err_diff, "cross-unit newtype mismatch: userid", 0) < 0)):
        return ("Self-test failed: t21a conflicting newtype metas not rejected: " + str(err_diff))
    elif ((err_coll is None) or (string_find(err_coll, "cross-unit newtype mismatch: userid", 0) < 0)):
        return ("Self-test failed: t21a newtype/struct collision not rejected: " + str(err_coll))
    else:
        return None

# Checks per-producer `t21` marker validation on metadata, signature-only producers, compound lengths, and both unit orders.
# local
# !caps: !try
def xal_t21a_st_producers() -> str | None:
    mk = "(__xa_xif_feat \"t21\")"
    nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)"
    sg_nt = ["use-id", 1, "(def use-id ((u UserId)) -> i64 nil)"]
    sg_ok = ["plain", 1, "(def plain ((x i64)) -> i64 nil)"]
    sg_cl = ["grow", 1, "(def (grow N) ((v (vec i64 (+ N 1)))) -> i64 nil)"]
    im_nomk = map_put(map_put({}, 0, [["userid"], [nt], None]), 1, [None, None, None])
    ic_nomk = xal_xif_context(im_nomk, 2, {})
    im_sig_ok = map_put(map_put(map_put({}, 0, [["userid"], [mk, nt], None]), 1, [None, [mk], [sg_nt]]), 2, [None, None, None])
    ic_sig_ok = xal_xif_context(im_sig_ok, 3, {})
    im_sig_bad = map_put(map_put(map_put({}, 0, [["userid"], [mk, nt], None]), 1, [None, None, [sg_nt]]), 2, [None, None, None])
    ic_sig_bad = xal_xif_context(im_sig_bad, 3, {})
    im_rev_bad = map_put(map_put(map_put({}, 0, [None, None, [sg_nt]]), 1, [["userid"], [mk, nt], None]), 2, [None, None, None])
    ic_rev_bad = xal_xif_context(im_rev_bad, 3, {})
    im_ab_ok = map_put(map_put(map_put({}, 0, [["userid"], [mk, nt], None]), 1, [None, None, [sg_ok]]), 2, [None, None, None])
    ic_ab_ok = xal_xif_context(im_ab_ok, 3, {})
    im_ba_ok = map_put(map_put(map_put({}, 0, [None, None, [sg_ok]]), 1, [["userid"], [mk, nt], None]), 2, [None, None, None])
    ic_ba_ok = xal_xif_context(im_ba_ok, 3, {})
    im_cl_bad = map_put(map_put({}, 0, [None, None, [sg_cl]]), 1, [None, None, None])
    ic_cl_bad = xal_xif_context(im_cl_bad, 2, {})
    c_uid = bytes_concat([bytes_u32(6), "userid"])
    c_use = bytes_concat([bytes_u32(6), "use-id"])
    c_both = bytes_concat([bytes_u32(6), "userid", bytes_u32(5), "plain"])
    c_grow = bytes_concat([bytes_u32(4), "grow"])
    return al_or(
        xal_t21a_st_expect_err("meta-without-marker", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (lambda : xal_xif_meta_text_for(1, c_uid, "", "", ic_nomk))),
        lambda: al_or(
            xal_t21a_st_expect_err("sig-only-without-marker", "cross-unit interface of 1 uses Wave-T21 records without the t21 marker", (lambda : xal_xif_text_for(2, c_use, "", "", ic_sig_bad))),
            lambda: al_or(
                xal_t21a_st_expect_err("two-prods-ba-rej", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (lambda : xal_xif_text_for(2, c_use, "", "", ic_rev_bad))),
                lambda: al_or(
                    xal_t21a_st_expect_err("compound-len-without-marker", "cross-unit interface of 0 uses Wave-T21 records without the t21 marker", (lambda : xal_xif_text_for(1, c_grow, "", "", ic_cl_bad))),
                    lambda: (
                        lambda ok1, ok2, ok3:
                            (("Self-test failed: t21a sig-only producer grouping: " + ok1) if ((string_find(ok1, "(xif-unit 0 t)\n", 0) < 0) or
                                (string_find(ok1, "(xif-unit 1 t)\n", 0) < 0) or
                                (string_find(ok1, "(xif-sig \"use-id\"", 0) < 0)) else (("Self-test failed: t21a two-producers AB grouping: " + ok2) if ((string_find(ok2, "(xif-unit 0 t)\n", 0) < 0) or
                                (string_find(ok2, "(xif-unit 1 nil)\n", 0) < 0)) else (("Self-test failed: t21a two-producers BA grouping: " + ok3) if ((string_find(ok3, "(xif-unit 0 nil)\n", 0) < 0) or
                                (string_find(ok3, "(xif-unit 1 t)\n", 0) < 0)) else None)))
                    )(xal_xif_text_for(2, c_use, "", "", ic_sig_ok), xal_xif_text_for(2, c_both, "", "", ic_ab_ok), xal_xif_text_for(2, c_both, "", "", ic_ba_ok))
                )
            )
        )
    )

# Checks grouping layout: legacy units keep zero boundaries, T21 units emit per-producer groups, `xif-ustd` and pins
# stay outside after the last group, and `xal-xif-meta-text-for` uses the same grouped format.
# local
def xal_t21a_st_grouping() -> str | None:
    mk = "(__xa_xif_feat \"t21\")"
    nt = "(__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)"
    st = "(__xa_struct_meta \"pt\" 1 (1) 0 (i64) nil)"
    sg_a = ["alpha", 1, "(def alpha ((u UserId)) -> i64 nil)"]
    sg_b = ["beta", 1, "(def beta ((x i64)) -> i64 nil)"]
    im_leg = map_put(map_put({}, 0, [["pt"], [st], [sg_b]]), 1, [None, None, None])
    ic_leg = xal_xif_context(im_leg, 2, {})
    c_leg = bytes_concat([bytes_u32(2), "pt", bytes_u32(4), "beta"])
    t_leg = xal_xif_text_for(1, c_leg, "", "", ic_leg)
    m_leg = xal_xif_meta_text_for(1, c_leg, "", "", ic_leg)
    im_t21 = map_put(map_put(map_put({}, 0, [["userid"], [mk, nt], [sg_a]]), 1, [None, None, [sg_b]]), 2, [None, None, None])
    ic_t21 = xal_xif_context(im_t21, 3, map_put({}, "my-std", True))
    c_t21 = bytes_concat([bytes_u32(6), "userid", bytes_u32(5), "alpha", bytes_u32(4), "beta", bytes_u32(6), "my-std"])
    t_t21 = xal_xif_text_for(2, c_t21, "", "", ic_t21)
    t_pin = xal_xif_items_with_pins(t_t21, "(xif-meta (__xa_data_base \"d\" 1000))")
    m_t21 = xal_xif_meta_text_for(2, c_t21, "", "", ic_t21)
    p_u0 = string_find(t_pin, "(xif-unit 0 t)\n", 0)
    p_nt = string_find(t_pin, "(xif-meta (__xa_newtype_meta", 0)
    p_al = string_find(t_pin, "(xif-sig \"alpha\"", 0)
    p_u1 = string_find(t_pin, "(xif-unit 1 nil)\n", 0)
    p_be = string_find(t_pin, "(xif-sig \"beta\"", 0)
    p_us = string_find(t_pin, "(xif-ustd \"my-std\")", 0)
    p_db = string_find(t_pin, "(xif-meta (__xa_data_base", 0)
    if ((string_find(t_leg, "xif-unit", 0) >= 0) or (string_find(m_leg, "xif-unit", 0) >= 0)):
        return "Self-test failed: t21a legacy non-T21 output emitted xif-unit boundary"
    elif (not ((p_u0 >= 0) and
        (p_nt > p_u0) and
        (p_al > p_nt) and
        (p_u1 > p_al) and
        (p_be > p_u1) and
        (p_us > p_be) and
        (p_db > p_us))):
        return ("Self-test failed: t21a grouped output order wrong: " + t_pin)
    elif ((string_find(m_t21, "(xif-unit 0 t)\n", 0) < 0) or
        (string_find(m_t21, "(xif-meta (__xa_newtype_meta", 0) < 0) or
        (string_find(m_t21, "xif-sig", 0) >= 0)):
        return ("Self-test failed: t21a meta-text-for grouping wrong: " + m_t21)
    elif (not al_truthy(xal_t21a_needs_refine_p(1, [None, None, [sg_a]], ic_t21))):
        return "Self-test failed: t21a phase-2 refine gate missed signature mentioning sibling newtype"
    else:
        return None

# Runs all Wave-T21 Pillar A linker self-tests, returning the first failure message or nil.
# !caps: !try
def xal_run_self_test_t21a() -> str | None:
    return al_or(
        xal_t21a_st_records(),
        lambda: al_or(
            xal_t21a_st_dups(),
            lambda: al_or(xal_t21a_st_producers(), lambda: xal_t21a_st_grouping())
        )
    )

