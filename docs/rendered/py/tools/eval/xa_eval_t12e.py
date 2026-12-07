# [Alien pure view (python) | 64 fns, 0 structs | 0 effectful]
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

# Capability names a definite effect clause may carry (`!dyn` admits every effect, so it is never definite).
def xae_t12e_cap_name_p(s) -> bool:
    return (
        stringp(s) and
        (
            al_equal(s, "!io") or
            (
                al_equal(s, "!fs-ro") or
                (
                    al_equal(s, "!fs-rw") or
                    (
                        al_equal(s, "!fs") or
                        (
                            al_equal(s, "!net") or
                            (
                                al_equal(s, "!exec") or
                                (
                                    al_equal(s, "!actors") or
                                    (al_equal(s, "!jit") or (al_equal(s, "!try") or al_equal(s, "!ffi")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when every element of a proper list is a capability name.
def xae_t12e_all_caps_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif al_truthy(xae_t12e_cap_name_p(xae_t12s_nm(head(xs)))):
        return xae_t12e_all_caps_p(tail(xs))
    else:
        return None

# Lowercase capability names of a capability list.
def xae_t12e_cap_names(xs, acc):
    if (not pairp(xs)):
        return xae_t12s_uniq(reverse(acc), None)
    else:
        return xae_t12e_cap_names(tail(xs), cons(xae_t12s_nm(head(xs)), acc))

# Definite effect set of an effect clause or effect type argument: `!pure` is the empty set (nil), a capability
# or a non-empty capability list is its names; an effect variable, `!dyn`, `()` or anything else is `unk`.
def xae_t12e_eff_of(x):
    nm = xae_t12s_nm(x)
    if al_equal(nm, "!pure"):
        return None
    elif al_truthy(xae_t12e_cap_name_p(nm)):
        return [nm]
    elif (pairp(x) and al_truthy(xae_proper_list_p(x)) and al_truthy(xae_t12e_all_caps_p(x))):
        return xae_t12e_cap_names(x, None)
    else:
        return sym("unk")

# Union of two effect name lists.
def xae_t12e_union(a, b):
    return xae_t12s_uniq(append(a, b), None)

# Compiler-style display of an effect set: `()` when empty, the single name, or a parenthesized list.
def xae_t12e_eff_disp(effs) -> str:
    if (effs is None):
        return "()"
    elif (tail(effs) is None):
        return head(effs)
    else:
        return ("(" + xae_t12e_join(effs, "") + ")")

# Space-separated join of effect names.
def xae_t12e_join(xs, acc: str) -> str:
    if (not pairp(xs)):
        return acc
    else:
        return xae_t12e_join(tail(xs), (head(xs) if al_equal(acc, "") else (acc + " " + head(xs))))

# Key under which the audit stores its struct table in its private copy of the declaration map.
def xae_t12e_skey():
    return sym("__xa_t12s_structs")

# Struct table entry #(params fields) of a lowercase struct name, or nil (params are lowercase strings, `!e` kept).
def xae_t12e_struct(nm, smap):
    tbl = smap.get(xae_t12e_skey())
    if (tbl is None):
        return None
    else:
        return tbl.get(nm)

# Field type expressions of a struct form's field list, or `bad` when a field is not a plain `(name T ...)` spec.
def xae_t12e_field_tys(fs, acc):
    if (fs is None):
        return reverse(acc)
    elif (pairp(fs) and
        pairp(head(fs)) and
        al_truthy(xae_t12s_nm(head(head(fs)))) and
        pairp(tail(head(fs))) and
        al_truthy(xae_proper_list_p(head(fs)))):
        return xae_t12e_field_tys(tail(fs), cons(head(tail(head(fs))), acc))
    else:
        return sym("bad")

# Lowercase names of a struct header's parameters.
def xae_t12e_hdr_params(ps, acc):
    if (not pairp(ps)):
        return reverse(acc)
    else:
        return xae_t12e_hdr_params(tail(ps), cons(xae_t12s_nm(head(ps)), acc))

# Records one `struct` / `defstruct` form in the struct table; a malformed one, or a name declared twice, is
# recorded as `bad` so no check relies on it.
def xae_t12e_add_struct(f, acc):
    hdr = head(tail(f))
    nm = (xae_t12s_nm(head(hdr)) if pairp(hdr) else xae_t12s_nm(hdr))
    ps = (xae_t12e_hdr_params(tail(hdr), None) if pairp(hdr) else None)
    fs = xae_t12e_field_tys(tail(tail(f)), None)
    if (nm is None):
        return acc
    elif ((nm in acc) or al_eq(fs, sym("bad")) or (not al_truthy(xae_proper_list_p(f)))):
        return map_put(acc, nm, sym("bad"))
    else:
        return map_put(acc, nm, [ps, fs])

# Collects every top-level struct declaration (inside `progn`, `module` and `__xa_mod_top` wrappers).
def xae_t12e_collect_structs(forms, acc):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        hn = xae_t12s_hd(f)
        if ((al_equal(hn, "progn") or al_equal(hn, "module")) and al_truthy(xae_proper_list_p(f))):
            return xae_t12e_collect_structs(tail(forms), xae_t12e_collect_structs(tail(f), acc))
        elif (al_equal(hn, "__xa_mod_top") and (xae_proper_list_len_loop(f, 0) >= 3)):
            return xae_t12e_collect_structs(tail(forms), xae_t12e_collect_structs([nth(2, f)], acc))
        elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and pairp(tail(f))):
            return xae_t12e_collect_structs(tail(forms), xae_t12e_add_struct(f, acc))
        else:
            return xae_t12e_collect_structs(tail(forms), acc)

# The one effect parameter of a struct whose header declares exactly that (`(struct (Router !e) ...)`), or nil.
def xae_t12e_sole_eff_param(st):
    if (vecp(st) and
        pairp(al_at(st, 0)) and
        (tail(al_at(st, 0)) is None) and
        stringp(head(al_at(st, 0))) and
        (al_len(head(al_at(st, 0))) > 1) and
        al_num_eq(al_at(head(al_at(st, 0)), 0), 33)):
        return head(al_at(st, 0))
    else:
        return None

# Static type of an annotation the T12 table does not cover: `(S E)` on a struct whose only parameter is an effect
# parameter, with a definite effect argument, is `#(nom s effs)`; a `fn` type with a definite effect clause is
# `#(fnref effs)`; anything else is unknown.
def xae_t12e_app_sty(et, hd: str, smap, tpset):
    n = xae_proper_list_len_loop(tail(et), 0)
    if (hd in tpset):
        return None
    elif ((al_equal(hd, "fn") or al_equal(hd, "function")) and al_num_eq(n, 3)):
        ef = xae_t12e_eff_of(nth(3, et))
        if al_eq(ef, sym("unk")):
            return None
        else:
            return [sym("fnref"), ef]
    elif (al_num_eq(n, 1) and (not (xae_t12e_sole_eff_param(xae_t12e_struct(hd, smap)) is None))):
        ef = xae_t12e_eff_of(head(tail(et)))
        if al_eq(ef, sym("unk")):
            return None
        else:
            return [sym("nom"), hd, ef]
    else:
        return None

# Display of a nominal effect type, `(router !io)`.
def xae_t12e_nom_disp(s) -> str:
    return ("(" + al_at(s, 1) + " " + xae_t12e_eff_disp(al_at(s, 2)) + ")")

# Lower bound on the effects a reference to top-level function `nm` carries (nil when none is known).
def xae_t12e_fn_effs(nm: str, cx):
    return al_map_get_or(xae_t12s_cx_effmap(cx), nm, None)

# Static type of a free symbol naming a top-level function with a known non-empty effect, or nil.
def xae_t12e_sym_sty(nm: str, cx):
    ef = xae_t12e_fn_effs(nm, cx)
    if (ef is None):
        return None
    else:
        return [sym("fnref"), ef]

# Static type of a `lambda` literal whose body definitely performs an effect, or nil.
def xae_t12e_lambda_sty(args, env, cx):
    if (not pairp(args)):
        return None
    else:
        ef = xae_t12e_scan(xae_t12e_push_all(xae_t12s_body(tail(args)), xae_t12s_bind_params(head(args), env, cx), None), cx, None)
        if (ef is None):
            return None
        else:
            return [sym("fnref"), ef]

# Effects one constructor argument lends the struct's effect parameter `ep` through field type `fty`: a `fn`
# field whose effect clause is `ep` takes the argument's function effects, a `(S2 ep)` field its nominal effects.
def xae_t12e_field_effs(fty, ep: str, s):
    if (not (pairp(fty) and al_truthy(xae_proper_list_p(fty)))):
        return None
    elif ((al_equal(xae_t12s_hd(fty), "fn") or al_equal(xae_t12s_hd(fty), "function")) and
        al_num_eq(xae_proper_list_len_loop(fty, 0), 4) and
        al_equal(xae_t12s_nm(nth(3, fty)), ep) and
        al_eq(xae_t12s_tag(s), sym("fnref"))):
        return al_at(s, 1)
    elif (al_num_eq(xae_proper_list_len_loop(fty, 0), 2) and
        al_equal(xae_t12s_nm(head(tail(fty))), ep) and
        al_eq(xae_t12s_tag(s), sym("nom")) and
        al_equal(xae_t12s_hd(fty), al_at(s, 1))):
        return al_at(s, 2)
    else:
        return None

# Union of the effects every constructor argument lends the effect parameter, a lower bound on the instance's.
def xae_t12e_ctor_effs(ftys, args, ep: str, env, cx, acc):
    if ((not pairp(ftys)) or (not pairp(args))):
        return acc
    else:
        return xae_t12e_ctor_effs(tail(ftys), tail(args), ep, env, cx, xae_t12e_union(acc, xae_t12e_field_effs(head(ftys), ep, xae_t12s_sty(head(args), env, cx))))

# Static type of `(make-S a ...)` for a struct whose only parameter is an effect parameter: `#(nom s effs)` with
# the effects its arguments lend that parameter (a lower bound), or nil for any other call.
def xae_t12e_ctor_sty(hn: str, args, env, cx):
    if (not ((al_len(hn) > 5) and al_equal(al_sub(hn, 0, 5), "make-"))):
        return None
    else:
        sn = al_sub(hn, 5, al_len(hn))
        st = xae_t12e_struct(sn, xae_t12s_cx_smap(cx))
        ep = xae_t12e_sole_eff_param(st)
        if ((ep is None) or
            (al_map_get_or(xae_t12s_cx_counts(cx), hn, 0) > 0) or
            (not al_num_eq(xae_proper_list_len_loop(args, 0), xae_proper_list_len_loop(al_at(st, 1), 0)))):
            return None
        else:
            return [sym("nom"), sn, xae_t12e_ctor_effs(al_at(st, 1), args, ep, env, cx, None)]

# Nominal element type shared by every element of a container literal, effects unioned, or nil when an element
# is not a nominal effect type of the same struct.
def xae_t12e_noms_join(xs, env, cx, acc):
    if (not pairp(xs)):
        return acc
    else:
        s = xae_t12s_sty(head(xs), env, cx)
        if (not al_eq(xae_t12s_tag(s), sym("nom"))):
            return None
        elif (acc is None):
            return xae_t12e_noms_join(tail(xs), env, cx, s)
        elif al_equal(al_at(s, 1), al_at(acc, 1)):
            return xae_t12e_noms_join(tail(xs), env, cx, [sym("nom"), al_at(s, 1), xae_t12e_union(al_at(acc, 2), al_at(s, 2))])
        else:
            return None

# Static type of a `(vec e ...)` / `(list e ...)` literal of nominal effect values: `#(vlit nom n)` or `#(llit nom)`
# (flow checks only: `car` of a heterogeneous list keeps its first element's type, never this join).
def xae_t12e_lit_sty(hn: str, args, env, cx):
    j = (xae_t12e_noms_join(args, env, cx, None) if pairp(args) else None)
    if (j is None):
        return None
    elif al_equal(hn, "vec"):
        return [sym("vlit"), j, xae_proper_list_len_loop(args, 0)]
    else:
        return [sym("llit"), j]

# Effects every call of a builtin performs, from the capability table the runtime check uses (`xae-bi-cap-name`,
# mirroring the compiler's `xa-op-required-cap`): `!io`, `!fs-rw`, ... or the parts of a composite such as `io+fs-ro`.
def xae_t12e_bi_effs(hn: str):
    cn = xae_bi_cap_name(hn)
    if (cn is None):
        return None
    else:
        return xae_t12e_cap_parts(cn, 0, 0, None)

# Splits a capability name on `+` into `!`-prefixed effect names.
def xae_t12e_cap_parts(cn: str, start: int, i: int, acc):
    if (i >= al_len(cn)):
        return reverse(cons(("!" + al_sub(cn, start, i)), acc))
    elif al_num_eq(al_at(cn, i), 43):
        return xae_t12e_cap_parts(cn, al_wrap((i + 1)), al_wrap((i + 1)), cons(("!" + al_sub(cn, start, i)), acc))
    else:
        return xae_t12e_cap_parts(cn, start, al_wrap((i + 1)), acc)

# Pushes every expression of a body onto the effect-scan worklist under scope `env`.
def xae_t12e_push_all(xs, env, rem):
    if (not pairp(xs)):
        return rem
    else:
        return xae_t12e_push_all(tail(xs), env, cons(cons(head(xs), env), rem))

# Scope with every symbol of a binder list or pattern bound as an unknown local (over-shadowing only hides calls).
def xae_t12e_shadow(x, env):
    return xae_t12s_bind_all_syms([x], env)

# Scope with the name of every `let` binding bound as an unknown local.
def xae_t12e_shadow_bnds(bnds, env):
    if (not pairp(bnds)):
        return env
    else:
        nm = xae_t12s_bnd_name(head(bnds))
        return xae_t12e_shadow_bnds(tail(bnds), (env if (nm is None) else map_put(env, nm, None)))

# Pushes every `let` binding initializer onto the effect-scan worklist under scope `env`.
def xae_t12e_push_inits(bnds, env, rem):
    if (not pairp(bnds)):
        return rem
    else:
        return xae_t12e_push_inits(tail(bnds), env, (
            cons(cons(head(tail(head(bnds))), env), rem)
            if (pairp(head(bnds)) and pairp(tail(head(bnds))))
            else rem
        ))

# Pushes the bodies of `case` clauses (never their unevaluated keys) onto the effect-scan worklist.
def xae_t12e_push_arms(cls, env, rem):
    if (not pairp(cls)):
        return rem
    else:
        return xae_t12e_push_arms(tail(cls), env, (xae_t12e_push_all(tail(head(cls)), env, rem) if pairp(head(cls)) else rem))

# Effects the head call of one form performs itself: an unshadowed effectful builtin, a top-level function with a
# known effect, or `funcall` / `apply` of a local whose declared `fn` type carries one.
def xae_t12e_head_effs(hn: str, args, env, cx):
    if (hn in env):
        return None
    elif al_truthy(xae_t12s_bi_p(hn, env, cx)):
        if ((al_equal(hn, "funcall") or al_equal(hn, "apply")) and pairp(args) and symbolp(head(args))):
            s = xae_t12s_sty(head(args), env, cx)
            if al_eq(xae_t12s_tag(s), sym("fnref")):
                return al_at(s, 1)
            else:
                return None
        else:
            return xae_t12e_bi_effs(hn)
    else:
        return xae_t12e_fn_effs(hn, cx)

# Worklist scan collecting a lower bound on the effects evaluating the queued `(expr . scope)` items performs.
# Bodies of `lambda`s an expression merely creates are latent and skipped, except a `lambda` applied directly by
# `funcall`; quoted data, `case` keys, nested definitions and pattern-binding forms are skipped too.
def xae_t12e_scan(stk, cx, acc):
    if (not pairp(stk)):
        return acc
    else:
        e = head(head(stk))
        env = tail(head(stk))
        rem = tail(stk)
        hn = xae_t12s_hd(e)
        if (not pairp(e)):
            return xae_t12e_scan(rem, cx, acc)
        elif (hn is None):
            return xae_t12e_scan(xae_t12e_push_all(e, env, rem), cx, acc)
        elif (hn in env):
            return xae_t12e_scan(xae_t12e_push_all(tail(e), env, rem), cx, acc)
        elif (al_truthy(xae_t12s_opaque_p(hn)) or
            al_truthy(xae_t12s_def_head_p(hn)) or
            al_equal(hn, "lambda") or
            al_equal(hn, "match") or
            al_equal(hn, "recv-match")):
            return xae_t12e_scan(rem, cx, acc)
        elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and pairp(tail(e))):
            env2 = xae_t12e_shadow_bnds(head(tail(e)), env)
            return xae_t12e_scan(xae_t12e_push_inits(head(tail(e)), (env2 if al_equal(hn, "let*") else env), xae_t12e_push_all(tail(tail(e)), env2, rem)), cx, acc)
        elif ((al_equal(hn, "bind") or al_equal(hn, "mv-let")) and pairp(tail(e)) and pairp(tail(tail(e)))):
            return xae_t12e_scan(cons(
                cons(nth(2, e), env),
                xae_t12e_push_all(tail(tail(tail(e))), xae_t12e_shadow(head(tail(e)), env), rem)
            ), cx, acc)
        elif (al_equal(hn, "let") or
            al_equal(hn, "let*") or
            al_equal(hn, "par-let") or
            al_equal(hn, "bind") or
            al_equal(hn, "mv-let")):
            return xae_t12e_scan(rem, cx, acc)
        elif al_equal(hn, "case"):
            return xae_t12e_scan((
                cons(cons(head(tail(e)), env), xae_t12e_push_arms(tail(tail(e)), env, rem))
                if pairp(tail(e))
                else rem
            ), cx, acc)
        elif (al_equal(hn, "funcall") and
            al_truthy(xae_t12s_bi_p(hn, env, cx)) and
            pairp(tail(e)) and
            al_equal(xae_t12s_hd(head(tail(e))), "lambda") and
            pairp(tail(head(tail(e))))):
            return xae_t12e_scan(xae_t12e_push_all(xae_t12s_body(tail(tail(head(tail(e))))), xae_t12s_bind_params(head(tail(head(tail(e)))), env, cx), xae_t12e_push_all(tail(tail(e)), env, rem)), cx, acc)
        else:
            return xae_t12e_scan(xae_t12e_push_all(tail(e), env, rem), cx, xae_t12e_union(acc, xae_t12e_head_effs(hn, tail(e), env, cx)))

# Top-level definitions in program order (inside `progn`, `module` and `__xa_mod_top` wrappers).
def xae_t12e_top_defs(forms, acc):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        hn = xae_t12s_hd(f)
        if ((al_equal(hn, "progn") or al_equal(hn, "module")) and al_truthy(xae_proper_list_p(f))):
            return xae_t12e_top_defs(tail(forms), xae_t12e_top_defs(tail(f), acc))
        elif (al_equal(hn, "__xa_mod_top") and (xae_proper_list_len_loop(f, 0) >= 3)):
            return xae_t12e_top_defs(tail(forms), xae_t12e_top_defs([nth(2, f)], acc))
        elif (al_truthy(xae_t12s_def_head_p(hn)) and (not (xae_t12s_def_name(f) is None))):
            return xae_t12e_top_defs(tail(forms), cons(f, acc))
        else:
            return xae_t12e_top_defs(tail(forms), acc)

# Effects one top-level definition's body definitely performs, under the current effect table; nil for a name
# defined more than once or a header with effect parameters (its effect depends on the call).
def xae_t12e_def_effs(f, cx):
    hinfo = xae_parse_fn_hdr(head(tail(f)))
    nm = xae_t12s_def_name(f)
    if ((al_map_get_or(xae_t12s_cx_counts(cx), nm, 0) > 1) or (not (al_at(hinfo, 3) is None))):
        return None
    else:
        cx2 = [
            str(al_at(hinfo, 0)),
            al_at(hinfo, 2),
            xae_t12s_cx_sigs(cx),
            xae_t12s_cx_smap(cx),
            xae_t12s_cx_counts(cx),
            xae_t12s_cx_effmap(cx)
        ]
        return xae_t12e_scan(xae_t12e_push_all(xae_t12s_body(tail(tail(tail(f)))), xae_t12s_bind_params(nth(2, f), {}, cx2), None), cx2, None)

# One round over the top-level definitions: returns (values effmap changed).
def xae_t12e_effs_round(defs, cx, effmap, changed: bool):
    if (not pairp(defs)):
        return (effmap, changed)
    else:
        cx1 = [None, {}, xae_t12s_cx_sigs(cx), xae_t12s_cx_smap(cx), xae_t12s_cx_counts(cx), effmap]
        nm = xae_t12s_def_name(head(defs))
        old = al_map_get_or(effmap, nm, None)
        new = xae_t12e_union(old, xae_t12e_def_effs(head(defs), cx1))
        if al_num_eq(xae_proper_list_len_loop(new, 0), xae_proper_list_len_loop(old, 0)):
            return xae_t12e_effs_round(tail(defs), cx, effmap, changed)
        else:
            return xae_t12e_effs_round(tail(defs), cx, map_put(effmap, nm, new), True)

# Least fixpoint of the per-definition effect lower bounds across the call graph (bounded rounds; stopping early
# only leaves effects out, which never refuses a program).
def xae_t12e_effmap(defs, cx, effmap, rounds: int):
    if (rounds <= 0):
        return effmap
    else:
        m2, changed = xae_t12e_effs_round(defs, cx, effmap, None)
        if al_truthy(changed):
            return xae_t12e_effmap(defs, cx, m2, al_wrap((rounds - 1)))
        else:
            return m2

# True when an annotation makes a definite POSITIVE effect claim that the compiler's `xa-gtyp-eff-claim-p` also
# sees: a definite effect argument of a declared struct, a `fn` type with a definite effect clause (or a claiming
# result), a builtin container, nullable or handle wrapping one, or a declared struct whose fields claim one.
def xae_t12e_claim_p(te, tps, cx, depth: int) -> bool:
    et = xae_t12s_resolve(te, xae_t12s_cx_smap(cx), tps, 32)
    if ((depth <= 0) or (et is None)):
        return None
    elif symbolp(et):
        if (xae_t12s_nm(et) in tps):
            return None
        else:
            return xae_t12e_struct_claim_p(xae_t12s_nm(et), cx, depth)
    elif (not (pairp(et) and al_truthy(xae_proper_list_p(et)) and al_truthy(xae_t12s_nm(head(et))))):
        return None
    elif (xae_t12s_hd(et) in tps):
        return None
    else:
        return xae_t12e_claim_app_p(et, xae_t12s_hd(et), tps, cx, depth)

# `xae-t12e-claim-p` for a type constructor application.
def xae_t12e_claim_app_p(et, hd: str, tps, cx, depth: int) -> bool:
    n = xae_proper_list_len_loop(tail(et), 0)
    if (al_equal(hd, "fn") or al_equal(hd, "function")):
        if al_num_eq(n, 3):
            return (
                True
                if (not al_eq(xae_t12e_eff_of(nth(3, et)), sym("unk")))
                else xae_t12e_claim_p(nth(2, et), tps, cx, al_wrap((depth - 1)))
            )
        elif al_num_eq(n, 2):
            return xae_t12e_claim_p(nth(2, et), tps, cx, al_wrap((depth - 1)))
        else:
            return None
    elif (al_equal(hd, "vec") or
        al_equal(hd, "list") or
        al_equal(hd, "pvec") or
        al_equal(hd, "?") or
        al_equal(hd, "pid")):
        return (xae_t12e_claim_p(head(tail(et)), tps, cx, al_wrap((depth - 1))) if (n >= 1) else None)
    elif al_equal(hd, "map"):
        return (xae_t12e_claim_p(nth(2, et), tps, cx, al_wrap((depth - 1))) if al_num_eq(n, 2) else None)
    elif vecp(xae_t12e_struct(hd, xae_t12s_cx_smap(cx))):
        return al_or(
            xae_t12e_pos_eff_arg_p(hd, tail(et), 0, xae_t12s_cx_smap(cx)),
            lambda: xae_t12e_struct_claim_p(hd, cx, depth)
        )
    else:
        return None

# True when some definite effect argument (`!pure`, a capability or a capability list) of `(S a0 a1 ...)` sits at a
# parameter of struct `S` that occurs in a positive position of its fields: an effect parameter used only where the
# holder supplies values (a callback's parameter) makes no positive claim, as in the compiler's variance rule.
def xae_t12e_pos_eff_arg_p(sn: str, args, idx: int, smap) -> bool:
    if (not pairp(args)):
        return None
    elif ((symbolp(head(args)) or pairp(head(args))) and
        (not al_eq(xae_t12e_eff_of(head(args)), sym("unk"))) and
        al_truthy(head(xae_t12e_param_pol(sn, idx, smap, 6)))):
        return True
    else:
        return xae_t12e_pos_eff_arg_p(sn, tail(args), al_wrap((idx + 1)), smap)

# Polarity of parameter `idx` of declared struct `sn` across its field types, as `(positive-p . negative-p)`: a field
# reads positively, a function type's parameters flip, its result and effect keep the polarity, builtin containers
# keep it, a nested declared struct applies its own parameter's polarity, and any other type constructor is not
# looked into (no occurrence). Depth-bounded; an unknown struct or index is `(nil . nil)`.
def xae_t12e_param_pol(sn: str, idx: int, smap, depth: int):
    st = xae_t12e_struct(sn, smap)
    if ((depth <= 0) or (not vecp(st)) or (idx >= xae_proper_list_len_loop(al_at(st, 0), 0))):
        return cons(None, None)
    else:
        return xae_t12e_occ(xae_t12e_push_pol(al_at(st, 1), True, None), nth(idx, al_at(st, 0)), smap, depth, cons(None, None))

# Pushes each type of a list onto the polarity worklist with polarity `pol`.
def xae_t12e_push_pol(xs, pol: bool, rem):
    if (not pairp(xs)):
        return rem
    else:
        return xae_t12e_push_pol(tail(xs), pol, cons(cons(head(xs), pol), rem))

# Pushes the arguments of a nested declared struct application, each with the polarity its parameter has there.
def xae_t12e_push_nested(sn: str, args, idx: int, pol: bool, smap, depth: int, rem):
    if (not pairp(args)):
        return rem
    else:
        pp = xae_t12e_param_pol(sn, idx, smap, al_wrap((depth - 1)))
        r1 = (cons(cons(head(args), pol), rem) if al_truthy(head(pp)) else rem)
        r2 = (cons(cons(head(args), al_bool((not al_truthy(pol)))), r1) if al_truthy(tail(pp)) else r1)
        return xae_t12e_push_nested(sn, tail(args), al_wrap((idx + 1)), pol, smap, depth, r2)

# Worklist of `(type . positive-p)` items accumulating whether parameter `target` occurs positively / negatively.
def xae_t12e_occ(stk, target, smap, depth: int, acc):
    if (not pairp(stk)):
        return acc
    else:
        ty = head(head(stk))
        pol = tail(head(stk))
        rem = tail(stk)
        hd = xae_t12s_hd(ty)
        if symbolp(ty):
            return xae_t12e_occ(rem, target, smap, depth, (
                (cons(True, tail(acc)) if al_truthy(pol) else cons(head(acc), True))
                if al_equal(xae_t12s_nm(ty), target)
                else acc
            ))
        elif (not (pairp(ty) and al_truthy(xae_proper_list_p(ty)))):
            return xae_t12e_occ(rem, target, smap, depth, acc)
        elif (hd is None):
            return xae_t12e_occ(xae_t12e_push_pol(ty, pol, rem), target, smap, depth, acc)
        elif (al_equal(hd, "fn") or al_equal(hd, "function")):
            return xae_t12e_occ(xae_t12e_push_pol((tail(tail(ty)) if pairp(tail(ty)) else None), pol, xae_t12e_push_pol((head(tail(ty)) if pairp(tail(ty)) else None), al_bool((not al_truthy(pol))), rem)), target, smap, depth, acc)
        elif (al_equal(hd, "vec") or
            al_equal(hd, "list") or
            al_equal(hd, "pvec") or
            al_equal(hd, "?") or
            al_equal(hd, "map") or
            al_equal(hd, "or")):
            return xae_t12e_occ(xae_t12e_push_pol(tail(ty), pol, rem), target, smap, depth, acc)
        elif vecp(xae_t12e_struct(hd, smap)):
            return xae_t12e_occ(xae_t12e_push_nested(hd, tail(ty), 0, pol, smap, depth, rem), target, smap, depth, acc)
        else:
            return xae_t12e_occ(rem, target, smap, depth, acc)

# True when a declared struct's own field types make a definite positive claim (its own parameters claim nothing).
def xae_t12e_struct_claim_p(nm, cx, depth: int) -> bool:
    st = (None if (nm is None) else xae_t12e_struct(nm, xae_t12s_cx_smap(cx)))
    return (
        xae_t12e_fields_claim_p(al_at(st, 1), xae_t12e_tpset(al_at(st, 0), {}), cx, al_wrap((depth - 1)))
        if vecp(st)
        else None
    )

# Set of a struct header's parameter names.
def xae_t12e_tpset(ps, acc):
    if (not pairp(ps)):
        return acc
    else:
        return xae_t12e_tpset(tail(ps), (acc if (head(ps) is None) else map_put(acc, head(ps), True)))

# True when some field type makes a definite positive claim.
def xae_t12e_fields_claim_p(ftys, tps, cx, depth: int) -> bool:
    if (not pairp(ftys)):
        return None
    elif al_truthy(xae_t12e_claim_p(head(ftys), tps, cx, depth)):
        return True
    else:
        return xae_t12e_fields_claim_p(tail(ftys), tps, cx, depth)

# True when nominal source `s` (`#(nom n effs)`) with a non-empty effect lower bound meets a target that resolves
# to the same struct applied to `!pure`.
def xae_t12e_nom_pure_bad_p(te, tps, s, cx) -> bool:
    et = xae_t12s_resolve(te, xae_t12s_cx_smap(cx), tps, 32)
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        head(xae_t12e_param_pol(al_at(s, 1), 0, xae_t12s_cx_smap(cx), 6))
                                        if (not al_eq(xae_t12e_eff_of(head(tail(et))), sym("unk")))
                                        else None
                                    )
                                    if (xae_t12e_eff_of(head(tail(et))) is None)
                                    else None
                                )
                                if (not (al_at(s, 1) in tps))
                                else None
                            )
                            if al_equal(xae_t12s_hd(et), al_at(s, 1))
                            else None
                        )
                        if al_num_eq(xae_proper_list_len_loop(et, 0), 2)
                        else None
                    )
                    if al_truthy(xae_proper_list_p(et))
                    else None
                )
                if pairp(et)
                else None
            )
            if (not (al_at(s, 2) is None))
            else None
        )
        if al_eq(xae_t12s_tag(s), sym("nom"))
        else None
    )

# Element type of a resolved `(vec T ...)` / `(list T)` target with head `hd`, or nil.
def xae_t12e_elem_of(te, tps, cx, hd: str):
    et = xae_t12s_resolve(te, xae_t12s_cx_smap(cx), tps, 32)
    if (pairp(et) and
        al_truthy(xae_proper_list_p(et)) and
        al_equal(xae_t12s_hd(et), hd) and
        pairp(tail(et)) and
        (al_equal(hd, "vec") or (tail(tail(et)) is None))):
        return head(tail(et))
    else:
        return None

# Element type of a source container type: a vector or list literal's join, or a declared container's element.
def xae_t12e_src_elem(s):
    tg = xae_t12s_tag(s)
    if (al_eq(tg, sym("vlit")) or al_eq(tg, sym("llit")) or al_eq(tg, sym("lst"))):
        return al_at(s, 1)
    elif (al_eq(tg, sym("bare")) and (al_len(s) > 3)):
        return al_at(s, 3)
    elif (al_eq(tg, sym("vn")) and (al_len(s) > 4)):
        return al_at(s, 4)
    else:
        return None

# Display of a source type for an effect-flow diagnostic, `(vec (router !io))` style.
def xae_t12e_src_disp(s) -> str:
    tg = xae_t12s_tag(s)
    if al_eq(tg, sym("nom")):
        return xae_t12e_nom_disp(s)
    elif al_eq(tg, sym("vlit")):
        return ("(vec " + xae_t12e_nom_disp(al_at(s, 1)) + ")")
    elif (al_eq(tg, sym("llit")) or al_eq(tg, sym("lst"))):
        return ("(list " + xae_t12e_src_disp(al_at(s, 1)) + ")")
    elif al_eq(tg, sym("any")):
        return "any"
    else:
        return xae_t12s_disp(s)

# True when a source value carrying a definite effect cannot flow into the target: a nominal effect value, or a
# vector / list whose nominal elements carry one, against the same struct applied to `!pure`.
def xae_t12e_eff_src_bad_p(te, tps, s, cx) -> bool:
    tg = xae_t12s_tag(s)
    if al_eq(tg, sym("nom")):
        return xae_t12e_nom_pure_bad_p(te, tps, s, cx)
    elif (al_eq(tg, sym("vlit")) or al_eq(tg, sym("bare")) or al_eq(tg, sym("vn"))):
        el = xae_t12e_elem_of(te, tps, cx, "vec")
        return (xae_t12e_nom_pure_bad_p(el, tps, xae_t12e_src_elem(s), cx) if (not (el is None)) else None)
    elif (al_eq(tg, sym("llit")) or al_eq(tg, sym("lst"))):
        el = xae_t12e_elem_of(te, tps, cx, "list")
        return (xae_t12e_nom_pure_bad_p(el, tps, xae_t12e_src_elem(s), cx) if (not (el is None)) else None)
    else:
        return None

# Display of a target annotation: call-site length and type parameters print as `_`, and a bare declared struct
# prints as `struct:<name>`, as in the compiler's diagnostics.
def xae_t12e_tgt_disp(te, tps, cx, call: bool) -> str:
    et = xae_t12s_resolve(te, xae_t12s_cx_smap(cx), tps, 32)
    if (symbolp(et) and
        (not (xae_t12s_nm(et) in tps)) and
        vecp(xae_t12e_struct(xae_t12s_nm(et), xae_t12s_cx_smap(cx)))):
        return ("struct:" + xae_t12s_nm(et))
    elif (et is None):
        return xae_t12s_fmt(te)
    elif al_truthy(call):
        return xae_t12s_fmt(xae_t12s_subst(et, xae_t12e_under_map(map_keys(tps), {})))
    else:
        return xae_t12s_fmt(et)

# Maps each type parameter name to the `_` placeholder.
def xae_t12e_under_map(ks, acc):
    if (not pairp(ks)):
        return acc
    else:
        return xae_t12e_under_map(tail(ks), map_put(acc, head(ks), sym("_")))

# Error text when source type `s` cannot flow into target annotation `te` for an effect reason, else nil: a value
# with a definite effect against a `!pure` claim, or a definitely-`any` value against any definite positive claim.
def xae_t12e_flow_bad(te, tps, s, cx, call: bool):
    if ((te is None) or (s is None)):
        return None
    elif al_eq(xae_t12s_tag(s), sym("any")):
        if al_truthy(xae_t12e_claim_p(te, tps, cx, 8)):
            return ("expected " + xae_t12e_tgt_disp(te, tps, cx, call) + ", got any")
        else:
            return None
    elif al_truthy(xae_t12e_eff_src_bad_p(te, tps, s, cx)):
        return ("expected " + xae_t12e_tgt_disp(te, tps, cx, call) + ", got " + xae_t12e_src_disp(s))
    else:
        return None

# Definite effect set of a target that resolves to a `fn` type with a definite effect clause (nil for `!pure`),
# or `unk` for every other target.
def xae_t12e_fn_eff(te, tps, cx):
    et = xae_t12s_resolve(te, xae_t12s_cx_smap(cx), tps, 32)
    if (pairp(et) and
        al_truthy(xae_proper_list_p(et)) and
        (al_equal(xae_t12s_hd(et), "fn") or al_equal(xae_t12s_hd(et), "function")) and
        al_num_eq(xae_proper_list_len_loop(et, 0), 4)):
        return xae_t12e_eff_of(nth(3, et))
    else:
        return sym("unk")

# Checks one call argument of static type `s` against parameter annotation `te`. A `fn` parameter with a definite
# effect clause refuses a definitely-`any` value, and a pure one also a function with a definite effect, with the
# compiler's capability diagnostics; every other target goes through `xae-t12e-flow-bad`.
def xae_t12e_chk_arg(callee: str, te, tps, s, cx):
    fe = (sym("unk") if (te is None) else xae_t12e_fn_eff(te, tps, cx))
    if (te is None):
        return True
    elif al_eq(fe, sym("unk")):
        bad = xae_t12e_flow_bad(te, tps, s, cx, True)
        if (bad is None):
            return True
        else:
            return xae_t12s_fail(cx, ("argument to " + callee + " " + bad))
    elif al_eq(xae_t12s_tag(s), sym("any")):
        return xae_raise(("Capability error in " + xae_t12s_cx_fn(cx) + ": polymorphic or dynamic effect argument to " + callee + " exceeds expected " + xae_t12e_eff_disp(fe)))
    elif ((fe is None) and al_eq(xae_t12s_tag(s), sym("fnref")) and (not (al_at(s, 1) is None))):
        return xae_raise(("Capability error in " + xae_t12s_cx_fn(cx) + ": argument to " + callee + " has effect " + xae_t12e_eff_disp(al_at(s, 1)) + " exceeding expected ()"))
    else:
        return True

# Constructor signatures for structs without parameters: `make-<s>` takes the declared field types in order
# (a generic struct's fields mention its parameters, so its constructor is not checked this way).
def xae_t12e_ctor_sigs(ks, smap, counts, sigs):
    if (not pairp(ks)):
        return sigs
    else:
        st = xae_t12e_struct(head(ks), smap)
        cn = ("make-" + head(ks))
        return xae_t12e_ctor_sigs(tail(ks), smap, counts, (
            map_put(sigs, cn, [
                {},
                xae_t12s_param_stys(xae_t12e_pseudo_params(al_at(st, 1), None), smap, {}, None),
                None,
                xae_proper_list_len_loop(al_at(st, 1), 0),
                al_at(st, 1)
            ])
            if (vecp(st) and
                (al_at(st, 0) is None) and
                (not (cn in sigs)) and
                al_num_eq(al_map_get_or(counts, cn, 0), 0))
            else sigs
        ))

# Field types as `(f T)` pseudo parameter specs, for `xae-t12s-param-stys`.
def xae_t12e_pseudo_params(ftys, acc):
    if (not pairp(ftys)):
        return reverse(acc)
    else:
        return xae_t12e_pseudo_params(tail(ftys), cons([sym("f"), head(ftys)], acc))

# Raw parameter annotations and type-parameter set of a callee form whose signature is certain: an unshadowed
# top-level definition (or generated constructor) name, or a `lambda` literal with a positional parameter list.
def xae_t12e_callee_ptes(f, env, cx):
    if symbolp(f):
        nm = xae_t12s_nm(f)
        sig = (None if ((nm is None) or (nm in env)) else xae_t12s_cx_sigs(cx).get(nm))
        if vecp(sig):
            return cons(al_at(sig, 4), al_at(sig, 0))
        else:
            return None
    elif (al_equal(xae_t12s_hd(f), "lambda") and
        (not ("lambda" in env)) and
        pairp(tail(f)) and
        (not al_truthy(xae_t12s_variadic_p(head(tail(f)))))):
        return cons(xae_t12_raw_param_tys(head(tail(f)), None), xae_t12s_cx_tps(cx))
    else:
        return None

# Checks each argument against the matching parameter annotation for the effect-claim rules only.
def xae_t12e_chk_each(callee: str, ptes, tps, args, env, cx):
    if ((not pairp(ptes)) or (not pairp(args))):
        return True
    else:
        xae_t12e_chk_arg(callee, head(ptes), tps, xae_t12s_sty(head(args), env, cx), cx)
        return xae_t12e_chk_each(callee, tail(ptes), tps, tail(args), env, cx)

# Checks `(funcall f a ...)` of a callee with a certain signature against its parameters' effect claims, reporting
# the compiler's `argument to funcall` / `argument to apply` diagnostics.
def xae_t12e_chk_funcall(callee: str, f, args, env, cx):
    pr = xae_t12e_callee_ptes(f, env, cx)
    if ((pr is None) or
        (not al_num_eq(xae_proper_list_len_loop(head(pr), 0), xae_proper_list_len_loop(args, 0)))):
        return True
    else:
        return xae_t12e_chk_each(callee, head(pr), tail(pr), args, env, cx)

# Checks `(apply f a ... (list b ...))` whose spread argument is a literal list, as the call it spreads into.
def xae_t12e_chk_apply(f, rest, env, cx):
    lst = xae_t12s_last(rest)
    if (al_equal(xae_t12s_hd(lst), "list") and
        (not ("list" in env)) and
        al_truthy(xae_proper_list_p(lst))):
        return xae_t12e_chk_funcall("apply", f, append(xae_t12e_butlast(rest, None), tail(lst)), env, cx)
    else:
        return True

# All but the last element of a non-empty proper list.
def xae_t12e_butlast(xs, acc):
    if (not pairp(tail(xs))):
        return reverse(acc)
    else:
        return xae_t12e_butlast(tail(xs), cons(head(xs), acc))

