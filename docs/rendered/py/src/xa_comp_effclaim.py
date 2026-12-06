# [Alien pure view (python) | 12 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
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

# True when `t0` claims in the NEGATIVE reading: its holder must SUPPLY a value carrying a definite effect contract, so letting it flow into `any` or a bare `fn` hands that obligation to code nothing checks.
def xa_gtyp_eff_claim_neg_p(t0, subst):
    return (xa_gtyp_eff_claim_pol_p([cons(t0, None)], subst, 0) if pairp(t0) else None)

# Worklist step of `xa-gtyp-any-claim-pair-bad-p`: pushes the paired children of two same-shaped terms.
def xa_gtyp_any_claim_push(a, b, rem):
    if ((pairp(a) is None) or (pairp(b) is None)):
        return rem
    elif (al_equal(head(a), "fn") and
        al_equal(head(b), "fn") and
        al_equal(xa_list_len(nth(1, a)), xa_list_len(nth(1, b)))):
        return cons(cons(nth(2, a), nth(2, b)), xa_gtyp_push_pairs(nth(1, a), nth(1, b), rem))
    elif ((al_equal(head(a), "g") or al_equal(head(a), "m")) and
        (al_equal(head(b), "g") or al_equal(head(b), "m")) and
        al_equal(nth(1, a), nth(1, b)) and
        al_equal(xa_list_len(nth(2, a)), xa_list_len(nth(2, b)))):
        return xa_gtyp_push_pairs(nth(2, a), nth(2, b), rem)
    elif (al_equal(head(a), "?") and al_equal(head(b), "?")):
        return cons(cons(nth(1, a), nth(1, b)), rem)
    elif (al_equal(head(a), "vn") and al_equal(head(b), "vn")):
        return cons(cons(nth(2, a), nth(2, b)), rem)
    elif (al_equal(head(a), "u") and al_equal(head(b), "u")):
        return cons(cons(nth(1, a), nth(1, b)), cons(cons(nth(2, a), nth(2, b)), rem))
    else:
        return rem

# True when some `(actual . expected)` pair in `stk` puts a gradual `any` against a claiming type ANYWHERE inside the two terms: `(Sink !e (list any))` versus `(Sink !e (list HO))` hides it one level below the top.
def xa_gtyp_any_claim_pair_bad_p(stk, subst, n):
    if (stk is None):
        return None
    else:
        pr = head(stk)
        a = xa_gtyp_deref(head(pr), subst)
        b = xa_gtyp_deref(tail(pr), subst)
        rem = tail(stk)
        effp = ((pairp(a) and al_equal(head(a), "eff")) or (pairp(b) and al_equal(head(b), "eff")))
        if (n > (4 * xa_gtyp_size_lim())):
            return True
        elif al_truthy(effp):
            return xa_gtyp_any_claim_pair_bad_p(rem, subst, (n + 1))
        elif ((a is None) and al_truthy(xa_gtyp_eff_cast_bad_at_p(sym("strict"), b, subst))):
            return True
        elif ((b is None) and al_truthy(xa_gtyp_eff_cast_bad_at_p(sym("strict"), a, subst))):
            return True
        elif ((a is None) or (b is None)):
            return xa_gtyp_any_claim_pair_bad_p(rem, subst, (n + 1))
        else:
            return xa_gtyp_any_claim_pair_bad_p(xa_gtyp_any_claim_push(a, b, rem), subst, (n + 1))

# `xa-gtyp-eff-cast-bad-p` for a type-argument position of variance `m`: an invariant or contravariant position reads both polarities, every other keeps the positive one; the bottom-slot half is unchanged.
def xa_gtyp_eff_cast_bad_at_p(m, t2, subst):
    return (
        (
            al_or(
                xa_gtyp_eff_claim_p([t2], subst, 0),
                lambda: al_or(
                    (
                        xa_gtyp_eff_claim_neg_p(t2, subst)
                        if (al_eq(m, sym("strict")) or al_eq(m, sym("contra")))
                        else None
                    ),
                    lambda: xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_pol([t2], True, None), subst, 0, None)
                )
            )
            if (not al_equal(t2, "__err__"))
            else None
        )
        if (not (t2 is None))
        else None
    )

# True when an invariant or contravariant argument position of two same-head generic applications pairs a gradual `any` with a claiming type, which let `(Sink !e any)` forge a `(Sink !e HO)`; a nominal `("eff" ...)` argument is exempt, as in `xa-gtyp-push-g-args`.
def xa_gtyp_claim_any_args_bad_p(name, mode, as_, bs, subst, idx):
    if ((as_ is None) or (bs is None)):
        return None
    else:
        m = xa_gtyp_inv_mode_at(name, mode, idx, subst)
        a = xa_gtyp_deref(head(as_), subst)
        b = xa_gtyp_deref(head(bs), subst)
        effp = ((pairp(a) and al_equal(head(a), "eff")) or (pairp(b) and al_equal(head(b), "eff")))
        if ((al_eq(m, sym("strict")) or al_eq(m, sym("contra")) or al_eq(m, sym("inv"))) and
            (effp is None) and
            al_truthy(xa_gtyp_any_claim_pair_bad_p([cons(a, b)], subst, 0))):
            return True
        else:
            return xa_gtyp_claim_any_args_bad_p(name, mode, tail(as_), tail(bs), subst, (idx + 1))

# Per-position variance check of two same-head generic applications plus the guard above (the direct unification and its deferred re-check both apply them).
def xa_gtyp_inv_args_claim_ok_p(name, mode, as_, bs, subst):
    return (
        al_bool((xa_gtyp_claim_any_args_bad_p(name, mode, as_, bs, subst, 0) is None))
        if al_truthy(xa_gtyp_inv_args_ok_p(name, mode, as_, bs, subst, 0))
        else None
    )

# Pushes a `map` field's type arguments onto the variance worklist: the key is invariant for type parameters (`'invt` keeps a nested effect parameter covariant, Wave-T11 Feature 2), the value keeps the enclosing polarity.
def xa_gtyp_tvar_push_map(args, pol, rem):
    r1 = (cons(cons(head(args), sym("invt")), rem) if pairp(args) else rem)
    if (pairp(args) and pairp(tail(args))):
        return cons(cons(head(tail(args)), pol), r1)
    else:
        return r1

# True when `a` makes a definite effect claim in either polarity.
def xa_gtyp_eff_claim_either_p(a, subst):
    return al_or(xa_gtyp_eff_claim_p([a], subst, 0), lambda: xa_gtyp_eff_claim_neg_p(a, subst))

# True when one call argument needs no unification: an expected `any` takes any actual that owes no effect obligation, and an unknown actual meets any expected type that claims nothing.
def xa_gtyp_arg_skip_p(ta, tk, dyn):
    return (
        (al_bool((tk is None)) and al_bool((xa_gtyp_eff_claim_neg_p(ta, head(dyn)) is None))) or
        (
            al_bool((ta is None)) and
            al_bool((xa_gtyp_eff_cast_bad_p(tk, xa_gtyp_absorb_unk_deep(tk, head(dyn))) is None))
        )
    )

# Join of a gradual `any` with the other branch's type: the claiming side when that side owes an effect obligation (widening it away would drop it), else `any` as before.
def xa_gtyp_join_any_claim(d1, d2, subst):
    if ((d1 is None) and al_truthy(xa_gtyp_eff_claim_neg_p(d2, subst))):
        return d2
    elif ((d2 is None) and al_truthy(xa_gtyp_eff_claim_neg_p(d1, subst))):
        return d1
    else:
        return None

# Refines a surviving closed-union member under a numeric predicate outcome, matching scalar narrowing: a held
# `fixnump` makes an `int` or `num` member `i64`, a held `integerp` / `numberp` makes a `num` member `int` and a held
# `f64p` makes it `f64`, while a failed `f64p` leaves a `num` member `int` and a failed `integerp` / `numberp` `f64`.
def xa_gtyp_or_refine_mem(bn, m, truth):
    if (al_truthy(truth) and al_equal(bn, "fixnump") and (al_equal(m, "int") or al_equal(m, "num"))):
        return "i64"
    elif (not al_equal(m, "num")):
        return m
    elif al_equal(bn, "f64p"):
        if al_truthy(truth):
            return "f64"
        else:
            return "int"
    elif (al_equal(bn, "integerp") or al_equal(bn, "numberp")):
        if al_truthy(truth):
            return "int"
        else:
            return "f64"
    else:
        return m

# Checks call arguments passed to an all-`any` signature: every actual must owe no negative effect obligation (`xa-gtyp-eff-claim-neg-p`), matching `xa-gtyp-chk-arg-pairs` on expected `nil` slots.
def xa_gtyp_chk_any_args(hn, args, state, dyn):
    if (args is None):
        return dyn
    else:
        ta = head(args)
        if (pairp(ta) and al_truthy(xa_gtyp_eff_claim_neg_p(ta, head(dyn)))):
            raise RuntimeError(("Type error in " + (state[0] + (": argument to " + (hn + (" expected any, got " + xa_gtyp_fmt_eval(ta, head(dyn), None)))))))
        else:
            return xa_gtyp_chk_any_args(hn, tail(args), state, dyn)

