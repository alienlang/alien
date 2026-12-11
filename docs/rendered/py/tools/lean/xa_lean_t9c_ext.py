# [Alien pure view (python) | 67 fns, 0 structs | 0 effectful]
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d

# True when any element of `xs` satisfies `xal-t9c-dynamic-ann-p`.
# local
def xal_t9c_any_compat_list_p(xs: Any) -> bool:
    if (not pairp(xs)):
        return None
    elif al_truthy(xal_t9c_dynamic_ann_p(head(xs))):
        return True
    else:
        return xal_t9c_any_compat_list_p(tail(xs))

# Identifies dynamic slots for the tag-only fallback. xat9-audit checks structural compatibility first.
# local
def xal_t9c_dynamic_ann_p(ann: Any) -> bool:
    if (symbolp(ann) and (not (ann is None)) and al_equal(string_downcase(str(ann)), "any")):
        return True
    elif (not (pairp(ann) and
        al_truthy(xal_proper_list_p(ann)) and
        symbolp(head(ann)) and
        (not (head(ann) is None)))):
        return None
    else:
        h = string_downcase(str(head(ann)))
        n = xal_proper_list_len(ann)
        if (al_num_eq(n, 2) and
            (al_equal(h, "list") or al_equal(h, "vec") or al_equal(h, "pvec") or al_equal(h, "?"))):
            return xal_t9c_dynamic_ann_p(nth(1, ann))
        elif (al_num_eq(n, 3) and al_equal(h, "vec") and numberp(nth(2, ann))):
            return xal_t9c_dynamic_ann_p(nth(1, ann))
        elif (al_num_eq(n, 3) and (al_equal(h, "pair") or al_equal(h, "map"))):
            return (xal_t9c_dynamic_ann_p(nth(2, ann)) if al_truthy(xal_t9c_dynamic_ann_p(nth(1, ann))) else None)
        elif ((n >= 3) and (al_equal(h, "fn") or al_equal(h, "function"))):
            return xal_t9c_dynamic_ann_p(nth(2, ann))
        elif al_equal(h, "or"):
            return xal_t9c_any_compat_list_p(tail(ann))
        else:
            return None

# True when `ann` is `any` or `(map K V)` whose value type `V` is `any`-compatible.
# local
def xal_t9c_map_val_any_p(ann: Any) -> bool:
    if (ann is None):
        return True
    elif al_truthy(xal_t9c_dynamic_ann_p(ann)):
        return True
    elif (pairp(ann) and
        al_truthy(xal_proper_list_p(ann)) and
        al_num_eq(xal_proper_list_len(ann), 3) and
        symbolp(head(ann)) and
        al_equal(string_downcase(str(head(ann))), "map")):
        return xal_t9c_dynamic_ann_p(nth(2, ann))
    else:
        return None

# True when every non-`any`-compatible typed parameter in `ps` has a known inferred argument type in `atys`.
# local
def xal_t9c_psig_all_known_p(ps: list[Any], atys: list[Any]) -> bool:
    if ((not pairp(ps)) or (not pairp(atys))):
        return True
    elif ((not (tail(head(ps)) is None)) and
        (not al_truthy(xal_t9c_dynamic_ann_p(tail(head(ps))))) and
        (head(atys) is None)):
        return None
    else:
        return xal_t9c_psig_all_known_p(tail(ps), tail(atys))

# Inside a generic body, checks non-receiver parameters of a trait method call against caller type variables
# after substituting the solved receiver type `rsub`.
# local
def xal_t9c_check_trait_nonrecv(tps: Any, atys: list[Any], tvlow: str, rsub: dict[str, Any], ctx: list[Any], hn: str) -> tuple[bool, Any]:
    if ((not pairp(tps)) or (atys is None)):
        return cons(True, True)
    else:
        pty = nth(1, head(tps))
        if (symbolp(pty) and (not (pty is None)) and al_equal(string_downcase(str(pty)), tvlow)):
            return xal_t9c_check_trait_nonrecv(tail(tps), tail(atys), tvlow, rsub, ctx, hn)
        else:
            spty = xal_t9c_subst(pty, rsub)
            dty = xal_t9c_ty_of(spty, al_at(ctx, 5), al_at(ctx, 7))
            aty = head(atys)
            if ((not (pty is None)) and
                (not al_truthy(xal_t9c_any_ann_p(pty))) and
                al_truthy(xal_t9c_ty_mentions_caller_tv_p(aty, al_at(ctx, 5))) and
                (not ((not (dty is None)) and al_truthy(xal_t9c_ty_compat_p(dty, aty))))):
                return cons(
                    None,
                    ("Trait error: an argument to trait method " + hn + " of a caller type variable does not have its declared type inside a constrained generic")
                )
            else:
                return xal_t9c_check_trait_nonrecv(tail(tps), tail(atys), tvlow, rsub, ctx, hn)

# Inside a generic body, checks every concrete (non-type-variable) parameter of a constrained generic call so a
# caller type variable cannot be passed where the callee declares a concrete type like `i64`.
# local
def xal_t9c_check_gen_nonvar(ps: Any, atys: list[Any], tvset: dict[str, Any], ctx: list[Any], hn: str) -> tuple[bool, Any]:
    if ((not pairp(ps)) or (atys is None)):
        return cons(True, True)
    else:
        p = head(ps)
        pty = (
            nth(1, p)
            if (pairp(p) and
                al_truthy(xal_proper_list_p(p)) and
                al_truthy((lambda n: (al_bool(al_num_eq(n, 2)) or al_bool(al_num_eq(n, 3))))(xal_proper_list_len(p))))
            else None
        )
        if ((pty is None) or
            al_truthy(xal_t9c_dynamic_ann_p(xat9_expand_ann(pty, al_at(ctx, 9), {}))) or
            al_truthy(xal_t9c_ty_mentions_tv_p(pty, tvset))):
            return xal_t9c_check_gen_nonvar(tail(ps), tail(atys), tvset, ctx, hn)
        else:
            dty = xal_t9c_ty_of(pty, {}, al_at(ctx, 7))
            aty = head(atys)
            if (al_truthy(xal_t9c_ty_mentions_caller_tv_p(aty, al_at(ctx, 5))) and
                (not ((not (dty is None)) and al_truthy(xal_t9c_ty_compat_p(dty, aty))))):
                return cons(
                    None,
                    ("Trait error: an argument to generic " + hn + " of a caller type variable does not have its declared type inside a constrained generic")
                )
            else:
                return xal_t9c_check_gen_nonvar(tail(ps), tail(atys), tvset, ctx, hn)

# Union of two caller-TV string lists without duplicates.
# local
def xal_t9c_tvs_union(a: list[str], b: list[str]) -> list[str]:
    if (a is None):
        return b
    elif al_truthy(xal_t9c_str_mem_p(head(a), b)):
        return xal_t9c_tvs_union(tail(a), b)
    else:
        return xal_t9c_tvs_union(tail(a), cons(head(a), b))

# True when every caller TV name in `xs` appears in `allowed`.
# local
def xal_t9c_str_subset_p(xs: list[str], allowed: list[str]) -> bool:
    if (xs is None):
        return True
    elif (not al_truthy(xal_t9c_str_mem_p(head(xs), allowed))):
        return None
    else:
        return xal_t9c_str_subset_p(tail(xs), allowed)

# Collects all caller type variable names from `tvmap` mentioned anywhere in type annotation `ann`.
# local
def xal_t9c_ann_tvs(ann: Any, tvmap: dict[str, Any], acc: list[str]) -> list[str]:
    if (symbolp(ann) and (not (ann is None))):
        low = string_downcase(str(ann))
        if ((low in tvmap) and (not al_truthy(xal_t9c_str_mem_p(low, acc)))):
            return cons(low, acc)
        else:
            return acc
    elif pairp(ann):
        return xal_t9c_ann_tvs(tail(ann), tvmap, xal_t9c_ann_tvs(head(ann), tvmap, acc))
    else:
        return acc

# Extracts declared parameter annotation (or nil if untyped) from one parameter form.
# local
def xal_t9c_raw_param_ann(p: Any) -> Any:
    if (pairp(p) and
        al_truthy(xal_proper_list_p(p)) and
        al_truthy((lambda n: (al_bool(al_num_eq(n, 2)) or al_bool(al_num_eq(n, 3))))(xal_proper_list_len(p))) and
        symbolp(head(p)) and
        (not (head(p) is None))):
        return nth(1, p)
    else:
        return None

# Extracts the binder symbol from a plain or typed parameter/binding form, or nil.
# local
def xal_t9c_raw_binder_sym(p: Any) -> Any:
    if (pairp(p) and symbolp(head(p)) and (not (head(p) is None))):
        return head(p)
    elif (symbolp(p) and (not (p is None))):
        return p
    else:
        return None

# Seeds caller-TV environment from generic parameter list `ps`.
# local
def xal_t9c_raw_param_tvenv(ps: Any, tvmap: dict[str, Any], acc: dict[str, Any]) -> dict[str, Any]:
    if (not pairp(ps)):
        return acc
    else:
        p = head(ps)
        ann = xal_t9c_raw_param_ann(p)
        tvs = (None if (ann is None) else xal_t9c_ann_tvs(ann, tvmap, None))
        return xal_t9c_raw_param_tvenv(tail(ps), tvmap, (
            map_put(acc, string_downcase(str(head(p))), tvs)
            if ((not (tvs is None)) and pairp(p) and symbolp(head(p)))
            else acc
        ))

# Seeds known-concrete (non-TV, non-`any`) parameter names from generic parameter list `ps`.
# local
def xal_t9c_raw_param_cenv(ps: Any, tvmap: dict[str, Any], acc: dict[str, bool]) -> dict[str, bool]:
    if (not pairp(ps)):
        return acc
    else:
        p = head(ps)
        nm = xal_t9c_raw_binder_sym(p)
        ann = xal_t9c_raw_param_ann(p)
        conc = (
            al_bool((not (nm is None))) and
            (
                al_bool((not (ann is None))) and
                (
                    al_bool((not al_truthy(xal_t9c_dynamic_ann_p(ann)))) and
                    al_bool((xal_t9c_ann_tvs(ann, tvmap, None) is None))
                )
            )
        )
        return xal_t9c_raw_param_cenv(tail(ps), tvmap, (map_put(acc, string_downcase(str(nm)), True) if al_truthy(conc) else acc))

# Seeds `any`-valued map parameter names from generic parameter list `ps`.
# local
def xal_t9c_raw_param_amaps(ps: Any, acc: dict[str, bool]) -> dict[str, bool]:
    if (not pairp(ps)):
        return acc
    else:
        p = head(ps)
        nm = xal_t9c_raw_binder_sym(p)
        ann = xal_t9c_raw_param_ann(p)
        return xal_t9c_raw_param_amaps(tail(ps), (
            map_put(acc, string_downcase(str(nm)), True)
            if ((not (nm is None)) and al_truthy(xal_t9c_map_val_any_p(ann)))
            else acc
        ))

# Records lowercase local binder names from parameter list `ps` into `locs`.
# local
def xal_t9c_raw_add_locs(ps: Any, locs: dict[str, bool]) -> dict[str, bool]:
    if (not pairp(ps)):
        return locs
    else:
        nm = xal_t9c_raw_binder_sym(head(ps))
        return xal_t9c_raw_add_locs(tail(ps), (locs if (nm is None) else map_put(locs, string_downcase(str(nm)), True)))

# Removes parameter names in `ps` from environment map `env`.
# local
def xal_t9c_raw_drop_ps(ps: Any, env: dict[str, Any]) -> dict[str, Any]:
    if (not pairp(ps)):
        return env
    else:
        nm = xal_t9c_raw_binder_sym(head(ps))
        return xal_t9c_raw_drop_ps(tail(ps), (env if (nm is None) else map_del(env, string_downcase(str(nm)))))

# Removes parameter names in `ps` from bool map `env`.
# local
def xal_t9c_raw_drop_ps_b(ps: Any, env: dict[str, bool]) -> dict[str, bool]:
    if (not pairp(ps)):
        return env
    else:
        nm = xal_t9c_raw_binder_sym(head(ps))
        return xal_t9c_raw_drop_ps_b(tail(ps), (env if (nm is None) else map_del(env, string_downcase(str(nm)))))

# Tags pattern variables in `pat` with `stags` in `tvenv` (or removes them when `stags` is empty).
# local
def xal_t9c_raw_tag_pat(pat: Any, stags: list[str], tvenv: dict[str, Any]) -> dict[str, Any]:
    if (symbolp(pat) and (not (pat is None)) and (not al_eq(pat, True))):
        low = string_downcase(str(pat))
        if (al_equal(low, "_") or al_equal(low, "nil")):
            return tvenv
        elif (stags is None):
            return map_del(tvenv, low)
        else:
            return map_put(tvenv, low, stags)
    elif pairp(pat):
        hd = head(pat)
        if (symbolp(hd) and (not (hd is None)) and (al_eq(hd, sym("quote")) or al_eq(hd, sym("or")))):
            if al_eq(hd, sym("or")):
                return xal_t9c_raw_tag_pat_list(tail(pat), stags, tvenv)
            else:
                return tvenv
        else:
            return xal_t9c_raw_tag_pat_list(tail(pat), stags, tvenv)
    else:
        return tvenv

# Tags every sub-pattern in `ps` with `stags`.
# local
def xal_t9c_raw_tag_pat_list(ps: Any, stags: list[str], tvenv: dict[str, Any]) -> dict[str, Any]:
    if (not pairp(ps)):
        return tvenv
    else:
        return xal_t9c_raw_tag_pat_list(tail(ps), stags, xal_t9c_raw_tag_pat(head(ps), stags, tvenv))

# Records lowercase symbol names from pattern tree `pat` into `locs`.
# local
def xal_t9c_raw_pat_locs(pat: Any, locs: dict[str, bool]) -> dict[str, bool]:
    if (symbolp(pat) and (not (pat is None)) and (not al_eq(pat, True))):
        return map_put(locs, string_downcase(str(pat)), True)
    elif pairp(pat):
        return xal_t9c_raw_pat_locs(tail(pat), xal_t9c_raw_pat_locs(head(pat), locs))
    else:
        return locs

# Clears pattern variable names in `pat` from bool map `env`.
# local
def xal_t9c_raw_pat_drop_b(pat: Any, env: dict[str, bool]) -> dict[str, bool]:
    if (symbolp(pat) and (not (pat is None)) and (not al_eq(pat, True))):
        return map_del(env, string_downcase(str(pat)))
    elif pairp(pat):
        return xal_t9c_raw_pat_drop_b(tail(pat), xal_t9c_raw_pat_drop_b(head(pat), env))
    else:
        return env

# Last element of proper non-empty list `xs`, or nil.
# local
def xal_t9c_raw_last(xs: Any) -> Any:
    if (not pairp(xs)):
        return None
    elif (tail(xs) is None):
        return head(xs)
    else:
        return xal_t9c_raw_last(tail(xs))

# Total polymorphic builtins returning a fixed scalar type independent of operand type variables.
# local
def xal_t9c_poly_scalar_p(hn: str) -> bool:
    return al_or(xat9_length_p(hn), lambda: al_or(xat9_predicate_p(hn), lambda: al_equal(hn, "str")))

# True when expression `e` evaluates to an `any`-valued map (`(map)`, `amaps` variable, or `put`/`del` over one).
# local
def xal_t9c_any_map_p(e: Any, locs: dict[str, bool], amaps: dict[str, bool]) -> bool:
    if (symbolp(e) and (not (e is None))):
        return al_map_get_or(amaps, string_downcase(str(e)), None)
    elif (not (pairp(e) and al_truthy(xal_proper_list_p(e)) and symbolp(head(e)) and (not (head(e) is None)))):
        return None
    else:
        hn = string_downcase(str(head(e)))
        if (hn in locs):
            return None
        elif (al_equal(hn, "map") or al_equal(hn, "make-map")):
            return True
        elif ((al_equal(hn, "put") or
                al_equal(hn, "map-put") or
                al_equal(hn, "del") or
                al_equal(hn, "map-del")) and
            pairp(tail(e))):
            return xal_t9c_any_map_p(head(tail(e)), locs, amaps)
        else:
            return None

# True when `e` is a gradual map lookup (`get`/`map-get` on any map, or `get-or`/`map-get-or` on an `any`-valued map).
# local
def xal_t9c_any_map_get_p(e: Any, locs: dict[str, bool], amaps: dict[str, bool]) -> bool:
    if (not (pairp(e) and
        al_truthy(xal_proper_list_p(e)) and
        symbolp(head(e)) and
        (not (head(e) is None)) and
        pairp(tail(e)))):
        return None
    else:
        hn = string_downcase(str(head(e)))
        return (
            (
                True
                if al_equal(hn, "get")
                else (
                    True
                    if al_equal(hn, "map-get")
                    else (
                        xal_t9c_any_map_p(head(tail(e)), locs, amaps)
                        if (al_equal(hn, "get-or") or al_equal(hn, "map-get-or"))
                        else None
                    )
                )
            )
            if (not (hn in locs))
            else None
        )

# Union of caller TVs across all expressions in list `es`.
# local
def xal_t9c_tvs_items(es: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any], acc: list[str]) -> list[str]:
    if (not pairp(es)):
        return acc
    else:
        return xal_t9c_tvs_items(tail(es), tvenv, locs, amaps, ctx, xal_t9c_tvs_union(xal_t9c_tvs_of(head(es), tvenv, locs, amaps, ctx), acc))

# Union of caller TVs across every `cond` clause's result expression.
# local
def xal_t9c_tvs_cond(cls: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any], acc: list[str]) -> list[str]:
    if (not pairp(cls)):
        return acc
    else:
        c = head(cls)
        r = (xal_t9c_raw_last(c) if (pairp(c) and al_truthy(xal_proper_list_p(c))) else None)
        return xal_t9c_tvs_cond(tail(cls), tvenv, locs, amaps, ctx, (acc if (r is None) else xal_t9c_tvs_union(xal_t9c_tvs_of(r, tvenv, locs, amaps, ctx), acc)))

# Union of caller TVs across every `case` clause's body result.
# local
def xal_t9c_tvs_case(cls: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any], acc: list[str]) -> list[str]:
    if (not pairp(cls)):
        return acc
    else:
        c = head(cls)
        r = (
            xal_t9c_raw_last(tail(c))
            if (pairp(c) and al_truthy(xal_proper_list_p(c)) and pairp(tail(c)))
            else None
        )
        return xal_t9c_tvs_case(tail(cls), tvenv, locs, amaps, ctx, (acc if (r is None) else xal_t9c_tvs_union(xal_t9c_tvs_of(r, tvenv, locs, amaps, ctx), acc)))

# Union of caller TVs across every `match` clause's body result under pattern-tagged binders.
# local
def xal_t9c_tvs_match(cls: Any, stags: list[str], tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any], acc: list[str]) -> list[str]:
    if (not pairp(cls)):
        return acc
    else:
        sp = xal_split_match_clause(head(cls))
        if (al_at(sp, 0) is None):
            return xal_t9c_tvs_match(tail(cls), stags, tvenv, locs, amaps, ctx, acc)
        else:
            ntv = xal_t9c_raw_tag_pat(al_at(sp, 1), stags, tvenv)
            nloc = xal_t9c_raw_pat_locs(al_at(sp, 1), locs)
            nam = xal_t9c_raw_pat_drop_b(al_at(sp, 1), amaps)
            r = xal_t9c_raw_last(al_at(sp, 4))
            return xal_t9c_tvs_match(tail(cls), stags, tvenv, locs, amaps, ctx, (acc if (r is None) else xal_t9c_tvs_union(xal_t9c_tvs_of(r, ntv, nloc, nam, ctx), acc)))

# Threads caller-TV environment, locals, and `any`-maps through a `let`/`let*`/`par-let` binding list.
# local
def xal_t9c_tvs_binds(bs: Any, seq: bool, itv: dict[str, Any], ctv: dict[str, Any], iloc: dict[str, bool], cloc: dict[str, bool], iam: dict[str, bool], cam: dict[str, bool], ctx: list[Any]) -> list[Any]:
    if (not pairp(bs)):
        return [ctv, cloc, cam]
    else:
        b = head(bs)
        ut = (ctv if al_truthy(seq) else itv)
        ul = (cloc if al_truthy(seq) else iloc)
        ua = (cam if al_truthy(seq) else iam)
        if (not (pairp(b) and al_truthy(xal_proper_list_p(b)) and al_num_eq(xal_proper_list_len(b), 2))):
            return xal_t9c_tvs_binds(tail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ctx)
        else:
            bv = head(b)
            nm = xal_t9c_raw_binder_sym(bv)
            ann = xal_t9c_raw_param_ann(bv)
            itvs = xal_t9c_tvs_of(nth(1, b), ut, ul, ua, ctx)
            is_am = al_or(
                (xal_t9c_map_val_any_p(ann) if (not (ann is None)) else None),
                lambda: (xal_t9c_any_map_p(nth(1, b), ul, ua) if (ann is None) else None)
            )
            ntv = (ctv if (nm is None) else (map_del(ctv, string_downcase(str(nm))) if (itvs is None) else map_put(ctv, string_downcase(str(nm)), itvs)))
            nloc = (cloc if (nm is None) else map_put(cloc, string_downcase(str(nm)), True))
            nam = (cam if (nm is None) else (map_put(cam, string_downcase(str(nm)), True) if al_truthy(is_am) else map_del(cam, string_downcase(str(nm)))))
            return xal_t9c_tvs_binds(tail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ctx)

# Binds every variable in `bind`/`mv-let` parameter list `ps` to `tvs` when producer is not a literal `(values ...)`.
# local
def xal_t9c_tvs_bind_all(ps: Any, tvs: list[str], tvenv: dict[str, Any]) -> dict[str, Any]:
    if (not pairp(ps)):
        return tvenv
    else:
        nm = xal_t9c_raw_binder_sym(head(ps))
        return xal_t9c_tvs_bind_all(tail(ps), tvs, (tvenv if (nm is None) else (map_del(tvenv, string_downcase(str(nm))) if (tvs is None) else map_put(tvenv, string_downcase(str(nm)), tvs))))

# Binds each variable in `bind`/`mv-let` parameter list `ps` to the caller TVs of its matching `(values ...)` element.
# local
def xal_t9c_tvs_bind_vals(ps: Any, vs: Any, itv: dict[str, Any], ctv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any]) -> dict[str, Any]:
    if ((not pairp(ps)) or (not pairp(vs))):
        return ctv
    else:
        nm = xal_t9c_raw_binder_sym(head(ps))
        tvs = xal_t9c_tvs_of(head(vs), itv, locs, amaps, ctx)
        return xal_t9c_tvs_bind_vals(tail(ps), tail(vs), itv, (ctv if (nm is None) else (map_del(ctv, string_downcase(str(nm))) if (tvs is None) else map_put(ctv, string_downcase(str(nm)), tvs))), locs, amaps, ctx)

# Extracts caller TVs flowing into a constrained generic call's return type from matching arguments.
# local
def xal_t9c_tvs_gen_call(g: list[Any], args: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any]) -> list[str]:
    sig = al_at(g, 5)
    raw_rt = (head(tail(sig)) if (pairp(sig) and al_eq(head(sig), sym("->")) and pairp(tail(sig))) else None)
    tvset = xal_t9c_tvset(al_at(g, 2), {})
    if (raw_rt is None):
        return xal_t9c_tvs_items(args, tvenv, locs, amaps, ctx, None)
    elif (not al_truthy(xal_t9c_ty_mentions_tv_p(raw_rt, tvset))):
        return None
    else:
        return xal_t9c_tvs_items(args, tvenv, locs, amaps, ctx, None)

# Computes all caller type variables an expression can evaluate to inside a constrained generic body,
# unioning across `if`/`cond`/`case`/`match`/`and`/`or`/`when`/`let`/`bind` and binder flows.
# local
def xal_t9c_tvs_of(e: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any]) -> list[str]:
    if al_num_eq(al_len(tvenv), 0):
        return None
    elif (symbolp(e) and (not (e is None))):
        return al_map_get_or(tvenv, string_downcase(str(e)), None)
    elif (not pairp(e)):
        return None
    elif (not (al_truthy(xal_proper_list_p(e)) and symbolp(head(e)))):
        return xal_t9c_tvs_items(e, tvenv, locs, amaps, ctx, None)
    elif al_truthy(xal_t9c_any_map_get_p(e, locs, amaps)):
        return None
    else:
        hn = string_downcase(str(head(e)))
        if (al_equal(hn, "quote") or al_equal(hn, "quasiquote") or al_equal(hn, "__xa_vec_lit")):
            return None
        elif (al_equal(hn, "if") and al_num_eq(xal_proper_list_len(e), 4)):
            return xal_t9c_tvs_union(xal_t9c_tvs_of(nth(2, e), tvenv, locs, amaps, ctx), xal_t9c_tvs_of(nth(3, e), tvenv, locs, amaps, ctx))
        elif (al_equal(hn, "if") and al_num_eq(xal_proper_list_len(e), 3)):
            return xal_t9c_tvs_of(nth(2, e), tvenv, locs, amaps, ctx)
        elif al_equal(hn, "cond"):
            return xal_t9c_tvs_cond(tail(e), tvenv, locs, amaps, ctx, None)
        elif (al_equal(hn, "case") and (xal_proper_list_len(e) >= 2)):
            return xal_t9c_tvs_case(tail(tail(e)), tvenv, locs, amaps, ctx, None)
        elif (al_equal(hn, "match") and (xal_proper_list_len(e) >= 2)):
            return xal_t9c_tvs_match(tail(tail(e)), xal_t9c_tvs_of(head(tail(e)), tvenv, locs, amaps, ctx), tvenv, locs, amaps, ctx, None)
        elif ((al_equal(hn, "progn") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "when") or
                al_equal(hn, "unless") or
                al_equal(hn, "and")) and
            pairp(tail(e))):
            return xal_t9c_tvs_of(xal_t9c_raw_last(tail(e)), tvenv, locs, amaps, ctx)
        elif (al_equal(hn, "or") or al_equal(hn, "values")):
            return xal_t9c_tvs_items(tail(e), tvenv, locs, amaps, ctx, None)
        elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
            (xal_proper_list_len(e) >= 3) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            br = xal_t9c_tvs_binds(head(tail(e)), al_equal(hn, "let*"), tvenv, tvenv, locs, locs, amaps, amaps, ctx)
            return xal_t9c_tvs_of(xal_t9c_raw_last(tail(tail(e))), al_at(br, 0), al_at(br, 1), al_at(br, 2), ctx)
        elif ((al_equal(hn, "bind") or al_equal(hn, "mv-let")) and
            (xal_proper_list_len(e) >= 4) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            ps = head(tail(e))
            prod = nth(2, e)
            vs = (
                tail(prod)
                if (pairp(prod) and al_truthy(xal_proper_list_p(prod)) and al_eq(head(prod), sym("values")))
                else None
            )
            base = xal_t9c_raw_drop_ps(ps, tvenv)
            ntv = (
                xal_t9c_tvs_bind_all(ps, xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx), base)
                if (vs is None)
                else xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx)
            )
            return xal_t9c_tvs_of(xal_t9c_raw_last(tail(tail(tail(e)))), ntv, xal_t9c_raw_add_locs(ps, locs), xal_t9c_raw_drop_ps_b(ps, amaps), ctx)
        elif (al_equal(hn, "lambda") and
            (xal_proper_list_len(e) >= 3) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            rest = tail(tail(e))
            has_rt = (pairp(rest) and (al_eq(head(rest), sym("->")) and pairp(tail(rest))))
            ert = (
                xat9_expand_ann(head(tail(rest)), al_at(ctx, 9), xat9_vars(map_keys(al_at(ctx, 5)), {}))
                if al_truthy(has_rt)
                else None
            )
            b = (tail(tail(rest)) if al_truthy(has_rt) else rest)
            if (al_truthy(ert) and al_truthy(xal_t9c_dynamic_ann_p(ert))):
                return None
            else:
                return xal_t9c_tvs_of(xal_t9c_raw_last(b), xal_t9c_raw_drop_ps(head(tail(e)), tvenv), xal_t9c_raw_add_locs(head(tail(e)), locs), xal_t9c_raw_drop_ps_b(head(tail(e)), amaps), ctx)
        elif ((hn in al_at(ctx, 0)) and (not (hn in locs))):
            trec = (al_at(ctx, 1)).get((al_at(ctx, 0)).get(hn))
            tm = xal_t9c_find_method(al_at(trec, 2), hn)
            tvs = map_put({}, string_downcase(str(al_at(trec, 1))), True)
            if ((not (tm is None)) and (not al_truthy(xal_t9c_ty_mentions_tv_p(al_at(tm, 2), tvs)))):
                return None
            else:
                return xal_t9c_tvs_items(tail(e), tvenv, locs, amaps, ctx, None)
        elif ((hn in al_at(ctx, 3)) and (not (hn in locs))):
            return xal_t9c_tvs_gen_call((al_at(ctx, 3)).get(hn), tail(e), tvenv, locs, amaps, ctx)
        elif ((not (hn in locs)) and
            al_truthy(xat9_fixed_ret_p(al_map_get_or(al_at(ctx, 9), head(e), None)))):
            return None
        elif ((hn in al_at(ctx, 8)) and (not (hn in locs))):
            return None
        elif (al_truthy(xal_t9c_poly_scalar_p(hn)) and (not (hn in locs))):
            return None
        else:
            return xal_t9c_tvs_items(tail(e), tvenv, locs, amaps, ctx, None)

# Checks a list of join-branch expressions `es`, returning `t` if they mix a caller-TV branch with a non-nil concrete branch.
# local
def xal_t9c_mixed_arms_p(es: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any], has_tv: bool, has_conc: bool) -> bool:
    if (al_truthy(has_tv) and al_truthy(has_conc)):
        return True
    elif (not pairp(es)):
        return None
    else:
        arm = head(es)
        mx = xal_t9c_mixed_join_p(arm, tvenv, locs, amaps, ctx)
        if al_truthy(mx):
            return True
        else:
            tvs = xal_t9c_tvs_of(arm, tvenv, locs, amaps, ctx)
            nt = (has_tv if al_truthy(has_tv) else al_bool((not (tvs is None))))
            nc = (has_conc if al_truthy(has_conc) else (al_bool((tvs is None)) and al_bool((not (arm is None)))))
            return xal_t9c_mixed_arms_p(tail(es), tvenv, locs, amaps, ctx, nt, nc)

# Extracts result expressions from `cond` clauses for gradual-join detection.
# local
def xal_t9c_cond_results(cls: Any, acc: list[Any]) -> list[Any]:
    if (not pairp(cls)):
        return reverse(acc)
    else:
        c = head(cls)
        r = (xal_t9c_raw_last(c) if (pairp(c) and al_truthy(xal_proper_list_p(c))) else None)
        return xal_t9c_cond_results(tail(cls), (cons(r, acc) if pairp(c) else acc))

# Extracts body result expressions from `case` clauses for gradual-join detection.
# local
def xal_t9c_case_results(cls: Any, acc: list[Any]) -> list[Any]:
    if (not pairp(cls)):
        return reverse(acc)
    else:
        c = head(cls)
        r = (
            xal_t9c_raw_last(tail(c))
            if (pairp(c) and al_truthy(xal_proper_list_p(c)) and pairp(tail(c)))
            else None
        )
        return xal_t9c_case_results(tail(cls), (cons(r, acc) if (pairp(c) and pairp(tail(c))) else acc))

# Detects a gradual match join using each arm's own lexical scope.
# local
def xal_t9c_mixed_match_p(cls: Any, stags: list[str], tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any], has_tv: bool, has_conc: bool) -> bool:
    if (al_truthy(has_tv) and al_truthy(has_conc)):
        return True
    elif (not pairp(cls)):
        return None
    else:
        sp = xal_split_match_clause(head(cls))
        if (al_at(sp, 0) is None):
            return xal_t9c_mixed_match_p(tail(cls), stags, tvenv, locs, amaps, ctx, has_tv, has_conc)
        else:
            ntv = xal_t9c_raw_tag_pat(al_at(sp, 1), stags, tvenv)
            nloc = xal_t9c_raw_pat_locs(al_at(sp, 1), locs)
            nam = xal_t9c_raw_pat_drop_b(al_at(sp, 1), amaps)
            r = xal_t9c_raw_last(al_at(sp, 4))
            tagged = al_bool((not (xal_t9c_tvs_of(r, ntv, nloc, nam, ctx) is None)))
            return al_or(
                xal_t9c_mixed_join_p(r, ntv, nloc, nam, ctx),
                lambda: xal_t9c_mixed_match_p(tail(cls), stags, tvenv, locs, amaps, ctx, (has_tv if al_truthy(has_tv) else tagged), (has_conc if al_truthy(has_conc) else al_bool((not al_truthy(tagged)))))
            )

# True when a `cond` clause list includes a `t`, `else`, or `otherwise` catch-all arm.
# local
def xal_t9c_cond_has_def_p(cls: Any) -> bool:
    if (not pairp(cls)):
        return None
    else:
        c = head(cls)
        if (pairp(c) and
            symbolp(head(c)) and
            (al_eq(head(c), True) or al_eq(head(c), sym("else")) or al_eq(head(c), sym("otherwise")))):
            return True
        else:
            return xal_t9c_cond_has_def_p(tail(cls))

# True when a `case` clause list includes an `else` or `t` default arm with a body.
# local
def xal_t9c_case_has_def_p(cls: Any) -> bool:
    if (not pairp(cls)):
        return None
    else:
        c = head(cls)
        if (pairp(c) and
            pairp(tail(c)) and
            symbolp(head(c)) and
            (al_eq(head(c), sym("else")) or al_eq(head(c), True))):
            return True
        else:
            return xal_t9c_case_has_def_p(tail(cls))

# True when expanded parameter annotation `epty` is a function type or nullable function type.
# local
def xal_t9c_fn_slot_p(epty: Any) -> bool:
    return al_or(
        xat9_fn_type_p(epty),
        lambda: (
            (
                (xat9_fn_type_p(head(tail(epty))) if pairp(tail(epty)) else None)
                if al_eq(head(epty), sym("?"))
                else None
            )
            if pairp(epty)
            else None
        )
    )

# True when `arg` is a gradual join that the compiler accepts at `epty` (never a tail-lambda join at a fn slot).
# local
def xal_t9c_arg_mixed_ok_p(epty: Any, arg: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any]) -> bool:
    return (
        al_bool((not (al_truthy(xal_t9c_fn_slot_p(epty)) and al_truthy(xat9_tail_lambda_p(arg)))))
        if al_truthy(xal_t9c_mixed_join_p(arg, tvenv, locs, amaps, ctx))
        else None
    )

# True when `xat9-type` infers a definite, caller-TV-free type for `e` under `xenv`.
# local
def xal_t9c_gradual_p(e: Any, xenv: dict[str, Any], xctx: list[Any]) -> bool:
    return xat9_gradual_free_p(e, xenv, al_at(xctx, 1), al_at(xctx, 0))

# True when `arg` is a gradual-join form (`if`, `cond`, `case`, `or`, nested `if`, or wrapper) mixing a caller-TV
# branch with a non-nil concrete branch, so the compiler infers `any` at a plain callee parameter.
# local
def xal_t9c_mixed_join_p(arg: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any]) -> bool:
    if (not (pairp(arg) and
        al_truthy(xal_proper_list_p(arg)) and
        symbolp(head(arg)) and
        (not (head(arg) is None)))):
        return None
    else:
        hn = string_downcase(str(head(arg)))
        n = xal_proper_list_len(arg)
        if (al_equal(hn, "if") and al_num_eq(n, 4)):
            a = nth(2, arg)
            b = nth(3, arg)
            if ((a is None) or (b is None)):
                return al_bool((not (xal_t9c_tvs_of((a if al_truthy(a) else b), tvenv, locs, amaps, ctx) is None)))
            else:
                return xal_t9c_mixed_arms_p([a, b], tvenv, locs, amaps, ctx, None, None)
        elif al_equal(hn, "cond"):
            return (
                True
                if (not al_truthy(xal_t9c_cond_has_def_p(tail(arg))))
                else xal_t9c_mixed_arms_p(xal_t9c_cond_results(tail(arg), None), tvenv, locs, amaps, ctx, None, None)
            )
        elif (al_equal(hn, "case") and (n >= 2)):
            return (
                True
                if (not al_truthy(xal_t9c_case_has_def_p(tail(tail(arg)))))
                else xal_t9c_mixed_arms_p(xal_t9c_case_results(tail(tail(arg)), None), tvenv, locs, amaps, ctx, None, None)
            )
        elif (al_equal(hn, "match") and (n >= 2)):
            return xal_t9c_mixed_match_p(tail(tail(arg)), xal_t9c_tvs_of(head(tail(arg)), tvenv, locs, amaps, ctx), tvenv, locs, amaps, ctx, None, None)
        elif al_equal(hn, "or"):
            return xal_t9c_mixed_arms_p(tail(arg), tvenv, locs, amaps, ctx, None, None)
        elif ((al_equal(hn, "progn") or al_equal(hn, "with-arena")) and pairp(tail(arg))):
            return xal_t9c_mixed_join_p(xal_t9c_raw_last(tail(arg)), tvenv, locs, amaps, ctx)
        elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
            (n >= 3) and
            al_truthy(xal_proper_list_p(head(tail(arg))))):
            br = xal_t9c_tvs_binds(head(tail(arg)), al_equal(hn, "let*"), tvenv, tvenv, locs, locs, amaps, amaps, ctx)
            return xal_t9c_mixed_join_p(xal_t9c_raw_last(tail(tail(arg))), al_at(br, 0), al_at(br, 1), al_at(br, 2), ctx)
        else:
            return None

# Checks arguments of a plain def / struct / data / direct lambda call against concrete parameter annotations.
# local
def xal_t9c_raw_check_pargs(hn: str, ps: list[Any], args: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], ctx: list[Any]) -> tuple[bool, Any]:
    if ((not pairp(ps)) or (not pairp(args))):
        return cons(True, True)
    else:
        ann = xat9_expand_ann(tail(head(ps)), al_at(ctx, 9), {})
        if al_eq(ann, sym("__xat9_budget_err")):
            return cons(None, "Type alias expansion size limit exceeded")
        elif ((not (ann is None)) and
            (not al_truthy(xal_t9c_dynamic_ann_p(ann))) and
            (not (xal_t9c_tvs_of(head(args), tvenv, locs, amaps, ctx) is None)) and
            (not (al_truthy(xat9_slot_ok_p(ann, head(args), xenv, al_at(xctx, 0))) and
                (not (al_truthy(xal_t9c_fn_slot_p(ann)) and al_truthy(xat9_tail_lambda_p(head(args))))))) and
            (not al_truthy(xal_t9c_arg_mixed_ok_p(ann, head(args), tvenv, locs, amaps, ctx)))):
            return cons(
                None,
                ("Trait error: an argument to " + hn + " of a caller type variable does not have its declared type inside a constrained generic")
            )
        else:
            return xal_t9c_raw_check_pargs(hn, tail(ps), tail(args), tvenv, locs, amaps, xenv, xctx, ctx)

# Checks typed binders of `bind` / `mv-let` against their producer components, refusing concrete relabeling.
# local
def xal_t9c_raw_check_bind_ps(ps: Any, vs: Any, prod: Any, ptvs: list[str], tvmap: dict[str, Any], tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], ctx: list[Any]) -> tuple[bool, Any]:
    if (not pairp(ps)):
        return cons(True, True)
    else:
        p = head(ps)
        ann = xat9_expand_ann(xal_t9c_raw_param_ann(p), al_at(ctx, 9), al_at(xctx, 1))
        vexpr = (head(vs) if pairp(vs) else prod)
        itvs = (ptvs if (vs is None) else (xal_t9c_tvs_of(head(vs), tvenv, locs, amaps, ctx) if pairp(vs) else None))
        if al_eq(ann, sym("__xat9_budget_err")):
            return cons(None, "Type alias expansion size limit exceeded")
        elif ((not (ann is None)) and
            (not al_truthy(xal_t9c_dynamic_ann_p(ann))) and
            (not al_truthy(xal_t9c_str_subset_p(itvs, xal_t9c_ann_tvs(ann, tvmap, None)))) and
            (not (al_truthy(xat9_slot_ok_p(ann, vexpr, xenv, al_at(xctx, 0))) and
                (not (al_truthy(xal_t9c_fn_slot_p(ann)) and al_truthy(xat9_tail_lambda_p(vexpr))))))):
            return cons(
                None,
                "Trait error: typed bind declares another type than its value of a caller type variable inside a constrained generic"
            )
        else:
            return xal_t9c_raw_check_bind_ps(tail(ps), (tail(vs) if pairp(vs) else None), prod, ptvs, tvmap, tvenv, locs, amaps, xenv, xctx, ctx)

# Builds `(nil . ann)` parameter list from a lambda's parameter list for direct-call argument checking.
# local
def xal_t9c_lam_psig(ps: Any, acc: list[Any]) -> list[Any]:
    if (not pairp(ps)):
        return reverse(acc)
    else:
        return xal_t9c_lam_psig(tail(ps), cons(cons(None, xal_t9c_raw_param_ann(head(ps))), acc))

# Walks raw `let`/`let*`/`par-let` bindings checking initializers and typed relabeling against caller TVs.
# local
def xal_t9c_raw_check_binds(bs: Any, seq: bool, itv: dict[str, Any], ctv: dict[str, Any], iloc: dict[str, bool], cloc: dict[str, bool], iam: dict[str, bool], cam: dict[str, bool], ix: dict[str, Any], cx: dict[str, Any], xctx: list[Any], tvmap: dict[str, Any], ctx: list[Any]) -> tuple[bool, Any]:
    if (not pairp(bs)):
        return cons(True, [ctv, cloc, cam, cx])
    else:
        b = head(bs)
        ut = (ctv if al_truthy(seq) else itv)
        ul = (cloc if al_truthy(seq) else iloc)
        ua = (cam if al_truthy(seq) else iam)
        ux = (cx if al_truthy(seq) else ix)
        if (not (pairp(b) and al_truthy(xal_proper_list_p(b)) and al_num_eq(xal_proper_list_len(b), 2))):
            return xal_t9c_raw_check_binds(tail(bs), seq, itv, ctv, iloc, cloc, iam, cam, ix, cx, xctx, tvmap, ctx)
        else:
            ir = xal_t9c_raw_check_expr(nth(1, b), ut, ul, ua, ux, xctx, tvmap, ctx)
            if (head(ir) is None):
                return ir
            else:
                bv = head(b)
                ann = xat9_expand_ann(xal_t9c_raw_param_ann(bv), al_at(ctx, 9), al_at(xctx, 1))
                nm = xal_t9c_raw_binder_sym(bv)
                itvs = xal_t9c_tvs_of(nth(1, b), ut, ul, ua, ctx)
                is_am = al_or(
                    (xal_t9c_map_val_any_p(ann) if (not (ann is None)) else None),
                    lambda: (xal_t9c_any_map_p(nth(1, b), ul, ua) if (ann is None) else None)
                )
                if al_eq(ann, sym("__xat9_budget_err")):
                    return cons(None, "Type alias expansion size limit exceeded")
                elif ((not (ann is None)) and
                    (not al_truthy(xal_t9c_dynamic_ann_p(ann))) and
                    (not al_truthy(xal_t9c_str_subset_p(itvs, xal_t9c_ann_tvs(ann, tvmap, None)))) and
                    (not (al_truthy(xat9_slot_ok_p(ann, nth(1, b), ux, al_at(xctx, 0))) and
                        (not (al_truthy(xal_t9c_fn_slot_p(ann)) and al_truthy(xat9_tail_lambda_p(nth(1, b)))))))):
                    return cons(
                        None,
                        "Trait error: typed binding declares another type than its value of a caller type variable inside a constrained generic"
                    )
                else:
                    rty = xat9_type(nth(1, b), ux, al_at(xctx, 0))
                    if al_truthy(xat9_budget_err_msg(rty)):
                        return cons(None, xat9_budget_err_msg(rty))
                    else:
                        ntv = (ctv if (nm is None) else (map_del(ctv, string_downcase(str(nm))) if (itvs is None) else map_put(ctv, string_downcase(str(nm)), itvs)))
                        nloc = (cloc if (nm is None) else map_put(cloc, string_downcase(str(nm)), True))
                        nam = (cam if (nm is None) else (map_put(cam, string_downcase(str(nm)), True) if al_truthy(is_am) else map_del(cam, string_downcase(str(nm)))))
                        nx = xat9_let_bind_one(bv, rty, cx, al_at(xctx, 0), al_at(xctx, 1))
                        return xal_t9c_raw_check_binds(tail(bs), seq, itv, ntv, iloc, nloc, iam, nam, ix, nx, xctx, tvmap, ctx)

# Walks a list of raw expressions inside a constrained generic body.
# local
def xal_t9c_raw_check_items(es: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], tvmap: dict[str, Any], ctx: list[Any]) -> tuple[bool, Any]:
    if (not pairp(es)):
        return cons(True, True)
    else:
        r = xal_t9c_raw_check_expr(head(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        if (head(r) is None):
            return r
        else:
            return xal_t9c_raw_check_items(tail(es), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)

# Rejects any operand carrying a caller type variable at an operand-typed builtin unless gradual.
# local
def xal_t9c_raw_check_op_args(hn: str, args: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], ctx: list[Any]) -> tuple[bool, Any]:
    if (not pairp(args)):
        return cons(True, True)
    elif ((not (xal_t9c_tvs_of(head(args), tvenv, locs, amaps, ctx) is None)) and
        (not al_truthy(xal_t9c_gradual_p(head(args), xenv, xctx)))):
        return cons(
            None,
            ("Trait error: " + hn + " takes a value of a caller type variable inside a constrained generic")
        )
    else:
        return xal_t9c_raw_check_op_args(hn, tail(args), tvenv, locs, amaps, xenv, xctx, ctx)

# Walks raw `match` clauses tagging pattern variables with scrutinee caller TVs.
# local
def xal_t9c_raw_check_match(cls: Any, stags: list[str], sty: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], tvmap: dict[str, Any], ctx: list[Any]) -> tuple[bool, Any]:
    if (not pairp(cls)):
        return cons(True, True)
    else:
        sp = xal_split_match_clause(head(cls))
        if (al_at(sp, 0) is None):
            return xal_t9c_raw_check_match(tail(cls), stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        else:
            ntv = xal_t9c_raw_tag_pat(al_at(sp, 1), stags, tvenv)
            nloc = xal_t9c_raw_pat_locs(al_at(sp, 1), locs)
            nam = xal_t9c_raw_pat_drop_b(al_at(sp, 1), amaps)
            nx = xat9_pattern_types(al_at(sp, 1), sty, xenv, al_at(xctx, 0))
            gr = (
                xal_t9c_raw_check_expr(al_at(sp, 3), ntv, nloc, nam, nx, xctx, tvmap, ctx)
                if al_truthy(al_at(sp, 2))
                else cons(True, True)
            )
            if (head(gr) is None):
                return gr
            else:
                br = xal_t9c_raw_check_items(al_at(sp, 4), ntv, nloc, nam, nx, xctx, tvmap, ctx)
                if (head(br) is None):
                    return br
                else:
                    return xal_t9c_raw_check_match(tail(cls), stags, sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)

# Walks raw `case` clauses skipping datum key lists.
# local
def xal_t9c_raw_check_case(cls: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], tvmap: dict[str, Any], ctx: list[Any]) -> tuple[bool, Any]:
    if (not pairp(cls)):
        return cons(True, True)
    else:
        c = head(cls)
        if (not (pairp(c) and al_truthy(xal_proper_list_p(c)) and pairp(tail(c)))):
            return xal_t9c_raw_check_case(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        else:
            r = xal_t9c_raw_check_items(tail(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            if (head(r) is None):
                return r
            else:
                return xal_t9c_raw_check_case(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)

# Walks raw `cond` clauses checking all test and body forms while threading flow narrowing into `xenv`.
# local
def xal_t9c_raw_check_cond(cls: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], tvmap: dict[str, Any], ctx: list[Any]) -> tuple[bool, Any]:
    if (not pairp(cls)):
        return cons(True, True)
    else:
        c = head(cls)
        if (not (pairp(c) and al_truthy(xal_proper_list_p(c)))):
            return xal_t9c_raw_check_cond(tail(cls), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        else:
            tr = xal_t9c_raw_check_expr(head(c), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            if (head(tr) is None):
                return tr
            else:
                br = xal_t9c_raw_check_items(tail(c), tvenv, locs, amaps, xat9_narrow(head(c), True, xenv, al_at(xctx, 0)), xctx, tvmap, ctx)
                if (head(br) is None):
                    return br
                else:
                    return xal_t9c_raw_check_cond(tail(cls), tvenv, locs, amaps, xat9_narrow(head(c), None, xenv, al_at(xctx, 0)), xctx, tvmap, ctx)

# Builds `(nil . ann)` parameter list for a constrained generic, keeping only concrete (non-callee-TV) annotations.
# local
def xal_t9c_gen_conc_psig(ps: Any, tvset: dict[str, Any], acc: list[Any]) -> list[Any]:
    if (not pairp(ps)):
        return reverse(acc)
    else:
        ann = xal_t9c_raw_param_ann(head(ps))
        keep = (
            ann
            if ((not (ann is None)) and (not al_truthy(xal_t9c_ty_mentions_tv_p(ann, tvset))))
            else None
        )
        return xal_t9c_gen_conc_psig(tail(ps), tvset, cons(cons(None, keep), acc))

# Checks a non-symbol-headed call, validating direct `((lambda ps ...) args...)` parameter types.
# local
def xal_t9c_raw_check_non_sym(e: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], tvmap: dict[str, Any], ctx: list[Any]) -> tuple[bool, Any]:
    hd = head(e)
    is_lam = (
        (
            (
                (xal_proper_list_p(head(tail(hd))) if al_eq(head(hd), sym("lambda")) else None)
                if (xal_proper_list_len(hd) >= 3)
                else None
            )
            if al_truthy(xal_proper_list_p(hd))
            else None
        )
        if pairp(hd)
        else None
    )
    lr = (
        xal_t9c_raw_check_pargs("lambda", xal_t9c_lam_psig(head(tail(hd)), None), tail(e), tvenv, locs, amaps, xenv, xctx, ctx)
        if al_truthy(is_lam)
        else cons(True, True)
    )
    if (head(lr) is None):
        return lr
    else:
        return xal_t9c_raw_check_items(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)

# Pre-substitution caller-TV flow check over one raw expression inside a constrained generic body.
# local
def xal_t9c_raw_check_expr(e: Any, tvenv: dict[str, Any], locs: dict[str, bool], amaps: dict[str, bool], xenv: dict[str, Any], xctx: list[Any], tvmap: dict[str, Any], ctx: list[Any]) -> tuple[bool, Any]:
    if (not pairp(e)):
        return cons(True, True)
    elif (not al_truthy(xal_proper_list_p(e))):
        return cons(True, True)
    elif (not symbolp(head(e))):
        return xal_t9c_raw_check_non_sym(e, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
    else:
        hn = string_downcase(str(head(e)))
        if (al_equal(hn, "quote") or al_equal(hn, "quasiquote") or al_equal(hn, "__xa_vec_lit")):
            return cons(True, True)
        elif (al_equal(hn, "if") and (xal_proper_list_len(e) >= 3)):
            cr = xal_t9c_raw_check_expr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            if (head(cr) is None):
                return cr
            else:
                tr = xal_t9c_raw_check_expr(nth(2, e), tvenv, locs, amaps, xat9_narrow(head(tail(e)), True, xenv, al_at(xctx, 0)), xctx, tvmap, ctx)
                if ((head(tr) is None) or (xal_proper_list_len(e) < 4)):
                    return tr
                else:
                    return xal_t9c_raw_check_expr(nth(3, e), tvenv, locs, amaps, xat9_narrow(head(tail(e)), None, xenv, al_at(xctx, 0)), xctx, tvmap, ctx)
        elif ((al_equal(hn, "when") or al_equal(hn, "unless")) and (xal_proper_list_len(e) >= 2)):
            cr = xal_t9c_raw_check_expr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            if (head(cr) is None):
                return cr
            else:
                return xal_t9c_raw_check_items(tail(tail(e)), tvenv, locs, amaps, xat9_narrow(head(tail(e)), al_equal(hn, "when"), xenv, al_at(xctx, 0)), xctx, tvmap, ctx)
        elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
            (xal_proper_list_len(e) >= 3) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            br = xal_t9c_raw_check_binds(head(tail(e)), al_equal(hn, "let*"), tvenv, tvenv, locs, locs, amaps, amaps, xenv, xenv, xctx, tvmap, ctx)
            if (head(br) is None):
                return br
            else:
                return xal_t9c_raw_check_items(tail(tail(e)), al_at(tail(br), 0), al_at(tail(br), 1), al_at(tail(br), 2), al_at(tail(br), 3), xctx, tvmap, ctx)
        elif ((al_equal(hn, "bind") or al_equal(hn, "mv-let")) and
            (xal_proper_list_len(e) >= 4) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            ps = head(tail(e))
            prod = nth(2, e)
            vs = (
                tail(prod)
                if (pairp(prod) and al_truthy(xal_proper_list_p(prod)) and al_eq(head(prod), sym("values")))
                else None
            )
            ptvs = xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx)
            base = xal_t9c_raw_drop_ps(ps, tvenv)
            ntv = (
                xal_t9c_tvs_bind_all(ps, ptvs, base)
                if (vs is None)
                else xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx)
            )
            nloc = xal_t9c_raw_add_locs(ps, locs)
            nam = xal_t9c_raw_drop_ps_b(ps, amaps)
            vts = xat9_values_types(prod, xenv, al_at(xctx, 0))
            pr = (
                cons(None, xat9_budget_err_msg(vts))
                if al_truthy(xat9_budget_err_msg(vts))
                else xal_t9c_raw_check_expr(prod, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            )
            if (head(pr) is None):
                return pr
            else:
                cr = xal_t9c_raw_check_bind_ps(ps, vs, prod, ptvs, tvmap, tvenv, locs, amaps, xenv, xctx, ctx)
                if (head(cr) is None):
                    return cr
                else:
                    return xal_t9c_raw_check_items(tail(tail(tail(e))), ntv, nloc, nam, xat9_bind_types(ps, vts, xenv, al_at(xctx, 0), al_at(xctx, 1)), xctx, tvmap, ctx)
        elif (al_equal(hn, "lambda") and
            (xal_proper_list_len(e) >= 3) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            rest = tail(tail(e))
            b = (
                tail(tail(rest))
                if (pairp(rest) and al_eq(head(rest), sym("->")) and pairp(tail(rest)))
                else rest
            )
            return xal_t9c_raw_check_items(b, xal_t9c_raw_drop_ps(head(tail(e)), tvenv), xal_t9c_raw_add_locs(head(tail(e)), locs), xal_t9c_raw_drop_ps_b(head(tail(e)), amaps), xat9_bind_types(head(tail(e)), None, xenv, al_at(xctx, 0), al_at(xctx, 1)), xctx, tvmap, ctx)
        elif (al_equal(hn, "match") and (xal_proper_list_len(e) >= 2)):
            sr = xal_t9c_raw_check_expr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            if (head(sr) is None):
                return sr
            else:
                sty = xat9_type(head(tail(e)), xenv, al_at(xctx, 0))
                if al_truthy(xat9_budget_err_msg(sty)):
                    return cons(None, xat9_budget_err_msg(sty))
                else:
                    return xal_t9c_raw_check_match(tail(tail(e)), xal_t9c_tvs_of(head(tail(e)), tvenv, locs, amaps, ctx), sty, tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        elif (al_equal(hn, "case") and (xal_proper_list_len(e) >= 2)):
            sr = xal_t9c_raw_check_expr(head(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
            if (head(sr) is None):
                return sr
            else:
                return xal_t9c_raw_check_case(tail(tail(e)), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        elif al_equal(hn, "cond"):
            return xal_t9c_raw_check_cond(tail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)
        else:
            pr = (cons(True, True) if (hn in locs) else (xal_t9c_raw_check_pargs(hn, (al_at(ctx, 8)).get(hn), tail(e), tvenv, locs, amaps, xenv, xctx, ctx) if (hn in al_at(ctx, 8)) else ((
                lambda g:
                    xal_t9c_raw_check_pargs(hn, xal_t9c_gen_conc_psig(al_at(g, 4), xal_t9c_tvset(al_at(g, 2), {}), None), tail(e), tvenv, locs, amaps, xenv, xctx, ctx)
            )((al_at(ctx, 3)).get(hn)) if (hn in al_at(ctx, 3)) else (xal_t9c_raw_check_op_args(hn, tail(e), tvenv, locs, amaps, xenv, xctx, ctx) if al_truthy(xal_t9c_operand_op_p(hn)) else cons(True, True)))))
            if (head(pr) is None):
                return pr
            else:
                return xal_t9c_raw_check_items(tail(e), tvenv, locs, amaps, xenv, xctx, tvmap, ctx)

# Classifies a TV-mentioning return type as `'bare`, `'opt`, `'list`, `'vec`, or nil if concrete arms are permitted.
# local
def xal_t9c_ret_tv_kind(raw_ret: Any, tvmap: dict[str, Any]) -> Any:
    if (symbolp(raw_ret) and (not (raw_ret is None)) and (string_downcase(str(raw_ret)) in tvmap)):
        return sym("bare")
    elif (not (pairp(raw_ret) and
        al_truthy(xal_proper_list_p(raw_ret)) and
        symbolp(head(raw_ret)) and
        (not (head(raw_ret) is None)))):
        return None
    else:
        h = string_downcase(str(head(raw_ret)))
        n = xal_proper_list_len(raw_ret)
        if (al_num_eq(n, 2) and al_equal(h, "?")):
            if (not (xal_t9c_ret_tv_kind(nth(1, raw_ret), tvmap) is None)):
                return sym("opt")
            else:
                return None
        elif (al_num_eq(n, 2) and al_equal(h, "list")):
            if (not (xal_t9c_ret_tv_kind(nth(1, raw_ret), tvmap) is None)):
                return sym("list")
            else:
                return None
        elif ((al_num_eq(n, 2) or al_num_eq(n, 3)) and (al_equal(h, "vec") or al_equal(h, "pvec"))):
            if (not (xal_t9c_ret_tv_kind(nth(1, raw_ret), tvmap) is None)):
                return sym("vec")
            else:
                return None
        elif (al_num_eq(n, 3) and al_equal(h, "pair")):
            if ((not (xal_t9c_ret_tv_kind(nth(1, raw_ret), tvmap) is None)) or
                (not (xal_t9c_ret_tv_kind(nth(2, raw_ret), tvmap) is None))):
                return sym("bare")
            else:
                return None
        elif (al_num_eq(n, 2) and pairp(nth(1, raw_ret))):
            return xal_t9c_ret_tv_kind(head(raw_ret), tvmap)
        else:
            return None

# True for builtins that always return a concrete scalar type (i64/bool/str), never `any` or a caller TV.
# local
def xal_t9c_conc_builtin_p(hn: str) -> bool:
    return al_or(
        xal_t9c_poly_scalar_p(hn),
        lambda: al_or(
            xal_t9c_operand_op_p(hn),
            lambda: (al_equal(hn, "/") or (al_equal(hn, "mod") or (al_equal(hn, "=") or al_equal(hn, "char-code"))))
        )
    )

# True when expression `e` (with no caller TVs) definitely has a concrete non-`any` static type.
# local
def xal_t9c_expr_concrete_p(e: Any, tvenv: dict[str, Any], cenv: dict[str, bool], locs: dict[str, bool], amaps: dict[str, bool], ctx: list[Any]) -> bool:
    if (e is None):
        return None
    elif (numberp(e) or stringp(e) or al_eq(e, True)):
        return True
    elif symbolp(e):
        return al_map_get_or(cenv, string_downcase(str(e)), None)
    elif (not (pairp(e) and al_truthy(xal_proper_list_p(e)) and symbolp(head(e)) and (not (head(e) is None)))):
        return None
    else:
        hn = string_downcase(str(head(e)))
        if (al_equal(hn, "quote") or al_equal(hn, "quasiquote") or al_equal(hn, "__xa_vec_lit")):
            return True
        elif (al_equal(hn, "list") or al_equal(hn, "vec")):
            return pairp(tail(e))
        elif (al_equal(hn, "cons") or
            al_equal(hn, "tuple") or
            al_equal(hn, "map") or
            al_equal(hn, "make-map")):
            return True
        elif ((al_equal(hn, "car") or al_equal(hn, "cdr") or al_equal(hn, "at") or al_equal(hn, "vec-ref")) and
            pairp(tail(e))):
            return xal_t9c_expr_concrete_p(head(tail(e)), tvenv, cenv, locs, amaps, ctx)
        elif (al_equal(hn, "nth") and pairp(tail(e)) and pairp(tail(tail(e)))):
            return xal_t9c_expr_concrete_p(nth(2, e), tvenv, cenv, locs, amaps, ctx)
        elif ((al_equal(hn, "progn") or al_equal(hn, "with-arena")) and pairp(tail(e))):
            return xal_t9c_expr_concrete_p(xal_t9c_raw_last(tail(e)), tvenv, cenv, locs, amaps, ctx)
        elif (hn in locs):
            return None
        elif al_truthy(xal_t9c_conc_builtin_p(hn)):
            return True
        elif (hn in al_at(ctx, 0)):
            trec = (al_at(ctx, 1)).get((al_at(ctx, 0)).get(hn))
            tm = xal_t9c_find_method(al_at(trec, 2), hn)
            tvs = map_put({}, string_downcase(str(al_at(trec, 1))), True)
            return (
                al_bool((not (tm is None))) and
                (
                    al_bool((not al_truthy(xal_t9c_dynamic_ann_p(al_at(tm, 2))))) and
                    al_bool((not al_truthy(xal_t9c_ty_mentions_tv_p(al_at(tm, 2), tvs))))
                )
            )
        elif (hn in al_at(ctx, 3)):
            g = (al_at(ctx, 3)).get(hn)
            sig = al_at(g, 5)
            rt = (head(tail(sig)) if (pairp(sig) and al_eq(head(sig), sym("->")) and pairp(tail(sig))) else None)
            tvset = xal_t9c_tvset(al_at(g, 2), {})
            return (
                al_bool((not (rt is None))) and
                (
                    al_bool((not al_truthy(xal_t9c_dynamic_ann_p(rt)))) and
                    al_bool((not al_truthy(xal_t9c_ty_mentions_tv_p(rt, tvset))))
                )
            )
        elif (hn in al_at(ctx, 4)):
            return al_bool((not ((al_at(ctx, 4)).get(hn) is None)))
        else:
            return None

# Threads `tvenv`, `cenv`, `locs`, and `amaps` through `let`/`let*`/`par-let` bindings for return-position checks.
# local
def xal_t9c_ret_binds(bs: Any, seq: bool, itv: dict[str, Any], ctv: dict[str, Any], ic: dict[str, bool], cc: dict[str, bool], iloc: dict[str, bool], cloc: dict[str, bool], iam: dict[str, bool], cam: dict[str, bool], tvmap: dict[str, Any], ctx: list[Any]) -> list[Any]:
    if (not pairp(bs)):
        return [ctv, cc, cloc, cam]
    else:
        b = head(bs)
        ut = (ctv if al_truthy(seq) else itv)
        uc = (cc if al_truthy(seq) else ic)
        ul = (cloc if al_truthy(seq) else iloc)
        ua = (cam if al_truthy(seq) else iam)
        if (not (pairp(b) and al_truthy(xal_proper_list_p(b)) and al_num_eq(xal_proper_list_len(b), 2))):
            return xal_t9c_ret_binds(tail(bs), seq, itv, ctv, ic, cc, iloc, cloc, iam, cam, tvmap, ctx)
        else:
            bv = head(b)
            nm = xal_t9c_raw_binder_sym(bv)
            ann = xat9_expand_ann(xal_t9c_raw_param_ann(bv), al_at(ctx, 9), xat9_vars(map_keys(tvmap), {}))
            itvs = xal_t9c_tvs_of(nth(1, b), ut, ul, ua, ctx)
            iconc = (
                (
                    al_bool((not al_truthy(xal_t9c_dynamic_ann_p(ann)))) and
                    al_bool((xal_t9c_ann_tvs(ann, tvmap, None) is None))
                )
                if ((not (ann is None)) and (not al_eq(ann, sym("any"))))
                else (xal_t9c_expr_concrete_p(nth(1, b), ut, uc, ul, ua, ctx) if (itvs is None) else None)
            )
            is_am = al_or(
                (xal_t9c_map_val_any_p(ann) if (not (ann is None)) else None),
                lambda: (xal_t9c_any_map_p(nth(1, b), ul, ua) if (ann is None) else None)
            )
            ntv = (ctv if (nm is None) else (map_del(ctv, string_downcase(str(nm))) if (itvs is None) else map_put(ctv, string_downcase(str(nm)), itvs)))
            nc = (cc if (nm is None) else (map_put(cc, string_downcase(str(nm)), True) if al_truthy(iconc) else map_del(cc, string_downcase(str(nm)))))
            nloc = (cloc if (nm is None) else map_put(cloc, string_downcase(str(nm)), True))
            nam = (cam if (nm is None) else (map_put(cam, string_downcase(str(nm)), True) if al_truthy(is_am) else map_del(cam, string_downcase(str(nm)))))
            return xal_t9c_ret_binds(tail(bs), seq, itv, ntv, ic, nc, iloc, nloc, iam, nam, tvmap, ctx)

# Checks every expression in `es` at a TV-typed return position.
# local
def xal_t9c_check_ret_list(es: Any, rkind: Any, tvenv: dict[str, Any], cenv: dict[str, bool], locs: dict[str, bool], amaps: dict[str, bool], tvmap: dict[str, Any], ctx: list[Any], gname: str) -> tuple[bool, Any]:
    if (not pairp(es)):
        return cons(True, True)
    else:
        r = xal_t9c_check_ret_tv(head(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        if (head(r) is None):
            return r
        else:
            return xal_t9c_check_ret_list(tail(es), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)

# Checks every `match` clause body result at a TV-typed return position.
# local
def xal_t9c_check_ret_match(cls: Any, stags: list[str], rkind: Any, tvenv: dict[str, Any], cenv: dict[str, bool], locs: dict[str, bool], amaps: dict[str, bool], tvmap: dict[str, Any], ctx: list[Any], gname: str) -> tuple[bool, Any]:
    if (not pairp(cls)):
        return cons(True, True)
    else:
        sp = xal_split_match_clause(head(cls))
        if ((al_at(sp, 0) is None) or al_eq(al_at(sp, 1), sym("__xt18a_end"))):
            return xal_t9c_check_ret_match(tail(cls), stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        else:
            ntv = xal_t9c_raw_tag_pat(al_at(sp, 1), stags, tvenv)
            nc = xal_t9c_raw_pat_drop_b(al_at(sp, 1), cenv)
            nloc = xal_t9c_raw_pat_locs(al_at(sp, 1), locs)
            nam = xal_t9c_raw_pat_drop_b(al_at(sp, 1), amaps)
            r = xal_t9c_check_ret_tv(xal_t9c_raw_last(al_at(sp, 4)), rkind, ntv, nc, nloc, nam, tvmap, ctx, gname)
            if (head(r) is None):
                return r
            else:
                return xal_t9c_check_ret_match(tail(cls), stags, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)

# Walks every result position of `e` when a constrained generic declares a TV-typed return (`rkind`),
# rejecting concrete values (and `nil` at non-nullable returns) that cannot inhabit the caller type variable.
# local
def xal_t9c_check_ret_tv(e: Any, rkind: Any, tvenv: dict[str, Any], cenv: dict[str, bool], locs: dict[str, bool], amaps: dict[str, bool], tvmap: dict[str, Any], ctx: list[Any], gname: str) -> tuple[bool, Any]:
    err = cons(
        None,
        ("Trait error: concrete return value of generic " + gname + " does not match its declared type variable return type")
    )
    if (e is None):
        if (al_eq(rkind, sym("opt")) or al_eq(rkind, sym("list"))):
            return cons(True, True)
        else:
            return err
    elif (not (pairp(e) and al_truthy(xal_proper_list_p(e)) and symbolp(head(e)) and (not (head(e) is None)))):
        etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx)
        if ((etvs is None) and al_truthy(xal_t9c_expr_concrete_p(e, tvenv, cenv, locs, amaps, ctx))):
            return err
        else:
            return cons(True, True)
    else:
        hn = string_downcase(str(head(e)))
        n = xal_proper_list_len(e)
        if (al_equal(hn, "list") and al_num_eq(n, 1)):
            if al_eq(rkind, sym("list")):
                return cons(True, True)
            else:
                return err
        elif (al_equal(hn, "vec") and al_num_eq(n, 1)):
            if al_eq(rkind, sym("vec")):
                return cons(True, True)
            else:
                return err
        elif ((al_equal(hn, "progn") or al_equal(hn, "with-arena")) and pairp(tail(e))):
            return xal_t9c_check_ret_tv(xal_t9c_raw_last(tail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        elif (al_equal(hn, "if") and al_num_eq(n, 4)):
            return xal_t9c_check_ret_list([nth(2, e), nth(3, e)], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        elif (al_equal(hn, "if") and al_num_eq(n, 3)):
            return xal_t9c_check_ret_list([nth(2, e), None], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        elif ((al_equal(hn, "when") or al_equal(hn, "unless")) and pairp(tail(e))):
            return xal_t9c_check_ret_list([xal_t9c_raw_last(tail(e)), None], rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        elif al_equal(hn, "cond"):
            return xal_t9c_check_ret_list(xal_t9c_cond_results(tail(e), None), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        elif (al_equal(hn, "case") and (n >= 2)):
            return xal_t9c_check_ret_list(xal_t9c_case_results(tail(tail(e)), None), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        elif (al_equal(hn, "match") and (n >= 2)):
            return xal_t9c_check_ret_match(tail(tail(e)), xal_t9c_tvs_of(head(tail(e)), tvenv, locs, amaps, ctx), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        elif al_equal(hn, "or"):
            if (tail(e) is None):
                return xal_t9c_check_ret_tv(None, rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
            elif (tail(tail(e)) is None):
                return xal_t9c_check_ret_tv(head(tail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
            else:
                etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx)
                if ((etvs is None) and
                    al_truthy(xal_t9c_expr_concrete_p(xal_t9c_raw_last(tail(e)), tvenv, cenv, locs, amaps, ctx))):
                    return err
                else:
                    return cons(True, True)
        elif (al_equal(hn, "and") and pairp(tail(e))):
            return xal_t9c_check_ret_list(([xal_t9c_raw_last(tail(e)), None] if (n > 2) else tail(e)), rkind, tvenv, cenv, locs, amaps, tvmap, ctx, gname)
        elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
            (n >= 3) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            br = xal_t9c_ret_binds(head(tail(e)), al_equal(hn, "let*"), tvenv, tvenv, cenv, cenv, locs, locs, amaps, amaps, tvmap, ctx)
            return xal_t9c_check_ret_tv(xal_t9c_raw_last(tail(tail(e))), rkind, al_at(br, 0), al_at(br, 1), al_at(br, 2), al_at(br, 3), tvmap, ctx, gname)
        elif ((al_equal(hn, "bind") or al_equal(hn, "mv-let")) and
            (n >= 4) and
            al_truthy(xal_proper_list_p(head(tail(e))))):
            ps = head(tail(e))
            prod = nth(2, e)
            vs = (
                tail(prod)
                if (pairp(prod) and al_truthy(xal_proper_list_p(prod)) and al_eq(head(prod), sym("values")))
                else None
            )
            base = xal_t9c_raw_drop_ps(ps, tvenv)
            ntv = (
                xal_t9c_tvs_bind_all(ps, xal_t9c_tvs_of(prod, tvenv, locs, amaps, ctx), base)
                if (vs is None)
                else xal_t9c_tvs_bind_vals(ps, vs, tvenv, base, locs, amaps, ctx)
            )
            return xal_t9c_check_ret_tv(xal_t9c_raw_last(tail(tail(tail(e)))), rkind, ntv, xal_t9c_raw_drop_ps_b(ps, cenv), xal_t9c_raw_add_locs(ps, locs), xal_t9c_raw_drop_ps_b(ps, amaps), tvmap, ctx, gname)
        else:
            etvs = xal_t9c_tvs_of(e, tvenv, locs, amaps, ctx)
            if ((etvs is None) and al_truthy(xal_t9c_expr_concrete_p(e, tvenv, cenv, locs, amaps, ctx))):
                return err
            else:
                return cons(True, True)

# Skips leading contract clauses (`requires`/`ensures`/`decreases`) to locate body expression forms.
# local
def xal_t9c_raw_body_exprs(es: Any) -> Any:
    if (not pairp(es)):
        return None
    elif al_truthy((
        lambda h:
            (al_equal(h, "requires") or (al_equal(h, "ensures") or al_equal(h, "decreases")))
    )(xal_t9c_head(head(es)))):
        return xal_t9c_raw_body_exprs(tail(es))
    else:
        return es

# Pre-substitution caller-TV flow and return-type audit of one constrained generic body: refuses caller-TV flows
# through control/binder forms, typed relabels, direct lambdas, and concrete returns at TV-typed return positions.
# local
def xal_t9c_check_generic_raw(g: list[Any], tvmap: dict[str, Any], cctx: list[Any]) -> tuple[bool, Any]:
    tvenv = xal_t9c_raw_param_tvenv(al_at(g, 4), tvmap, {})
    cenv = xal_t9c_raw_param_cenv(al_at(g, 4), tvmap, {})
    locs = xal_t9c_raw_add_locs(al_at(g, 4), {})
    amaps = xal_t9c_raw_param_amaps(al_at(g, 4), {})
    sig = al_at(g, 5)
    has_ret = (pairp(sig) and (al_eq(head(sig), sym("->")) and pairp(tail(sig))))
    raw_ret = (head(tail(sig)) if al_truthy(has_ret) else None)
    bexprs = xal_t9c_raw_body_exprs(al_at(g, 6))
    blast = xal_t9c_raw_last(bexprs)
    gname = string_downcase(str(al_at(g, 1)))
    vars = xat9_vars(al_at(g, 2), {})
    esigs = map_put(al_at(cctx, 9), sym("__xat9_vars"), vars)
    xctx = [esigs, vars]
    xenv = xat9_bind_types(al_at(g, 4), None, {}, esigs, vars)
    shape_error = xat9_audit(gname, vars, al_at(g, 4), bexprs, raw_ret, al_at(cctx, 9))
    br = (
        cons(None, shape_error)
        if al_truthy(shape_error)
        else xal_t9c_raw_check_items(bexprs, tvenv, locs, amaps, xenv, xctx, tvmap, cctx)
    )
    if (head(br) is None):
        return br
    else:
        exp_ret = (xat9_expand_ann(raw_ret, al_at(cctx, 9), vars) if al_truthy(has_ret) else None)
        ret_tvs = (xal_t9c_ann_tvs(exp_ret, tvmap, None) if al_truthy(has_ret) else None)
        btvs = (None if (blast is None) else xal_t9c_tvs_of(blast, tvenv, locs, amaps, cctx))
        rkind = (
            xal_t9c_ret_tv_kind(exp_ret, tvmap)
            if (al_truthy(has_ret) and
                (not (ret_tvs is None)) and
                (not al_truthy(xal_t9c_dynamic_ann_p(exp_ret))))
            else None
        )
        if al_eq(exp_ret, sym("__xat9_budget_err")):
            return cons(None, "Type alias expansion size limit exceeded")
        elif (al_truthy(has_ret) and
            (not al_truthy(xal_t9c_dynamic_ann_p(exp_ret))) and
            (not (blast is None)) and
            (not al_truthy(xal_t9c_str_subset_p(btvs, ret_tvs))) and
            (not (al_truthy(xat9_slot_ok_p(exp_ret, blast, xenv, al_at(xctx, 0))) and
                (not (al_truthy(xal_t9c_fn_slot_p(exp_ret)) and al_truthy(xat9_tail_lambda_p(blast))))))):
            return cons(
                None,
                ("Trait error: return value of generic " + gname + " of a caller type variable does not match its declared return type")
            )
        elif ((not (rkind is None)) and pairp(bexprs)):
            return xal_t9c_check_ret_tv(blast, rkind, tvenv, cenv, locs, amaps, tvmap, cctx, gname)
        else:
            return cons(True, True)

# Round 53/55/57 T9C negative extraction parity cases (kept in shard so `xal-st-t9c-extract-negs` stays under cap).
# local
def xal_st_t9c_r55_negs() -> list[str]:
    s = xal_st_t9c_r16_sink()
    return [
        (s + "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (fx= (car (list x)) 0) t)) (def top () -> i64 (bad 5))"),
        (s + "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (< (car (list x)) 1) t)) (def top () -> i64 (bad 5))"),
        (s + "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (cat (car (list x)) \"a\") \"a\")) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (cmp (h (car (list x))) 0)) (def top () -> i64 (bad 5))"),
        (s + "(struct Box (v i64)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (Box-v (make-Box (car (list x)))) 0)) (def top () -> i64 (bad 5))"),
        (s + "(struct Box (v i64)) (def (bad (b Sh)) ((x b) (bx Box)) -> i64 (cmp (Box-v (Box-with-v bx (car (list x)))) 0)) (def top ((bx Box)) -> i64 (bad 5 bx))"),
        (s + "(trait (Ord2 a) (cmp2 ((x a) (k i64)) -> i64)) (impl (Ord2 i64) (def cmp2 ((x i64) (k i64)) -> i64 k)) (def (bad (b Sh)) ((x b)) -> i64 (cmp2 1 x)) (def top () -> i64 (bad 5))"),
        (s + "(def (gk (a Ord)) ((x a) (k i64)) -> i64 (cmp x x)) (def (bad (b Sh)) ((x b)) -> i64 (gk 1 x)) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> i64 x) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c x 0)) (def top () -> i64 (bad 5 t))"),
        (s + "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (cond (c x) (t 0))) (def top () -> i64 (bad 5 t))"),
        (s + "(def (bad (b Sh)) ((x b) (k i64)) -> i64 (case k (1 x) (else 0))) (def top () -> i64 (bad 5 1))"),
        (s + "(def (bad (b Sh)) ((x b)) -> i64 (and t x)) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> i64 (or nil x)) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c (progn x) 0)) (def top () -> i64 (bad 5 t))"),
        (s + "(def (bad (b Sh)) ((x b)) -> i64 ((lambda ((v i64)) v) x)) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> i64 (bind ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> i64 (mv-let ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (or nil x))) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (bind (u) (values x) (h u))) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (data (Opt a) (Som (v a)) (Non)) (def (bad (b Sh)) ((x b)) -> i64 (match (Som x) ((Som y) (h y)) (Non 0))) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (at (vec x) 0))) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (nth 0 (list x)))) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (cdr (cons 1 x)))) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> b 0) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> b (progn 0)) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> b (fx+ 0 0)) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> (list b) (list 0)) (def top () -> i64 (len (bad 5)))"),
        (s + "(def (bad (b Sh)) ((x b) (c bool)) -> b (if c x 0)) (def top () -> i64 (bad 5 t))"),
        (s + "(module mm (export h) (def h ((v i64)) -> i64 v)) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/h x) 0)) (def top () -> i64 (bad 5))"),
        (s + "(module mm (export Pt make-Pt Pt-x) (struct Pt (x i64))) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/make-Pt x) 0)) (def top () -> i64 (bad 5))"),
        (s + "(trait (Ord3 a) (cmp3 ((x a) (k (list any))) -> i64)) (impl (Ord3 i64) (def cmp3 ((x i64) (k (list any))) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp3 1 (list x))) (def top () -> i64 (bad 5))"),
        (s + "(def hf ((f (fn () i64))) -> i64 0) (def (bad (b Sh)) ((x b) (c bool)) -> i64 (hf (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5 t))"),
        (s + "(def (bad (b Sh)) ((x b) (c bool)) -> (fn () b) (lambda () (if c x 0))) (def top () -> i64 (progn (bad 5 t) 0))"),
        (s + "(def (bad (b Sh)) ((x b) (k i64)) -> b (case k (1 x))) (def top () -> i64 (bad 5 1))"),
        (s + "(def (bad (b Sh)) ((x b)) -> i64 (progn (list-head-or x 0) 0)) (def top () -> i64 (bad 5))"),
        (s + "(type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a))) (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a))) (def (bad (b Sh)) ((x b) (y (D5 i64))) -> i64 0) (def top () -> i64 0)"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u any) x)) (h u))) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u (? any)) x)) (h u))) (def top () -> i64 (bad 5))"),
        (s + "(type AnyT any) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u AnyT) x)) (h u))) (def top () -> i64 (bad 5))"),
        (s + "(def (bad (b Sh)) ((x b)) -> b (let (((u any) 0)) u)) (def top () -> i64 (bad 5))"),
        (s + "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (list (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
        (s + "(def hvf ((fs (vec (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hvf (vec (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
        (s + "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (reverse (list (lambda () x) (lambda () 0))))) (def top () -> i64 (bad 5))"),
        (s + "(def (dup a) ((v a)) -> (pair a a) (cons v v)) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup 1)))))))))))))))) (def top () -> i64 0)"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list x) (get m \"k\")))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ys list)) -> i64 (hli (append (list x) ys))) (def top ((ys list)) -> i64 (bad 5 ys))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list 0) (get m \"k\") (list x)))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ws (list any))) -> i64 (hli (append (list x) ws))) (def top ((ws (list any))) -> i64 (bad 5 ws))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> i64 (hli (list x (vec-ref tp 0)))) (def top ((tp (tuple i64 str))) -> i64 (bad 5 tp))"),
        (s + "(def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> (list i64) (list x (vec-ref tp 0))) (def top ((tp (tuple i64 str))) -> i64 (len (bad 5 tp)))"),
        (s + "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple (fn () i64) str))) -> i64 (hlf (list (lambda () x) (vec-ref tp 0)))) (def top ((tp (tuple (fn () i64) str))) -> i64 (bad 5 tp))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (pl (pair i64 (list i64)))) -> i64 (hli (list x (nth 1 pl)))) (def top ((pl (pair i64 (list i64)))) -> i64 (bad 5 pl))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (list x) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)))) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 0 0)))) (def top () -> i64 (bad 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp -2 \"s\")))) (def top () -> i64 (bad 5))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (cons ((lambda (z) z) x) (list 0)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str i64))) -> i64 (hm (put m \"k\" ((lambda (z) z) x)))) (def top ((m (map str i64))) -> i64 (bad 5 m))"),
        (s + "(def (bad (b Sh)) ((x b)) -> (list i64) (append (list 0) (list ((lambda (z) z) x)))) (def top () -> i64 (len (bad 5)))"),
        (s + "(def hv ((v (vec i64))) -> i64 0) (def (bad (b Sh)) ((x b) (v (vec i64))) -> i64 (hv (vec-set v 0 ((lambda (z) z) x)))) (def top ((v (vec i64))) -> i64 (bad 5 v))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (put m \"k\" x))) (hm m))) (def top () -> i64 (bad 5))"),
        (s + "(def (pk a) ((m (map str a)) (v a)) -> (map str a) (put m \"k\" v)) (def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hvf ((fs (vec (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((v (vec (fn (b) i64))) (vec (lambda ((q b)) 0)))) (hvf (vec-set v 0 d)))) (def top () -> i64 (bad 5 0))"),
        (s + "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((m (map str (fn (b) i64))) (put (map) \"a\" (lambda ((q b)) 0)))) (hmf (put m \"k\" d)))) (def top () -> i64 (bad 5 0))"),
        (s + "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 d)))) (def top () -> i64 (bad 5 0))"),
        (s + "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 (lambda (q) q))))) (def top () -> i64 (bad 5))"),
        (s + "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((y (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        (s + "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let (((y i64) (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        (s + "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((x (car xs))) (if (functionp x) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        (s + "(impl (Sh bool) (def shw ((x bool)) -> i64 (if x 1 0))) (def (g (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (g t) 1 0))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((m2 (put m \"k\" x))) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((f (lambda () (put m \"k\" x)))) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (hm m) (put m \"k\" x) 0)) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if t (put m \"k\" x) m))) (hm m))) (def top () -> i64 (bad 5))"),
        (s + "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        (s + "(def (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        (s + "(def- (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        (s + "(defun-local (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        (s + "(data (D a) (functionp (v a)) (Nn)) (def (g (b Sh)) ((x b) (n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (g 5 3))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m (map)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (or m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (cond ((null x) m) (t m)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (let (((mb (map str b)) (vec-ref vv 0))) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (ll (list m))) (progn (pk (car ll) x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (progn (pk (vec-get-or vv 0 m) x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (struct (Bx a) (v a)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (bx (make-Bx m))) (progn (pk (Bx-v bx) x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (data (Op a) (Sm (v a)) (Nn)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (o (Sm m))) (progn (match o ((Sm mm) (pk mm x)) (Nn 0)) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (if (null x) (map) (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (or nil (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (hm m) (put m \"k\" x)) 0))) (def top () -> i64 (bad 5))")
    ]

# Round 53/55/57/63/65/67 T9C positive extraction parity controls: gradual joins, map get, narrowing, T12 refinements.
# local
def xal_st_t9c_r55_poss() -> list[str]:
    s = xal_st_t9c_r16_sink()
    return [
        (s + "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (good (b Sh)) ((xs (list b))) -> i64 (cmp (null xs) nil)) (def top ((w (list i64))) -> i64 (good w))"),
        (s + "(def (gk (a Ord)) ((x a) (k (list any))) -> i64 (cmp x x)) (def (good (b Sh)) ((x b)) -> i64 (gk 1 (list x))) (def top () -> i64 (good 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (get (put (map) \"k\" x) \"k\"))) (def top () -> i64 (good 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (h (cond (c x) (t 0)))) (def top () -> i64 (good 5 t))"),
        (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (or x 0))) (def top () -> i64 (good 5))"),
        (s + "(def ap ((f (fn () any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ap (lambda () x))) (def top () -> i64 (good 5))"),
        (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let ((f (if c (lambda () x) (lambda () 0)))) (hf f))) (def top () -> i64 (good 5 t))"),
        (s + "(def (good (b Sh)) ((x b) (c bool)) -> b (let (((u (or b str)) (if c x \"s\"))) (if (stringp u) x u))) (def top () -> i64 (good 5 t))"),
        (s + "(def (good (b Sh)) ((x b) (a any)) -> b (if a x a)) (def top () -> i64 (good 5 1))"),
        (s + "(def (good (b Sh)) ((m (map str b))) -> i64 (get m \"k\")) (def top ((m (map str i64))) -> i64 (good m))"),
        (s + "(type Pz (i64 b (> b 0))) (def h ((v Pz)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h 1)) (def top () -> i64 (good 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let (((u any) (if c x 0))) (h u))) (def top () -> i64 (good 5 t))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str (list i64)))) -> i64 (hli (append (get m \"k\") (list x)))) (def top ((m (map str (list i64)))) -> i64 (good 5 m))"),
        (s + "(trait (Ap a) (apf ((x a) (f (fn () i64))) -> i64)) (impl (Ap i64) (def apf ((x i64) (f (fn () i64))) -> i64 0)) (def (good (b Sh) (c2 Ap)) ((x b) (y c2) (c bool)) -> i64 (apf y (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (good 5 1 t))"),
        (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> any x))) (def top () -> i64 (good 5))"),
        (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (car (list (lambda () x) (lambda () 0))))) (def top () -> i64 (good 5))"),
        (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (cadr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (nth 1 (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (at (vec (lambda () 0) (lambda () x)) 1))) (def top () -> i64 (good 5))"),
        (s + "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hlf (cdr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x (mod 5 2)))) (def top () -> i64 (good 5))"),
        (s + "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x 9223372036854775807))) (def top () -> i64 (good 5))"),
        (s + "(def hm ((m (map str any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hm (put (put (map) \"k\" x) \"j\" 0))) (def top () -> i64 (good 5))"),
        (s + "(def hf ((f (fn () (list i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> (list any) (list x)))) (def top () -> i64 (good 5))"),
        (s + "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str any))) -> i64 (hf (car (append (list (lambda () x)) (get m \"k\"))))) (def top ((m (map str any))) -> i64 (good 5 m))"),
        (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 1 0)))) (def top () -> i64 (good 5))"),
        (s + "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
        (s + "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
        (s + "(struct (Box a) (v a)) (def (good (b Sh)) ((x b)) -> (Box any) (make-Box x)) (def top () -> i64 (progn (good 5) 0))"),
        (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (car (cdr (list x 0))))) (def top () -> i64 (good 5))"),
        (s + "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (vec-ref (vec-set (vec x 0) 1 0) 0))) (def top () -> i64 (good 5))"),
        (s + "(def hlf ((fs (list (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let (((l (list (fn (b) i64))) (list (lambda ((q b)) 0)))) (hlf (append (list d) l)))) (def top () -> i64 (good 5 0))"),
        (s + "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let* ((m (map)) (m2 (put m \"b\" d)) (m3 (put m2 \"a\" (lambda ((q b)) 0)))) (hmf m3))) (def top () -> i64 (good 5 0))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (put m \"k\" x) (hm m))) (def top () -> i64 (good 5))"),
        (s + "(impl (Sh str) (def shw ((x str)) -> i64 2)) (def (good (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (good \"a\") 1 0))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (list (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
        (s + "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (idm a) ((m (map str a))) -> (map str a) m) (def (good (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (idm m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (good 5))"),
        (s + "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (if (functionp n) 1 0)) (def top () -> i64 (h 3))")
    ]

