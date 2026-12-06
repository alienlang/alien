# [Alien pure view (python) | 326 fns, 0 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Maps one capability name to its bitmask (`io`=1, `fs-ro`=2, `fs-rw`=4, `fs`=6, `net`=8, `exec`=16,
# `actors`=32, `jit`=64, `try`=128, `dyn`=256, `ffi`=512; composites `io+ffi`, `io+fs-ro`, `io+fs-rw` OR theirs).
def xa_cap_one_mask(c):
    return xa_str_case(
        c,
        "io"(1),
        "fs-ro"(2),
        "fs-rw"(4),
        "fs"(6),
        "net"(8),
        "exec"(16),
        "actors"(32),
        "jit"(64),
        "try"(128),
        "dyn"(256),
        "ffi"(512),
        "io+ffi"(513),
        "io+fs-ro"(3),
        "io+fs-rw"(5),
        t(0)
    )

# Folds a list of capability names into a combined capability bitmask.
def xa_caps_to_mask_loop(caps, acc):
    if (caps is None):
        return acc
    else:
        return xa_caps_to_mask_loop(tail(caps), (acc | xa_cap_one_mask(head(caps))))

# Converts a list of capability name strings into a single integer bitmask.
def xa_caps_to_mask(caps):
    return xa_caps_to_mask_loop(caps, 0)

# Decodes a capability bitmask back into its ordered list of capability name strings.
def xa_mask_to_caps(mask):
    c9 = (["ffi"] if (not al_equal((mask & 512), 0)) else None)
    c8 = (cons("dyn", c9) if (not al_equal((mask & 256), 0)) else c9)
    c7 = (cons("try", c8) if (not al_equal((mask & 128), 0)) else c8)
    c6 = (cons("jit", c7) if (not al_equal((mask & 64), 0)) else c7)
    c5 = (cons("actors", c6) if (not al_equal((mask & 32), 0)) else c6)
    c4 = (cons("exec", c5) if (not al_equal((mask & 16), 0)) else c5)
    c3 = (cons("net", c4) if (not al_equal((mask & 8), 0)) else c4)
    c2 = (cons("fs-rw", c3) if (not al_equal((mask & 4), 0)) else c3)
    c1 = (cons("fs-ro", c2) if (not al_equal((mask & 2), 0)) else c2)
    if (not al_equal((mask & 1), 0)):
        return cons("io", c1)
    else:
        return c1

# Inserts a non-nil string into a small deduplicated capability/callee list.
def xa_fncap_add_cap(c, acc):
    if (c is None):
        return acc
    elif stringp(c):
        if al_truthy(xa_str_in_list_p(c, acc)):
            return acc
        else:
            return cons(c, acc)
    elif al_truthy(xa_fncap_cap_member_p(c, acc)):
        return acc
    else:
        return cons(c, acc)

# Structural membership test for a non-string capability item, so an instantiated call-site effect
# variable `("euv" e)` merges into an effect union without tripping the string-only fast path.
def xa_fncap_cap_member_p(c, xs):
    if (xs is None):
        return None
    elif al_equal(head(xs), c):
        return True
    else:
        return xa_fncap_cap_member_p(c, tail(xs))

# Unions two deduplicated string lists used during per-function capability and escape scanning.
def xa_fncap_union_caps(cs, acc):
    if (cs is None):
        return acc
    else:
        return xa_fncap_union_caps(tail(cs), xa_fncap_add_cap(head(cs), acc))

# Separates `"dyn"` from concrete capability names in a function's declared capability list.
def xa_fncap_split_dyn(cs, hasdyn, acc):
    if (cs is None):
        return cons(hasdyn, reverse(acc))
    elif al_equal(head(cs), "dyn"):
        return xa_fncap_split_dyn(tail(cs), True, acc)
    else:
        return xa_fncap_split_dyn(tail(cs), hasdyn, cons(head(cs), acc))

# Looks up an external `.xao2` function's recorded capability bitmask under `" ?xc <name>"` in `globs`.
def xa_fncap_ext_lookup(nm, globs):
    if (globs is None):
        return None
    else:
        h1 = xa_sb_get((" ?xc " + string_downcase(nm)), globs)
        if (al_bool((h1 is None)) is None):
            return h1
        else:
            return xa_sb_get((" ?xc " + nm), globs)

# Pushes all test and body expressions of `cond` clauses onto the per-function capability scan stack.
def xa_fncap_push_cond(cls, bnd, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        s1 = (xa_push_exprs_with(bnd, stk, cl) if pairp(cl) else stk)
        return xa_fncap_push_cond(tail(cls), bnd, s1)

# Pushes all `case` clause bodies onto the per-function capability scan stack.
def xa_fncap_push_case(cls, bnd, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        s1 = (xa_push_exprs_with(bnd, stk, tail(cl)) if pairp(cl) else stk)
        return xa_fncap_push_case(tail(cls), bnd, s1)

# Pushes `let` initializer RHS expressions onto the per-function capability scan stack.
def xa_fncap_push_let_rhss(bnds, bnd, stk):
    if (bnds is None):
        return stk
    else:
        b = head(bnds)
        s1 = (cons(cons(nth(1, b), bnd), stk) if (pairp(b) and pairp(tail(b))) else stk)
        return xa_fncap_push_let_rhss(tail(bnds), bnd, s1)

# Sequentially pushes `let*` initializer RHSs while extending lexical shadowing `bnd` for capability scanning.
def xa_fncap_push_letstar(bnds, bnd, stk):
    if (bnds is None):
        return cons(bnd, stk)
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None)):
            return xa_fncap_push_letstar(tail(bnds), bnd, stk)
        else:
            s1 = cons(cons(nth(1, b), bnd), stk)
            nm = str(xa_mac_bnd_var(b))
            return xa_fncap_push_letstar(tail(bnds), xa_avl_put(nm, True, bnd), s1)

# Scan state: (caps_mask calset callist ind effesc escfns esclams pmapfns pmaplams escbis hasu targs evars)
# Allocates an empty 13-slot capability scan state seeded with initial capability mask `caps0`.
def xa_fncap_st_new(caps0):
    return [caps0, None, None, None, None, None, None, None, None, None, 0, None, None]

# Sets a required capability's bit in slot 0 of the capability scan state.
def xa_fncap_st_cap(st, rc):
    if (rc is None):
        return st
    else:
        cm = xa_cap_one_mask(rc)
        oldm = nth(0, st)
        if al_equal((oldm & cm), cm):
            return st
        else:
            return [
                (oldm | cm),
                nth(1, st),
                nth(2, st),
                nth(3, st),
                nth(4, st),
                nth(5, st),
                nth(6, st),
                nth(7, st),
                nth(8, st),
                nth(9, st),
                nth(10, st),
                nth(11, st),
                nth(12, st)
            ]

# Bitwise-ORs a capability bitmask directly into slot 0 of the capability scan state.
def xa_fncap_st_mask(st, mask):
    oldm = nth(0, st)
    if al_equal((oldm & mask), mask):
        return st
    else:
        return [
            (oldm | mask),
            nth(1, st),
            nth(2, st),
            nth(3, st),
            nth(4, st),
            nth(5, st),
            nth(6, st),
            nth(7, st),
            nth(8, st),
            nth(9, st),
            nth(10, st),
            nth(11, st),
            nth(12, st)
        ]

# Unions invoked polymorphic effect variable names `evs` into slot 12 (`evars`) of the capability scan state.
def xa_fncap_st_evars(st, evs):
    if (evs is None):
        return st
    else:
        return [
            nth(0, st),
            nth(1, st),
            nth(2, st),
            nth(3, st),
            nth(4, st),
            nth(5, st),
            nth(6, st),
            nth(7, st),
            nth(8, st),
            nth(9, st),
            nth(10, st),
            nth(11, st),
            xa_fncap_union_caps(evs, nth(12, st))
        ]

# Records a typed-effect call-site argument entry in slot 11 (`targs`) of the capability scan state.
def xa_fncap_st_targ(st, item):
    return [
        nth(0, st),
        nth(1, st),
        nth(2, st),
        nth(3, st),
        nth(4, st),
        nth(5, st),
        nth(6, st),
        nth(7, st),
        nth(8, st),
        nth(9, st),
        nth(10, st),
        cons(item, nth(11, st)),
        nth(12, st)
    ]

# Records a direct user-function call dependency in slots 1–2 of the capability scan state.
def xa_fncap_st_callee(st, hn):
    if (not (xa_sb_has_p(hn, nth(1, st)) is None)):
        return st
    else:
        return [
            nth(0, st),
            xa_avl_put(hn, True, nth(1, st)),
            cons(hn, nth(2, st)),
            nth(3, st),
            nth(4, st),
            nth(5, st),
            nth(6, st),
            nth(7, st),
            nth(8, st),
            nth(9, st),
            nth(10, st),
            nth(11, st),
            nth(12, st)
        ]

# Marks slot 3 (`ind`) when a function performs an indirect/dynamic closure call whose target carries no
# tracked effect; `t` always wins over an earlier effect-tracked `'tracked` marker.
def xa_fncap_st_ind(st):
    if al_eq(nth(3, st), True):
        return st
    else:
        return [
            nth(0, st),
            nth(1, st),
            nth(2, st),
            True,
            nth(4, st),
            nth(5, st),
            nth(6, st),
            nth(7, st),
            nth(8, st),
            nth(9, st),
            nth(10, st),
            nth(11, st),
            nth(12, st)
        ]

# Marks slot 3 (`ind`) as an EFFECT-TRACKED dynamic closure call: the target's effect is published by a
# type the effect checker already charges the caller for (a callback read out of an `(Router !e)` field,
# say), so `!dyn` isolation does not have to cover it even when the module has escaping effectful closures.
def xa_fncap_st_ind_tracked(st):
    if (nth(3, st) is None):
        return [
            nth(0, st),
            nth(1, st),
            nth(2, st),
            sym("tracked"),
            nth(4, st),
            nth(5, st),
            nth(6, st),
            nth(7, st),
            nth(8, st),
            nth(9, st),
            nth(10, st),
            nth(11, st),
            nth(12, st)
        ]
    else:
        return st

# Joins two indirection markers: an untracked call (`t`) wins over an effect-tracked one (`'tracked`),
# which wins over no indirection at all.
def xa_fncap_ind_join(a, b):
    if (al_eq(a, True) or al_eq(b, True)):
        return True
    elif ((a is None) and (b is None)):
        return None
    elif (((a is None) or al_eq(a, sym("tracked"))) and ((b is None) or al_eq(b, sym("tracked")))):
        return sym("tracked")
    else:
        return True

# Records an effectful builtin escaping as a first-class value (setting `effesc`, `caps_mask`, and `escbis`).
def xa_fncap_st_escbi(st, nm, rc):
    nc = (nth(0, st) | xa_cap_one_mask(rc))
    nb = xa_fncap_add_cap(nm, nth(9, st))
    return [
        nc,
        nth(1, st),
        nth(2, st),
        nth(3, st),
        True,
        nth(5, st),
        nth(6, st),
        nth(7, st),
        nth(8, st),
        nb,
        nth(10, st),
        nth(11, st),
        nth(12, st)
    ]

# Records an effect-carrying parameter or binding escaping as a first-class value: same bookkeeping as
# `xa-fncap-st-escbi`, but tagged so the `!dyn` diagnostic does not call it an effectful builtin.
def xa_fncap_st_escpv(st, nm, rc):
    return xa_fncap_st_escbi(st, (" ?pv " + nm), rc)

# Records a user function escaping as a first-class value in `escfns` (slot 5) for post-fixpoint effect checks.
def xa_fncap_st_escfn(st, nm):
    nf = xa_fncap_add_cap(nm, nth(5, st))
    return [
        nth(0, st),
        nth(1, st),
        nth(2, st),
        nth(3, st),
        nth(4, st),
        nf,
        nth(6, st),
        nth(7, st),
        nth(8, st),
        nth(9, st),
        nth(10, st),
        nth(11, st),
        nth(12, st)
    ]

# Records an escaping `lambda` `(bnd body)` in `esclams` (slot 6) for deferred nested effect analysis.
def xa_fncap_st_esclam(st, nbnd, lbody):
    return [
        nth(0, st),
        nth(1, st),
        nth(2, st),
        nth(3, st),
        nth(4, st),
        nth(5, st),
        cons([nbnd, lbody], nth(6, st)),
        nth(7, st),
        nth(8, st),
        nth(9, st),
        nth(10, st),
        nth(11, st),
        nth(12, st)
    ]

# Records a user function passed as a parallel worker (`pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) for
# purity verification.
def xa_fncap_st_pmapfn(st, nm):
    np = xa_fncap_add_cap(nm, nth(7, st))
    return [
        nth(0, st),
        nth(1, st),
        nth(2, st),
        nth(3, st),
        nth(4, st),
        nth(5, st),
        nth(6, st),
        np,
        nth(8, st),
        nth(9, st),
        nth(10, st),
        nth(11, st),
        nth(12, st)
    ]

# Records an inline lambda passed as a parallel worker in `pmaplams` (slot 8) for worker-purity verification.
def xa_fncap_st_pmaplam(st, nbnd, lbody):
    return [
        nth(0, st),
        nth(1, st),
        nth(2, st),
        nth(3, st),
        nth(4, st),
        nth(5, st),
        nth(6, st),
        nth(7, st),
        cons([nbnd, lbody], nth(8, st)),
        nth(9, st),
        nth(10, st),
        nth(11, st),
        nth(12, st)
    ]

# Sets bitmask flags in `hasu` (slot 10): bit 1 marks real uniqueness/arena use, bit 2 marks a typed
# `let`/`let*`/`lambda`/`bind` annotation wrapper requiring `xa-gtyp-check-mod-lim` and post-typecheck stripping.
def xa_fncap_st_uniq_bit(st, bit):
    old = nth(10, st)
    if al_num_eq((old & bit), bit):
        return st
    else:
        return [
            nth(0, st),
            nth(1, st),
            nth(2, st),
            nth(3, st),
            nth(4, st),
            nth(5, st),
            nth(6, st),
            nth(7, st),
            nth(8, st),
            nth(9, st),
            (old | bit),
            nth(11, st),
            nth(12, st)
        ]

# Sets bit 1 of `hasu` (slot 10) when `__xa_uniq`, `with-arena`, or a `!T` lambda param is encountered to
# trigger uniqueness checking.
def xa_fncap_st_uniq(st):
    return xa_fncap_st_uniq_bit(st, 1)

# Parses a raw parameter type as an explicit effect-annotated `(fn (A ...) R eff)` (unwrapping `(? ...)`), returning `("eff" mask evars)` or `nil`.
def xa_fncap_rawt_fn_eff(rawt):
    if (pairp(rawt) and
        al_truthy(xa_proper_list_p(rawt)) and
        symbolp(head(rawt)) and
        al_equal(string_downcase(str(head(rawt))), "?") and
        al_equal(xa_list_len(tail(rawt)), 1)):
        return xa_fncap_rawt_fn_eff(nth(1, rawt))
    elif (pairp(rawt) and
        al_truthy(xa_proper_list_p(rawt)) and
        symbolp(head(rawt)) and
        al_equal(string_downcase(str(head(rawt))), "or")):
        return xa_fncap_rawt_or_fn_eff(tail(rawt))
    elif (pairp(rawt) and
        al_truthy(xa_proper_list_p(rawt)) and
        symbolp(head(rawt)) and
        al_equal(string_downcase(str(head(rawt))), "fn") and
        al_equal(xa_list_len(tail(rawt)), 3)):
        return xa_parse_fn_type_eff(nth(3, rawt), None, None)
    else:
        return None

# Returns the effect spec of the first effect-annotated `(fn ...)` member of a union annotation, so a
# union-wrapped callback (`(or (fn (i64) i64 !e) i64)`) still counts as an effect-carrying parameter.
def xa_fncap_rawt_or_fn_eff(ms):
    if (pairp(ms) is None):
        return None
    else:
        pe = xa_fncap_rawt_fn_eff(head(ms))
        if (pe is None):
            return xa_fncap_rawt_or_fn_eff(tail(ms))
        else:
            return pe

# Builds initial lexical binding map `bnd0` mapping each parameter to `("eff" mask evars)` if effect-annotated,
# to `("eff" mask evars "cont")` if it is a CONTAINER of effect-polymorphic callbacks, else `t`. A `"cont"`
# entry is read only by the effect-tracking test (`xa-fncap-eff-tracked-p`): every escape rule keeps
# ignoring it, because merely projecting a callback out of such a parameter is not an escape.
# Binds `nm` to `val` in `bnd`, recording `" ?has_eff_bnd"` whenever `val` carries an effect or tracked status.
def xa_fncap_put_bnd(nm, val, bnd):
    if al_eq(val, True):
        return xa_avl_put(nm, True, bnd)
    else:
        return xa_avl_put(" ?has_eff_bnd", True, xa_avl_put(nm, val, bnd))

# Seeds the capability scanner's lexical binding map `bnd` from function parameters with effect-annotated entries marked.
def xa_fncap_init_bnd(params, rawps, acc):
    if (params is None):
        return acc
    else:
        nm = str(head(params))
        rt = (head(rawps) if pairp(rawps) else None)
        pe = xa_fncap_rawt_fn_eff(rt)
        ce = (xa_fncap_rawt_cont_eff(rt) if (pe is None) else None)
        rnext = (tail(rawps) if pairp(rawps) else None)
        return xa_fncap_init_bnd(tail(params), rnext, xa_fncap_put_bnd(nm, (pe if (not (pe is None)) else (ce if (not (ce is None)) else True)), acc))

# Effect spec of a parameter whose effect-polymorphic callbacks sit inside a container type
# (`(list (fn (A) R !e))`, `(map K (fn (A) R !e))`), tagged `"cont"`, or `nil` when it carries none or when any
# other slot of it could hold an unannotated callable (`xa-fncap-rawt-calls-eff-p`), which a projection could read.
def xa_fncap_rawt_cont_eff(rawt):
    pe = xa_fncap_rawt_arg_eff(rawt)
    if (pairp(pe) and (not (nth(2, pe) is None)) and al_truthy(xa_fncap_rawt_calls_eff_p([rawt]))):
        return ["eff", nth(1, pe), nth(2, pe), "cont"]
    else:
        return None

# Extends `bnd` with lambda parameters from `rawps` as plain opaque bindings, never trusting a `(fn ... eff)`
# annotation on them: nothing verifies what a caller passes to a lambda, so calling one must stay an `ind`/`!dyn` call.
def xa_fncap_bind_lam_params(rawps, bnd):
    if (rawps is None):
        return bnd
    else:
        p = head(rawps)
        if (pairp(p) and symbolp(head(p)) and pairp(tail(p))):
            return xa_fncap_bind_lam_params(tail(rawps), xa_avl_put(str(head(p)), True, bnd))
        elif symbolp(p):
            return xa_fncap_bind_lam_params(tail(rawps), xa_avl_put(str(p), True, bnd))
        else:
            return xa_fncap_bind_lam_params(tail(rawps), bnd)

# True when `ps` is a proper list of plain 2-element `(param type)` pairs with no `&rest`, refinements, or
# `error` parameter shadowing the builtin `error`.
def xa_fncap_stub_params_ok_p(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    else:
        p = head(ps)
        if (pairp(p) and
            al_truthy(xa_proper_list_p(p)) and
            al_equal(xa_list_len(p), 2) and
            symbolp(head(p)) and
            (not al_equal(string_downcase(str(head(p))), "error")) and
            (not al_equal(string_downcase(str(head(p))), "&rest"))):
            return xa_fncap_stub_params_ok_p(tail(ps))
        else:
            return None

# True when `val` is a literal 5-element `(lambda ((p0 T0) ...) -> R (error "<msg>"))` stub with no header
# contracts/refinements and unshadowed builtin `error` (not in `bnd`, `funs`, or its own parameters), so its
# declared effect annotation stays sound even under `--no-typecheck`.
def xa_fncap_pure_err_lam_p(val, bnd, funs):
    return (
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
                                                lambda body:
                                                    (
                                                        (
                                                            (
                                                                al_equal(xa_list_len(body), 2) and
                                                                (symbolp(head(body)) and (al_equal(str(head(body)), "error") and stringp(nth(1, body))))
                                                            )
                                                            if al_truthy(xa_proper_list_p(body))
                                                            else None
                                                        )
                                                        if pairp(body)
                                                        else None
                                                    )
                                            )(nth(4, val))
                                            if (xa_sb_has_p("error", funs) is None)
                                            else None
                                        )
                                        if (xa_sb_has_p("error", bnd) is None)
                                        else None
                                    )
                                    if al_equal(str(nth(2, val)), "->")
                                    else None
                                )
                                if symbolp(nth(2, val))
                                else None
                            )
                            if al_truthy(xa_fncap_stub_params_ok_p(nth(1, val)))
                            else None
                        )
                        if al_equal(string_downcase(str(head(val))), "lambda")
                        else None
                    )
                    if symbolp(head(val))
                    else None
                )
                if al_equal(xa_list_len(val), 5)
                else None
            )
            if al_truthy(xa_proper_list_p(val))
            else None
        )
        if pairp(val)
        else None
    )

# Extracts an explicit `(fn ... eff)` effect annotation from a typed `let` binding's 3-arg `(__xa_uniq _ rhs (quote T))`
# RHS, trusting it only for a literal lambda whose body the checker itself walks (or an unshadowed pure
# `(error "<msg>")` stub when `--no-typecheck` is set), never for an opaque value.
def xa_fncap_let_bnd_peff(b, notc, bnd, funs):
    if ((pairp(b) is None) or (pairp(tail(b)) is None)):
        return None
    else:
        rhs = nth(1, b)
        if (pairp(rhs) and
            symbolp(head(rhs)) and
            al_equal(str(head(rhs)), "__xa_uniq") and
            pairp(tail(rhs)) and
            pairp(tail(tail(rhs))) and
            pairp(tail(tail(tail(rhs)))) and
            pairp(nth(3, rhs)) and
            al_equal(head(nth(3, rhs)), sym("quote")) and
            pairp(tail(nth(3, rhs)))):
            pe = xa_fncap_rawt_fn_eff(nth(1, nth(3, rhs)))
            val = nth(2, rhs)
            if (pairp(val) and
                symbolp(head(val)) and
                al_equal(string_downcase(str(head(val))), "lambda") and
                ((notc is None) or
                    ((not al_eq(funs, sym("no-funs"))) and al_truthy(xa_fncap_pure_err_lam_p(val, bnd, funs))))):
                return pe
            else:
                return None
        else:
            return None

# Extends `bnd` with parallel `let` bindings, preserving typed `(fn ... eff)` annotations when typechecking is enabled.
def xa_fncap_bind_let_bnds(bnds, bnd, notc):
    if (bnds is None):
        return bnd
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            nm = str(xa_mac_bnd_var(b))
            pe = xa_fncap_let_bnd_peff(b, notc, bnd, sym("no-funs"))
            return xa_fncap_bind_let_bnds(tail(bnds), xa_fncap_put_bnd(nm, (True if (pe is None) else pe), bnd), notc)
        else:
            return xa_fncap_bind_let_bnds(tail(bnds), bnd, notc)

# Sequentially pushes `let*` initializer RHSs while extending `bnd` with explicit `(fn ... eff)` annotations when typechecking is enabled.
def xa_fncap_push_letstar_eff(bnds, bnd, stk, notc):
    if (bnds is None):
        return cons(bnd, stk)
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None)):
            return xa_fncap_push_letstar_eff(tail(bnds), bnd, stk, notc)
        else:
            s1 = cons(cons(nth(1, b), bnd), stk)
            nm = str(xa_mac_bnd_var(b))
            pe = xa_fncap_let_bnd_peff(b, notc, bnd, sym("no-funs"))
            return xa_fncap_push_letstar_eff(tail(bnds), xa_fncap_put_bnd(nm, (True if (pe is None) else pe), bnd), s1, notc)

# Effect carried by a parameter whose EFFECT-POLYMORPHIC callbacks sit INSIDE a container
# (`(list (fn (A) R !e))`, `(map K (fn (A) R !e))`, `(tuple i64 (fn (A) R !e))`), so an effectful function
# may be built into such an argument exactly as it may be passed directly, bounded by the effect the call
# site instantiates. Only the argument-checking path uses this wider search; a parameter's own binding
# keeps the narrow `xa-fncap-rawt-fn-eff` reading, and a nominal effect argument such as `(Router !e)` is
# left to the precise generic checker.
def xa_fncap_rawt_arg_eff(rawt):
    direct = xa_fncap_rawt_fn_eff(rawt)
    if (not (direct is None)):
        return direct
    elif ((pairp(rawt) is None) or (xa_proper_list_p(rawt) is None) or (symbolp(head(rawt)) is None)):
        return None
    else:
        hs = string_downcase(str(head(rawt)))
        if al_equal(hs, "fn"):
            return None
        else:
            return xa_fncap_rawt_arg_eff_list(tail(rawt), None)

# Returns the single EFFECT-POLYMORPHIC callback effect a container type's arguments agree on, `nil` when
# there is none, or `'multi` when two different ones appear (which no single positional effect can
# describe). Only an effect variable widens the escape rule: a container of concretely effectful callbacks
# keeps the historical "cannot escape as first-class value without !dyn" treatment.
def xa_fncap_rawt_arg_eff_list(xs, acc):
    if (pairp(xs) is None):
        return acc
    else:
        pe = xa_fncap_rawt_arg_eff(head(xs))
        if al_eq(pe, sym("multi")):
            return sym("multi")
        elif ((pe is None) or (nth(2, pe) is None)):
            return xa_fncap_rawt_arg_eff_list(tail(xs), acc)
        elif (acc is None):
            return xa_fncap_rawt_arg_eff_list(tail(xs), pe)
        elif al_equal(acc, pe):
            return xa_fncap_rawt_arg_eff_list(tail(xs), acc)
        else:
            return sym("multi")

# Collects `(idx . ("eff" mask evars))` entries for all effect-carrying parameters of `rawps`.
# Effect an argument at this parameter must satisfy. A direct `(fn ... eff)` annotation always counts; a
# container's element effect counts only when the callee itself declares every effect variable it names,
# because only then can the callee propagate that effect to its own caller.
def xa_fncap_param_eff(rawt, decl):
    direct = xa_fncap_rawt_fn_eff(rawt)
    if (not (direct is None)):
        return direct
    else:
        pe = xa_fncap_rawt_arg_eff(rawt)
        if (pairp(pe) and al_truthy(xa_fncap_evars_all_in_p(nth(2, pe), decl))):
            return pe
        else:
            return None

# Tests whether every effect variable name in `evs` is declared in `target`.
def xa_fncap_evars_all_in_p(evs, target):
    if (evs is None):
        return True
    elif (stringp(head(evs)) and al_truthy(xa_str_in_list_p(head(evs), target))):
        return xa_fncap_evars_all_in_p(tail(evs), target)
    else:
        return None

def xa_fncap_eff_params_loop(rawps, idx, decl, acc):
    if (rawps is None):
        return reverse(acc)
    else:
        pe = xa_fncap_param_eff(head(rawps), decl)
        return xa_fncap_eff_params_loop(tail(rawps), (idx + 1), decl, (acc if (pe is None) else cons(cons(idx, pe), acc)))

# Looks up the list of effect-annotated `(idx . eff)` parameters for `callee` from `stypes` (`nil` if none).
def xa_fncap_callee_eff_params(callee, stypes):
    if (stypes is None):
        return None
    else:
        ghit = xa_sb_get_val((" ?gfn:" + callee), stypes)
        if (ghit is None):
            return None
        else:
            return xa_fncap_eff_params_loop(head(ghit), 0, xa_sb_get_val((" ?fneffdecl:" + callee), stypes), None)

# Returns the `("eff" mask evars)` spec for positional index `idx` from an `eps` alist, or `nil`.
def xa_fncap_eff_param_at(idx, eps):
    if (eps is None):
        return None
    elif al_equal(head(head(eps)), idx):
        return tail(head(eps))
    else:
        return xa_fncap_eff_param_at(idx, tail(eps))

# Checks whether `bnd` binds `nm` to an unshadowed effect-annotated parameter `("eff" mask evars)`, returning it or `nil`.
# A `"cont"` container binding is deliberately NOT returned here: projecting a callback out of a container
# is not a call of it and not an escape of it, so every caller of this lookup keeps its previous behavior.
def xa_fncap_bnd_peff(nm, bnd):
    pe = xa_fncap_bnd_peff_any(nm, bnd)
    if ((not (pe is None)) and (xa_nth_safe(3, pe) is None)):
        return pe
    else:
        return None

# Same lookup as `xa-fncap-bnd-peff`, but container (`"cont"`) bindings count too: used only to decide
# whether a dynamic call target is effect-tracked.
def xa_fncap_bnd_peff_any(nm, bnd):
    bh = xa_avl_get(nm, bnd)
    if ((not (bh is None)) and pairp(tail(bh)) and al_equal(head(tail(bh)), "eff")):
        return tail(bh)
    else:
        return None

# Builtins that read a callback back out of a container: the effect an effect-tracked container publishes
# travels with the element, so calling that element is still an accounted dynamic call.
def xa_fncap_proj_bi_p(bn):
    return xa_str_in(
        bn,
        "car",
        "cdr",
        "at",
        "vec-ref",
        "pvec-get",
        "get",
        "get-or",
        "map-get",
        "map-get-or",
        "vec-get-or",
        "pvec-get-or",
        "list-head-or",
        "first",
        "second",
        "third",
        "last",
        "rest"
    )

# True when module function `fn` publishes an effect variable in its declared return type, EVERY such variable
# also occurs in one of its parameter types, and every callable slot of that return type is an effect-annotated
# function type (`xa-fncap-rawt-calls-eff-p`), so whatever a projection reads out of the result carries an effect
# the call site binds from an argument (a generated `Router-routes` field accessor, say). A return effect variable
# no parameter mentions is bound by nothing at a call site (`(def (get-h !e) ((r any)) -> (fn (map) map !e) ...)`),
# and an `any` or effect-less slot (`(pair (fn (i64) i64 !e) any)`) charges no effect, so neither makes a dynamic
# call through the result effect-tracked.
def xa_fncap_fn_ret_evars_p(fn, stypes):
    ghit = (None if (stypes is None) else xa_sb_get_val((" ?gfn:" + fn), stypes))
    if (ghit is None):
        return None
    else:
        revs = xa_fncap_rawt_evars([tail(ghit)], None)
        return (
            (
                xa_fncap_rawt_calls_eff_p([tail(ghit)])
                if al_truthy(xa_fncap_evars_all_in_p(revs, xa_fncap_rawt_evars(head(ghit), None)))
                else None
            )
            if (not (revs is None))
            else None
        )

# True when every component of the raw types in worklist `stk` that can hold a callable is a function type with an
# explicit effect annotation. Scalars qualify; `any`, a bare `fn`, an effect-less `(fn (A) R)`, a bare container
# name, a type parameter and a nominal type do not, since a call through such a slot charges no known effect.
def xa_fncap_rawt_calls_eff_p(stk):
    if (stk is None):
        return True
    else:
        x = head(stk)
        rem = tail(stk)
        if numberp(x):
            return xa_fncap_rawt_calls_eff_p(rem)
        elif symbolp(x):
            if al_truthy(xa_fncap_rawt_scalar_p(string_downcase(str(x)))):
                return xa_fncap_rawt_calls_eff_p(rem)
            else:
                return None
        elif ((pairp(x) is None) or (xa_proper_list_p(x) is None) or (symbolp(head(x)) is None)):
            return None
        else:
            hs = string_downcase(str(head(x)))
            if al_equal(hs, "fn"):
                if (xa_fncap_rawt_fn_eff(x) is None):
                    return None
                else:
                    return xa_fncap_rawt_calls_eff_p(rem)
            elif al_truthy(xa_str_in(hs, "list", "vec", "pvec", "pair", "tuple", "?", "or", "values", "map", "future")):
                return xa_fncap_rawt_calls_eff_p(xa_rev_prepend(tail(x), rem))
            elif al_truthy(xa_fncap_rawt_scalar_p(hs)):
                return xa_fncap_rawt_calls_eff_p(rem)
            else:
                return None

# Base type names whose values are never callable (numbers, strings, symbols, actor handles, strbuf, packed vectors).
def xa_fncap_rawt_scalar_p(s):
    return al_or(
        xa_str_in(
            s,
            "i64",
            "f64",
            "f32",
            "i32",
            "u8",
            "bool",
            "str",
            "sym",
            "nil",
            "slice",
            "strbuf",
            "pid"
        ),
        lambda: xa_str_in(s, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec")
    )

# Collects the effect variables a worklist of raw types passes as NOMINAL effect arguments (the `!e` of
# `(r (Router !e))` or `(r (Router (!e !io)))`). A function type's own effect slot is skipped: the typed-effect
# argument checks already cover a callback passed there, while nothing outside the type checker sees a nominal arg.
def xa_fncap_rawt_nom_evars(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            ev = xa_eff_token_name(x)
            return xa_fncap_rawt_nom_evars(rem, (xa_fncap_add_cap(ev, acc) if stringp(ev) else acc))
        elif ((pairp(x) is None) or (xa_proper_list_p(x) is None)):
            return xa_fncap_rawt_nom_evars(rem, acc)
        elif (symbolp(head(x)) and al_equal(string_downcase(str(head(x))), "fn")):
            ps = xa_nth_safe(1, x)
            r1 = cons(xa_nth_safe(2, x), rem)
            return xa_fncap_rawt_nom_evars((xa_rev_prepend(ps, r1) if al_truthy(xa_proper_list_p(ps)) else r1), acc)
        elif al_truthy(xa_eff_list_targ_p(x)):
            return xa_fncap_rawt_nom_evars(xa_rev_prepend(x, rem), acc)
        else:
            return xa_fncap_rawt_nom_evars(xa_rev_prepend(tail(x), rem), acc)

# True when module function `fn` declares an effect variable that one of its parameters takes as a nominal
# effect argument (`(r (Router !e))`). Only a DIRECT call lets the type checker instantiate that variable from
# the argument and charge the caller for it, so a `funcall`/`apply`/`spawn` naming `fn` is an unaccounted
# dynamic call (`(funcall dispatch io-router req)` would otherwise run the `!io` handler uncharged).
def xa_fncap_fn_nom_evars_p(fn, stypes):
    ghit = (None if (stypes is None) else xa_sb_get_val((" ?gfn:" + fn), stypes))
    return (
        al_bool((not (ghit is None))) and
        (
            al_bool((not (xa_sb_get_val((" ?fneffdecl:" + fn), stypes) is None))) and
            al_bool((not (xa_fncap_rawt_nom_evars(head(ghit), None) is None)))
        )
    )

# Tests whether a dynamic call target expression is EFFECT-TRACKED: an effect-annotated binding, a
# projection out of one, or a call to a function whose declared return type publishes an effect variable.
# The effect checker already charges the caller for such a call, so it is not the unaccounted `any`-typed
# dynamic call that `!dyn` isolation exists to catch; `xa-fncap-pass2-loop` exempts it.
def xa_fncap_eff_tracked_p(e, bnd, stypes, depth):
    if (depth > 8):
        return None
    elif symbolp(e):
        bh = xa_avl_get(str(e), bnd)
        return (
            al_bool((not (bh is None))) and
            (
                al_eq(tail(bh), sym("tracked-val")) or
                al_bool((not (xa_fncap_bnd_peff_any(str(e), bnd) is None)))
            )
        )
    elif ((pairp(e) is None) or
        (xa_proper_list_p(e) is None) or
        (symbolp(head(e)) is None) or
        (pairp(tail(e)) is None)):
        return None
    elif (not (xa_sb_has_p(str(head(e)), bnd) is None)):
        return None
    else:
        hn = string_downcase(str(head(e)))
        if al_truthy(xa_fncap_fn_ret_evars_p(hn, stypes)):
            return True
        elif al_equal(xa_bi_name(hn), "nth"):
            return xa_fncap_eff_tracked_p(xa_nth_safe(2, e), bnd, stypes, (depth + 1))
        elif al_truthy(xa_fncap_proj_bi_p(xa_bi_name(hn))):
            return xa_fncap_eff_tracked_p(nth(1, e), bnd, stypes, (depth + 1))
        else:
            return None

# Marks `bnd` as being OUTSIDE the enclosing function's return position, so an effect-polymorphic value
# escaping here is not covered by the declared return type's effect variables. Only a function whose return
# type publishes an effect variable pays for the marker, so the common path allocates nothing.
def xa_fncap_noret(bnd, effctx):
    if ((xa_nth_safe(4, effctx) is None) or (not (xa_sb_has_p(" ?noret", bnd) is None))):
        return bnd
    else:
        return xa_avl_put(" ?noret", True, bnd)

# Pure constructors that build the returned value itself (including the in-place field update a generated
# struct updater emits): return-position status propagates into their arguments and into nothing else, so a
# callback reaching the return value through one of them is still published by the declared return type.
# `values` is excluded on purpose: nothing here says WHICH component a callback lands in, and C2's
# `(values (NoBox 0) (vec-set slot 0 f))` hides `f` in the component that publishes no effect.
def xa_fncap_ret_ctor_p(hn, bnd):
    return (
        xa_str_in(
            xa_bi_name(hn),
            "list",
            "vec",
            "__xa_vec_lit",
            "cons",
            "tuple",
            "pair",
            "vec-set",
            "put",
            "map-put",
            "__xa_raw_i64_struct",
            "__xa_raw_f64_struct"
        )
        if (xa_sb_has_p(hn, bnd) is None)
        else None
    )

# Fast-guarded wrapper around `xa-fncap-eff-tracked-p` skipping the walk when neither `bnd` has effect-tracked
# bindings nor the module declares any return-effect-polymorphic functions.
def xa_fncap_eff_tracked_ctx_p(rhs, bnd, effctx):
    idx = xa_nth_safe(6, effctx)
    if ((not (idx is None)) and
        (al_at(idx, 3) is None) and
        (xa_sb_has_p(" ?has_eff_bnd", bnd) is None)):
        return None
    else:
        return xa_fncap_eff_tracked_p(rhs, bnd, nth(0, effctx), 0)

# Binding value a `let`/`let*` name takes in the capability scanner: a trusted explicit `(fn ... eff)`
# annotation when there is one, `'tracked-val` when the initializer is an effect-tracked projection (so
# calling the name later stays an accounted dynamic call), else an opaque `t`.
def xa_fncap_let_bnd_val(b, rhs, bnd, funs, effctx):
    pe = xa_fncap_let_bnd_peff(b, xa_nth_safe(3, effctx), bnd, funs)
    if (not (pe is None)):
        return pe
    elif al_truthy(xa_fncap_eff_tracked_ctx_p(rhs, bnd, effctx)):
        return sym("tracked-val")
    else:
        return True

# Verifies every effect variable in `evars` is declared in `effdecl-set` on `curfn`, raising a capability error if missing.
def xa_fncap_chk_evars_decl(evars, effdecl_set, curfn, what):
    if (evars is None):
        return True
    elif ((not (effdecl_set is None)) and al_truthy(xa_sb_has_p(head(evars), effdecl_set))):
        return xa_fncap_chk_evars_decl(tail(evars), effdecl_set, curfn, what)
    else:
        raise RuntimeError(("Capability error in " + (curfn + (": " + (what + (" requires effect !" + (head(evars) + (" not declared on " + curfn))))))))

# Formats a capability bitmask as `()`, `!cap`, or `(!c1 !c2 ...)` for effect error diagnostics.
def xa_fncap_fmt_mask_loop(cs, acc):
    if (cs is None):
        return (acc + ")")
    else:
        sep = ("" if al_equal(al_len(acc), 1) else " ")
        return xa_fncap_fmt_mask_loop(tail(cs), (acc + (sep + ("!" + head(cs)))))

# Formats a capability bitmask into readable surface syntax (`()`, `!io`, `(!io !fs)`).
def xa_fncap_fmt_mask(mask):
    if al_equal(mask, 0):
        return "()"
    else:
        cs = xa_mask_to_caps(mask)
        if (tail(cs) is None):
            return ("!" + head(cs))
        else:
            return xa_fncap_fmt_mask_loop(cs, "(")

# Tests whether any effect variable in `evs` appears in `target-list`.
def xa_fncap_any_in_list_p(evs, target_list):
    if ((evs is None) or (target_list is None)):
        return None
    elif al_truthy(xa_str_in_list_p(head(evs), target_list)):
        return True
    else:
        return xa_fncap_any_in_list_p(tail(evs), target_list)

# Classifies higher-order builtins (`spawn`=0, `xa-try`=1, `pmap`=2, `funcall`/`apply`=3, `pmap-vec`=4,
# `pfold`=5, `__xa_future`=6, `__xa_par_run`=7), stripping `__xa_b_` builtin aliases.
def xa_fncap_ho_kind(hn0):
    hn = xa_bi_name(hn0)
    if (al_len(hn) < 4):
        return None
    else:
        __xar_case_k = al_at(hn, 0)
        if al_equal(__xar_case_k, 95):
            if al_equal(hn, "__xa_future"):
                return 6
            elif al_equal(hn, "__xa_par_run"):
                return 7
            else:
                return None
        elif al_equal(__xar_case_k, 97):
            if al_equal(hn, "apply"):
                return 3
            else:
                return None
        elif al_equal(__xar_case_k, 102):
            if al_equal(hn, "funcall"):
                return 3
            else:
                return None
        elif al_equal(__xar_case_k, 112):
            if al_equal(hn, "pmap"):
                return 2
            elif al_equal(hn, "pmap-vec"):
                return 4
            elif al_equal(hn, "pfold"):
                return 5
            else:
                return None
        elif al_equal(__xar_case_k, 115):
            if al_equal(hn, "spawn"):
                return 0
            else:
                return None
        elif al_equal(__xar_case_k, 120):
            if al_equal(hn, "xa-try"):
                return 1
            else:
                return None
        else:
            return None

# Returns the capability required directly by a higher-order op (`"actors"` for `spawn`/`pmap`, `"try"` for `xa-try`).
def xa_fncap_ho_req(kind):
    if (al_equal(kind, 0) or al_equal(kind, 2)):
        return "actors"
    elif al_equal(kind, 1):
        return "try"
    else:
        return None

# Recognizes an inline `(lambda ...)` argument so higher-order calls can analyze its body directly.
def xa_fncap_is_inline_lam_p(x):
    return (pairp(x) and (symbolp(head(x)) and (al_equal(str(head(x)), "lambda") and pairp(tail(x)))))

# Identifies parallel worker forms (`pmap`, `pmap-vec`, `pfold`, `__xa_future`, `__xa_par_run`) whose
# worker must be pure.
def xa_fncap_pure_worker_kind_p(kind):
    return (
        al_equal(kind, 2) or
        (al_equal(kind, 4) or (al_equal(kind, 5) or (al_equal(kind, 6) or al_equal(kind, 7))))
    )

# Validates a worker argument passed to a parallel form, rejecting effectful builtins and `extern-c` foreign
# functions (`stypes`) and recording user fns/lambdas for purity checks.
def xa_fncap_scan_pure_arg(targ, kind, bnd, funs, stypes, st, sr):
    if (symbolp(targ) and (xa_sb_has_p(str(targ), bnd) is None)):
        tn = str(targ)
        if al_truthy(xa_sb_has_p(tn, funs)):
            return cons(xa_fncap_st_pmapfn(st, tn), sr)
        else:
            ext_p = xa_extern_c_p(tn, stypes)
            rc = ("ffi" if al_truthy(ext_p) else xa_op_required_cap(tn))
            thk = (None if al_truthy(ext_p) else xa_fncap_ho_kind(tn))
            if (not (rc is None)):
                raise RuntimeError((
    "Capability error: pmap worker function must be pure"
    if al_equal(kind, 2)
    else "Capability error: worker function must be pure"
))
            elif (al_equal(thk, 4) or al_equal(thk, 5) or al_equal(thk, 6) or al_equal(thk, 7)):
                raise RuntimeError(("Capability error: " + (tn + " cannot be used as first-class value (worker purity requires direct call)")))
            elif al_equal(thk, 2):
                raise RuntimeError("Capability error: indirect pmap call cannot verify worker purity")
            elif ((not (thk is None)) or (xa_builtin_info(tn) is None)):
                return cons(xa_fncap_st_pmaplam(st, bnd, [[sym("funcall"), None]]), sr)
            else:
                return cons(st, sr)
    elif (symbolp(targ) and (not (xa_fncap_bnd_peff(str(targ), bnd) is None))):
        pe = xa_fncap_bnd_peff(str(targ), bnd)
        if (al_equal(nth(1, pe), 0) and (nth(2, pe) is None)):
            return cons(st, sr)
        else:
            raise RuntimeError((
    "Capability error: pmap worker function must be pure"
    if al_equal(kind, 2)
    else "Capability error: worker function must be pure"
))
    elif al_truthy(xa_fncap_is_inline_lam_p(targ)):
        lh = xa_parse_lambda_hdr(tail(targ))
        _lhok = xa_chk_lam_hdr_types(lh)
        nbnd = xa_sym_set_add_list(nth(1, lh), bnd)
        lbody = nth(4, lh)
        st1 = (xa_fncap_st_uniq(st) if al_truthy(xa_uq_ps_has_uniq_p(nth(0, lh))) else st)
        st2 = (
            xa_fncap_st_uniq_bit(st1, 2)
            if (al_truthy(xa_pure_typed_binder_p(nth(0, lh))) or al_truthy(nth(2, lh)))
            else st1
        )
        return cons(xa_fncap_st_pmaplam(st2, nbnd, lbody), sr)
    else:
        return cons(xa_fncap_st_pmaplam(st, bnd, [[sym("funcall"), None]]), cons(cons(targ, bnd), sr))

# Scans every thunk inside `(__xa_par_vec ...)` for `par-let` worker purity.
def xa_fncap_scan_par_vec(elems, kind, bnd, funs, stypes, st, sr):
    if (elems is None):
        return cons(st, sr)
    else:
        res = xa_fncap_scan_pure_arg(head(elems), kind, bnd, funs, stypes, st, sr)
        return xa_fncap_scan_par_vec(tail(elems), kind, bnd, funs, stypes, head(res), tail(res))

# Analyzes higher-order calls (`spawn`, `xa-try`, `funcall`/`apply`, `pmap*`, `pfold`, `par-let`, `future`)
# for caps, indirection, and worker purity.
def xa_fncap_scan_ho(kind, args, bnd, rem, funs, st, effctx):
    st0 = xa_fncap_st_cap(st, xa_fncap_ho_req(kind))
    nbd = xa_fncap_noret(bnd, effctx)
    if (pairp(args) is None):
        if al_equal(kind, 7):
            return xa_fncap_scan_loop(rem, funs, xa_fncap_st_pmaplam(st0, bnd, [[sym("funcall"), None]]), effctx)
        else:
            return xa_fncap_scan_loop(rem, funs, st0, effctx)
    elif al_equal(kind, 7):
        a0 = head(args)
        if ((tail(args) is None) and
            pairp(a0) and
            symbolp(head(a0)) and
            al_equal(str(head(a0)), "__xa_par_vec")):
            pr = xa_fncap_scan_par_vec(tail(a0), kind, bnd, funs, nth(0, effctx), st0, rem)
            return xa_fncap_scan_loop(tail(pr), funs, head(pr), effctx)
        else:
            return xa_fncap_scan_loop(xa_push_exprs_with(nbd, rem, args), funs, xa_fncap_st_pmaplam(st0, bnd, [[sym("funcall"), None]]), effctx)
    elif al_equal(kind, 5):
        rest1 = tail(args)
        if pairp(rest1):
            sr0 = xa_push_exprs_with(nbd, rem, tail(rest1))
            p0 = xa_fncap_scan_pure_arg(head(args), kind, bnd, funs, nth(0, effctx), st0, sr0)
            p1 = xa_fncap_scan_pure_arg(head(rest1), kind, bnd, funs, nth(0, effctx), head(p0), tail(p0))
            return xa_fncap_scan_loop(tail(p1), funs, head(p1), effctx)
        else:
            p0 = xa_fncap_scan_pure_arg(head(args), kind, bnd, funs, nth(0, effctx), st0, rem)
            return xa_fncap_scan_loop(tail(p0), funs, head(p0), effctx)
    elif al_truthy(xa_fncap_pure_worker_kind_p(kind)):
        sr0 = xa_push_exprs_with(nbd, rem, tail(args))
        p0 = xa_fncap_scan_pure_arg(head(args), kind, bnd, funs, nth(0, effctx), st0, sr0)
        return xa_fncap_scan_loop(tail(p0), funs, head(p0), effctx)
    else:
        targ = head(args)
        sr = xa_push_exprs_with(nbd, rem, tail(args))
        if (symbolp(targ) and (not (xa_fncap_bnd_peff(str(targ), bnd) is None))):
            pe = xa_fncap_bnd_peff(str(targ), bnd)
            _evok = xa_fncap_chk_evars_decl(nth(2, pe), nth(2, effctx), nth(1, effctx), ("calling " + str(targ)))
            return xa_fncap_scan_loop(sr, funs, xa_fncap_st_evars(xa_fncap_st_mask(st0, nth(1, pe)), nth(2, pe)), effctx)
        elif (symbolp(targ) and (xa_sb_has_p(str(targ), bnd) is None)):
            tn = str(targ)
            if al_truthy(xa_sb_has_p(tn, funs)):
                return xa_fncap_scan_loop(sr, funs, xa_fncap_st_callee((xa_fncap_st_ind(st0) if al_truthy(xa_fncap_fn_nom_evars_p(tn, nth(0, effctx))) else st0), tn), effctx)
            else:
                ext_p = xa_extern_c_p(tn, nth(0, effctx))
                rc = ("ffi" if al_truthy(ext_p) else xa_op_required_cap(tn))
                thk = (None if al_truthy(ext_p) else xa_fncap_ho_kind(tn))
                if (not (rc is None)):
                    if al_equal(thk, 2):
                        raise RuntimeError("Capability error: indirect pmap call cannot verify worker purity")
                    else:
                        st1 = xa_fncap_st_cap(st0, rc)
                        st2 = (xa_fncap_st_ind(st1) if (al_truthy(ext_p) or (not (thk is None))) else st1)
                        return xa_fncap_scan_loop(sr, funs, st2, effctx)
                elif (al_equal(thk, 4) or al_equal(thk, 5) or al_equal(thk, 6) or al_equal(thk, 7)):
                    raise RuntimeError(("Capability error: " + (tn + " cannot be used as first-class value (worker purity requires direct call)")))
                elif ((not (thk is None)) or (xa_builtin_info(tn) is None)):
                    return xa_fncap_scan_loop(sr, funs, xa_fncap_st_ind(st0), effctx)
                else:
                    return xa_fncap_scan_loop(sr, funs, st0, effctx)
        elif al_truthy(xa_fncap_is_inline_lam_p(targ)):
            lh = xa_parse_lambda_hdr(tail(targ))
            _lhok = xa_chk_lam_hdr_types(lh)
            nbnd = xa_sym_set_add_list(nth(1, lh), bnd)
            lbody = nth(4, lh)
            st1 = (xa_fncap_st_uniq(st0) if al_truthy(xa_uq_ps_has_uniq_p(nth(0, lh))) else st0)
            st2 = xa_fncap_st_uniq_bit(st1, (10 if (al_truthy(xa_pure_typed_binder_p(nth(0, lh))) or al_truthy(nth(2, lh))) else 8))
            return xa_fncap_scan_loop(xa_push_exprs_with(nbnd, sr, lbody), funs, st2, effctx)
        else:
            return xa_fncap_scan_loop(cons(cons(targ, nbd), sr), funs, (
                xa_fncap_st_ind_tracked(st0)
                if (al_equal(kind, 3) and
                    (xa_nth_safe(3, effctx) is None) and
                    al_truthy(xa_fncap_eff_tracked_ctx_p(targ, bnd, effctx)))
                else xa_fncap_st_ind(st0)
            ), effctx)

# Checks direct call arguments against a callee's effect-annotated parameters, expanding an inline
# container constructor in an effect-checked position first so its elements are checked one by one.
def xa_fncap_scan_eff_args(callee, args, idx, eps, bnd, funs, stypes, notc, st, sr):
    ex = xa_fncap_expand_eff_args(args, idx, eps, bnd, None, None, idx)
    return xa_fncap_scan_eff_args_loop(callee, head(ex), idx, tail(ex), bnd, funs, stypes, notc, st, sr)

# Expands an inline container constructor sitting in an effect-checked argument position into its own
# elements (each inheriting the container's element effect), returning `(args . eps)` for one flat
# tail-recursive scan. The non-element parts of the constructor (a `put` receiver and key) follow the
# elements with no effect entry, so they are still scanned as ordinary arguments. Everything else is
# passed through unchanged.
def xa_fncap_expand_eff_args(args, idx, eps, bnd, aacc, eacc, nidx):
    if (args is None):
        return cons(reverse(aacc), eacc)
    else:
        a = head(args)
        pe = xa_fncap_eff_param_at(idx, eps)
        sp = (None if (pe is None) else xa_fncap_cont_split(a, bnd))
        if (not (sp is None)):
            es = head(sp)
            os = tail(sp)
            ne = xa_list_len(es)
            return xa_fncap_expand_eff_args(tail(args), (idx + 1), eps, bnd, xa_rev_prepend(os, xa_rev_prepend(es, aacc)), xa_fncap_all_eff_eps(es, nidx, pe, eacc), (nidx + (ne + xa_list_len(os))))
        else:
            return xa_fncap_expand_eff_args(tail(args), (idx + 1), eps, bnd, cons(a, aacc), (eacc if (pe is None) else cons(cons(nidx, pe), eacc)), (nidx + 1))

# Worker of `xa-fncap-scan-eff-args` partitioning already-expanded call arguments into `targs` vs normal
def xa_fncap_scan_eff_args_loop(callee, args, idx, eps, bnd, funs, stypes, notc, st, sr):
    if (args is None):
        return cons(st, sr)
    else:
        a = head(args)
        pe = xa_fncap_eff_param_at(idx, eps)
        if (pe is None):
            return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, st, cons(cons(a, bnd), sr))
        else:
            emask = nth(1, pe)
            eevars = nth(2, pe)
            ecnt = xa_nth_safe(3, pe)
            if ((a is None) or numberp(a) or stringp(a)):
                return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, st, sr)
            elif al_truthy(xa_fncap_is_inline_lam_p(a)):
                lh = xa_parse_lambda_hdr(tail(a))
                _lhok = xa_chk_lam_hdr_types(lh)
                nbnd = xa_sym_set_add_list(nth(1, lh), bnd)
                st1 = (xa_fncap_st_uniq(st) if al_truthy(xa_uq_ps_has_uniq_p(nth(0, lh))) else st)
                st2 = (
                    xa_fncap_st_uniq_bit(st1, 2)
                    if (al_truthy(xa_pure_typed_binder_p(nth(0, lh))) or al_truthy(nth(2, lh)))
                    else st1
                )
                st3 = xa_fncap_st_targ(st2, [callee, emask, eevars, sym("lam"), [nbnd, nth(4, lh)], ecnt])
                return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, st3, sr)
            elif (symbolp(a) and (not (xa_fncap_bnd_peff(str(a), bnd) is None))):
                st1 = xa_fncap_st_targ(st, [callee, emask, eevars, sym("peff"), xa_fncap_bnd_peff(str(a), bnd), ecnt])
                return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, st1, sr)
            elif (symbolp(a) and (xa_sb_has_p(str(a), bnd) is None)):
                sn = str(a)
                if al_truthy(xa_sb_has_p(sn, funs)):
                    return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, (xa_fncap_st_targ(xa_fncap_st_callee(xa_fncap_st_ind(st), sn), [callee, emask, eevars, sym("dyn"), None, ecnt]) if (not (xa_fncap_callee_eff_params(sn, stypes) is None)) else (xa_fncap_st_targ(xa_fncap_st_ind(st), [callee, emask, eevars, sym("dyn"), None, ecnt]) if ((not (stypes is None)) and (not (xa_sb_get_val((" ?fneffdecl:" + sn), stypes) is None))) else xa_fncap_st_targ(st, [callee, emask, eevars, sym("fn"), sn, ecnt]))), sr)
                elif (not (xa_builtin_info(xa_bi_name(sn)) is None)):
                    ext_p = xa_extern_c_p(sn, stypes)
                    rc = ("ffi" if al_truthy(ext_p) else xa_op_required_cap(sn))
                    thk = (None if al_truthy(ext_p) else xa_fncap_ho_kind(sn))
                    bm = (0 if (rc is None) else xa_cap_one_mask(rc))
                    if (al_equal(thk, 2) or
                        al_equal(thk, 4) or
                        al_equal(thk, 5) or
                        al_equal(thk, 6) or
                        al_equal(thk, 7)):
                        raise RuntimeError(("Capability error: " + (sn + " cannot be used as first-class value (worker purity requires direct call)")))
                    elif (not (thk is None)):
                        return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, xa_fncap_st_targ(xa_fncap_st_mask(xa_fncap_st_ind(st), bm), [callee, emask, eevars, sym("dyn"), None, ecnt]), sr)
                    else:
                        return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, xa_fncap_st_targ(st, [callee, emask, eevars, sym("bi"), cons(sn, bm), ecnt]), sr)
                else:
                    return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, xa_fncap_st_targ(xa_fncap_st_ind(st), [callee, emask, eevars, sym("dyn"), None, ecnt]), cons(cons(a, bnd), sr))
            else:
                return xa_fncap_scan_eff_args_loop(callee, tail(args), (idx + 1), eps, bnd, funs, stypes, notc, xa_fncap_st_targ((
                    xa_fncap_st_ind_tracked(st)
                    if ((notc is None) and al_truthy(xa_fncap_eff_tracked_p(a, bnd, stypes, 0)))
                    else xa_fncap_st_ind(st)
                ), [callee, emask, eevars, sym("dyn"), None, ecnt]), cons(cons(a, bnd), sr))

# Classifies an inline container constructor argument whose elements land in a parameter whose element
# type carries the callee's effect: `1` for a `list`/`vec` literal (every argument is an element), `2` for
# a `put`/`map-put` insertion (only the value is), `0` for anything else.
def xa_fncap_cont_kind(a, bnd):
    if ((pairp(a) is None) or
        (symbolp(head(a)) is None) or
        (xa_proper_list_p(a) is None) or
        (pairp(tail(a)) is None) or
        (not (xa_sb_has_p(str(head(a)), bnd) is None))):
        return 0
    else:
        bn = xa_bi_name(str(head(a)))
        if al_truthy(xa_str_in(bn, "list", "vec", "__xa_vec_lit")):
            return 1
        elif (al_truthy(xa_str_in(bn, "put", "map-put")) and al_equal(xa_list_len(tail(a)), 3)):
            return 2
        else:
            return 0

# Recognizes an inline container constructor argument (`(list ...)`, `(vec ...)`, `#(...)`,
# `(put m k v)`) whose elements land in a parameter whose element type carries the callee's effect, so
# each element is checked against that effect instead of counting as an unconstrained escape.
def xa_fncap_container_ctor_p(a, bnd):
    return al_bool((xa_fncap_cont_kind(a, bnd) > 0))

# Tags each argument of a `list`/`vec` literal as an element candidate for `xa-fncap-cont-split-loop`.
def xa_fncap_cont_items(xs, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    else:
        return xa_fncap_cont_items(tail(xs), cons(cons(head(xs), True), acc))

# Worklist flattening nested container constructors into `(elems . others)`: an item marked an element
# candidate becomes an element unless it is itself a container, in which case its own parts are queued.
# `n` bounds the work so a pathological literal cannot blow up the scan; exceeding it gives up (`nil`),
# which leaves the argument opaque exactly as before this expansion existed.
def xa_fncap_cont_split_loop(stk, bnd, elems, others, n):
    if (stk is None):
        return cons(reverse(elems), reverse(others))
    elif (n > 512):
        return None
    else:
        it = head(stk)
        x = head(it)
        rem = tail(stk)
        k = xa_fncap_cont_kind(x, bnd)
        if al_equal(k, 1):
            return xa_fncap_cont_split_loop(xa_append_fast(xa_fncap_cont_items(tail(x), None), rem), bnd, elems, others, (n + 1))
        elif al_equal(k, 2):
            as_ = tail(x)
            return xa_fncap_cont_split_loop(cons(cons(nth(0, as_), None), cons(cons(nth(1, as_), None), cons(cons(nth(2, as_), True), rem))), bnd, elems, others, (n + 1))
        elif (tail(it) is None):
            return xa_fncap_cont_split_loop(rem, bnd, elems, cons(x, others), (n + 1))
        else:
            return xa_fncap_cont_split_loop(rem, bnd, cons(x, elems), others, (n + 1))

# Splits a container-constructor argument into the element expressions that inherit the parameter's
# element effect and the remaining sub-expressions that stay ordinary arguments, flattening nested
# containers so `(list (list io-fn))` and `(put (make-map) "k" io-fn)` are checked element by element.
# Returns `(elems . others)`, or `nil` when the argument is not a container constructor.
def xa_fncap_cont_split(a, bnd):
    if (xa_fncap_container_ctor_p(a, bnd) is None):
        return None
    else:
        return xa_fncap_cont_split_loop([cons(a, True)], bnd, None, None, 0)

# Prepends onto `acc` a positional effect entry for EVERY element of a container constructor, each
# carrying the element effect `pe` of the parameter the container flows into, tagged `"cont"` so the
# module-wide laundering check can tell a closure built into a container from one passed directly.
def xa_fncap_all_eff_eps(xs, idx, pe, acc):
    if (xs is None):
        return acc
    else:
        return xa_fncap_all_eff_eps(tail(xs), (idx + 1), pe, cons(cons(idx, ["eff", nth(1, pe), nth(2, pe), "cont"]), acc))

# Returns `(name . eps)` when the target of a `funcall`/`apply`/`spawn` is an unshadowed user function with
# effect-typed callback parameters (whose arguments must be checked like a direct call's), else `nil`.
def xa_fncap_cb_target(args, bnd, funs, stypes):
    if (pairp(args) and
        symbolp(head(args)) and
        (not (head(args) is None)) and
        (xa_sb_has_p(str(head(args)), bnd) is None)):
        tn = str(head(args))
        if al_truthy(xa_sb_has_p(tn, funs)):
            eps = xa_fncap_callee_eff_params(tn, stypes)
            if (eps is None):
                return None
            else:
                return cons(tn, eps)
        else:
            return None
    else:
        return None

# Records an unchecked dynamic (`'dyn`, plus `ind`) argument for every effect-typed parameter at index >= `from`
# (the ones an `apply`/`spawn` feeds from a runtime list).
def xa_fncap_dyn_eff_params(callee, eps, from_, st):
    if (eps is None):
        return st
    elif (head(head(eps)) >= from_):
        pe = tail(head(eps))
        return xa_fncap_dyn_eff_params(callee, tail(eps), from_, xa_fncap_st_targ(xa_fncap_st_ind(st), [callee, nth(1, pe), nth(2, pe), sym("dyn"), None]))
    else:
        return xa_fncap_dyn_eff_params(callee, tail(eps), from_, st)

# Scans `(funcall F a ...)`, `(apply F a ... xs)` or `(spawn F xs)` for a user function F with effect-typed
# callback parameters: positional arguments get the direct-call typed-effect checks, list-fed ones count as `'dyn`.
def xa_fncap_scan_ho_cb(bn, cbt, args, bnd, rem, funs, st, effctx):
    tn = head(cbt)
    eps = tail(cbt)
    rest = tail(args)
    nrest = xa_list_len(rest)
    abnd = xa_fncap_noret(bnd, effctx)
    npos = (nrest if al_equal(bn, "funcall") else ((nrest - 1) if (al_equal(bn, "apply") and (nrest > 0)) else 0))
    td = xa_take_drop(rest, npos, None)
    pr = xa_fncap_scan_eff_args(tn, head(td), 0, eps, abnd, funs, nth(0, effctx), xa_nth_safe(3, effctx), xa_fncap_st_callee(st, tn), xa_push_exprs_with(abnd, rem, tail(td)))
    st1 = (head(pr) if al_equal(bn, "funcall") else xa_fncap_dyn_eff_params(tn, eps, npos, head(pr)))
    st2 = (xa_fncap_st_ind(st1) if al_truthy(xa_fncap_fn_nom_evars_p(tn, nth(0, effctx))) else st1)
    return xa_fncap_scan_loop(tail(pr), funs, st2, effctx)

# Pushes only compound expressions and symbols from `xs` paired with `bnd` onto the capability scan stack,
# skipping inert literals (numbers, strings, `nil`, `t`, floats).
def xa_fncap_push_exprs(bnd, acc, xs):
    if (xs is None):
        return acc
    else:
        x = head(xs)
        return xa_fncap_push_exprs(bnd, (cons(cons(x, bnd), acc) if (pairp(x) or symbolp(x)) else acc), tail(xs))

# Sets `hasu` bit 16 on capability scan state `st` when `nm` names a function with `!unique` parameters in `fidx`.
def xa_fncap_mark_uq_name(st, nm, effctx):
    idx = xa_nth_safe(6, effctx)
    if ((idx is None) or (al_len(idx) < 5)):
        return st
    else:
        up = al_at(idx, 4)
        if (up is None):
            return st
        elif (nm in head(up)):
            return xa_fncap_st_uniq_bit(st, 16)
        elif (al_truthy(xa_str_has_upper_p(nm, 0, al_len(nm))) and (string_downcase(nm) in tail(up))):
            return xa_fncap_st_uniq_bit(st, 16)
        else:
            return st

# True when any name in list `nms` matches an entry in string-keyed uniqueness table `up` `(exact-map . low-map)`.
def xa_fncap_names_in_up_p(nms, up):
    if (nms is None):
        return None
    else:
        nm = head(nms)
        if ((nm in head(up)) or
            (al_truthy(xa_str_has_upper_p(nm, 0, al_len(nm))) and (string_downcase(nm) in tail(up)))):
            return True
        else:
            return xa_fncap_names_in_up_p(tail(nms), up)

# True when any typed-effect argument in `targs` (recursing into `'lamrec`) references a `!unique`-param function in `up`.
def xa_fncap_targs_in_up_p(stk, up):
    if (stk is None):
        return None
    else:
        ta = head(stk)
        rem = tail(stk)
        kind = nth(3, ta)
        aval = nth(4, ta)
        if al_eq(kind, sym("fn")):
            if ((aval in head(up)) or
                (al_truthy(xa_str_has_upper_p(aval, 0, al_len(aval))) and (string_downcase(aval) in tail(up)))):
                return True
            else:
                return xa_fncap_targs_in_up_p(rem, up)
        elif al_eq(kind, sym("lamrec")):
            return xa_fncap_targs_in_up_p(xa_append_fast(nth(9, aval), rem), up)
        else:
            return xa_fncap_targs_in_up_p(rem, up)

# Builds a string-keyed `(exact-map . low-map)` of `!unique`-parameter function names from `utbl` for fused scanning.
def xa_fncap_build_upstr_loop(ks, utbl, em, lm):
    if (ks is None):
        if al_num_eq(al_len(em), 0):
            return None
        else:
            return cons(em, lm)
    else:
        fn = head(ks)
        uhit = xa_sb_get_val(fn, utbl)
        if (pairp(uhit) and (not (head(uhit) is None))):
            return xa_fncap_build_upstr_loop(tail(ks), utbl, map_put(em, fn, True), map_put(lm, string_downcase(fn), True))
        else:
            return xa_fncap_build_upstr_loop(tail(ks), utbl, em, lm)

# Builds the string-keyed `!unique`-parameter set from `utbl`'s `" ?uq_pfns"` list (falling back to all `utbl` keys).
def xa_fncap_build_upstr(utbl):
    if (utbl is None):
        return None
    else:
        pfns = xa_sb_get_val(" ?uq_pfns", utbl)
        if (not (pfns is None)):
            return xa_fncap_build_upstr_loop(pfns, utbl, {}, {})
        else:
            return xa_fncap_build_upstr_loop(map_keys(utbl), utbl, {}, {})

# True when capability summary `rec1` needs uniqueness checking (uses `with-arena`/`__xa_uniq`/unique lambda or
# references any `!unique`-parameter function via calls, escapes, parallel workers, or typed-effect args).
def xa_fncap_rec_needs_uq_p(rec1, fidx):
    h = nth(9, rec1)
    if (not al_num_eq((h & 17), 0)):
        return True
    elif ((fidx is None) or (al_len(fidx) < 5) or (al_at(fidx, 4) is None)):
        return None
    else:
        up = al_at(fidx, 4)
        return al_or(
            xa_fncap_names_in_up_p(nth(2, rec1), up),
            lambda: al_or(
                xa_fncap_names_in_up_p(nth(6, rec1), up),
                lambda: (xa_fncap_targs_in_up_p(nth(10, rec1), up) if (not (nth(10, rec1) is None)) else None)
            )
        )

# Scans a non-special call form `(hn args...)`, validating `xa-try` thunk arity, higher-order calls,
# `extern-c` calls, local effect variables, and callee typed-effect arguments.
def xa_fncap_scan_call(hn, args, bnd, rem, funs, st, effctx):
    abnd = (
        bnd
        if ((xa_nth_safe(4, effctx) is None) or al_truthy(xa_fncap_ret_ctor_p(hn, bnd)))
        else xa_fncap_noret(bnd, effctx)
    )
    s1 = xa_fncap_push_exprs(abnd, rem, args)
    st_2 = xa_fncap_mark_uq_name(st, hn, effctx)
    if ((al_equal(hn, "__xa_b_xa-try") or
            (al_equal(hn, "xa-try") and
                (xa_sb_has_p(hn, bnd) is None) and
                (xa_sb_get_val(hn, funs) is None) and
                (xa_extern_c_p(hn, nth(0, effctx)) is None))) and
        pairp(args) and
        (tail(args) is None) and
        al_truthy(xa_fncap_is_inline_lam_p(head(args))) and
        pairp(head(tail(head(args))))):
        raise RuntimeError(("Type error: xa-try expects a 0-argument thunk, got " + (str(xa_list_len(head(tail(head(args))))) + "-arg lambda")))
    elif (al_equal(hn, "__xa_par_run") or al_equal(hn, "__xa_future")):
        return xa_fncap_scan_ho(xa_fncap_ho_kind(hn), args, bnd, rem, funs, st_2, effctx)
    elif (al_equal(hn, "__xa_par_vec") or al_equal(hn, "__xa_par_ref")):
        return xa_fncap_scan_loop(s1, funs, st_2, effctx)
    else:
        bh = xa_avl_get(hn, bnd)
        if (not (bh is None)):
            bv = tail(bh)
            if (pairp(bv) and al_equal(head(bv), "eff") and (xa_nth_safe(3, bv) is None)):
                _evok = xa_fncap_chk_evars_decl(nth(2, bv), nth(2, effctx), nth(1, effctx), ("calling " + hn))
                st1 = xa_fncap_st_evars(xa_fncap_st_mask(st_2, nth(1, bv)), nth(2, bv))
                return xa_fncap_scan_loop(s1, funs, st1, effctx)
            elif al_eq(bv, sym("local-lam")):
                return xa_fncap_scan_loop(s1, funs, st_2, effctx)
            else:
                return xa_fncap_scan_loop(s1, funs, xa_fncap_st_ind(st_2), effctx)
        elif al_truthy(xa_extern_c_p(hn, nth(0, effctx))):
            return xa_fncap_scan_loop(s1, funs, xa_fncap_st_cap(st_2, "ffi"), effctx)
        else:
            frec = xa_sb_get_val(hn, funs)
            if (not (frec is None)):
                if al_num_eq(xa_list_len(args), nth(1, frec)):
                    st1 = xa_fncap_st_callee(st_2, hn)
                    idx = xa_nth_safe(6, effctx)
                    eps = (
                        (lambda epm: (None if (epm is None) else epm.get(hn)))(al_at(idx, 2))
                        if (not (idx is None))
                        else xa_fncap_callee_eff_params(hn, nth(0, effctx))
                    )
                    if (eps is None):
                        return xa_fncap_scan_loop(s1, funs, st1, effctx)
                    else:
                        pr = xa_fncap_scan_eff_args(hn, args, 0, eps, abnd, funs, nth(0, effctx), xa_nth_safe(3, effctx), st1, rem)
                        return xa_fncap_scan_loop(tail(pr), funs, head(pr), effctx)
                else:
                    return xa_fncap_scan_loop(s1, funs, xa_fncap_st_ind(st_2), effctx)
            else:
                hk = xa_fncap_ho_kind(hn)
                cbt = (
                    xa_fncap_cb_target(args, bnd, funs, nth(0, effctx))
                    if (al_equal(hk, 0) or al_equal(hk, 3))
                    else None
                )
                if (not (cbt is None)):
                    return xa_fncap_scan_ho_cb(xa_bi_name(hn), cbt, args, bnd, rem, funs, xa_fncap_st_cap(st_2, xa_fncap_ho_req(hk)), effctx)
                elif (not (hk is None)):
                    return xa_fncap_scan_ho(hk, args, bnd, rem, funs, st_2, effctx)
                else:
                    bn = xa_bi_name(hn)
                    s2 = (
                        rem
                        if ((al_equal(bn, "null") or al_equal(bn, "not") or al_equal(bn, "functionp")) and
                            pairp(args) and
                            (tail(args) is None) and
                            symbolp(head(args)) and
                            al_truthy(xa_sb_has_p(" ?has_eff_bnd", bnd)) and
                            (not (xa_fncap_bnd_peff(str(head(args)), bnd) is None)))
                        else s1
                    )
                    return xa_fncap_scan_loop(s2, funs, xa_fncap_st_cap(st_2, xa_op_call_required_cap(hn, args)), effctx)

# Tests whether symbol name `nm` appears in a list of binding symbols `syms`.
def xa_fncap_sym_in_list_p(nm, syms):
    if (syms is None):
        return None
    elif (symbolp(head(syms)) and al_equal(str(head(syms)), nm)):
        return True
    else:
        return xa_fncap_sym_in_list_p(nm, tail(syms))

# Counts bindings in `bnds` whose bound variable name equals `nm` to detect duplicate parallel `let` binders.
def xa_fncap_dup_bnd_p(nm, bnds, cnt):
    if (pairp(bnds) is None):
        return al_bool((cnt > 1))
    elif (pairp(head(bnds)) and
        symbolp(xa_mac_bnd_var(head(bnds))) and
        al_equal(str(xa_mac_bnd_var(head(bnds))), nm)):
        return xa_fncap_dup_bnd_p(nm, tail(bnds), (cnt + 1))
    else:
        return xa_fncap_dup_bnd_p(nm, tail(bnds), cnt)

# Tests whether any parameter spec in a lambda's `rawps` carries an explicit `(fn ... eff)` effect annotation.
def xa_fncap_lam_has_eff_param_p(rawps):
    if (pairp(rawps) is None):
        return None
    elif (pairp(head(rawps)) and
        pairp(tail(head(rawps))) and
        (not (xa_fncap_rawt_fn_eff(nth(1, head(rawps))) is None))):
        return True
    else:
        return xa_fncap_lam_has_eff_param_p(tail(rawps))

# Pushes every RHS of a `let` binding list onto the direct-call escape-check stack, returning `'bad` on malformed entries.
def xa_fncap_direct_push_let_rhss(bnds, in_lam, stk):
    if (bnds is None):
        return stk
    elif (pairp(bnds) is None):
        return sym("bad")
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None)):
            return sym("bad")
        else:
            return xa_fncap_direct_push_let_rhss(tail(bnds), in_lam, cons(cons(nth(1, b), in_lam), stk))

# Checks whether any binding in a `let` binding list shadows `nm`, returning `'bad` on malformed binding lists.
def xa_fncap_direct_let_shadows_p(bnds, nm):
    if (bnds is None):
        return None
    elif (pairp(bnds) is None):
        return sym("bad")
    elif ((pairp(head(bnds)) is None) or (symbolp(xa_mac_bnd_var(head(bnds))) is None)):
        return sym("bad")
    elif al_equal(str(xa_mac_bnd_var(head(bnds))), nm):
        return True
    else:
        return xa_fncap_direct_let_shadows_p(tail(bnds), nm)

# Sequentially pushes `let*` RHSs (and `body` if `nm` is never shadowed) onto the direct-call escape-check stack.
def xa_fncap_direct_push_letstar(bnds, body, nm, in_lam, stk):
    if (bnds is None):
        return xa_push_exprs_with(in_lam, stk, body)
    elif (pairp(bnds) is None):
        return sym("bad")
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None) or (symbolp(xa_mac_bnd_var(b)) is None)):
            return sym("bad")
        else:
            s1 = cons(cons(nth(1, b), in_lam), stk)
            if al_equal(str(xa_mac_bnd_var(b)), nm):
                return s1
            else:
                return xa_fncap_direct_push_letstar(tail(bnds), body, nm, in_lam, s1)

# Pushes all `cond` clause expressions onto the direct-call escape-check stack, returning `'bad` on malformed clauses.
def xa_fncap_direct_push_cond(cls, in_lam, stk):
    if (cls is None):
        return stk
    elif ((pairp(cls) is None) or (pairp(head(cls)) is None) or (xa_proper_list_p(head(cls)) is None)):
        return sym("bad")
    else:
        return xa_fncap_direct_push_cond(tail(cls), in_lam, xa_push_exprs_with(in_lam, stk, head(cls)))

# Pushes all `case` clause bodies (skipping key datums) onto the direct-call escape-check stack, returning `'bad` on malformed clauses.
def xa_fncap_direct_push_case(cls, in_lam, stk):
    if (cls is None):
        return stk
    elif ((pairp(cls) is None) or (pairp(head(cls)) is None) or (xa_proper_list_p(head(cls)) is None)):
        return sym("bad")
    else:
        return xa_fncap_direct_push_case(tail(cls), in_lam, xa_push_exprs_with(in_lam, stk, tail(head(cls))))

# Explicit-stack escape verifier proving local binding `nm` is never mutated, never captured by any nested `lambda`,
# and never referenced outside direct same-level call head position `(nm arg ...)`.
def xa_fncap_var_direct_loop(stk, nm):
    if (stk is None):
        return True
    else:
        it = head(stk)
        rem = tail(stk)
        expr = head(it)
        in_lam = tail(it)
        if symbolp(expr):
            if al_equal(str(expr), nm):
                return None
            else:
                return xa_fncap_var_direct_loop(rem, nm)
        elif (pairp(expr) is None):
            return xa_fncap_var_direct_loop(rem, nm)
        elif (xa_proper_list_p(expr) is None):
            return None
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_fncap_var_direct_loop(xa_push_exprs_with(in_lam, rem, expr), nm)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_fncap_var_direct_loop(rem, nm)
                elif al_equal(__xar_case_k, sym("let")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        s1 = xa_fncap_direct_push_let_rhss(head(args), in_lam, rem)
                        sh = xa_fncap_direct_let_shadows_p(head(args), nm)
                        if (al_eq(s1, sym("bad")) or al_eq(sh, sym("bad"))):
                            return None
                        else:
                            return xa_fncap_var_direct_loop((s1 if al_truthy(sh) else xa_push_exprs_with(in_lam, s1, tail(args))), nm)
                elif al_equal(__xar_case_k, sym("let*")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return None
                    else:
                        s1 = xa_fncap_direct_push_letstar(head(args), tail(args), nm, in_lam, rem)
                        if al_eq(s1, sym("bad")):
                            return None
                        else:
                            return xa_fncap_var_direct_loop(s1, nm)
                elif al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")):
                    if ((pairp(args) is None) or
                        (pairp(tail(args)) is None) or
                        (pairp(tail(tail(args))) is None) or
                        (xa_proper_list_p(head(args)) is None)):
                        return None
                    else:
                        sh = xa_fncap_sym_in_list_p(nm, xa_pure_param_names(head(args), None))
                        s1 = cons(
                            cons(nth(1, args), in_lam),
                            (rem if al_truthy(sh) else xa_push_exprs_with(in_lam, rem, tail(tail(args))))
                        )
                        return xa_fncap_var_direct_loop(s1, nm)
                elif al_equal(__xar_case_k, sym("lambda")):
                    if (pairp(args) is None):
                        return None
                    else:
                        lh = xa_parse_lambda_hdr(args)
                        if al_truthy(xa_fncap_sym_in_list_p(nm, nth(1, lh))):
                            return xa_fncap_var_direct_loop(rem, nm)
                        else:
                            return xa_fncap_var_direct_loop(xa_push_exprs_with(True, rem, nth(4, lh)), nm)
                elif al_equal(__xar_case_k, sym("cond")):
                    s1 = xa_fncap_direct_push_cond(args, in_lam, rem)
                    if al_eq(s1, sym("bad")):
                        return None
                    else:
                        return xa_fncap_var_direct_loop(s1, nm)
                elif al_equal(__xar_case_k, sym("case")):
                    if (pairp(args) is None):
                        return None
                    else:
                        s1 = xa_fncap_direct_push_case(tail(args), in_lam, cons(cons(head(args), in_lam), rem))
                        if al_eq(s1, sym("bad")):
                            return None
                        else:
                            return xa_fncap_var_direct_loop(s1, nm)
                elif al_equal(__xar_case_k, sym("if")) or al_equal(__xar_case_k, sym("and")) or al_equal(__xar_case_k, sym("or")) or al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("catch-return")) or al_equal(__xar_case_k, sym("return-val")) or al_equal(__xar_case_k, sym("values")) or al_equal(__xar_case_k, sym("with-arena")):
                    return xa_fncap_var_direct_loop(xa_push_exprs_with(in_lam, rem, args), nm)
                else:
                    hn = str(hd)
                    if al_equal(hn, "__xa_vec_lit"):
                        return xa_fncap_var_direct_loop(rem, nm)
                    elif al_equal(hn, "__xa_setq"):
                        if ((pairp(args) is None) or (pairp(tail(args)) is None) or (symbolp(head(args)) is None)):
                            return None
                        elif al_equal(str(head(args)), nm):
                            return None
                        else:
                            return xa_fncap_var_direct_loop(cons(cons(nth(1, args), in_lam), rem), nm)
                    elif al_equal(hn, "__xa_uniq"):
                        if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                            return None
                        else:
                            return xa_fncap_var_direct_loop(cons(cons(nth(1, args), in_lam), rem), nm)
                    elif al_equal(hn, "__xa_while"):
                        return xa_fncap_var_direct_loop(xa_push_exprs_with(in_lam, rem, args), nm)
                    elif al_equal(hn, nm):
                        if al_truthy(in_lam):
                            return None
                        else:
                            return xa_fncap_var_direct_loop(xa_push_exprs_with(in_lam, rem, args), nm)
                    else:
                        return xa_fncap_var_direct_loop(xa_push_exprs_with(in_lam, rem, args), nm)

# Processes parallel `let` bindings for `xa-fncap-scan-loop`: inlines non-escaping local lambda bodies directly into
# the enclosing scan state (binding `'local-lam` in `nbnd`) so direct calls require no `!dyn`. An initializer is
# scanned outside return position, and a name bound to an effect-tracked projection keeps that status.
def xa_fncap_scan_let_bnds(bnds, allb, body, obnd, nbnd, funs, st, stk, effctx):
    if (pairp(bnds) is None):
        return [nbnd, st, stk]
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None)):
            return xa_fncap_scan_let_bnds(tail(bnds), allb, body, obnd, nbnd, funs, st, stk, effctx)
        else:
            v0 = head(b)
            rhs = nth(1, b)
            nm = str(xa_mac_bnd_var(b))
            if (symbolp(v0) and
                (not (v0 is None)) and
                (tail(tail(b)) is None) and
                al_truthy(xa_fncap_is_inline_lam_p(rhs)) and
                (xa_fncap_dup_bnd_p(nm, allb, 0) is None) and
                al_truthy((
                    lambda lh:
                        (
                            xa_fncap_var_direct_loop(xa_push_exprs_with(None, None, body), nm)
                            if (xa_fncap_lam_has_eff_param_p(nth(0, lh)) is None)
                            else None
                        )
                )(xa_parse_lambda_hdr(tail(rhs))))):
                lh = xa_parse_lambda_hdr(tail(rhs))
                lbnd = xa_fncap_bind_lam_params(nth(0, lh), obnd)
                st1 = (xa_fncap_st_uniq(st) if al_truthy(xa_uq_ps_has_uniq_p(nth(0, lh))) else st)
                st2 = xa_fncap_st_uniq_bit(st1, (10 if (al_truthy(xa_pure_typed_binder_p(nth(0, lh))) or al_truthy(nth(2, lh))) else 8))
                stk1 = xa_push_exprs_with(lbnd, stk, nth(4, lh))
                return xa_fncap_scan_let_bnds(tail(bnds), allb, body, obnd, xa_avl_put(nm, sym("local-lam"), nbnd), funs, st2, stk1, effctx)
            else:
                return xa_fncap_scan_let_bnds(tail(bnds), allb, body, obnd, xa_fncap_put_bnd(nm, xa_fncap_let_bnd_val(b, rhs, obnd, funs, effctx), nbnd), funs, st, cons(cons(rhs, xa_fncap_noret(obnd, effctx)), stk), effctx)

# Processes sequential `let*` bindings for `xa-fncap-scan-loop`, inlining non-escaping local lambda bodies directly
# into the enclosing scan state (binding `'local-lam`) when remaining bindings and body only direct-call it.
def xa_fncap_scan_letstar_bnds(bnds, body, cbnd, funs, st, stk, effctx):
    if (pairp(bnds) is None):
        return [cbnd, st, stk]
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None)):
            return xa_fncap_scan_letstar_bnds(tail(bnds), body, cbnd, funs, st, stk, effctx)
        else:
            v0 = head(b)
            rhs = nth(1, b)
            nm = str(xa_mac_bnd_var(b))
            tail_2 = tail(bnds)
            if (symbolp(v0) and
                (not (v0 is None)) and
                (tail(tail(b)) is None) and
                al_truthy(xa_fncap_is_inline_lam_p(rhs)) and
                al_truthy((
                    lambda lh:
                        (
                            (
                                lambda s0:
                                    (xa_fncap_var_direct_loop(s0, nm) if (not al_eq(s0, sym("bad"))) else None)
                            )(xa_fncap_direct_push_letstar(tail_2, body, nm, None, None))
                            if (xa_fncap_lam_has_eff_param_p(nth(0, lh)) is None)
                            else None
                        )
                )(xa_parse_lambda_hdr(tail(rhs))))):
                lh = xa_parse_lambda_hdr(tail(rhs))
                lbnd = xa_fncap_bind_lam_params(nth(0, lh), cbnd)
                st1 = (xa_fncap_st_uniq(st) if al_truthy(xa_uq_ps_has_uniq_p(nth(0, lh))) else st)
                st2 = xa_fncap_st_uniq_bit(st1, (10 if (al_truthy(xa_pure_typed_binder_p(nth(0, lh))) or al_truthy(nth(2, lh))) else 8))
                stk1 = xa_push_exprs_with(lbnd, stk, nth(4, lh))
                return xa_fncap_scan_letstar_bnds(tail_2, body, xa_avl_put(nm, sym("local-lam"), cbnd), funs, st2, stk1, effctx)
            else:
                return xa_fncap_scan_letstar_bnds(tail_2, body, xa_fncap_put_bnd(nm, xa_fncap_let_bnd_val(b, rhs, cbnd, funs, effctx), cbnd), funs, st, cons(cons(rhs, xa_fncap_noret(cbnd, effctx)), stk), effctx)

# Component types of a declared `(values T0 T1 ...)` return type, or `nil` for any other return type.
def xa_fncap_values_comps(rawret):
    if (pairp(rawret) and
        al_truthy(xa_proper_list_p(rawret)) and
        symbolp(head(rawret)) and
        al_equal(string_downcase(str(head(rawret))), "values")):
        return tail(rawret)
    else:
        return None

# Pushes the operands of a `(values ...)`, keeping return-position status only on the components whose
# declared return-type slot publishes an effect variable. C2 hid an effectful callback in the `(vec any)`
# component of a `(values (Box !e) (vec any))` return, which publishes none and must not be covered.
def xa_fncap_push_values_loop(args, idx, comps, bnd, nbnd, stk):
    if (pairp(args) is None):
        return stk
    else:
        return xa_fncap_push_values_loop(tail(args), (idx + 1), comps, bnd, nbnd, cons(
            cons(head(args), (nbnd if (xa_fncap_rawt_evars([xa_nth_safe(idx, comps)], None) is None) else bnd)),
            stk
        ))

# Entry point of `xa-fncap-push-values-loop`, skipped when the function publishes no effect variable at all.
def xa_fncap_push_values(args, bnd, rem, effctx):
    if (xa_nth_safe(4, effctx) is None):
        return xa_push_exprs_with(bnd, rem, args)
    else:
        return xa_fncap_push_values_loop(args, 0, xa_fncap_values_comps(xa_nth_safe(5, effctx)), bnd, xa_fncap_noret(bnd, effctx), rem)

# Explicit-stack per-function capability/effect scanner tracking caps, callees, escapes (escaping `!e` callbacks need
# `!e` declared), parallel workers, typed-effect args, and `!T`/typed binders (alias-expanded `!` binders rejected).
def xa_fncap_scan_loop(stk, funs, st, effctx):
    if (stk is None):
        return st
    else:
        it = head(stk)
        rem = tail(stk)
        expr = head(it)
        bnd = tail(it)
        if symbolp(expr):
            nm = str(expr)
            bh = xa_avl_get(nm, bnd)
            if (bh is None):
                if (((al_len(nm) > 0) and
                        al_num_eq(al_at(nm, 0), 95) and
                        (al_equal(nm, "__xa_par_run") or al_equal(nm, "__xa_future"))) or
                    al_eq(expr, sym("pmap")) or
                    al_eq(expr, sym("pmap-vec")) or
                    al_eq(expr, sym("pfold"))):
                    raise RuntimeError(("Capability error: " + (nm + " cannot be used as first-class value (worker purity requires direct call)")))
                else:
                    st0 = xa_fncap_mark_uq_name(st, nm, effctx)
                    rc = ("ffi" if al_truthy(xa_extern_c_p(nm, nth(0, effctx))) else xa_op_required_cap(nm))
                    if (not (rc is None)):
                        return xa_fncap_scan_loop(rem, funs, xa_fncap_st_escbi(st0, nm, rc), effctx)
                    elif al_truthy(xa_sb_has_p(nm, funs)):
                        return xa_fncap_scan_loop(rem, funs, xa_fncap_st_escfn(st0, nm), effctx)
                    else:
                        return xa_fncap_scan_loop(rem, funs, st0, effctx)
            elif (xa_sb_has_p(" ?has_eff_bnd", bnd) is None):
                return xa_fncap_scan_loop(rem, funs, st, effctx)
            else:
                bv = tail(bh)
                if (pairp(bv) and
                    al_equal(head(bv), "eff") and
                    (xa_nth_safe(3, bv) is None) and
                    ((not al_equal(nth(1, bv), 0)) or (not (nth(2, bv) is None)))):
                    _evok = xa_fncap_chk_evars_decl(nth(2, bv), nth(2, effctx), nth(1, effctx), ("escaping " + nm))
                    retok = (
                        xa_fncap_evars_all_in_p(nth(2, bv), xa_nth_safe(4, effctx))
                        if (xa_sb_has_p(" ?noret", bnd) is None)
                        else None
                    )
                    st1 = xa_fncap_st_evars(xa_fncap_st_mask(st, nth(1, bv)), nth(2, bv))
                    return xa_fncap_scan_loop(rem, funs, (xa_fncap_st_escpv(st1, nm, head(xa_mask_to_caps(nth(1, bv)))) if (not al_equal(nth(1, bv), 0)) else (st1 if al_truthy(retok) else xa_fncap_st_escpv(st1, nm, "dyn"))), effctx)
                else:
                    return xa_fncap_scan_loop(rem, funs, st, effctx)
        elif (pairp(expr) is None):
            return xa_fncap_scan_loop(rem, funs, st, effctx)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_fncap_scan_loop(xa_push_exprs_with(bnd, rem, expr), funs, xa_fncap_st_ind(st), effctx)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_fncap_scan_loop(rem, funs, st, effctx)
                elif al_equal(__xar_case_k, sym("let")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_fncap_scan_loop(rem, funs, st, effctx)
                    else:
                        bnds = head(args)
                        body = tail(args)
                        lr = xa_fncap_scan_let_bnds(bnds, bnds, body, bnd, bnd, funs, st, rem, effctx)
                        return xa_fncap_scan_loop(xa_push_exprs_with(nth(0, lr), nth(2, lr), body), funs, nth(1, lr), effctx)
                elif al_equal(__xar_case_k, sym("let*")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_fncap_scan_loop(rem, funs, st, effctx)
                    else:
                        body = tail(args)
                        lr = xa_fncap_scan_letstar_bnds(head(args), body, bnd, funs, st, rem, effctx)
                        return xa_fncap_scan_loop(xa_push_exprs_with(nth(0, lr), nth(2, lr), body), funs, nth(1, lr), effctx)
                elif al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return xa_fncap_scan_loop(rem, funs, st, effctx)
                    else:
                        _uqok = xa_chk_binder_uniq_loop(head(args))
                        _nvok = xa_chk_binder_not_values_loop(head(args))
                        nbnd = xa_sym_set_add_list(xa_pure_param_names(head(args), None), bnd)
                        st1 = (xa_fncap_st_uniq_bit(st, 10) if al_truthy(xa_pure_typed_binder_p(head(args))) else st)
                        s1 = cons(
                            cons(nth(1, args), xa_fncap_noret(bnd, effctx)),
                            xa_push_exprs_with(nbnd, rem, tail(tail(args)))
                        )
                        return xa_fncap_scan_loop(s1, funs, st1, effctx)
                elif al_equal(__xar_case_k, sym("lambda")):
                    if (pairp(args) is None):
                        return xa_fncap_scan_loop(rem, funs, st, effctx)
                    else:
                        lh = xa_parse_lambda_hdr(args)
                        _rtok = (
                            raise_err("Type error: uniqueness annotation ! is not supported in lambda return type")
                            if (al_truthy(nth(2, lh)) and al_truthy(xa_lam_ret_has_uniq_p(nth(3, lh))))
                            else True
                        )
                        _lhok = xa_chk_lam_hdr_types(lh)
                        nbnd = xa_sym_set_add_list(nth(1, lh), bnd)
                        st1 = (xa_fncap_st_uniq(st) if al_truthy(xa_uq_ps_has_uniq_p(nth(0, lh))) else st)
                        st2 = xa_fncap_st_uniq_bit(st1, (10 if (al_truthy(xa_pure_typed_binder_p(nth(0, lh))) or al_truthy(nth(2, lh))) else 8))
                        return xa_fncap_scan_loop(rem, funs, xa_fncap_st_esclam(st2, nbnd, nth(4, lh)), effctx)
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_fncap_scan_loop(xa_fncap_push_cond(args, bnd, rem), funs, st, effctx)
                elif al_equal(__xar_case_k, sym("case")):
                    if (pairp(args) is None):
                        return xa_fncap_scan_loop(rem, funs, st, effctx)
                    else:
                        s1 = cons(cons(head(args), bnd), rem)
                        return xa_fncap_scan_loop(xa_fncap_push_case(tail(args), bnd, s1), funs, st, effctx)
                elif al_equal(__xar_case_k, sym("if")):
                    s1 = (
                        xa_fncap_push_exprs(bnd, rem, tail(args))
                        if (pairp(args) and
                            symbolp(head(args)) and
                            al_truthy(xa_sb_has_p(" ?has_eff_bnd", bnd)) and
                            (not (xa_fncap_bnd_peff(str(head(args)), bnd) is None)))
                        else xa_fncap_push_exprs(bnd, rem, args)
                    )
                    return xa_fncap_scan_loop(s1, funs, st, effctx)
                elif al_equal(__xar_case_k, sym("and")) or al_equal(__xar_case_k, sym("or")) or al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("catch-return")) or al_equal(__xar_case_k, sym("return-val")):
                    return xa_fncap_scan_loop(xa_fncap_push_exprs(bnd, rem, args), funs, st, effctx)
                elif al_equal(__xar_case_k, sym("values")):
                    return xa_fncap_scan_loop(xa_fncap_push_values(args, bnd, rem, effctx), funs, st, effctx)
                elif al_equal(__xar_case_k, sym("with-arena")):
                    return xa_fncap_scan_loop(xa_push_exprs_with(bnd, rem, args), funs, xa_fncap_st_uniq(st), effctx)
                else:
                    hn = str(hd)
                    if ((al_len(hn) > 0) and al_num_eq(al_at(hn, 0), 95)):
                        if al_equal(hn, "__xa_vec_lit"):
                            return xa_fncap_scan_loop(rem, funs, st, effctx)
                        elif al_equal(hn, "__xa_setq"):
                            s1 = (cons(cons(nth(1, args), bnd), rem) if pairp(tail(args)) else rem)
                            return xa_fncap_scan_loop(s1, funs, xa_fncap_st_uniq_bit(st, 4), effctx)
                        elif al_equal(hn, "__xa_uniq"):
                            s1 = (cons(cons(nth(1, args), bnd), rem) if pairp(tail(args)) else rem)
                            b1 = (1 if (pairp(args) and (not (head(args) is None))) else 0)
                            b2 = (2 if (pairp(tail(args)) and pairp(tail(tail(args)))) else 0)
                            bits = (8 | (b1 | b2))
                            st1 = xa_fncap_st_uniq_bit(st, bits)
                            return xa_fncap_scan_loop(s1, funs, st1, effctx)
                        elif al_equal(hn, "__xa_while"):
                            return xa_fncap_scan_loop(xa_push_exprs_with(bnd, rem, args), funs, st, effctx)
                        else:
                            return xa_fncap_scan_call(hn, args, bnd, rem, funs, st, effctx)
                    else:
                        return xa_fncap_scan_call(hn, args, bnd, rem, funs, st, effctx)

# Extracts `'lam` payload `(nbnd lbody)` entries from `targs` onto `acc` for transitive worklist scanning.
def xa_fncap_targs_lams(targs, acc):
    if (targs is None):
        return acc
    else:
        ta = head(targs)
        return xa_fncap_targs_lams(tail(targs), (cons(nth(4, ta), acc) if al_eq(nth(3, ta), sym("lam")) else acc))

# Bitwise-ORs required capability masks of escaping effectful builtins from typed-effect callbacks into `mask`;
# a name an `(extern-c ...)` of the module binds (`stypes`) is a foreign function, charged `!ffi`.
def xa_fncap_escbis_mask(escbis, stypes, mask):
    if (escbis is None):
        return mask
    else:
        rc = ("ffi" if al_truthy(xa_extern_c_p(head(escbis), stypes)) else xa_op_required_cap(head(escbis)))
        return xa_fncap_escbis_mask(tail(escbis), stypes, (mask if (rc is None) else (mask | xa_cap_one_mask(rc))))

# Explicit-worklist analyzer computing transitive caps, indirection, escaping/worker refs, nested typed-effect
# args, invoked effect variables, and nested escaping lambdas of an escaping or worker lambda.
def xa_fncap_analyze_lam_work(work, funs, caps, ind, effesc, callist, escfns, pmapfns, pmaplams, escbis, hasu, targs, evars, esclams, effctx):
    if (work is None):
        return [caps, ind, effesc, callist, escfns, pmapfns, pmaplams, escbis, hasu, targs, evars, esclams]
    else:
        lam = head(work)
        nbnd = nth(0, lam)
        lbody = nth(1, lam)
        lst = xa_fncap_scan_loop(xa_push_exprs_with(nbnd, None, lbody), funs, xa_fncap_st_new(0), effctx)
        nwork0 = xa_append_fast(nth(6, lst), tail(work))
        nwork = xa_fncap_targs_lams(nth(11, lst), nwork0)
        return xa_fncap_analyze_lam_work(nwork, funs, (nth(0, lst) | caps), (ind if al_truthy(ind) else nth(3, lst)), (effesc if al_truthy(effesc) else nth(4, lst)), xa_fncap_union_caps(nth(2, lst), callist), xa_fncap_union_caps(nth(5, lst), escfns), xa_fncap_union_caps(nth(7, lst), pmapfns), xa_append_fast(nth(8, lst), pmaplams), xa_fncap_union_caps(nth(9, lst), escbis), (hasu | nth(10, lst)), xa_append_fast(nth(11, lst), targs), xa_fncap_union_caps(nth(12, lst), evars), xa_append_fast(nth(6, lst), esclams), effctx)

# Analyzes all typed-effect call-site arguments (`'lam` entries scanned into `'lamrec` records that keep slot 5, the
# container-expansion flag `xa-fncap-targs-cont-ee-p` reads), propagating worker-purity targets, indirection, `hasu`,
# and nested escaping closures/fns/builtins while keeping outer callbacks out of `esclams`.
def xa_fncap_analyze_targs_loop(todo, funs, effctx, ind, effesc, escfns, pmapfns, pmaplams, escbis, hasu, esclams, acc):
    if (todo is None):
        return [ind, pmapfns, pmaplams, hasu, reverse(acc), effesc, escfns, escbis, esclams]
    else:
        ta = head(todo)
        kind = nth(3, ta)
        if al_eq(kind, sym("lam")):
            lr = xa_fncap_analyze_lam_work([nth(4, ta)], funs, 0, None, None, None, None, None, None, None, 0, None, None, None, effctx)
            ntodo = xa_append_fast(nth(9, lr), tail(todo))
            nta = [nth(0, ta), nth(1, ta), nth(2, ta), sym("lamrec"), lr, xa_nth_safe(5, ta)]
            return xa_fncap_analyze_targs_loop(ntodo, funs, effctx, (ind if al_truthy(ind) else nth(1, lr)), (effesc if al_truthy(effesc) else nth(2, lr)), xa_fncap_union_caps(nth(4, lr), escfns), xa_fncap_union_caps(nth(5, lr), pmapfns), xa_append_fast(nth(6, lr), pmaplams), xa_fncap_union_caps(nth(7, lr), escbis), (hasu | nth(8, lr)), xa_append_fast(nth(11, lr), esclams), cons(nta, acc))
        else:
            return xa_fncap_analyze_targs_loop(tail(todo), funs, effctx, ind, effesc, escfns, pmapfns, pmaplams, escbis, hasu, esclams, cons(ta, acc))

# Analyzes a list of captured lambdas individually (including nested typed-effect call args) and aggregates
# their combined capabilities, dependencies, uniqueness flags, and analyzed typed-effect arguments.
def xa_fncap_analyze_lams(lams, funs, caps, ind, callist, escfns, pmapfns, pmaplams, hasu, targs, effctx, acc):
    if (lams is None):
        return [caps, ind, callist, escfns, pmapfns, pmaplams, hasu, reverse(acc), targs]
    else:
        r0 = xa_fncap_analyze_lam_work([head(lams)], funs, 0, None, None, None, None, None, None, None, 0, None, None, None, effctx)
        tr = (
            [None, None, None, 0, None, None, None, None, None]
            if (nth(9, r0) is None)
            else xa_fncap_analyze_targs_loop(nth(9, r0), funs, effctx, None, None, None, None, None, None, 0, None, None)
        )
        atargs = nth(4, tr)
        r = [
            nth(0, r0),
            al_or(nth(1, r0), lambda: nth(0, tr)),
            al_or(nth(2, r0), lambda: nth(5, tr)),
            nth(3, r0),
            xa_fncap_union_caps(nth(6, tr), nth(4, r0)),
            xa_fncap_union_caps(nth(1, tr), nth(5, r0)),
            xa_append_fast(nth(2, tr), nth(6, r0)),
            xa_fncap_union_caps(nth(7, tr), nth(7, r0)),
            (nth(8, r0) | nth(3, tr)),
            atargs,
            nth(10, r0)
        ]
        return xa_fncap_analyze_lams(tail(lams), funs, (nth(0, r) | caps), (ind if al_truthy(ind) else nth(1, r)), xa_fncap_union_caps(nth(3, r), callist), xa_fncap_union_caps(nth(4, r), escfns), xa_fncap_union_caps(nth(5, r), pmapfns), xa_append_fast(nth(6, r), pmaplams), (hasu | nth(8, r)), xa_append_fast(atargs, targs), effctx, cons(r, acc))

# Tests whether any callee dependency is an external declaration lacking `.xao2` capability metadata
# (forcing conservative `ind`).
def xa_fncap_has_unknown_ext_p(deps, funs, globs):
    if (deps is None):
        return None
    else:
        d = head(deps)
        frec = xa_sb_get_val(d, funs)
        if ((not (frec is None)) and (nth(3, frec) is None) and (xa_fncap_ext_lookup(d, globs) is None)):
            return True
        else:
            return xa_fncap_has_unknown_ext_p(tail(deps), funs, globs)

# Transitively analyzes nested parallel-worker lambdas discovered inside outer parallel workers,
# preserving all nested typed-effect arguments for capability propagation and checking.
def xa_fncap_collect_plams_loop(todo, funs, ind, pmapfns, pelams, hasu, ptargs, effctx):
    if (todo is None):
        return [ind, pmapfns, pelams, hasu, ptargs]
    else:
        pr = xa_fncap_analyze_lams(todo, funs, 0, None, None, None, None, None, 0, None, effctx, None)
        return xa_fncap_collect_plams_loop(nth(5, pr), funs, (ind if al_truthy(ind) else nth(1, pr)), xa_fncap_union_caps(nth(4, pr), pmapfns), xa_append_fast(nth(7, pr), pelams), (hasu | nth(6, pr)), xa_append_fast(nth(8, pr), ptargs), effctx)

# Pushes a function body onto the scan stack, marking every form but the last as outside return position:
# only the value the function actually returns is published by its declared return type, so a callback
# escaping into an earlier statement is not covered by the return type's effect variables.
def xa_fncap_push_body_loop(bnd, nbnd, exprs, acc):
    if (pairp(exprs) is None):
        return acc
    elif (pairp(tail(exprs)) is None):
        return cons(cons(head(exprs), bnd), acc)
    else:
        return xa_fncap_push_body_loop(bnd, nbnd, tail(exprs), cons(cons(head(exprs), nbnd), acc))

# Entry point of `xa-fncap-push-body-loop`, skipped entirely when the function publishes no effect
# variable in its return type (then no escape is ever covered and the marker would only cost work).
def xa_fncap_push_body(bnd, exprs, effctx):
    if (xa_nth_safe(4, effctx) is None):
        return xa_push_exprs_with(bnd, None, exprs)
    else:
        return xa_fncap_push_body_loop(bnd, xa_fncap_noret(bnd, effctx), exprs, None)

# Scans an expression list and all nested escaping/worker/typed-effect lambdas into an 11-slot function capability summary record.
def xa_fncap_scan_exprs(exprs, bnd0, funs, globs, effctx):
    st0 = xa_fncap_scan_loop(xa_fncap_push_body(bnd0, exprs, effctx), funs, xa_fncap_st_new(0), effctx)
    if ((nth(6, st0) is None) and (nth(8, st0) is None) and (nth(11, st0) is None)):
        prop0 = xa_fncap_union_caps(nth(5, st0), nth(2, st0))
        own_ind = xa_fncap_ind_join(nth(3, st0), (True if al_truthy(xa_fncap_has_unknown_ext_p(prop0, funs, globs)) else None))
        return [
            nth(0, st0),
            own_ind,
            prop0,
            nth(4, st0),
            nth(5, st0),
            None,
            nth(7, st0),
            None,
            nth(9, st0),
            nth(10, st0),
            None
        ]
    else:
        tr = xa_fncap_analyze_targs_loop(nth(11, st0), funs, effctx, None, None, None, None, None, None, 0, None, None)
        all_elam_raw = xa_append_fast(nth(8, tr), nth(6, st0))
        er = xa_fncap_analyze_lams(all_elam_raw, funs, 0, None, None, None, None, None, 0, None, effctx, None)
        all_plams = xa_append_fast(nth(2, tr), xa_append_fast(nth(8, st0), nth(5, er)))
        pr = xa_fncap_collect_plams_loop(all_plams, funs, None, None, None, 0, None, effctx)
        all_targs = xa_append_fast(nth(4, tr), xa_append_fast(nth(8, er), nth(4, pr)))
        all_effesc = al_or(nth(4, st0), lambda: nth(5, tr))
        all_escfns = xa_fncap_union_caps(nth(6, tr), nth(5, st0))
        all_escbis = xa_fncap_union_caps(nth(7, tr), nth(9, st0))
        prop0 = xa_fncap_union_caps(nth(3, er), xa_fncap_union_caps(nth(2, er), xa_fncap_union_caps(all_escfns, nth(2, st0))))
        own_ind = xa_fncap_ind_join(nth(3, st0), xa_fncap_ind_join(nth(1, er), xa_fncap_ind_join(nth(0, tr), xa_fncap_ind_join(nth(0, pr), (True if al_truthy(xa_fncap_has_unknown_ext_p(prop0, funs, globs)) else None)))))
        caps0 = (xa_fncap_escbis_mask(nth(7, tr), nth(0, effctx), 0) | (nth(0, er) | nth(0, st0)))
        all_pfns = xa_fncap_union_caps(nth(1, tr), xa_fncap_union_caps(nth(1, pr), xa_fncap_union_caps(nth(4, er), nth(7, st0))))
        hasu = (nth(10, st0) | (nth(6, er) | (nth(3, tr) | nth(3, pr))))
        return [
            caps0,
            own_ind,
            prop0,
            all_effesc,
            all_escfns,
            nth(7, er),
            all_pfns,
            nth(2, pr),
            all_escbis,
            hasu,
            all_targs
        ]

# Collects every effect variable a raw type expression mentions, so an escaping effect-polymorphic value
# is allowed exactly when the function's declared return type publishes that effect to its caller.
def xa_fncap_rawt_evars(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            ev = xa_eff_token_name(x)
            return xa_fncap_rawt_evars(rem, (xa_fncap_add_cap(ev, acc) if stringp(ev) else acc))
        elif pairp(x):
            return xa_fncap_rawt_evars(cons(head(x), cons(tail(x), rem)), acc)
        else:
            return xa_fncap_rawt_evars(rem, acc)

# Early-out predicate testing whether a raw type expression tree contains any `!e` effect variable token.
def xa_fncap_rawt_has_evar_p(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            if stringp(xa_eff_token_name(x)):
                return True
            else:
                return xa_fncap_rawt_has_evar_p(rem)
        elif pairp(x):
            return xa_fncap_rawt_has_evar_p(cons(head(x), cons(tail(x), rem)))
        else:
            return xa_fncap_rawt_has_evar_p(rem)

# True when any element of a raw parameter type list is a compound list (only compound types can carry `(fn ... eff)`).
def xa_fncap_rawps_has_pair_p(ps):
    if (ps is None):
        return None
    elif pairp(head(ps)):
        return True
    else:
        return xa_fncap_rawps_has_pair_p(tail(ps))

# Single pass over `stypes` keys indexing `" ?gfn:"` and `" ?fneffdecl:"` entries and detecting return-effect polymorphism.
def xa_fncap_index_stypes(ks, stypes, gfn, fneff, retp):
    if (ks is None):
        return [gfn, fneff, retp]
    else:
        k = head(ks)
        n = al_len(k)
        if ((n >= 6) and al_truthy(string_eq_at(k, 0, " ?gfn:"))):
            fn = al_sub(k, 6, n)
            g = stypes.get(k)
            nretp = (retp if (al_truthy(retp) or (tail(g) is None)) else xa_fncap_rawt_has_evar_p([tail(g)]))
            return xa_fncap_index_stypes(tail(ks), stypes, map_put(gfn, fn, g), fneff, nretp)
        elif ((n >= 12) and al_truthy(string_eq_at(k, 0, " ?fneffdecl:"))):
            return xa_fncap_index_stypes(tail(ks), stypes, gfn, map_put(fneff, al_sub(k, 12, n), stypes.get(k)), retp)
        else:
            return xa_fncap_index_stypes(tail(ks), stypes, gfn, fneff, retp)

# Precomputes effect-annotated parameter lists for every function in `gfn` that declares compound parameter types.
def xa_fncap_build_epm(ks, gfn, fneff, acc):
    if (ks is None):
        return acc
    else:
        fn = head(ks)
        rawps = head(gfn.get(fn))
        if al_truthy(xa_fncap_rawps_has_pair_p(rawps)):
            eps = xa_fncap_eff_params_loop(rawps, 0, (None if (fneff is None) else fneff.get(fn)), None)
            return xa_fncap_build_epm(tail(ks), gfn, fneff, (acc if (eps is None) else map_put(acc, fn, eps)))
        else:
            return xa_fncap_build_epm(tail(ks), gfn, fneff, acc)

# Builds compact lookup tables `#(gfn-idx fneff-idx eff-params-idx has-ret-evars-p upstr)` once per `xa-check-fn-caps-mod`.
def xa_fncap_build_idx(stypes, upstr):
    if ((stypes is None) or
        ((xa_sb_has_p(" ?has_gen", stypes) is None) and
            (xa_sb_has_p(" ?has_fneffdecl", stypes) is None))):
        return [None, None, None, None, upstr]
    else:
        ir = xa_fncap_index_stypes(map_keys(stypes), stypes, {}, {}, None)
        gfn0 = nth(0, ir)
        fneff0 = nth(1, ir)
        retp = nth(2, ir)
        gfn = (None if al_num_eq(al_len(gfn0), 0) else gfn0)
        fneff = (None if al_num_eq(al_len(fneff0), 0) else fneff0)
        epm0 = (None if (gfn is None) else xa_fncap_build_epm(map_keys(gfn), gfn, fneff, {}))
        epm = (None if ((epm0 is None) or al_num_eq(al_len(epm0), 0)) else epm0)
        return [gfn, fneff, epm, retp, upstr]

# Scans one function into `(rec1 . has5-p)`, or `nil` for extern/bodyless declarations, using precomputed `fidx`.
def xa_fncap_init_one(fn, fncaps, funs, globs, stypes, notc, fidx):
    frec = xa_sb_get_val(fn, funs)
    if ((frec is None) or (nth(3, frec) is None)):
        return None
    else:
        params = nth(2, frec)
        body = nth(3, frec)
        gfn = (None if (fidx is None) else al_at(fidx, 0))
        fneff = (None if (fidx is None) else al_at(fidx, 1))
        ghit = ((None if (gfn is None) else gfn.get(fn)) if (not (fidx is None)) else (None if (stypes is None) else xa_sb_get_val((" ?gfn:" + fn), stypes)))
        rawps = (None if (ghit is None) else head(ghit))
        bnd0 = xa_fncap_init_bnd(params, rawps, None)
        efdecl = ((None if (fneff is None) else fneff.get(fn)) if (not (fidx is None)) else (None if ((stypes is None) or (xa_sb_has_p(" ?has_fneffdecl", stypes) is None)) else xa_sb_get_val((" ?fneffdecl:" + fn), stypes)))
        efset = (None if (efdecl is None) else xa_str_list_to_avl(efdecl, None))
        retefs = (
            None
            if ((ghit is None) or (tail(ghit) is None) or ((not (fidx is None)) and (al_at(fidx, 3) is None)))
            else xa_fncap_rawt_evars([tail(ghit)], None)
        )
        effctx = [stypes, fn, efset, notc, retefs, (None if (ghit is None) else tail(ghit)), fidx]
        rec = xa_fncap_scan_exprs(body, bnd0, funs, globs, effctx)
        chit = xa_sb_get(fn, fncaps)
        cspec = (None if ((chit is None) or (tail(chit) is None)) else tail(chit))
        dcaps = (None if (cspec is None) else head(cspec))
        rec1 = (
            (
                lambda c1:
                    [
                        c1,
                        nth(1, rec),
                        nth(2, rec),
                        nth(3, rec),
                        nth(4, rec),
                        nth(5, rec),
                        nth(6, rec),
                        nth(7, rec),
                        nth(8, rec),
                        nth(9, rec),
                        nth(10, rec)
                    ]
            )((256 | nth(0, rec)))
            if al_truthy(xa_str_in_list_p("dyn", dcaps))
            else rec
        )
        return cons(rec1, al_bool((not (tail(tail(tail(tail(frec)))) is None))))

# True when a scanned function summary may need post-typecheck let/lambda annotation stripping.
def xa_fncap_rec_needs_la_p(rec1, has5):
    return (
        has5
        if al_truthy(has5)
        else (
            al_bool((not al_num_eq((nth(9, rec1) & 10), 0))) or
            (
                al_bool((not (nth(5, rec1) is None))) or
                (al_bool((not (nth(7, rec1) is None))) or al_bool((not (nth(10, rec1) is None))))
            )
        )
    )

# Sequential capability-summary scanner over `names`, collecting `tbl`, `depnames`, `hasu`, and per-feature function sets.
def xa_fncap_init_info_seq(names, fncaps, funs, globs, stypes, notc, fidx, tbl, depnames, hasu, uqfns, lafns, sqfns):
    if (names is None):
        return [tbl, reverse(depnames), hasu, uqfns, reverse(lafns), reverse(sqfns)]
    else:
        fn = head(names)
        r = xa_fncap_init_one(fn, fncaps, funs, globs, stypes, notc, fidx)
        if (r is None):
            return xa_fncap_init_info_seq(tail(names), fncaps, funs, globs, stypes, notc, fidx, tbl, depnames, hasu, uqfns, lafns, sqfns)
        else:
            rec1 = head(r)
            has5 = tail(r)
            h = nth(9, rec1)
            ndep = (depnames if ((nth(2, rec1) is None) and (nth(10, rec1) is None)) else cons(fn, depnames))
            nuq = (map_put(uqfns, fn, True) if al_truthy(xa_fncap_rec_needs_uq_p(rec1, fidx)) else uqfns)
            nla = (cons(fn, lafns) if al_truthy(xa_fncap_rec_needs_la_p(rec1, has5)) else lafns)
            nsq = (sqfns if al_num_eq((h & 4), 0) else cons(fn, sqfns))
            return xa_fncap_init_info_seq(tail(names), fncaps, funs, globs, stypes, notc, fidx, xa_sb_put(fn, rec1, tbl), ndep, (hasu | h), nuq, nla, nsq)

# Worker loop scanning one slice of function names into IPC-safe `(fn rec1 has5)` or `('deep . fn)` entries.
def xa_fncap_init_chunk_loop(names, fncaps, funs, globs, stypes, notc, fidx, acc):
    if (names is None):
        return reverse(acc)
    else:
        fn = head(names)
        r = xa_fncap_init_one(fn, fncaps, funs, globs, stypes, notc, fidx)
        if (r is None):
            return xa_fncap_init_chunk_loop(tail(names), fncaps, funs, globs, stypes, notc, fidx, acc)
        else:
            rec1 = head(r)
            has5 = tail(r)
            return xa_fncap_init_chunk_loop(tail(names), fncaps, funs, globs, stypes, notc, fidx, cons(
                (cons(sym("deep"), fn) if al_truthy(xa_ast_exceeds_depth_p(rec1, 200)) else [fn, rec1, has5]),
                acc
            ))

# `pmap-vec` worker entry scanning one slice of functions for `xa-fncap-init-info-par`.
def xa_fncap_init_chunk_worker(task):
    return xa_fncap_init_chunk_loop(al_at(task, 0), al_at(task, 1), al_at(task, 2), al_at(task, 3), al_at(task, 4), al_at(task, 5), al_at(task, 6), None)

# Builds the vector of chunk tasks for parallel `xa-fncap-init-info-par`.
def xa_fncap_mk_init_tasks(chunks, fncaps, funs, globs, stypes, notc, fidx, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_fncap_mk_init_tasks(tail(chunks), fncaps, funs, globs, stypes, notc, fidx, cons([head(chunks), fncaps, funs, globs, stypes, notc, fidx], acc))

# Merges one chunk's `(fn rec1 has5)` / `('deep . fn)` records into the capability summary tables in exact order.
def xa_fncap_merge_init_items(items, tbl, depnames, hasu, uqfns, lafns, sqfns, fncaps, funs, globs, stypes, notc, fidx):
    if (items is None):
        return [tbl, depnames, hasu, uqfns, lafns, sqfns]
    else:
        it = head(items)
        if al_eq(head(it), sym("deep")):
            fn = tail(it)
            r = xa_fncap_init_one(fn, fncaps, funs, globs, stypes, notc, fidx)
            rec1 = head(r)
            has5 = tail(r)
            h = nth(9, rec1)
            ndep = (depnames if ((nth(2, rec1) is None) and (nth(10, rec1) is None)) else cons(fn, depnames))
            nuq = (map_put(uqfns, fn, True) if al_truthy(xa_fncap_rec_needs_uq_p(rec1, fidx)) else uqfns)
            nla = (cons(fn, lafns) if al_truthy(xa_fncap_rec_needs_la_p(rec1, has5)) else lafns)
            nsq = (sqfns if al_num_eq((h & 4), 0) else cons(fn, sqfns))
            return xa_fncap_merge_init_items(tail(items), xa_sb_put(fn, rec1, tbl), ndep, (hasu | h), nuq, nla, nsq, fncaps, funs, globs, stypes, notc, fidx)
        else:
            fn = nth(0, it)
            rec1 = nth(1, it)
            has5 = nth(2, it)
            h = nth(9, rec1)
            ndep = (depnames if ((nth(2, rec1) is None) and (nth(10, rec1) is None)) else cons(fn, depnames))
            nuq = (map_put(uqfns, fn, True) if al_truthy(xa_fncap_rec_needs_uq_p(rec1, fidx)) else uqfns)
            nla = (cons(fn, lafns) if al_truthy(xa_fncap_rec_needs_la_p(rec1, has5)) else lafns)
            nsq = (sqfns if al_num_eq((h & 4), 0) else cons(fn, sqfns))
            return xa_fncap_merge_init_items(tail(items), xa_sb_put(fn, rec1, tbl), ndep, (hasu | h), nuq, nla, nsq, fncaps, funs, globs, stypes, notc, fidx)

# Merges all parallel chunk vectors from `xa-fncap-init-info-par` in exact chunk order.
def xa_fncap_merge_init_vec(res_vec, idx, n, tbl, depnames, hasu, uqfns, lafns, sqfns, fncaps, funs, globs, stypes, notc, fidx):
    if (idx >= n):
        return [tbl, reverse(depnames), hasu, uqfns, reverse(lafns), reverse(sqfns)]
    else:
        m = xa_fncap_merge_init_items(al_at(res_vec, idx), tbl, depnames, hasu, uqfns, lafns, sqfns, fncaps, funs, globs, stypes, notc, fidx)
        return xa_fncap_merge_init_vec(res_vec, al_wrap((idx + 1)), n, nth(0, m), nth(1, m), nth(2, m), nth(3, m), nth(4, m), nth(5, m), fncaps, funs, globs, stypes, notc, fidx)

# Scans all module functions to build initial capability records using precomputed `fidx`, parallelizing via
# `pmap-vec` only for large non-sandbox modules (>=1024 defs) so small/medium compiles stay single-threaded with no extra GC.
def xa_fncap_init_info_par(names, fncaps, funs, globs, stypes, notc, fidx, sb):
    n = xa_list_len(names)
    if ((sb is None) and (n >= 1024)):
        nw = 8
        chunks = xa_o2_split_names_loop(names, nw, al_wrap((n // nw)), (n % nw), None)
        tasks = xa_fncap_mk_init_tasks(chunks, fncaps, funs, globs, stypes, notc, fidx, None)
        rv = pmap_vec(xa_fncap_init_chunk_worker, tasks)
        return xa_fncap_merge_init_vec(rv, 0, al_len(rv), {}, None, 0, {}, None, None, fncaps, funs, globs, stypes, notc, fidx)
    else:
        return xa_fncap_init_info_seq(names, fncaps, funs, globs, stypes, notc, fidx, {}, None, 0, {}, None, None)

# Scans all module functions to build initial capability records (adding bit 256 for `!dyn`, seeding effect-annotated
# params in `bnd0`) and tracks uniqueness/typed-binder usage.
def xa_fncap_init_info(names, fncaps, funs, globs, stypes, tbl, depnames, hasu, notc):
    fidx = xa_fncap_build_idx(stypes, None)
    r = xa_fncap_init_info_seq(names, fncaps, funs, globs, stypes, notc, fidx, ({} if (tbl is None) else tbl), depnames, hasu, {}, None, None)
    return [nth(0, r), nth(1, r), nth(2, r)]

# Bitwise-ORs inferred capability masks from all direct and external `.xao2` dependencies into `mask`.
def xa_fncap_merge_deps(deps, info, globs, mask):
    if (deps is None):
        return mask
    else:
        d = head(deps)
        irec = xa_sb_get_val(d, info)
        if (not (irec is None)):
            return xa_fncap_merge_deps(tail(deps), info, globs, (nth(0, irec) | mask))
        else:
            xhit = xa_fncap_ext_lookup(d, globs)
            if (xhit is None):
                return xa_fncap_merge_deps(tail(deps), info, globs, mask)
            else:
                return xa_fncap_merge_deps(tail(deps), info, globs, (tail(xhit) | mask))

# Explicit-worklist helper computing the transitive capability bitmask of analyzed typed-effect arguments.
def xa_fncap_targ_mask_work(stk, info, globs, stypes, acc):
    if (stk is None):
        return acc
    else:
        ta = head(stk)
        rem = tail(stk)
        kind = nth(3, ta)
        aval = nth(4, ta)
        if al_eq(kind, sym("fn")):
            return xa_fncap_targ_mask_work(rem, info, globs, stypes, (acc | xa_fncap_fn_mask(aval, info, globs)))
        elif al_eq(kind, sym("bi")):
            return xa_fncap_targ_mask_work(rem, info, globs, stypes, (acc | tail(aval)))
        elif al_eq(kind, sym("peff")):
            return xa_fncap_targ_mask_work(rem, info, globs, stypes, (acc | nth(1, aval)))
        elif al_eq(kind, sym("lamrec")):
            m1 = xa_fncap_merge_deps(nth(3, aval), info, globs, nth(0, aval))
            m2 = xa_fncap_merge_deps(nth(4, aval), info, globs, m1)
            nrem = xa_append_fast(nth(9, aval), rem)
            return xa_fncap_targ_mask_work(nrem, info, globs, stypes, (acc | m2))
        else:
            return xa_fncap_targ_mask_work(rem, info, globs, stypes, acc)

# Explicit-worklist predicate testing whether any typed-effect arg (including those nested in analyzed lambda
# arguments) passes an unchecked dynamic value (`'dyn`).
def xa_fncap_targs_has_dyn_p(stk):
    if (stk is None):
        return None
    else:
        ta = head(stk)
        kind = nth(3, ta)
        if al_eq(kind, sym("dyn")):
            return True
        elif al_eq(kind, sym("lamrec")):
            return xa_fncap_targs_has_dyn_p(xa_append_fast(nth(9, nth(4, ta)), tail(stk)))
        else:
            return xa_fncap_targs_has_dyn_p(tail(stk))

# Explicit-worklist predicate testing whether any typed-effect arg invokes a polymorphic effect var, effect-poly fn, or dynamic call (`ind`).
def xa_fncap_targs_has_poly_or_ind_p(stk, funs, info, globs, stypes):
    if (stk is None):
        return None
    else:
        ta = head(stk)
        rem = tail(stk)
        kind = nth(3, ta)
        aval = nth(4, ta)
        if al_eq(kind, sym("dyn")):
            return True
        elif (al_eq(kind, sym("peff")) and (not (nth(2, aval) is None))):
            return True
        elif al_eq(kind, sym("fn")):
            irec = xa_sb_get_val(aval, info)
            if (((not (stypes is None)) and (not (xa_sb_get_val((" ?fneffdecl:" + aval), stypes) is None))) or
                al_truthy(xa_fncap_unknown_ext_p(aval, funs, info, globs)) or
                ((not (irec is None)) and al_truthy(nth(1, irec)))):
                return True
            else:
                return xa_fncap_targs_has_poly_or_ind_p(rem, funs, info, globs, stypes)
        elif al_eq(kind, sym("lamrec")):
            if (al_truthy(nth(1, aval)) or (not (nth(10, aval) is None))):
                return True
            else:
                return xa_fncap_targs_has_poly_or_ind_p(xa_append_fast(nth(9, aval), rem), funs, info, globs, stypes)
        else:
            return xa_fncap_targs_has_poly_or_ind_p(rem, funs, info, globs, stypes)

# Propagates polymorphic call-site argument capability masks into the caller's bitmask when `callee` declares `!e` or `!dyn`.
def xa_fncap_merge_targs(targs, fncaps, info, globs, stypes, mask):
    if (targs is None):
        return mask
    else:
        ta = head(targs)
        callee = nth(0, ta)
        eevars = nth(2, ta)
        cdecl = (
            None
            if ((eevars is None) or (stypes is None))
            else xa_sb_get_val((" ?fneffdecl:" + callee), stypes)
        )
        prop = al_or(
            xa_fncap_any_in_list_p(eevars, cdecl),
            lambda: (xa_fncap_fn_hasdyn_p(callee, fncaps, info, globs) if (not (eevars is None)) else None)
        )
        if al_truthy(prop):
            am = xa_fncap_targ_mask_work([ta], info, globs, stypes, 0)
            return xa_fncap_merge_targs(tail(targs), fncaps, info, globs, stypes, (mask | am))
        else:
            return xa_fncap_merge_targs(tail(targs), fncaps, info, globs, stypes, mask)

# Enforces monomorphic and polymorphic capability bounds on all typed-effect call-site arguments in `targs`.
def xa_fncap_check_targs_loop(fn, effdecl_set, targs, funs, fncaps, info, globs, stypes):
    if (targs is None):
        return True
    else:
        ta = head(targs)
        callee = nth(0, ta)
        emask = nth(1, ta)
        eevars = nth(2, ta)
        kind = nth(3, ta)
        aval = nth(4, ta)
        amask = xa_fncap_targ_mask_work([ta], info, globs, stypes, 0)
        if (eevars is None):
            if (not al_equal((amask & emask), amask)):
                raise RuntimeError(("Capability error in " + (fn + (": argument to " + (callee + (" has effect " + (xa_fncap_fmt_mask(amask) + (" exceeding expected " + xa_fncap_fmt_mask(emask)))))))))
            elif al_truthy(xa_fncap_targs_has_poly_or_ind_p([ta], funs, info, globs, stypes)):
                raise RuntimeError(("Capability error in " + (fn + (": polymorphic or dynamic effect argument to " + (callee + (" exceeds expected " + xa_fncap_fmt_mask(emask)))))))
            else:
                return xa_fncap_check_targs_loop(fn, effdecl_set, tail(targs), funs, fncaps, info, globs, stypes)
        else:
            cdecl = (None if (stypes is None) else xa_sb_get_val((" ?fneffdecl:" + callee), stypes))
            prop = al_or(
                xa_fncap_any_in_list_p(eevars, cdecl),
                lambda: xa_fncap_fn_hasdyn_p(callee, fncaps, info, globs)
            )
            _evok = (xa_fncap_chk_evars_decl(nth(2, aval), effdecl_set, fn, ("call to " + callee)) if (al_eq(kind, sym("peff")) and al_truthy(prop)) else (xa_fncap_chk_evars_decl(nth(10, aval), effdecl_set, fn, ("call to " + callee)) if (al_eq(kind, sym("lamrec")) and al_truthy(prop) and (not (nth(10, aval) is None))) else True))
            return xa_fncap_check_targs_loop(fn, effdecl_set, tail(targs), funs, fncaps, info, globs, stypes)

# Tests whether any typed-effect call-site argument passes an effectful callable into a `!dyn` callee (escaping effects).
def xa_fncap_targs_dyn_ee_p(targs, funs, fncaps, info, globs, stypes):
    if (targs is None):
        return None
    else:
        ta = head(targs)
        callee = nth(0, ta)
        eevars = nth(2, ta)
        if ((not (eevars is None)) and
            al_truthy(xa_fncap_fn_hasdyn_p(callee, fncaps, info, globs)) and
            ((not al_equal(xa_fncap_targ_mask_work([ta], info, globs, stypes, 0), 0)) or
                al_truthy(xa_fncap_targs_has_poly_or_unk_p([ta], funs, info, globs)))):
            return True
        else:
            return xa_fncap_targs_dyn_ee_p(tail(targs), funs, fncaps, info, globs, stypes)

# Tests whether any typed-effect call-site argument admitted an EFFECTFUL (or effect-unknown) callable where it
# becomes a first-class value the callee hands back: a container expanded at an effect-checked parameter, or a
# parameter whose effect variable the callee publishes in its declared return type, so the callable may come
# back out through the return value (a generated constructor such as `make-Router` or `HBox` always does, and
# so does `(def (wrap !e) ((f (fn (i64) i64 !e))) -> (fn (i64) i64 !e) !e f)`). Either way the closure can reach
# an `any`-typed or otherwise untyped slot, where an unaccounted dynamic call invokes it with no effect charged.
# Marking the module `has-ee` forces every such unaccounted dynamic call to declare `!dyn` (and every parallel
# worker to stay free of dynamic calls), while an effect-tracked one stays legal. `encl` names the function whose
# arguments `targs` are (nil at top level): a merely polymorphic argument it re-publishes is left to its callers.
def xa_fncap_targs_cont_ee_p(targs, encl, funs, info, globs, stypes):
    if (targs is None):
        return None
    else:
        ta = head(targs)
        cont = al_bool((not (xa_nth_safe(5, ta) is None)))
        if ((al_truthy(cont) or al_truthy(xa_fncap_ret_pubs_evars_p(nth(0, ta), nth(2, ta), stypes))) and
            ((not al_equal(xa_fncap_targ_mask_work([ta], info, globs, stypes, 0), 0)) or
                (al_truthy(xa_fncap_targs_has_poly_or_unk_p([ta], funs, info, globs)) and
                    (al_truthy(cont) or (xa_fncap_targ_repub_p(ta, encl, funs, info, globs, stypes) is None))))):
            return True
        else:
            return xa_fncap_targs_cont_ee_p(tail(targs), encl, funs, info, globs, stypes)

# True when a polymorphic typed-effect argument `ta` carries only effect variables (a parameter's own `!e`, or
# those a lambda calls through) that the enclosing function `encl` publishes in its declared return type, as
# `(acr-child-spec id start)` does passing `start` on to `make-ChildSpec`. The callable then leaves `encl` only
# with a value whose type names those variables, so every caller instantiating them with an effectful callable
# is itself marked by `xa-fncap-targs-cont-ee-p`, the same rule that lets `encl` return such a value at all.
def xa_fncap_targ_repub_p(ta, encl, funs, info, globs, stypes):
    kind = nth(3, ta)
    aval = nth(4, ta)
    evs = (nth(2, aval) if al_eq(kind, sym("peff")) else (nth(10, aval) if (al_eq(kind, sym("lamrec")) and
        (xa_fncap_targs_has_poly_or_unk_p(nth(9, aval), funs, info, globs) is None)) else None))
    ghit = (None if ((encl is None) or (stypes is None)) else xa_sb_get_val((" ?gfn:" + encl), stypes))
    return (
        al_bool((not (evs is None))) and
        (
            al_bool((not (ghit is None))) and
            al_bool((xa_gtyp_evars_minus(evs, xa_fncap_rawt_evars([tail(ghit)], None), None) is None))
        )
    )

# True when `callee`'s declared return type mentions one of the effect variables `evs` that a typed-effect
# parameter of it carries, so a callable passed at that parameter may be returned or built into the result.
def xa_fncap_ret_pubs_evars_p(callee, evs, stypes):
    if ((evs is None) or (stypes is None)):
        return None
    else:
        ghit = xa_sb_get_val((" ?gfn:" + callee), stypes)
        return (
            xa_fncap_any_in_list_p(evs, xa_fncap_rawt_evars([tail(ghit)], None))
            if (not (ghit is None))
            else None
        )

# Module-wide `xa-fncap-targs-cont-ee-p` sweep across every analyzed function record.
def xa_fncap_any_cont_ee_p(names, funs, info, globs, stypes):
    if (names is None):
        return None
    else:
        rec = xa_sb_get_val(head(names), info)
        if ((not (rec is None)) and
            al_truthy(xa_fncap_targs_cont_ee_p(nth(10, rec), head(names), funs, info, globs, stypes))):
            return True
        else:
            return xa_fncap_any_cont_ee_p(tail(names), funs, info, globs, stypes)

# Runs one inter-procedural capability propagation sweep across functions with dependencies or polymorphic effect calls.
def xa_fncap_fp_step(names, fncaps, info, globs, stypes, changed):
    if (names is None):
        return cons(changed, info)
    else:
        fn = head(names)
        rec = xa_sb_get_val(fn, info)
        if (rec is None):
            return xa_fncap_fp_step(tail(names), fncaps, info, globs, stypes, changed)
        else:
            ocaps = nth(0, rec)
            ncaps0 = xa_fncap_merge_deps(nth(2, rec), info, globs, ocaps)
            ncaps = xa_fncap_merge_targs(nth(10, rec), fncaps, info, globs, stypes, ncaps0)
            if (not al_equal(ncaps, ocaps)):
                nrec = [
                    ncaps,
                    nth(1, rec),
                    nth(2, rec),
                    nth(3, rec),
                    nth(4, rec),
                    nth(5, rec),
                    nth(6, rec),
                    nth(7, rec),
                    nth(8, rec),
                    nth(9, rec),
                    nth(10, rec)
                ]
                return xa_fncap_fp_step(tail(names), fncaps, xa_sb_put(fn, nrec, info), globs, stypes, True)
            else:
                return xa_fncap_fp_step(tail(names), fncaps, info, globs, stypes, changed)

# Iterates `xa-fncap-fp-step` to a least fixpoint computing transitive capability masks across the call graph.
def xa_fncap_fp_loop(names, fncaps, info, globs, stypes):
    if (names is None):
        return info
    else:
        st = xa_fncap_fp_step(names, fncaps, info, globs, stypes, None)
        if al_truthy(head(st)):
            return xa_fncap_fp_loop(names, fncaps, tail(st), globs, stypes)
        else:
            return tail(st)

# Verifies every capability declared on a function (other than `!dyn`) is permitted by the module's `--caps` allowlist.
def xa_fncap_chk_decl_allowed(fn, dcaps, allowed):
    if (dcaps is None):
        return True
    else:
        dc = head(dcaps)
        if (al_equal(dc, "dyn") or al_truthy(xa_cap_allowed_p(dc, allowed))):
            return xa_fncap_chk_decl_allowed(fn, tail(dcaps), allowed)
        else:
            raise RuntimeError(("Capability error in " + (fn + (": declared !" + (dc + " not allowed by module --caps")))))

# Verifies every transitively required capability is declared on the function (enforcing pure-by-default semantics).
def xa_fncap_chk_inf_caps(fn, icaps, deffcaps, hasdecl, rawstr):
    if (icaps is None):
        return True
    else:
        ic = head(icaps)
        if al_truthy(xa_cap_allowed_p(ic, deffcaps)):
            return xa_fncap_chk_inf_caps(fn, tail(icaps), deffcaps, hasdecl, rawstr)
        elif al_truthy(hasdecl):
            raise RuntimeError(("Capability error in " + (fn + (": requires !" + (ic + (" not in " + rawstr))))))
        else:
            raise RuntimeError(("Capability error in " + (fn + (": requires !" + (ic + (" (functions are pure by default; annotate !" + (ic + " if intended)")))))))

# Looks up a function's transitive capability bitmask from local `info` or external `.xao2` `globs`.
def xa_fncap_fn_mask(nm, info, globs):
    irec = xa_sb_get_val(nm, info)
    if (not (irec is None)):
        return nth(0, irec)
    else:
        xhit = xa_fncap_ext_lookup(nm, globs)
        if (xhit is None):
            return 0
        else:
            return tail(xhit)

# Checks whether a function is an external declaration with no `.xao2` capability summary (treated as
# potentially effectful).
def xa_fncap_unknown_ext_p(nm, funs, info, globs):
    return (
        (
            (
                lambda frec:
                    (al_bool((not (frec is None))) and al_bool((nth(3, frec) is None)))
            )(xa_sb_get_val(nm, funs))
            if (xa_fncap_ext_lookup(nm, globs) is None)
            else None
        )
        if (xa_sb_has_p(nm, info) is None)
        else None
    )

# Tests whether a local or external function carries the `!dyn` dynamic-effect permission.
def xa_fncap_fn_hasdyn_p(nm, fncaps, info, globs):
    irec = xa_sb_get_val(nm, info)
    if (not (irec is None)):
        if (not al_equal((nth(0, irec) & 256), 0)):
            return True
        else:
            chit = xa_sb_get(nm, fncaps)
            if ((chit is None) or (tail(chit) is None)):
                return None
            else:
                return head(xa_fncap_split_dyn(head(tail(chit)), None, None))
    else:
        xhit = xa_fncap_ext_lookup(nm, globs)
        if (xhit is None):
            return None
        else:
            return al_bool((not al_equal((tail(xhit) & 256), 0)))

# Enforces that every user function passed as a parallel worker
# (`pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) is strictly pure.
def xa_fncap_check_pmapfns(fn, pmapfns, funs, info, globs):
    if (pmapfns is None):
        return True
    else:
        pfn = head(pmapfns)
        if ((not al_equal(xa_fncap_fn_mask(pfn, info, globs), 0)) or
            al_truthy(xa_fncap_unknown_ext_p(pfn, funs, info, globs))):
            raise RuntimeError(("Capability error in " + (fn + (": pmap target " + (pfn + " must be pure")))))
        else:
            return xa_fncap_check_pmapfns(fn, tail(pmapfns), funs, info, globs)

# Tests whether any dependency of a lambda is effectful, unknown-extern, or (when `chk-dyn`) carries `!dyn`.
def xa_fncap_any_dep_eff_p(deps, funs, info, globs, chk_dyn, fncaps):
    if (deps is None):
        return None
    else:
        d = head(deps)
        if ((not al_equal(xa_fncap_fn_mask(d, info, globs), 0)) or
            al_truthy(xa_fncap_unknown_ext_p(d, funs, info, globs)) or
            (al_truthy(chk_dyn) and al_truthy(xa_fncap_fn_hasdyn_p(d, fncaps, info, globs)))):
            return True
        else:
            return xa_fncap_any_dep_eff_p(tail(deps), funs, info, globs, chk_dyn, fncaps)

# Explicit-worklist predicate testing whether any typed-effect arg inside an escaping or worker lambda
# invokes a polymorphic effect var or passes an unknown external function (excluding plain `'dyn` indirection,
# which already sets `ind` and is enforced by pass 2 and `xa-fncap-check-pmap-ind`).
def xa_fncap_targs_has_poly_or_unk_p(stk, funs, info, globs):
    if (stk is None):
        return None
    else:
        ta = head(stk)
        rem = tail(stk)
        kind = nth(3, ta)
        aval = nth(4, ta)
        if (al_eq(kind, sym("peff")) and (not (nth(2, aval) is None))):
            return True
        elif (al_eq(kind, sym("fn")) and al_truthy(xa_fncap_unknown_ext_p(aval, funs, info, globs))):
            return True
        elif al_eq(kind, sym("lamrec")):
            if (not (nth(10, aval) is None)):
                return True
            else:
                return xa_fncap_targs_has_poly_or_unk_p(xa_append_fast(nth(9, aval), rem), funs, info, globs)
        else:
            return xa_fncap_targs_has_poly_or_unk_p(rem, funs, info, globs)

# Decides whether a lambda record can perform or escape any side effect (directly or via callees,
# polymorphic effect vars, nested typed-effect calls, or nested escapes).
def xa_fncap_lam_eff_p(lam, funs, info, globs, fncaps, stypes):
    return (
        True
        if (not al_equal(nth(0, lam), 0))
        else al_or(
            nth(2, lam),
            lambda: (
                True
                if (not (nth(7, lam) is None))
                else (
                    True
                    if (not (xa_nth_safe(10, lam) is None))
                    else (
                        True
                        if (not al_equal(xa_fncap_targ_mask_work(nth(9, lam), info, globs, stypes, 0), 0))
                        else al_or(
                            xa_fncap_targs_has_poly_or_unk_p(nth(9, lam), funs, info, globs),
                            lambda: al_or(
                                xa_fncap_any_dep_eff_p(nth(3, lam), funs, info, globs, True, fncaps),
                                lambda: al_or(
                                    xa_fncap_any_dep_eff_p(nth(4, lam), funs, info, globs, True, fncaps),
                                    lambda: xa_fncap_any_dep_eff_p(nth(5, lam), funs, info, globs, True, fncaps)
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Enforces that every inline parallel-worker lambda is strictly pure.
def xa_fncap_check_pelams(fn, pelams, funs, info, globs, fncaps, stypes):
    if (pelams is None):
        return True
    elif al_truthy(xa_fncap_lam_eff_p(head(pelams), funs, info, globs, fncaps, stypes)):
        raise RuntimeError(("Capability error in " + (fn + ": pmap worker function must be pure")))
    else:
        return xa_fncap_check_pelams(fn, tail(pelams), funs, info, globs, fncaps, stypes)

# Describes an escaping first-class value in the `!dyn` diagnostic: an effect-carrying parameter or
# binding recorded by `xa-fncap-st-escpv` reads as one (a struct field carrying both `!e` and a concrete
# effect is not a builtin), every other entry is an effectful builtin.
def xa_fncap_esc_what(nm):
    if ((al_len(nm) > 5) and al_equal(al_sub(nm, 0, 5), " ?pv ")):
        return ("effect-carrying value " + al_sub(nm, 5, al_len(nm)))
    else:
        return ("effectful builtin " + nm)

# Enforces that effectful builtins cannot escape as first-class values from non-`!dyn` functions and tracks
# module-wide `has-ee`.
def xa_fncap_check_escbis(fn, hasdyn, istop, escbis, has_ee):
    if (escbis is None):
        return has_ee
    elif ((istop is None) and (hasdyn is None)):
        raise RuntimeError(("Capability error in " + (fn + (": " + (xa_fncap_esc_what(head(escbis)) + " cannot escape as first-class value without !dyn")))))
    else:
        return True

# Enforces that effectful user functions cannot escape as first-class values from non-`!dyn` functions and
# updates `has-ee`.
def xa_fncap_check_escfns(fn, hasdyn, istop, escfns, funs, info, globs, has_ee):
    if (escfns is None):
        return has_ee
    else:
        efn = head(escfns)
        if ((not al_equal(xa_fncap_fn_mask(efn, info, globs), 0)) or
            al_truthy(xa_fncap_unknown_ext_p(efn, funs, info, globs))):
            if ((istop is None) and (hasdyn is None)):
                raise RuntimeError(("Capability error in " + (fn + (": effectful function " + (efn + " cannot escape as first-class value without !dyn")))))
            else:
                return xa_fncap_check_escfns(fn, hasdyn, istop, tail(escfns), funs, info, globs, True)
        else:
            return xa_fncap_check_escfns(fn, hasdyn, istop, tail(escfns), funs, info, globs, has_ee)

# Enforces that effectful closures cannot escape as first-class values from non-`!dyn` functions and updates `has-ee`.
def xa_fncap_check_elams(fn, hasdyn, istop, elams, funs, info, globs, fncaps, stypes, has_ee):
    if (elams is None):
        return has_ee
    elif al_truthy(xa_fncap_lam_eff_p(head(elams), funs, info, globs, fncaps, stypes)):
        if ((istop is None) and (hasdyn is None)):
            raise RuntimeError(("Capability error in " + (fn + ": effectful closure cannot escape as first-class value without !dyn")))
        else:
            return xa_fncap_check_elams(fn, hasdyn, istop, tail(elams), funs, info, globs, fncaps, stypes, True)
    else:
        return xa_fncap_check_elams(fn, hasdyn, istop, tail(elams), funs, info, globs, fncaps, stypes, has_ee)

# Checks whether any external `.xao2` dependency carries `!dyn` (bit 256), propagating `has-ee` across
# compilation units.
def xa_fncap_deps_ext_dyneff_p(deps, info, globs):
    if (deps is None):
        return None
    else:
        d = head(deps)
        if (xa_sb_has_p(d, info) is None):
            xhit = xa_fncap_ext_lookup(d, globs)
            if ((not (xhit is None)) and numberp(tail(xhit)) and (not al_equal((tail(xhit) & 256), 0))):
                return True
            else:
                return xa_fncap_deps_ext_dyneff_p(tail(deps), info, globs)
        else:
            return xa_fncap_deps_ext_dyneff_p(tail(deps), info, globs)

# Pass 1 of capability enforcement: checks declared caps, typed-effect call-site bounds, parallel-worker purity,
# effectful escapes, and records ` ?xf <fn>` masks.
def xa_fncap_pass1_loop(names, fncaps, funs, info, globs, stypes, check_mod_p, allowed_mod, has_modcaps, has_ee):
    if (names is None):
        return cons(has_ee, globs)
    else:
        fn = head(names)
        rec = xa_sb_get_val(fn, info)
        if (rec is None):
            return xa_fncap_pass1_loop(tail(names), fncaps, funs, info, globs, stypes, check_mod_p, allowed_mod, has_modcaps, has_ee)
        else:
            chit = xa_sb_get(fn, fncaps)
            cspec = (None if ((chit is None) or (tail(chit) is None)) else tail(chit))
            hasdecl = al_bool((not (cspec is None)))
            dcaps = (head(cspec) if al_truthy(hasdecl) else None)
            rawstr = (tail(cspec) if al_truthy(hasdecl) else "")
            hasdyn = xa_str_in_list_p("dyn", dcaps)
            efdecl = (
                None
                if ((stypes is None) or (xa_sb_has_p(" ?has_fneffdecl", stypes) is None))
                else xa_sb_get_val((" ?fneffdecl:" + fn), stypes)
            )
            efset = (None if (efdecl is None) else xa_str_list_to_avl(efdecl, None))
            _mck = (
                xa_fncap_chk_decl_allowed(fn, dcaps, allowed_mod)
                if (al_truthy(check_mod_p) and al_truthy(has_modcaps))
                else True
            )
            _tck = xa_fncap_check_targs_loop(fn, efset, nth(10, rec), funs, fncaps, info, globs, stypes)
            _pfk = xa_fncap_check_pmapfns(fn, nth(6, rec), funs, info, globs)
            _plk = xa_fncap_check_pelams(fn, nth(7, rec), funs, info, globs, fncaps, stypes)
            ee1 = xa_fncap_check_escbis(fn, hasdyn, None, nth(8, rec), has_ee)
            ee2 = xa_fncap_check_escfns(fn, hasdyn, None, nth(4, rec), funs, info, globs, ee1)
            ee3 = xa_fncap_check_elams(fn, hasdyn, None, nth(5, rec), funs, info, globs, fncaps, stypes, ee2)
            imask = nth(0, rec)
            _cck = (
                True
                if al_equal(imask, 0)
                else xa_fncap_chk_inf_caps(fn, xa_mask_to_caps(imask), dcaps, hasdecl, rawstr)
            )
            ee4 = (
                ee3
                if al_truthy(ee3)
                else al_or(
                    xa_fncap_targs_dyn_ee_p(nth(10, rec), funs, fncaps, info, globs, stypes),
                    lambda: xa_fncap_deps_ext_dyneff_p(nth(2, rec), info, globs)
                )
            )
            dmask = xa_caps_to_mask(dcaps)
            globs1 = xa_sb_put(
                (" ?xd " + string_downcase(fn)),
                dmask,
                xa_sb_put((" ?xf " + string_downcase(fn)), imask, globs)
            )
            return xa_fncap_pass1_loop(tail(names), fncaps, funs, info, globs1, stypes, check_mod_p, allowed_mod, has_modcaps, ee4)

# Checks whether any parallel-worker lambda performs an indirect/dynamic closure call, directly or through a callee
# it calls (`xa-fncap-deps-poly-or-ind-p`).
def xa_fncap_pelams_ind_p(pelams, info, stypes):
    if (pelams is None):
        return None
    elif al_truthy(nth(1, head(pelams))):
        return True
    elif al_truthy(xa_fncap_deps_poly_or_ind_p(nth(3, head(pelams)), info, stypes)):
        return True
    else:
        return xa_fncap_pelams_ind_p(tail(pelams), info, stypes)

# True when one of the direct callees `deps` of a parallel worker is effect-polymorphic (` ?fneffdecl:`), so its
# effect at the call depends on arguments this pass cannot see (`(dispatch r x)` on an `(Router !io)`), or makes an
# effect-tracked dynamic call of its own (`ind` = `'tracked`), whose callback the type checker charges only to that
# callee's caller. Once effectful closures escape, either can run one inside the worker, which must stay pure. A
# callee with an untracked dynamic call is left to pass 2, which requires `!dyn` of it (and so purity checks reject it).
def xa_fncap_deps_poly_or_ind_p(deps, info, stypes):
    if (deps is None):
        return None
    elif al_truthy(xa_fncap_dep_poly_or_ind_p(head(deps), info, stypes)):
        return True
    else:
        return xa_fncap_deps_poly_or_ind_p(tail(deps), info, stypes)

# One callee of `xa-fncap-deps-poly-or-ind-p`.
def xa_fncap_dep_poly_or_ind_p(d, info, stypes):
    irec = xa_sb_get_val(d, info)
    return (
        (al_bool((not (irec is None))) and al_eq(nth(1, irec), sym("tracked"))) or
        (
            al_bool((not (stypes is None))) and
            al_bool((not (xa_sb_get_val((" ?fneffdecl:" + d), stypes) is None)))
        )
    )

# Checks whether any parallel-worker target function performs an indirect/dynamic or effect-polymorphic call, itself
# or through a direct callee (`xa-fncap-deps-poly-or-ind-p`); a worker with effect-typed callback parameters counts
# too, since its arguments (list elements, fold accumulators) are unchecked.
def xa_fncap_pmapfns_ind_p(pmapfns, info, stypes):
    if (pmapfns is None):
        return None
    else:
        pfn = head(pmapfns)
        irec = xa_sb_get_val(pfn, info)
        if (((not (irec is None)) and al_truthy(nth(1, irec))) or
            ((not (irec is None)) and al_truthy(xa_fncap_deps_poly_or_ind_p(nth(2, irec), info, stypes))) or
            ((not (stypes is None)) and (not (xa_sb_get_val((" ?fneffdecl:" + pfn), stypes) is None))) or
            (not (xa_fncap_callee_eff_params(pfn, stypes) is None))):
            return True
        else:
            return xa_fncap_pmapfns_ind_p(tail(pmapfns), info, stypes)

# Rejects dynamic closure calls inside parallel workers whenever the module has escaping effectful closures (`has-ee`).
def xa_fncap_check_pmap_ind(fn, pmapfns, pelams, info, stypes, has_ee, has_pi):
    if ((pmapfns is None) and (pelams is None)):
        return has_pi
    else:
        l_ind = xa_fncap_pelams_ind_p(pelams, info, stypes)
        f_ind = xa_fncap_pmapfns_ind_p(pmapfns, info, stypes)
        if (al_truthy(l_ind) and al_truthy(has_ee)):
            raise RuntimeError("Capability error: pmap worker lambda cannot perform dynamic closure call when module has escaping effectful closures")
        elif (al_truthy(f_ind) and al_truthy(has_ee)):
            raise RuntimeError(("Capability error in " + (fn + ": pmap target cannot perform dynamic closure call when module has escaping effectful closures")))
        else:
            return (has_pi if al_truthy(has_pi) else (l_ind if al_truthy(l_ind) else f_ind))

# Maps each parameter symbol of a function to its 0-based positional index (keyed by name string) in an AVL table.
def xa_fncap_param_idx_map(pnames, idx, acc):
    if (pnames is None):
        return acc
    else:
        return xa_fncap_param_idx_map(tail(pnames), (idx + 1), xa_avl_put(str(head(pnames)), idx, acc))

# Checks whether an integer parameter index is already recorded in `xs`.
def xa_fncap_int_in_list_p(x, xs):
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xa_fncap_int_in_list_p(x, tail(xs))

# Walks a function body to verify all dynamic calls target unshadowed parameters of the function directly,
# returning the list of invoked parameter indices or `'bad` if any other indirect call occurs.
def xa_fncap_param_ind_loop(stk, pmap, pset, funs, info, globs, stypes, pidxs):
    if (stk is None):
        return pidxs
    else:
        it = head(stk)
        rem = tail(stk)
        expr = head(it)
        sh = tail(it)
        if (pairp(expr) is None):
            return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return sym("bad")
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
                elif al_equal(__xar_case_k, sym("let")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
                    else:
                        bnds = head(args)
                        s1 = xa_fncap_push_let_rhss(bnds, sh, rem)
                        nsh = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), sh)
                        return xa_fncap_param_ind_loop(xa_push_exprs_with(nsh, s1, tail(args)), pmap, pset, funs, info, globs, stypes, pidxs)
                elif al_equal(__xar_case_k, sym("let*")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
                    else:
                        lr = xa_fncap_push_letstar(head(args), sh, rem)
                        return xa_fncap_param_ind_loop(xa_push_exprs_with(head(lr), tail(lr), tail(args)), pmap, pset, funs, info, globs, stypes, pidxs)
                elif al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
                    else:
                        nsh = xa_sym_set_add_list(xa_pure_param_names(head(args), None), sh)
                        s1 = cons(cons(nth(1, args), sh), xa_push_exprs_with(nsh, rem, tail(tail(args))))
                        return xa_fncap_param_ind_loop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
                elif al_equal(__xar_case_k, sym("lambda")):
                    if (pairp(args) is None):
                        return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
                    else:
                        lh = xa_parse_lambda_hdr(args)
                        allb = xa_sym_set_add_list(nth(1, lh), xa_sym_set_add_list(pset, sh))
                        lr = xa_fncap_analyze_lam_work([[allb, nth(4, lh)]], funs, 0, None, None, None, None, None, None, None, 0, None, None, None, [stypes, "", None])
                        if (al_truthy(nth(1, lr)) or al_truthy(xa_fncap_has_unknown_ext_p(nth(3, lr), funs, globs))):
                            return sym("bad")
                        else:
                            return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_fncap_param_ind_loop(xa_fncap_push_cond(args, sh, rem), pmap, pset, funs, info, globs, stypes, pidxs)
                elif al_equal(__xar_case_k, sym("case")):
                    if (pairp(args) is None):
                        return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
                    else:
                        return xa_fncap_param_ind_loop(cons(cons(head(args), sh), xa_fncap_push_case(tail(args), sh, rem)), pmap, pset, funs, info, globs, stypes, pidxs)
                elif al_equal(__xar_case_k, sym("if")) or al_equal(__xar_case_k, sym("and")) or al_equal(__xar_case_k, sym("or")) or al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("catch-return")) or al_equal(__xar_case_k, sym("return-val")) or al_equal(__xar_case_k, sym("values")) or al_equal(__xar_case_k, sym("with-arena")):
                    return xa_fncap_param_ind_loop(xa_push_exprs_with(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs)
                else:
                    hn = str(hd)
                    if al_equal(hn, "__xa_vec_lit"):
                        return xa_fncap_param_ind_loop(rem, pmap, pset, funs, info, globs, stypes, pidxs)
                    elif (al_equal(hn, "__xa_setq") or al_equal(hn, "__xa_uniq")):
                        s1 = (cons(cons(nth(1, args), sh), rem) if pairp(tail(args)) else rem)
                        return xa_fncap_param_ind_loop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
                    elif al_equal(hn, "__xa_while"):
                        return xa_fncap_param_ind_loop(xa_push_exprs_with(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs)
                    elif al_truthy(xa_sb_has_p(hn, sh)):
                        return sym("bad")
                    elif (not (xa_avl_get(hn, pmap) is None)):
                        pidx = tail(xa_avl_get(hn, pmap))
                        np = (pidxs if al_truthy(xa_fncap_int_in_list_p(pidx, pidxs)) else cons(pidx, pidxs))
                        return xa_fncap_param_ind_loop(xa_push_exprs_with(sh, rem, args), pmap, pset, funs, info, globs, stypes, np)
                    elif (not (xa_sb_get_val(hn, funs) is None)):
                        frec = xa_sb_get_val(hn, funs)
                        if (al_num_eq(xa_list_len(args), nth(1, frec)) and
                            (xa_fncap_unknown_ext_p(hn, funs, info, globs) is None) and
                            (xa_fncap_callee_eff_params(hn, stypes) is None) and
                            ((stypes is None) or (xa_sb_get_val((" ?fneffdecl:" + hn), stypes) is None))):
                            return xa_fncap_param_ind_loop(xa_push_exprs_with(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs)
                        else:
                            return sym("bad")
                    else:
                        hk = xa_fncap_ho_kind(hn)
                        if (hk is None):
                            return xa_fncap_param_ind_loop(xa_push_exprs_with(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs)
                        elif al_equal(hk, 3):
                            if (pairp(args) is None):
                                return sym("bad")
                            else:
                                t0 = head(args)
                                s1 = xa_push_exprs_with(sh, rem, tail(args))
                                if (symbolp(t0) and (xa_sb_has_p(str(t0), sh) is None)):
                                    tn = str(t0)
                                    ph = xa_avl_get(tn, pmap)
                                    if (not (ph is None)):
                                        pidx = tail(ph)
                                        np = (pidxs if al_truthy(xa_fncap_int_in_list_p(pidx, pidxs)) else cons(pidx, pidxs))
                                        return xa_fncap_param_ind_loop(s1, pmap, pset, funs, info, globs, stypes, np)
                                    elif (al_truthy(xa_sb_has_p(tn, funs)) and
                                        (xa_fncap_unknown_ext_p(tn, funs, info, globs) is None) and
                                        ((stypes is None) or (xa_sb_get_val((" ?fneffdecl:" + tn), stypes) is None))):
                                        return xa_fncap_param_ind_loop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
                                    elif ((not (xa_builtin_info(xa_bi_name(tn)) is None)) and
                                        (xa_fncap_ho_kind(tn) is None) and
                                        (xa_extern_c_p(tn, stypes) is None)):
                                        return xa_fncap_param_ind_loop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
                                    else:
                                        return sym("bad")
                                elif al_truthy(xa_fncap_is_inline_lam_p(t0)):
                                    lh = xa_parse_lambda_hdr(tail(t0))
                                    nsh = xa_sym_set_add_list(nth(1, lh), sh)
                                    return xa_fncap_param_ind_loop(xa_push_exprs_with(nsh, s1, nth(4, lh)), pmap, pset, funs, info, globs, stypes, pidxs)
                                else:
                                    return sym("bad")
                        elif (al_equal(hk, 0) or al_equal(hk, 1)):
                            if (pairp(args) is None):
                                return sym("bad")
                            else:
                                t0 = head(args)
                                s1 = xa_push_exprs_with(sh, rem, tail(args))
                                if al_truthy(xa_fncap_is_inline_lam_p(t0)):
                                    lh = xa_parse_lambda_hdr(tail(t0))
                                    nsh = xa_sym_set_add_list(nth(1, lh), sh)
                                    return xa_fncap_param_ind_loop(xa_push_exprs_with(nsh, s1, nth(4, lh)), pmap, pset, funs, info, globs, stypes, pidxs)
                                elif (symbolp(t0) and
                                    (xa_sb_has_p(str(t0), sh) is None) and
                                    al_truthy(xa_sb_has_p(str(t0), funs)) and
                                    (xa_fncap_unknown_ext_p(str(t0), funs, info, globs) is None) and
                                    ((stypes is None) or (xa_sb_get_val((" ?fneffdecl:" + str(t0)), stypes) is None))):
                                    return xa_fncap_param_ind_loop(s1, pmap, pset, funs, info, globs, stypes, pidxs)
                                else:
                                    return sym("bad")
                        else:
                            return xa_fncap_param_ind_loop(xa_push_exprs_with(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs)

# Seeds candidate non-`!dyn` indirect-calling functions whose only dynamic calls target unshadowed parameters
# (a function passing an unchecked `'dyn` value to an effect-typed callback parameter never qualifies).
def xa_fncap_init_cands(names, fncaps, funs, info, globs, stypes, acc):
    if (names is None):
        return acc
    else:
        fn = head(names)
        rec = xa_sb_get_val(fn, info)
        if ((rec is None) or (nth(1, rec) is None) or al_truthy(xa_fncap_targs_has_dyn_p(nth(10, rec)))):
            return xa_fncap_init_cands(tail(names), fncaps, funs, info, globs, stypes, acc)
        else:
            chit = xa_sb_get(fn, fncaps)
            cspec = (None if ((chit is None) or (tail(chit) is None)) else tail(chit))
            dcaps = (None if (cspec is None) else head(cspec))
            hasdyn = xa_str_in_list_p("dyn", dcaps)
            if al_truthy(hasdyn):
                return xa_fncap_init_cands(tail(names), fncaps, funs, info, globs, stypes, acc)
            else:
                frec = xa_sb_get_val(fn, funs)
                if ((frec is None) or (nth(3, frec) is None)):
                    return xa_fncap_init_cands(tail(names), fncaps, funs, info, globs, stypes, acc)
                else:
                    pnames = xa_pure_param_names(nth(2, frec), None)
                    pmap = xa_fncap_param_idx_map(pnames, 0, None)
                    pidxs = xa_fncap_param_ind_loop(xa_push_exprs_with(None, None, nth(3, frec)), pmap, pnames, funs, info, globs, stypes, None)
                    if (al_eq(pidxs, sym("bad")) or (pidxs is None)):
                        return xa_fncap_init_cands(tail(names), fncaps, funs, info, globs, stypes, acc)
                    else:
                        return xa_fncap_init_cands(tail(names), fncaps, funs, info, globs, stypes, xa_sb_put(fn, cons(True, pidxs), acc))

# Pushes a list of expressions tagged with `(sh . all-lex)` onto the call-site verification stack.
def xa_fncap_s_push(exprs, sh, all_lex, stk):
    if (exprs is None):
        return stk
    else:
        return xa_fncap_s_push(tail(exprs), sh, all_lex, cons([head(exprs), sh, all_lex], stk))

# Pushes `let` RHS expressions onto the call-site verification stack.
def xa_fncap_s_push_let_rhss(bnds, sh, all_lex, stk):
    if (bnds is None):
        return stk
    else:
        b = head(bnds)
        s1 = (cons([nth(1, b), sh, all_lex], stk) if (pairp(b) and pairp(tail(b))) else stk)
        return xa_fncap_s_push_let_rhss(tail(bnds), sh, all_lex, s1)

# Pushes sequential `let*` RHS expressions onto the call-site verification stack, returning `(final-sh final-lex . stk)`.
def xa_fncap_s_push_letstar(bnds, sh, all_lex, stk):
    if (bnds is None):
        return cons(cons(sh, all_lex), stk)
    else:
        b = head(bnds)
        s1 = (cons([nth(1, b), sh, all_lex], stk) if (pairp(b) and pairp(tail(b))) else stk)
        bns = xa_o2_let_bnd_names([b], None)
        nsh = xa_sym_set_add_list(bns, sh)
        nlex = xa_sym_set_add_list(bns, all_lex)
        return xa_fncap_s_push_letstar(tail(bnds), nsh, nlex, s1)

# Pushes `cond` clause expressions onto the call-site verification stack.
def xa_fncap_s_push_cond(cls, sh, all_lex, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        s1 = (xa_fncap_s_push(cl, sh, all_lex, stk) if pairp(cl) else stk)
        return xa_fncap_s_push_cond(tail(cls), sh, all_lex, s1)

# Pushes `case` arm bodies onto the call-site verification stack.
def xa_fncap_s_push_case(cls, sh, all_lex, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        s1 = (xa_fncap_s_push(tail(cl), sh, all_lex, stk) if pairp(cl) else stk)
        return xa_fncap_s_push_case(tail(cls), sh, all_lex, s1)

# Tests whether one argument passed to a candidate pure HO function is statically pure and indirection-free (a function
# with effect-typed callback parameters never is: the candidate calls it with unchecked arguments).
def xa_fncap_pure_ho_arg_p(arg, sh, all_lex, cur_fn, cur_pmap, target_fn, target_idx, funs, info, globs, fncaps, stypes):
    if ((not (cur_fn is None)) and
        al_equal(cur_fn, target_fn) and
        symbolp(arg) and
        (xa_sb_has_p(str(arg), sh) is None)):
        ph = xa_avl_get(str(arg), cur_pmap)
        return (al_bool((not (ph is None))) and al_equal(tail(ph), target_idx))
    elif al_truthy(xa_fncap_is_inline_lam_p(arg)):
        lh = xa_parse_lambda_hdr(tail(arg))
        nbnd = xa_sym_set_add_list(nth(1, lh), all_lex)
        lr = xa_fncap_analyze_lam_work([[nbnd, nth(4, lh)]], funs, 0, None, None, None, None, None, None, None, 0, None, None, None, [stypes, ("<top-level>" if (cur_fn is None) else cur_fn), None])
        return (
            al_bool((nth(1, lr) is None)) and
            (
                al_bool((xa_fncap_lam_eff_p(lr, funs, info, globs, fncaps, stypes) is None)) and
                al_bool((xa_fncap_has_unknown_ext_p(nth(3, lr), funs, globs) is None))
            )
        )
    elif (symbolp(arg) and (xa_sb_has_p(str(arg), all_lex) is None)):
        anm = str(arg)
        if al_truthy(xa_sb_has_p(anm, funs)):
            arec = xa_sb_get_val(anm, info)
            return (
                al_equal(xa_fncap_fn_mask(anm, info, globs), 0) and
                (
                    al_bool((xa_fncap_unknown_ext_p(anm, funs, info, globs) is None)) and
                    (
                        al_bool((xa_fncap_fn_hasdyn_p(anm, fncaps, info, globs) is None)) and
                        (
                            (al_bool((stypes is None)) or al_bool((xa_sb_get_val((" ?fneffdecl:" + anm), stypes) is None))) and
                            (
                                al_bool((not (arec is None))) and
                                (al_bool((nth(1, arec) is None)) and al_bool((xa_fncap_callee_eff_params(anm, stypes) is None)))
                            )
                        )
                    )
                )
            )
        else:
            return (
                al_bool((not (xa_builtin_info(xa_bi_name(anm)) is None))) and
                (
                    al_bool((xa_extern_c_p(anm, stypes) is None)) and
                    (al_bool((xa_op_required_cap(anm) is None)) and al_bool((xa_fncap_ho_kind(anm) is None)))
                )
            )
    else:
        return None

# Verifies every dynamically-called parameter index of `target-fn` receives a statically pure argument at one call site.
def xa_fncap_cand_args_ok_p(pidxs, args, sh, all_lex, cur_fn, cur_pmap, target_fn, funs, info, globs, fncaps, stypes):
    if (pidxs is None):
        return True
    elif al_truthy(xa_fncap_pure_ho_arg_p(nth(head(pidxs), args), sh, all_lex, cur_fn, cur_pmap, target_fn, head(pidxs), funs, info, globs, fncaps, stypes)):
        return xa_fncap_cand_args_ok_p(tail(pidxs), args, sh, all_lex, cur_fn, cur_pmap, target_fn, funs, info, globs, fncaps, stypes)
    else:
        return None

# Walks expressions to disqualify any candidate HO function that escapes as a value or receives a non-pure arg.
def xa_fncap_verify_sites_loop(stk, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands):
    if ((stk is None) or (cands is None)):
        return cands
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        sh = nth(1, it)
        all_lex = nth(2, it)
        if symbolp(expr):
            nm = str(expr)
            if ((xa_sb_has_p(nm, all_lex) is None) and (not (xa_sb_get_val(nm, cands) is None))):
                return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, xa_sb_put(nm, None, cands))
            else:
                return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
        elif (pairp(expr) is None):
            return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_fncap_verify_sites_loop(xa_fncap_s_push(expr, sh, all_lex, rem), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                elif al_equal(__xar_case_k, sym("let")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                    else:
                        bnds = head(args)
                        s1 = xa_fncap_s_push_let_rhss(bnds, sh, all_lex, rem)
                        bns = xa_o2_let_bnd_names(bnds, None)
                        nsh = xa_sym_set_add_list(bns, sh)
                        nlex = xa_sym_set_add_list(bns, all_lex)
                        return xa_fncap_verify_sites_loop(xa_fncap_s_push(tail(args), nsh, nlex, s1), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                elif al_equal(__xar_case_k, sym("let*")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                    else:
                        lr = xa_fncap_s_push_letstar(head(args), sh, all_lex, rem)
                        nsh = head(head(lr))
                        nlex = tail(head(lr))
                        return xa_fncap_verify_sites_loop(xa_fncap_s_push(tail(args), nsh, nlex, tail(lr)), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                elif al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                    else:
                        pns = xa_pure_param_names(head(args), None)
                        nsh = xa_sym_set_add_list(pns, sh)
                        nlex = xa_sym_set_add_list(pns, all_lex)
                        s1 = cons([nth(1, args), sh, all_lex], xa_fncap_s_push(tail(tail(args)), nsh, nlex, rem))
                        return xa_fncap_verify_sites_loop(s1, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                elif al_equal(__xar_case_k, sym("lambda")):
                    if (pairp(args) is None):
                        return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                    else:
                        lh = xa_parse_lambda_hdr(args)
                        pns = nth(1, lh)
                        nsh = xa_sym_set_add_list(pns, sh)
                        nlex = xa_sym_set_add_list(pns, all_lex)
                        return xa_fncap_verify_sites_loop(xa_fncap_s_push(nth(4, lh), nsh, nlex, rem), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_fncap_verify_sites_loop(xa_fncap_s_push_cond(args, sh, all_lex, rem), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                elif al_equal(__xar_case_k, sym("case")):
                    if (pairp(args) is None):
                        return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                    else:
                        return xa_fncap_verify_sites_loop(cons([head(args), sh, all_lex], xa_fncap_s_push_case(tail(args), sh, all_lex, rem)), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                elif al_equal(__xar_case_k, sym("if")) or al_equal(__xar_case_k, sym("and")) or al_equal(__xar_case_k, sym("or")) or al_equal(__xar_case_k, sym("progn")) or al_equal(__xar_case_k, sym("catch-return")) or al_equal(__xar_case_k, sym("return-val")) or al_equal(__xar_case_k, sym("values")) or al_equal(__xar_case_k, sym("with-arena")):
                    return xa_fncap_verify_sites_loop(xa_fncap_s_push(args, sh, all_lex, rem), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                else:
                    hn = str(hd)
                    if al_equal(hn, "__xa_vec_lit"):
                        return xa_fncap_verify_sites_loop(rem, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                    elif (al_equal(hn, "__xa_setq") or al_equal(hn, "__xa_uniq")):
                        s1 = (cons([nth(1, args), sh, all_lex], rem) if pairp(tail(args)) else rem)
                        return xa_fncap_verify_sites_loop(s1, cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                    elif al_equal(hn, "__xa_while"):
                        return xa_fncap_verify_sites_loop(xa_fncap_s_push(args, sh, all_lex, rem), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)
                    elif ((xa_sb_has_p(hn, all_lex) is None) and (not (xa_sb_get_val(hn, cands) is None))):
                        ce = xa_sb_get_val(hn, cands)
                        frec = xa_sb_get_val(hn, funs)
                        ok = (
                            (
                                xa_fncap_cand_args_ok_p(tail(ce), args, sh, all_lex, cur_fn, cur_pmap, hn, funs, info, globs, fncaps, stypes)
                                if al_num_eq(xa_list_len(args), nth(1, frec))
                                else None
                            )
                            if (not (frec is None))
                            else None
                        )
                        cands1 = (cands if al_truthy(ok) else xa_sb_put(hn, None, cands))
                        return xa_fncap_verify_sites_loop(xa_fncap_s_push(args, sh, all_lex, rem), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands1)
                    else:
                        return xa_fncap_verify_sites_loop(xa_fncap_s_push(args, sh, all_lex, rem), cur_fn, cur_pmap, funs, info, globs, fncaps, stypes, cands)

# Runs call-site and escape verification for candidate pure HO functions across all module function bodies.
def xa_fncap_verify_all_fns(names, funs, info, globs, fncaps, stypes, cands):
    if ((names is None) or (cands is None)):
        return cands
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if ((frec is None) or (nth(3, frec) is None)):
            return xa_fncap_verify_all_fns(tail(names), funs, info, globs, fncaps, stypes, cands)
        else:
            pnames = xa_pure_param_names(nth(2, frec), None)
            pmap = xa_fncap_param_idx_map(pnames, 0, None)
            plex = xa_sym_set_add_list(pnames, None)
            cands1 = xa_fncap_verify_sites_loop(xa_fncap_s_push(nth(3, frec), None, plex, None), fn, pmap, funs, info, globs, fncaps, stypes, cands)
            return xa_fncap_verify_all_fns(tail(names), funs, info, globs, fncaps, stypes, cands1)

# Computes verified pure-HO candidates for whole-program `has-ee` builds (functions whose only dynamic calls
# target unshadowed parameters, never escape as values, and receive only statically pure indirection-free args).
def xa_fncap_safe_ind_info(names, funs, info, globs, fncaps, stypes, xcmtops):
    __th_1 = None
    __th_2 = xa_fncap_init_cands(names, fncaps, funs, info, globs, stypes, __th_1)
    __th_3 = xa_fncap_verify_all_fns(names, funs, info, globs, fncaps, stypes, __th_2)
    return xa_fncap_verify_sites_loop(xa_fncap_s_push(xcmtops, None, None, None), None, None, funs, info, globs, fncaps, stypes, __th_3)

# Pass 2 of capability enforcement: requires `!dyn` on any function making an UNACCOUNTED dynamic closure
# call when `has-ee` is set. A call whose target the effect checker already charges (`'tracked`, a callback
# read out of an effect-parameterized container or struct field) is exempt, and never counts as the
# `PURE_IND_CALL` an escaping effectful closure may not be linked against.
def xa_fncap_pass2_loop(names, fncaps, info, stypes, has_ee, has_pi, safe_info):
    if (names is None):
        return has_pi
    else:
        fn = head(names)
        rec = xa_sb_get_val(fn, info)
        if (rec is None):
            return xa_fncap_pass2_loop(tail(names), fncaps, info, stypes, has_ee, has_pi, safe_info)
        else:
            pi0 = xa_fncap_check_pmap_ind(fn, nth(6, rec), nth(7, rec), info, stypes, has_ee, has_pi)
            if (nth(1, rec) is None):
                return xa_fncap_pass2_loop(tail(names), fncaps, info, stypes, has_ee, pi0, safe_info)
            else:
                chit = xa_sb_get(fn, fncaps)
                cspec = (None if ((chit is None) or (tail(chit) is None)) else tail(chit))
                dcaps = (None if (cspec is None) else head(cspec))
                trkd = al_eq(nth(1, rec), sym("tracked"))
                hasdyn = xa_str_in_list_p("dyn", dcaps)
                if al_truthy(has_ee):
                    if (al_truthy(hasdyn) or
                        al_truthy(trkd) or
                        ((not (safe_info is None)) and (not (xa_sb_get_val(fn, safe_info) is None)))):
                        return xa_fncap_pass2_loop(tail(names), fncaps, info, stypes, has_ee, pi0, safe_info)
                    else:
                        raise RuntimeError(("Capability error in " + (fn + ": dynamic closure call requires !dyn when module has escaping effectful closures")))
                else:
                    return xa_fncap_pass2_loop(tail(names), fncaps, info, stypes, has_ee, (pi0 if al_truthy(pi0) else (al_bool((hasdyn is None)) and al_bool((trkd is None)))), safe_info)

# Collects verified non-escaping `'fn` target names from `targs` (recursing into `'lamrec`) into `globs` as `" ?xcok <name>" -> mask`.
def xa_fncap_mark_targs_clo_ok(stk, info, globs, acc):
    if (stk is None):
        return acc
    else:
        ta = head(stk)
        rem = tail(stk)
        kind = nth(3, ta)
        aval = nth(4, ta)
        if al_eq(kind, sym("fn")):
            m = xa_fncap_fn_mask(aval, info, globs)
            return xa_fncap_mark_targs_clo_ok(rem, info, globs, (xa_sb_put((" ?xcok " + string_downcase(aval)), m, acc) if (not al_equal(m, 0)) else acc))
        elif al_eq(kind, sym("lamrec")):
            return xa_fncap_mark_targs_clo_ok(xa_append_fast(nth(9, aval), rem), info, globs, acc)
        else:
            return xa_fncap_mark_targs_clo_ok(rem, info, globs, acc)

# Records `" ?xcok <name>"` for every verified effect-typed/effect-poly `'fn` argument across all functions in `info`.
def xa_fncap_mark_all_clo_ok(names, info, globs, acc):
    if (names is None):
        return acc
    else:
        rec = xa_sb_get_val(head(names), info)
        return xa_fncap_mark_all_clo_ok(tail(names), info, globs, (
            acc
            if ((rec is None) or (nth(10, rec) is None))
            else xa_fncap_mark_targs_clo_ok(nth(10, rec), info, globs, acc)
        ))

# Records `" ?xsafe <fn>" -> pidxs` in `globs` for every verified pure higher-order candidate in `safe-info` (its
# dynamically called parameter indices), so `xa-gtyp-chk-pure-ho-args` checks each argument passed there against the
# types the checker inferred, including the parameters of an unannotated lambda, which this pass cannot see.
def xa_fncap_mark_safe(names, safe_info, acc):
    if (names is None):
        return acc
    else:
        ce = xa_sb_get_val(head(names), safe_info)
        return xa_fncap_mark_safe(tail(names), safe_info, (
            xa_sb_put((" ?xsafe " + string_downcase(head(names))), tail(ce), acc)
            if (pairp(ce) and pairp(tail(ce)))
            else acc
        ))

# Top-level per-function capability verifier enforcing pure-by-default, effect-annotated/polymorphic function
# bounds, `!dyn` isolation, worker purity, and `.xao2` ` ?xf`/` ?xe`/` ?xi` metadata.
def xa_check_fn_caps_mod(mod, check_mod_p):
    "Enforce pure-by-default functions, effect-checked closures, !dyn, and cross-XAO2 caps across module."
    _cbv = xa_ffi_check_callbacks_early(mod)
    names = xa_cmod_xcmfunord(mod)
    funs = xa_cmod_xcmfuns(mod)
    globs0 = xa_cmod_xcmglobs(mod)
    fncaps = xa_cmod_fncaps(mod)
    tt0 = xa_cmod_typtbl(mod)
    stypes = (None if (tt0 is None) else head(tail(tt0)))
    modcaps = xa_cmod_caps(mod)
    hasmc = al_bool((not (modcaps is None)))
    allowed = (tail(modcaps) if al_truthy(hasmc) else None)
    notc = al_bool((not (xa_nth_safe(6, xa_cmod_cflags(mod)) is None)))
    ut_pre = xa_uq_build_tbl(funs, xa_cmod_utbl(mod), globs0)
    upstr = xa_fncap_build_upstr(ut_pre)
    fidx = xa_fncap_build_idx(stypes, upstr)
    ir = xa_fncap_init_info_par(names, fncaps, funs, globs0, stypes, notc, fidx, xa_cmod_sandbox_p(mod))
    info0 = nth(0, ir)
    depnames = nth(1, ir)
    hasu0 = nth(2, ir)
    uqfns = nth(3, ir)
    lafns = nth(4, ir)
    sqfns = nth(5, ir)
    info1 = xa_fncap_fp_loop(depnames, fncaps, info0, globs0, stypes)
    trec = xa_fncap_scan_exprs(xa_cmod_xcmtops(mod), None, funs, globs0, [stypes, "<top-level>", None, notc, None, None, fidx])
    hasu = (hasu0 | nth(9, trec))
    p1 = xa_fncap_pass1_loop(names, fncaps, funs, info1, globs0, stypes, check_mod_p, allowed, hasmc, None)
    ee1 = head(p1)
    globs1 = tail(p1)
    _ttg = xa_fncap_check_targs_loop("<top-level>", None, nth(10, trec), funs, fncaps, info1, globs0, stypes)
    _tpf = xa_fncap_check_pmapfns("<top-level>", nth(6, trec), funs, info1, globs0)
    _tpl = xa_fncap_check_pelams("<top-level>", nth(7, trec), funs, info1, globs0, fncaps, stypes)
    ee2 = xa_fncap_check_escbis("<top-level>", None, True, nth(8, trec), ee1)
    ee3 = xa_fncap_check_escfns("<top-level>", None, True, nth(4, trec), funs, info1, globs0, ee2)
    ee4 = xa_fncap_check_elams("<top-level>", None, True, nth(5, trec), funs, info1, globs0, fncaps, stypes, ee3)
    has_ee = (
        ee4
        if al_truthy(ee4)
        else al_or(
            xa_fncap_targs_dyn_ee_p(nth(10, trec), funs, fncaps, info1, globs0, stypes),
            lambda: al_or(
                xa_fncap_deps_ext_dyneff_p(nth(2, trec), info1, globs0),
                lambda: al_or(
                    xa_fncap_targs_cont_ee_p(nth(10, trec), None, funs, info1, globs0, stypes),
                    lambda: xa_fncap_any_cont_ee_p(names, funs, info1, globs0, stypes)
                )
            )
        )
    )
    pi0 = xa_fncap_check_pmap_ind("<top-level>", nth(6, trec), nth(7, trec), info1, stypes, has_ee, None)
    _tind = (
        raise_err("Capability error: top-level dynamic closure call not allowed when module has escaping effectful closures")
        if (al_eq(nth(1, trec), True) and al_truthy(has_ee))
        else (
            lambda tmask0:
                (
                    lambda tmask:
                        (
                            raise_err("Capability error in <top-level>: requires !dyn (top-level has no !dyn declaration)")
                            if (not al_equal((tmask & 256), 0))
                            else True
                        )
                )(xa_fncap_merge_targs(nth(10, trec), fncaps, info1, globs0, stypes, tmask0))
        )(xa_fncap_merge_deps(nth(2, trec), info1, globs0, nth(0, trec)))
    )
    safe_info = (
        xa_fncap_safe_ind_info(names, funs, info1, globs0, fncaps, stypes, xa_cmod_xcmtops(mod))
        if (al_truthy(has_ee) and al_equal(xa_cmod_xcmobjpfx(mod), ""))
        else None
    )
    pi1 = xa_fncap_pass2_loop(names, fncaps, info1, stypes, has_ee, pi0, safe_info)
    has_pi = (pi1 if al_truthy(pi1) else al_eq(nth(1, trec), True))
    globs1b = xa_fncap_mark_targs_clo_ok(nth(10, trec), info1, globs0, xa_fncap_mark_all_clo_ok(names, info1, globs0, globs1))
    globs1c = (
        globs1b
        if (safe_info is None)
        else xa_fncap_mark_safe(map_keys(safe_info), safe_info, globs1b)
    )
    globs2 = xa_sb_put(
        " ?xi ",
        (1 if al_truthy(has_pi) else 0),
        xa_sb_put(" ?xe ", (1 if al_truthy(has_ee) else 0), globs1c)
    )
    mod1 = xa_cmod_with_v(mod, map_put(tail(tail(tail(mod))), 2, globs2))
    has_real_u = al_bool((not al_equal((hasu & 1), 0)))
    has_let_ann = al_bool((not al_equal((hasu & 2), 0)))
    ut0 = xa_cmod_utbl(mod1)
    ut1 = (ut0 if al_truthy(xa_sb_has_p(" ?saw_uq_scan", ut0)) else xa_sb_put(" ?saw_uq_scan", True, ut0))
    ut2 = (
        xa_sb_put(" ?has_uniq_use", True, ut1)
        if (al_truthy(has_real_u) and (xa_sb_has_p(" ?has_uniq_use", ut1) is None))
        else ut1
    )
    ut3 = (
        xa_sb_put(" ?no_xu", True, ut2)
        if ((globs0 is None) and (xa_sb_has_p(" ?no_xu", ut2) is None))
        else ut2
    )
    ut4 = xa_sb_put(
        " ?saw_uq_mentions",
        True,
        xa_sb_put(
            " ?uq_hasu_funs",
            (None if al_num_eq(al_len(uqfns), 0) else uqfns),
            xa_sb_put(
                " ?saw_uq_hasu",
                True,
                xa_sb_put(" ?setq_fns", sqfns, xa_sb_put(" ?saw_setq_scan", True, ut3))
            )
        )
    )
    mod2 = xa_cmod_set_utbl(mod1, ut4)
    if al_truthy(has_let_ann):
        tt = xa_cmod_typtbl(mod2)
        ft = (None if (tt is None) else head(tt))
        __th_1 = (None if (tt is None) else head(tail(tt)))
        __th_2 = xa_sb_put(" ?has_gen", True, __th_1)
        __th_3 = xa_sb_put(" ?has_let_ann", True, __th_2)
        __th_4 = xa_sb_put(" ?let_ann_fns", lafns, __th_3)
        __th_5 = [ft, __th_4]
        return xa_cmod_set_typtbl(mod2, __th_5)
    else:
        return mod2

# Tests whether unique variable id `uid` has already been consumed in the `dead` state `(map . uid-list)`.
def xa_uq_dead_has_p(uid, dead):
    return xa_sb_has_p(uid, head(dead))

# Marks unique variable id `uid` as consumed in `dead` (idempotently recording it in both map and branch log).
def xa_uq_dead_mark(uid, dead):
    if al_truthy(xa_uq_dead_has_p(uid, dead)):
        return dead
    else:
        return cons(xa_sb_put(uid, True, head(dead)), cons(uid, tail(dead)))

# Joins consumed uids produced inside a branch (stopping at pre-branch tail) into acc.
def xa_uq_dead_join(br_uids, stop_uids, acc):
    if ((br_uids is None) or al_eq(br_uids, stop_uids)):
        return acc
    else:
        return xa_uq_dead_join(tail(br_uids), stop_uids, xa_uq_dead_mark(head(br_uids), acc))

# Extracts the lexical variable ownership AVL map from slot 0 of a uniqueness environment.
def xa_uq_env_vars(env):
    return nth(0, env)

# Extracts the enclosing `__xa_while` loop nesting depth from slot 1 of a uniqueness environment.
def xa_uq_env_ldepth(env):
    return nth(1, env)

# Extracts the enclosing `with-arena` nesting depth from slot 2 of a uniqueness environment.
def xa_uq_env_adepth(env):
    return nth(2, env)

# Extracts the closure-entry `uid` floor from slot 3 of a uniqueness environment to reject capturing outer
# `!T` variables.
def xa_uq_env_lamfloor(env):
    return nth(3, env)

# Replaces slot 0 (`vars`) in a uniqueness environment while preserving loop/arena/lambda depths.
def xa_uq_env_set_vars(env, nvars):
    return [nvars, xa_uq_env_ldepth(env), xa_uq_env_adepth(env), xa_uq_env_lamfloor(env)]

# Binds a list of non-unique (shared) variables into `vars` with monotonically increasing uids.
def xa_uq_bind_shared_list(syms, vars, ld, ad, uid):
    if (syms is None):
        return cons(vars, uid)
    else:
        nm = str(head(syms))
        return xa_uq_bind_shared_list(tail(syms), xa_avl_put(nm, [None, ld, ad, uid], vars), ld, ad, (uid + 1))

# Binds a function's formal parameters with their optional `!T` unique container base types at depth 0.
def xa_uq_bind_params(params, puniques, vars, uid):
    if (params is None):
        return cons(vars, uid)
    else:
        nm = str(head(params))
        ub = (None if (puniques is None) else head(puniques))
        rpu = (None if (puniques is None) else tail(puniques))
        ent = [ub, 0, 0, uid]
        return xa_uq_bind_params(tail(params), rpu, xa_avl_put(nm, ent, vars), (uid + 1))

# Consumes a `'uvar` ownership token into `'ufresh` (rejecting double-use or consuming outer unique vars inside loops).
def xa_uq_consume_any(val, env, dead, fn):
    if (pairp(val) and al_eq(head(val), sym("uvar"))):
        ubase = nth(1, val)
        vuid = nth(2, val)
        vnm = nth(3, val)
        vbld = nth(4, val)
        if al_truthy(xa_uq_dead_has_p(vuid, dead)):
            raise RuntimeError(("Uniqueness error: aliased/double use of unique variable " + vnm))
        elif (vbld < xa_uq_env_ldepth(env)):
            raise RuntimeError(("Uniqueness error: cannot consume outer unique variable " + (vnm + " inside loop")))
        else:
            return cons([sym("ufresh"), ubase], xa_uq_dead_mark(vuid, dead))
    else:
        return cons(val, dead)

# Requires a value to be an unconsumed unique handle matching `want` (or `"!any"`), consuming `'uvar` and
# verifying container base type.
def xa_uq_consume_to_uniq(val, want, msg, env, dead):
    if al_eq(val, sym("err")):
        return cons((sym("err") if al_equal(want, "!any") else [sym("ufresh"), want]), dead)
    elif (pairp(val) and al_eq(head(val), sym("uvar"))):
        ubase = nth(1, val)
        vuid = nth(2, val)
        vnm = nth(3, val)
        vbld = nth(4, val)
        if (not (al_equal(want, "!any") or al_equal(ubase, want))):
            raise RuntimeError((msg + (" (expected !" + (want + (", got !" + (ubase + ")"))))))
        elif al_truthy(xa_uq_dead_has_p(vuid, dead)):
            raise RuntimeError(("Uniqueness error: aliased/double use of unique variable " + vnm))
        elif (vbld < xa_uq_env_ldepth(env)):
            raise RuntimeError(("Uniqueness error: cannot consume outer unique variable " + (vnm + " inside loop")))
        else:
            return cons([sym("ufresh"), ubase], xa_uq_dead_mark(vuid, dead))
    elif (pairp(val) and al_eq(head(val), sym("ufresh"))):
        ubase = nth(1, val)
        if (al_equal(want, "!any") or al_equal(ubase, want)):
            return cons(val, dead)
        else:
            raise RuntimeError((msg + (" (expected !" + (want + (", got !" + (ubase + ")"))))))
    else:
        raise RuntimeError(msg)

# Joins uniqueness ownership results across control-flow branches: preserves `'ufresh` only when both
# reachable branches yield the same `!T`.
def xa_uq_join_vals(v1, v2):
    if al_eq(v1, sym("err")):
        return v2
    elif al_eq(v2, sym("err")):
        return v1
    elif (pairp(v1) and
        pairp(v2) and
        al_eq(head(v1), sym("ufresh")) and
        al_eq(head(v2), sym("ufresh")) and
        al_equal(nth(1, v1), nth(1, v2))):
        return v1
    else:
        return sym("shared")

# Unary read-only builtins (predicates, lengths, sums) that borrow a `!T` argument without consuming ownership.
def xa_uq_ro_1arg_p(hn):
    return xa_str_in(
        hn,
        "null",
        "not",
        "pairp",
        "symbolp",
        "stringp",
        "numberp",
        "functionp",
        "futurep",
        "vecp",
        "pvecp",
        "__xa_plain_vec_p",
        "mapp",
        "pidp",
        "slicep",
        "f64p",
        "i64-vecp",
        "f64-vecp",
        "f32-vecp",
        "i32-vecp",
        "u8-vecp",
        "len",
        "length",
        "vec-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len",
        "map-len",
        "map-keys",
        "strbuf-len",
        "strbuf-to-str",
        "strbufp",
        "i64-vec-sum",
        "f64-vec-sum",
        "f32-vec-sum",
        "i32-vec-sum",
        "u8-vec-sum"
    )

# Binary read-only builtins (indexing, map lookups, equality, dot products) that borrow `!T` arguments
# without consuming ownership.
def xa_uq_ro_2arg_p(hn):
    return xa_str_in(
        hn,
        "vec-ref",
        "__xa_par_ref",
        "i64-vec-ref",
        "f64-vec-ref",
        "f32-vec-ref",
        "i32-vec-ref",
        "u8-vec-ref",
        "at",
        "get",
        "has",
        "map-get",
        "map-has",
        "eq",
        "equal",
        "f64-vec-dot",
        "f32-vec-dot",
        "i32-vec-dot",
        "__xa_raw_f64_ref",
        "__xa_raw_i64_ref"
    )

# Maps fresh-allocating container constructors (`vec`, `make-map`, `*-vec-make`/`from-list`/`add`/`scale`)
# to their `!T` base type.
def xa_uq_fresh_prod_type(hn, argc):
    if (al_equal(argc, 1) and al_equal(hn, "strbuf-new")):
        return "strbuf"
    elif al_truthy(xa_str_in(hn, "vec", "__xa_par_vec")):
        return "vec"
    elif (al_truthy(xa_str_in(hn, "make-map", "map")) and al_equal(argc, 0)):
        return "map"
    elif ((al_equal(argc, 2) and al_truthy(xa_str_in(hn, "i64-vec-make", "ffi-read-i64-vec"))) or
        (al_equal(argc, 1) and al_equal(hn, "i64-vec-from-list"))):
        return "i64-vec"
    elif ((al_equal(argc, 1) and al_equal(hn, "f64-vec-from-list")) or
        (al_equal(argc, 2) and
            al_truthy(xa_str_in(hn, "f64-vec-add", "f64-vec-mul", "f64-vec-scale", "ffi-read-f64-vec")))):
        return "f64-vec"
    elif ((al_equal(argc, 1) and al_equal(hn, "f32-vec-from-list")) or
        (al_equal(argc, 2) and al_truthy(xa_str_in(hn, "f32-vec-make", "f32-vec-add", "f32-vec-scale")))):
        return "f32-vec"
    elif ((al_equal(argc, 1) and al_equal(hn, "i32-vec-from-list")) or
        (al_equal(argc, 2) and al_truthy(xa_str_in(hn, "i32-vec-make", "i32-vec-add")))):
        return "i32-vec"
    elif ((al_equal(argc, 1) and al_equal(hn, "u8-vec-from-list")) or
        (al_equal(argc, 2) and
            al_truthy(xa_str_in(hn, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes")))):
        return "u8-vec"
    else:
        return None

# Recognizes fresh-allocating SIMD builtins that only borrow their input vectors read-only.
def xa_uq_fresh_ro_p(hn, argc):
    return (
        xa_str_in(
            hn,
            "f64-vec-add",
            "f64-vec-mul",
            "f64-vec-scale",
            "f32-vec-add",
            "f32-vec-scale",
            "i32-vec-add"
        )
        if al_equal(argc, 2)
        else None
    )

# Maps an in-place container updater (`*-vec-set`, `f64-vec-axpy`, `map-put`, `map-del`, `put`) to the `!T`
# base type it returns.
def xa_uq_upd_result_base(hn, vbase):
    if al_equal(hn, "i64-vec-set"):
        return "i64-vec"
    elif (al_equal(hn, "f64-vec-set") or
        al_equal(hn, "f64-vec-axpy") or
        al_equal(hn, "ffi-read-f64-vec-into!")):
        return "f64-vec"
    elif al_equal(hn, "f32-vec-set"):
        return "f32-vec"
    elif al_equal(hn, "i32-vec-set"):
        return "i32-vec"
    elif al_truthy(xa_str_in(hn, "u8-vec-set", "u8-vec-copy-str")):
        return "u8-vec"
    elif al_equal(hn, "vec-set"):
        return "vec"
    elif (al_equal(hn, "map-put") or al_equal(hn, "map-del") or al_equal(hn, "del")):
        return "map"
    else:
        return vbase

# Returns the argument index of the consumed container target for an in-place updater (`2` for
# `f64-vec-axpy`, `0` for `*-set`/`put`/`del`, else `-1`).
def xa_uq_upd_target_idx(hn, argc):
    if (al_truthy(xa_strbuf_update_p(hn, argc)) or
        (al_equal(argc, 1) and al_equal(hn, "strbuf-clear!"))):
        return 0
    elif (al_equal(argc, 3) and al_equal(hn, "f64-vec-axpy")):
        return 2
    elif ((al_equal(argc, 3) and
            (al_equal(hn, "put") or
                al_equal(hn, "vec-set") or
                al_equal(hn, "i64-vec-set") or
                al_equal(hn, "f64-vec-set") or
                al_equal(hn, "f32-vec-set") or
                al_equal(hn, "i32-vec-set") or
                al_equal(hn, "u8-vec-set") or
                al_equal(hn, "u8-vec-copy-str") or
                al_equal(hn, "map-put") or
                al_equal(hn, "ffi-read-f64-vec-into!"))) or
        (al_equal(argc, 2) and (al_equal(hn, "map-del") or al_equal(hn, "del")))):
        return 0
    else:
        return -1

# Looks up a variable in the uniqueness env, rejecting use-after-consume and closure capture, returning
# `'shared` on borrow or `'uvar` on move.
def xa_uq_sym_readable_ent(nm, borrow_p, env, dead):
    hit = xa_avl_get(nm, xa_uq_env_vars(env))
    if (hit is None):
        return sym("shared")
    else:
        ent = tail(hit)
        ubase = nth(0, ent)
        if (ubase is None):
            return sym("shared")
        else:
            vbld = nth(1, ent)
            vbad = nth(2, ent)
            vuid = nth(3, ent)
            if al_truthy(xa_uq_dead_has_p(vuid, dead)):
                raise RuntimeError(((
    "Uniqueness error: use after consume of "
    if al_truthy(borrow_p)
    else "Uniqueness error: aliased/double use of unique variable "
) + nm))
            elif (vuid <= xa_uq_env_lamfloor(env)):
                raise RuntimeError(("Uniqueness error: cannot capture unique variable in closure: " + nm))
            elif al_truthy(borrow_p):
                return sym("shared")
            else:
                return [sym("uvar"), ubase, vuid, nm, vbld, vbad]

# Tests whether a function's parameter-uniqueness list contains at least one `!T` parameter.
def xa_uq_any_nonnull_p(xs):
    if (xs is None):
        return None
    elif (al_bool((head(xs) is None)) is None):
        return True
    else:
        return xa_uq_any_nonnull_p(tail(xs))

# Looks up a function's uniqueness signature in `utbl` (trying exact name then lowercased name).
def xa_uq_utbl_get(fname, utbl):
    h = xa_sb_get(fname, utbl)
    if (h is None):
        return xa_sb_get(string_downcase(fname), utbl)
    else:
        return h

# Checks whether a named function requires any `!unique` parameter in `utbl`.
def xa_uq_has_uniq_param_p(fname, state):
    uhit = xa_uq_utbl_get(fname, nth(1, state))
    return (
        (xa_uq_any_nonnull_p(head(tail(uhit))) if (not (tail(uhit) is None)) else None)
        if (not (uhit is None))
        else None
    )

# Rejects first-class value references to functions with `!unique` parameters (which cannot be checked
# across `funcall`/`apply`).
def xa_uq_chk_fn_val(sym_2, env, state):
    nm = str(sym_2)
    if ((xa_sb_has_p(nm, xa_uq_env_vars(env)) is None) and
        al_truthy(xa_uq_has_uniq_param_p(nm, state))):
        raise RuntimeError(("Uniqueness error: function with !unique parameter cannot escape as a first-class value or be called via funcall/apply: " + nm))
    else:
        return True

# Rejects `(function 'fn)` references to functions with `!unique` parameters.
def xa_uq_chk_quote_fn(arg, env, state):
    if (pairp(arg) and
        symbolp(head(arg)) and
        al_equal(str(head(arg)), "quote") and
        pairp(tail(arg)) and
        symbolp(nth(1, arg))):
        qnm = str(nth(1, arg))
        if al_truthy(xa_uq_has_uniq_param_p(qnm, state)):
            raise RuntimeError(("Uniqueness error: function with !unique parameter cannot escape as a first-class value or be called via funcall/apply: " + qnm))
        else:
            return True
    else:
        return True

# Evaluates a sequence of forms in the uniqueness checker, forwarding only the final form's ownership result.
def xa_uq_eval_seq(forms, env, dead, uid, kstk, state):
    if (forms is None):
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    elif (tail(forms) is None):
        return xa_uq_eval(head(forms), None, env, dead, uid, kstk, state)
    else:
        return xa_uq_eval(head(forms), None, env, dead, uid, cons([sym("seq"), tail(forms), env], kstk), state)

# Core explicit-stack affine/linear uniqueness checker evaluating literals, variable borrows/moves, and
# special/call forms.
def xa_uq_eval(expr, borrow_p, env, dead, uid, kstk, state):
    if ((expr is None) or numberp(expr) or stringp(expr) or al_eq(expr, True)):
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    elif symbolp(expr):
        _fchk = xa_uq_chk_fn_val(expr, env, state)
        return xa_uq_cont(xa_uq_sym_readable_ent(str(expr), borrow_p, env, dead), dead, uid, kstk, state)
    elif (pairp(expr) is None):
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_uq_eval_fn_args(expr, 0, None, None, env, dead, uid, kstk, state)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
            else:
                return xa_uq_eval_form(hn, args, borrow_p, env, dead, uid, kstk, state)

# Recognizes compiler-generated `(__xa_par_ref gsym idx)` extraction forms inside `par-let` to restore `!T`
# fresh ownership.
def xa_uq_par_ref_form_p(rhs):
    return (
        pairp(rhs) and
        (
            symbolp(head(rhs)) and
            (
                al_equal(str(head(rhs)), "__xa_par_ref") and
                (
                    pairp(tail(rhs)) and
                    (
                        symbolp(head(tail(rhs))) and
                        (
                            pairp(tail(tail(rhs))) and
                            (numberp(head(tail(tail(rhs)))) and al_bool((tail(tail(tail(rhs))) is None)))
                        )
                    )
                )
            )
        )
    )

# Special-form dispatcher for the uniqueness checker handling `__xa_uniq`, `with-arena`, `let*`, `mv-let`,
# `lambda`, loops, branches, and calls.
def xa_uq_eval_form(hn, args, borrow_p, env, dead, uid, kstk, state):
    if al_equal(hn, "__xa_uniq"):
        ubase = (head(args) if pairp(args) else None)
        rhs = (nth(1, args) if pairp(tail(args)) else None)
        if al_truthy(xa_cc_copy_tag_p(xa_nth_safe(2, args))):
            return xa_uq_eval(rhs, None, env, dead, uid, cons([sym("ret-fresh"), ubase], kstk), state)
        elif ((ubase is None) and al_eq(xa_nth_safe(2, args), sym("cc-borrow"))):
            return xa_uq_eval(rhs, True, env, dead, uid, cons([sym("ret-shared")], kstk), state)
        elif (ubase is None):
            if pairp(tail(args)):
                return xa_uq_eval(rhs, borrow_p, env, dead, uid, kstk, state)
            else:
                return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
        elif (pairp(tail(args)) and al_truthy(xa_uq_par_ref_form_p(rhs))):
            return xa_uq_eval_ro_args(tail(rhs), env, dead, uid, cons([sym("ret-fresh"), ubase], kstk), state)
        else:
            return xa_uq_eval(rhs, None, env, dead, uid, cons([sym("uniq-cast"), ubase, env], kstk), state)
    elif al_equal(hn, "progn"):
        return xa_uq_eval_seq(args, env, dead, uid, kstk, state)
    elif al_equal(hn, "with-arena"):
        aenv = [xa_uq_env_vars(env), xa_uq_env_ldepth(env), (xa_uq_env_adepth(env) + 1), xa_uq_env_lamfloor(env)]
        return xa_uq_eval_seq(args, aenv, dead, uid, kstk, state)
    elif al_equal(hn, "let"):
        if ((pairp(args) is None) or (pairp(tail(args)) is None)):
            return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
        else:
            return xa_uq_eval_let(head(args), tail(args), env, dead, uid, kstk, state)
    elif al_equal(hn, "let*"):
        if ((pairp(args) is None) or (pairp(tail(args)) is None)):
            return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
        else:
            return xa_uq_eval_letstar(head(args), tail(args), env, dead, uid, kstk, state)
    elif al_equal(hn, "mv-let"):
        if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
            return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
        else:
            return xa_uq_eval(nth(1, args), None, env, dead, uid, cons([sym("mvlet"), head(args), tail(tail(args)), env], kstk), state)
    elif al_equal(hn, "lambda"):
        if (pairp(args) is None):
            return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
        else:
            lh = xa_parse_lambda_hdr(args)
            ps = nth(0, lh)
            _lchk = (
                raise_err("Uniqueness error: lambda cannot have !unique parameters")
                if al_truthy(tail(xa_parse_param_uniques(ps, None, None)))
                else True
            )
            pnames = nth(1, lh)
            pr = xa_uq_bind_shared_list(pnames, xa_uq_env_vars(env), xa_uq_env_ldepth(env), xa_uq_env_adepth(env), uid)
            lenv = [head(pr), xa_uq_env_ldepth(env), xa_uq_env_adepth(env), uid]
            return xa_uq_eval_seq(nth(4, lh), lenv, dead, tail(pr), cons([sym("lambda-done")], kstk), state)
    elif al_equal(hn, "__xa_while"):
        wenv = [xa_uq_env_vars(env), (xa_uq_env_ldepth(env) + 1), xa_uq_env_adepth(env), xa_uq_env_lamfloor(env)]
        if (pairp(args) is None):
            return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
        else:
            tst = head(args)
            return xa_uq_eval(tst, symbolp(tst), wenv, dead, uid, cons([sym("while-body"), tail(args), wenv], kstk), state)
    elif al_equal(hn, "if"):
        return xa_uq_eval_if(args, env, dead, uid, kstk, state)
    elif al_equal(hn, "cond"):
        return xa_uq_eval_cond(args, env, dead, tail(dead), None, sym("err"), uid, kstk, state)
    elif al_equal(hn, "case"):
        return xa_uq_eval_case(args, env, dead, uid, kstk, state)
    elif al_equal(hn, "and"):
        return xa_uq_eval_andor(True, args, borrow_p, env, dead, uid, kstk, state)
    elif al_equal(hn, "or"):
        return xa_uq_eval_andor(None, args, None, env, dead, uid, kstk, state)
    elif al_equal(hn, "__xa_setq"):
        return xa_uq_eval_setq(args, env, dead, uid, kstk, state)
    elif al_equal(hn, "function"):
        _fnchk = (
            (
                xa_uq_chk_fn_val(head(args), env, state)
                if symbolp(head(args))
                else xa_uq_chk_quote_fn(head(args), env, state)
            )
            if pairp(args)
            else True
        )
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    elif (al_equal(hn, "catch-return") or al_equal(hn, "return-val") or al_equal(hn, "values")):
        if al_equal(hn, "return-val"):
            return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("ret-err")], kstk), state)
        else:
            return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("drop-shared"), env], kstk), state)
    else:
        return xa_uq_eval_call(hn, args, borrow_p, env, dead, uid, kstk, state)

# Initiates parallel `let` uniqueness checking by evaluating initializers sequentially under outer `env`
# before binding all vars.
def xa_uq_eval_let(bnds, body, env, dead, uid, kstk, state):
    if (bnds is None):
        return xa_uq_eval_seq(body, env, dead, uid, kstk, state)
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (pairp(tail(b0)) is None)):
            return xa_uq_eval_let(tail(bnds), body, env, dead, uid, kstk, state)
        else:
            return xa_uq_eval(nth(1, b0), None, env, dead, uid, cons([sym("let-bnd"), b0, None, tail(bnds), body, env], kstk), state)

# Initiates sequential `let*` uniqueness checking binding each initializer's ownership before evaluating the next.
def xa_uq_eval_letstar(bnds, body, env, dead, uid, kstk, state):
    if (bnds is None):
        return xa_uq_eval_seq(body, env, dead, uid, kstk, state)
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (pairp(tail(b0)) is None)):
            return xa_uq_eval_letstar(tail(bnds), body, env, dead, uid, kstk, state)
        else:
            return xa_uq_eval(nth(1, b0), None, env, dead, uid, cons([sym("letstar-bnd"), b0, tail(bnds), body, env], kstk), state)

# Uniqueness checker step for `if`: borrows bare-symbol conditions and branches on the pre-branch `dead` state.
def xa_uq_eval_if(args, env, dead, uid, kstk, state):
    argc = xa_list_len(args)
    if ((argc < 2) or (argc > 3)):
        return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("drop-shared"), env], kstk), state)
    else:
        tst = head(args)
        els = (nth(2, args) if al_equal(argc, 3) else None)
        return xa_uq_eval(tst, symbolp(tst), env, dead, uid, cons([sym("if-thn"), nth(1, args), els, al_equal(argc, 3), env], kstk), state)

# Uniqueness checker driver for `cond` threading test-consumed `dead` states and joining consumed uids across arms.
def xa_uq_eval_cond(cls, env, tdead, rootuids, accdead, accval, uid, kstk, state):
    if (cls is None):
        fdead = (tdead if (accdead is None) else xa_uq_dead_join(tail(tdead), rootuids, accdead))
        return xa_uq_cont((sym("shared") if (accdead is None) else xa_uq_join_vals(accval, sym("shared"))), fdead, uid, kstk, state)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_uq_eval_cond(tail(cls), env, tdead, rootuids, accdead, accval, uid, kstk, state)
        else:
            tst = head(cl)
            hasb = pairp(tail(cl))
            isdef = (
                (
                    xa_typ_cond_catch_all_p(tst, xa_uq_env_vars(env), nth(0, state))
                    if (tail(cls) is None)
                    else None
                )
                if al_truthy(hasb)
                else None
            )
            return xa_uq_eval(tst, (symbolp(tst) if al_truthy(hasb) else None), env, tdead, uid, cons([sym("cond-tst"), cl, tail(cls), isdef, env, rootuids, accdead, accval], kstk), state)

# Uniqueness checker entry for `case`: borrows bare-symbol keys before branching across arms via `xa-uq-eval-case-cls`.
def xa_uq_eval_case(args, env, dead, uid, kstk, state):
    if (pairp(args) is None):
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    else:
        keye = head(args)
        return xa_uq_eval(keye, symbolp(keye), env, dead, uid, cons([sym("case-key"), tail(args), env], kstk), state)

# Evaluates every `case` clause against the pre-branch `dead` state and joins their consumed sets and ownership values.
def xa_uq_eval_case_cls(cls, hasdef, predead, accdead, accval, env, uid, kstk, state):
    if (cls is None):
        fdead = (predead if (accdead is None) else (accdead if al_truthy(hasdef) else xa_uq_dead_join(tail(predead), tail(predead), accdead)))
        fval = (sym("shared") if (accdead is None) else (accval if al_truthy(hasdef) else xa_uq_join_vals(accval, sym("shared"))))
        return xa_uq_cont(fval, fdead, uid, kstk, state)
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return xa_uq_eval_case_cls(tail(cls), hasdef, predead, accdead, accval, env, uid, kstk, state)
        else:
            nd = (hasdef if al_truthy(hasdef) else xa_case_is_def_head_p(head(cl)))
            return xa_uq_eval_seq(tail(cl), env, predead, uid, cons([sym("case-cl"), tail(cls), nd, predead, accdead, accval, env], kstk), state)

# Uniqueness checker step for short-circuiting `and`/`or` (borrowing prefix symbol tests in `and` and
# joining consumed sets).
def xa_uq_eval_andor(isand, args, borrow_p, env, dead, uid, kstk, state):
    if (args is None):
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    elif (tail(args) is None):
        return xa_uq_eval(head(args), (borrow_p if al_truthy(isand) else None), env, dead, uid, kstk, state)
    else:
        e0 = head(args)
        return xa_uq_eval(e0, (symbolp(e0) if al_truthy(isand) else None), env, dead, uid, cons([sym("andor"), isand, tail(args), (borrow_p if al_truthy(isand) else None), env], kstk), state)

# Enforces `with-arena` outer-mutation bans and rejects assigning to `!unique` variables in `__xa_setq`.
def xa_uq_eval_setq(args, env, dead, uid, kstk, state):
    if (pairp(args) is None):
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    else:
        v = head(args)
        if symbolp(v):
            vn = str(v)
            hit = xa_avl_get(vn, xa_uq_env_vars(env))
            if ((xa_uq_env_adepth(env) > 0) and ((hit is None) or (nth(2, tail(hit)) < xa_uq_env_adepth(env)))):
                raise RuntimeError("with-arena forbids mutating outer/global state")
            elif ((not (hit is None)) and (not (nth(0, tail(hit)) is None))):
                raise RuntimeError(("Uniqueness error: cannot assign to unique variable " + vn))
            elif pairp(tail(args)):
                return xa_uq_eval(nth(1, args), None, env, dead, uid, cons([sym("drop-shared"), env], kstk), state)
            else:
                return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
        elif pairp(tail(args)):
            return xa_uq_eval(nth(1, args), None, env, dead, uid, cons([sym("drop-shared"), env], kstk), state)
        else:
            return xa_uq_cont(sym("shared"), dead, uid, kstk, state)

# Evaluates call arguments left-to-right in the uniqueness checker, validating each `!T` parameter slot via `call-arg`.
def xa_uq_eval_fn_args(args, idx, pu, fname, env, dead, uid, kstk, state):
    if (args is None):
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    else:
        pt = (None if (pu is None) else head(pu))
        rpu = (None if (pu is None) else tail(pu))
        return xa_uq_eval(head(args), None, env, dead, uid, cons([sym("call-arg"), pt, tail(args), (idx + 1), rpu, fname, env], kstk), state)

# Collects `(vuid . var-name)` pairs for every bare-symbol `!T` argument borrowed by a call so sibling args cannot consume them.
def xa_uq_collect_ro_borrows(args, env, acc):
    if (args is None):
        return acc
    else:
        a0 = head(args)
        if symbolp(a0):
            nm = str(a0)
            hit = xa_avl_get(nm, xa_uq_env_vars(env))
            if ((not (hit is None)) and (not (nth(0, tail(hit)) is None))):
                return xa_uq_collect_ro_borrows(tail(args), env, cons(cons(nth(3, tail(hit)), nm), acc))
            else:
                return xa_uq_collect_ro_borrows(tail(args), env, acc)
        else:
            return xa_uq_collect_ro_borrows(tail(args), env, acc)

# Verifies that no `!T` variable borrowed by an earlier argument of a call was consumed by a later sibling argument.
def xa_uq_check_borrows(borrows, dead):
    if (borrows is None):
        return True
    else:
        b = head(borrows)
        if al_truthy(xa_uq_dead_has_p(head(b), dead)):
            raise RuntimeError(("Uniqueness error: cannot consume borrowed unique variable " + (tail(b) + " in sibling argument")))
        else:
            return xa_uq_check_borrows(tail(borrows), dead)

# Evaluates read-only builtin arguments, borrowing bare-symbol `!T` variables while rejecting consumption in sibling args.
def xa_uq_eval_ro_args_loop(args, env, dead, uid, kstk, state):
    if (args is None):
        return xa_uq_cont(sym("shared"), dead, uid, kstk, state)
    else:
        a0 = head(args)
        return xa_uq_eval(a0, symbolp(a0), env, dead, uid, cons([sym("ro-arg"), tail(args), env], kstk), state)

# Entry point for read-only builtin argument evaluation that guards all borrowed `!T` symbols against sibling consumption.
def xa_uq_eval_ro_args(args, env, dead, uid, kstk, state):
    bs = xa_uq_collect_ro_borrows(args, env, None)
    return xa_uq_eval_ro_args_loop(args, env, dead, uid, (kstk if (bs is None) else cons([sym("chk-borrows"), bs], kstk)), state)

# Call dispatcher for the uniqueness checker handling parallel ops, user fns with `!T` params/returns,
# read-only borrows, updaters, and fresh constructors.
def xa_uq_eval_call(hn, args, borrow_p, env, dead, uid, kstk, state):
    if al_equal(hn, "__xa_par_vec"):
        return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("ret-fresh"), "vec"], kstk), state)
    elif al_equal(hn, "__xa_par_ref"):
        if al_equal(xa_list_len(args), 2):
            return xa_uq_eval_ro_args(args, env, dead, uid, kstk, state)
        else:
            return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("ret-shared")], kstk), state)
    elif (al_equal(hn, "__xa_par_run") or al_equal(hn, "__xa_future")):
        return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("ret-shared")], kstk), state)
    else:
        is_bi = xa_bi_alias_p(hn)
        bhn = (xa_bi_name(hn) if al_truthy(is_bi) else hn)
        vars = xa_uq_env_vars(env)
        funs = nth(0, state)
        if ((is_bi is None) and (not (xa_sb_has_p(hn, vars) is None))):
            _chk = xa_uq_sym_readable_ent(hn, None, env, dead)
            return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("ret-shared")], kstk), state)
        else:
            stypes = xa_nth_safe(4, state)
            if ((al_equal(bhn, "map-get-or") or al_equal(bhn, "get-or") or al_equal(bhn, "vec-get-or")) and
                al_equal(xa_list_len(args), 3) and
                (al_truthy(is_bi) or (stypes is None) or (xa_sb_get_val((" ?user_std:" + bhn), stypes) is None))):
                ro_pair = [nth(0, args), nth(1, args)]
                bs = xa_uq_collect_ro_borrows(ro_pair, env, None)
                k1 = cons([sym("ret-shared")], kstk)
                k2 = (k1 if (bs is None) else cons([sym("chk-borrows"), bs], k1))
                return xa_uq_eval_ro_args_loop(ro_pair, env, dead, uid, cons([sym("call-arg"), None, [nth(2, args)], 2, None, bhn, env], k2), state)
            else:
                frec = (
                    None
                    if al_truthy(is_bi)
                    else (
                        lambda fh0:
                            (xa_sb_get_val(string_downcase(hn), funs) if (fh0 is None) else fh0)
                    )(xa_sb_get_val(hn, funs))
                )
                if (not (frec is None)):
                    utbl = nth(1, state)
                    uhit = xa_uq_utbl_get(hn, utbl)
                    pu = (None if ((uhit is None) or (tail(uhit) is None)) else head(tail(uhit)))
                    ru = (None if ((uhit is None) or (tail(uhit) is None)) else tail(tail(uhit)))
                    return xa_uq_eval_fn_args(args, 0, pu, hn, env, dead, uid, cons([sym("ret-fn"), ru], kstk), state)
                else:
                    argc = xa_list_len(args)
                    if (al_equal(bhn, "error") or al_equal(bhn, "__xa_contract_fail")):
                        return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("ret-err")], kstk), state)
                    elif ((al_equal(argc, 1) and al_truthy(xa_uq_ro_1arg_p(bhn))) or
                        (al_equal(argc, 2) and al_truthy(xa_uq_ro_2arg_p(bhn))) or
                        (al_equal(argc, 3) and
                            al_truthy(xa_str_in(bhn, "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p")))):
                        return xa_uq_eval_ro_args(args, env, dead, uid, kstk, state)
                    else:
                        tidx = xa_uq_upd_target_idx(bhn, argc)
                        if (tidx >= 0):
                            return xa_uq_eval_upd(bhn, args, argc, tidx, env, dead, uid, kstk, state)
                        else:
                            fprod = xa_uq_fresh_prod_type(bhn, argc)
                            if (not (fprod is None)):
                                if al_truthy(xa_uq_fresh_ro_p(bhn, argc)):
                                    return xa_uq_eval_ro_args(args, env, dead, uid, cons([sym("ret-fresh"), fprod], kstk), state)
                                else:
                                    return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("ret-fresh"), fprod], kstk), state)
                            else:
                                _qchk = (
                                    xa_uq_chk_quote_fn(head(args), env, state)
                                    if ((al_equal(bhn, "funcall") or al_equal(bhn, "apply")) and pairp(args))
                                    else True
                                )
                                return xa_uq_eval_fn_args(args, 0, None, None, env, dead, uid, cons([sym("ret-shared")], kstk), state)

# Evaluates in-place container updaters (`*-vec-set`, `f64-vec-axpy`, `map-put`, `map-del`, `put`),
# consuming the target and propagating `'ufresh`.
def xa_uq_eval_upd(hn, args, argc, tidx, env, dead, uid, kstk, state):
    targ = nth(tidx, args)
    if symbolp(targ):
        _fchk = xa_uq_chk_fn_val(targ, env, state)
        _alive = xa_uq_sym_readable_ent(str(targ), None, env, dead)
        if al_equal(hn, "f64-vec-axpy"):
            return xa_uq_eval(nth(0, args), None, env, dead, uid, cons([sym("upd-sym-axpy"), targ, nth(1, args), env], kstk), state)
        else:
            return xa_uq_eval_fn_args(tail(args), 0, None, None, env, dead, uid, cons([sym("upd-sym-finish"), hn, targ, env], kstk), state)
    elif al_equal(hn, "f64-vec-axpy"):
        return xa_uq_eval(nth(0, args), None, env, dead, uid, cons([sym("upd-cmpd-axpy"), nth(1, args), nth(2, args), env], kstk), state)
    else:
        return xa_uq_eval(head(args), None, env, dead, uid, cons([sym("upd-cmpd-target"), hn, tail(args), env], kstk), state)

# Primary continuation handler for `xa-uq-eval` managing sequences, `__xa_uniq` casts, `let`/`let*`,
# `mv-let`, `lambda`, and loops.
def xa_uq_cont(val, dead, uid, kstk, state):
    if (kstk is None):
        return [val, dead, uid]
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_eq(kind, sym("seq")):
            c = xa_uq_consume_any(val, nth(2, fr), dead, nth(3, state))
            return xa_uq_eval_seq(nth(1, fr), nth(2, fr), tail(c), uid, rem, state)
        elif al_eq(kind, sym("uniq-cast")):
            ubase = nth(1, fr)
            msg = ("Uniqueness error: non-unique value bound to !" + ubase)
            c = xa_uq_consume_to_uniq(val, ubase, msg, nth(2, fr), dead)
            return xa_uq_cont(head(c), tail(c), uid, rem, state)
        elif al_eq(kind, sym("let-bnd")):
            b0 = nth(1, fr)
            done = nth(2, fr)
            btodo = nth(3, fr)
            body = nth(4, fr)
            env = nth(5, fr)
            c = xa_uq_consume_any(val, env, dead, nth(3, state))
            vn = str(xa_mac_bnd_var(b0))
            rhs = nth(1, b0)
            isuniq = (pairp(rhs) and (symbolp(head(rhs)) and al_equal(str(head(rhs)), "__xa_uniq")))
            ubase = (head(tail(rhs)) if al_truthy(isuniq) else None)
            ndone = cons([vn, ubase], done)
            if (btodo is None):
                pr = xa_uq_bind_let_list(reverse(ndone), xa_uq_env_vars(env), xa_uq_env_ldepth(env), xa_uq_env_adepth(env), uid)
                return xa_uq_eval_seq(body, xa_uq_env_set_vars(env, head(pr)), tail(c), tail(pr), rem, state)
            else:
                bn = head(btodo)
                return xa_uq_eval(nth(1, bn), None, env, tail(c), uid, cons([sym("let-bnd"), bn, ndone, tail(btodo), body, env], rem), state)
        elif al_eq(kind, sym("letstar-bnd")):
            b0 = nth(1, fr)
            btodo = nth(2, fr)
            body = nth(3, fr)
            env = nth(4, fr)
            c = xa_uq_consume_any(val, env, dead, nth(3, state))
            vn = str(xa_mac_bnd_var(b0))
            rhs = nth(1, b0)
            ubase = (
                head(tail(rhs))
                if (pairp(rhs) and symbolp(head(rhs)) and al_equal(str(head(rhs)), "__xa_uniq"))
                else None
            )
            ent = [ubase, xa_uq_env_ldepth(env), xa_uq_env_adepth(env), uid]
            nenv = xa_uq_env_set_vars(env, xa_avl_put(vn, ent, xa_uq_env_vars(env)))
            return xa_uq_eval_letstar(btodo, body, nenv, tail(c), (uid + 1), rem, state)
        elif al_eq(kind, sym("mvlet")):
            env = nth(3, fr)
            c = xa_uq_consume_any(val, env, dead, nth(3, state))
            pnames = xa_pure_param_names(nth(1, fr), None)
            pr = xa_uq_bind_shared_list(pnames, xa_uq_env_vars(env), xa_uq_env_ldepth(env), xa_uq_env_adepth(env), uid)
            return xa_uq_eval_seq(nth(2, fr), xa_uq_env_set_vars(env, head(pr)), tail(c), tail(pr), rem, state)
        elif al_eq(kind, sym("lambda-done")):
            return xa_uq_cont(sym("shared"), dead, uid, rem, state)
        elif al_eq(kind, sym("while-body")):
            wenv = nth(2, fr)
            c = xa_uq_consume_any(val, wenv, dead, nth(3, state))
            return xa_uq_eval_seq(nth(1, fr), wenv, tail(c), uid, cons([sym("drop-shared"), wenv], rem), state)
        elif al_eq(kind, sym("drop-shared")):
            c = xa_uq_consume_any(val, nth(1, fr), dead, nth(3, state))
            return xa_uq_cont(sym("shared"), tail(c), uid, rem, state)
        else:
            return xa_uq_cont2(kind, fr, val, dead, uid, rem, state)

# Branch continuation handler for `xa-uq-eval` joining consumed uid sets and ownership tokens across `if`,
# `cond`, and `case` arms.
def xa_uq_cont2(kind, fr, val, dead, uid, rem, state):
    if al_eq(kind, sym("if-thn")):
        env = nth(4, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        predead = tail(c)
        return xa_uq_eval(nth(1, fr), None, env, predead, uid, cons([sym("if-els"), nth(2, fr), nth(3, fr), predead, env], rem), state)
    elif al_eq(kind, sym("if-els")):
        env = nth(4, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        predead = nth(3, fr)
        if al_truthy(nth(2, fr)):
            return xa_uq_eval(nth(1, fr), None, env, predead, uid, cons([sym("if-done"), head(c), tail(c), predead, env], rem), state)
        else:
            return xa_uq_cont(xa_uq_join_vals(head(c), sym("shared")), tail(c), uid, rem, state)
    elif al_eq(kind, sym("if-done")):
        env = nth(4, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        predead = nth(3, fr)
        jdead = xa_uq_dead_join(tail(tail(c)), tail(predead), nth(2, fr))
        return xa_uq_cont(xa_uq_join_vals(nth(1, fr), head(c)), jdead, uid, rem, state)
    elif al_eq(kind, sym("cond-tst")):
        cl = nth(1, fr)
        rest = nth(2, fr)
        isdef = nth(3, fr)
        env = nth(4, fr)
        rootuids = nth(5, fr)
        accdead = nth(6, fr)
        accval = nth(7, fr)
        hasb = pairp(tail(cl))
        ctst = (cons(val, dead) if al_truthy(hasb) else xa_uq_consume_any(val, env, dead, nth(3, state)))
        ntdead = tail(ctst)
        if al_truthy(hasb):
            return xa_uq_eval_seq(tail(cl), env, ntdead, uid, cons([sym("cond-arm"), rest, isdef, ntdead, rootuids, accdead, accval, env], rem), state)
        else:
            naccdead = (ntdead if (accdead is None) else xa_uq_dead_join(tail(ntdead), rootuids, accdead))
            naccval = (sym("shared") if (accdead is None) else xa_uq_join_vals(accval, sym("shared")))
            return xa_uq_eval_cond(rest, env, ntdead, rootuids, naccdead, naccval, uid, rem, state)
    elif al_eq(kind, sym("cond-arm")):
        rest = nth(1, fr)
        isdef = nth(2, fr)
        ntdead = nth(3, fr)
        rootuids = nth(4, fr)
        accdead = nth(5, fr)
        accval = nth(6, fr)
        env = nth(7, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        naccdead = (tail(c) if (accdead is None) else xa_uq_dead_join(tail(tail(c)), rootuids, accdead))
        naccval = (head(c) if (accdead is None) else xa_uq_join_vals(accval, head(c)))
        if al_truthy(isdef):
            fdead = xa_uq_dead_join(tail(ntdead), rootuids, naccdead)
            return xa_uq_cont(naccval, fdead, uid, rem, state)
        else:
            return xa_uq_eval_cond(rest, env, ntdead, rootuids, naccdead, naccval, uid, rem, state)
    elif al_eq(kind, sym("case-key")):
        env = nth(2, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        return xa_uq_eval_case_cls(nth(1, fr), None, tail(c), None, sym("err"), env, uid, rem, state)
    elif al_eq(kind, sym("case-cl")):
        env = nth(6, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        predead = nth(3, fr)
        accdead = nth(4, fr)
        accval = nth(5, fr)
        naccdead = (tail(c) if (accdead is None) else xa_uq_dead_join(tail(tail(c)), tail(predead), accdead))
        naccval = (head(c) if (accdead is None) else xa_uq_join_vals(accval, head(c)))
        return xa_uq_eval_case_cls(nth(1, fr), nth(2, fr), predead, naccdead, naccval, env, uid, rem, state)
    else:
        return xa_uq_cont3(kind, fr, val, dead, uid, rem, state)

# Call/short-circuit continuation handler for `xa-uq-eval` managing `and`/`or`, `!T` call arguments,
# borrows, and return-ownership frames.
def xa_uq_cont3(kind, fr, val, dead, uid, rem, state):
    if al_eq(kind, sym("andor")):
        isand = nth(1, fr)
        rest = nth(2, fr)
        borrow_p = nth(3, fr)
        env = nth(4, fr)
        c = (cons(val, dead) if al_truthy(isand) else xa_uq_consume_any(val, env, dead, nth(3, state)))
        if (tail(rest) is None):
            return xa_uq_eval(head(rest), borrow_p, env, tail(c), uid, (rem if al_truthy(borrow_p) else cons([sym("drop-shared"), env], rem)), state)
        else:
            return xa_uq_eval_andor(isand, rest, borrow_p, env, tail(c), uid, rem, state)
    elif al_eq(kind, sym("call-arg")):
        pt = nth(1, fr)
        rest = nth(2, fr)
        idx = nth(3, fr)
        rpu = nth(4, fr)
        fname = nth(5, fr)
        env = nth(6, fr)
        c = (
            xa_uq_consume_any(val, env, dead, nth(3, state))
            if (pt is None)
            else (
                lambda emsg:
                    xa_uq_consume_to_uniq(val, pt, emsg, env, dead)
            )((
                    ("Uniqueness error: non-unique value passed to !T param of " + fname)
                    if al_equal(pt, "!any")
                    else ("Uniqueness error: non-unique value passed to !param of " + (fname + (" (expected !" + (pt + ")"))))
                ))
        )
        return xa_uq_eval_fn_args(rest, idx, rpu, fname, env, tail(c), uid, rem, state)
    elif al_eq(kind, sym("ro-arg")):
        rest = nth(1, fr)
        env = nth(2, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        return xa_uq_eval_ro_args_loop(rest, env, tail(c), uid, rem, state)
    elif al_eq(kind, sym("chk-borrows")):
        _ok = xa_uq_check_borrows(nth(1, fr), dead)
        return xa_uq_cont(val, dead, uid, rem, state)
    elif al_eq(kind, sym("ret-shared")):
        return xa_uq_cont(sym("shared"), dead, uid, rem, state)
    elif al_eq(kind, sym("ret-err")):
        return xa_uq_cont(sym("err"), dead, uid, rem, state)
    elif al_eq(kind, sym("ret-fresh")):
        return xa_uq_cont([sym("ufresh"), nth(1, fr)], dead, uid, rem, state)
    elif al_eq(kind, sym("ret-fn")):
        ru = nth(1, fr)
        return xa_uq_cont((sym("shared") if (ru is None) else [sym("ufresh"), ru]), dead, uid, rem, state)
    else:
        return xa_uq_cont4(kind, fr, val, dead, uid, rem, state)

# Updater continuation handler for `xa-uq-eval` completing symbol and compound-target `f64-vec-axpy` and
# `*-set`/`put` ownership transfers.
def xa_uq_cont4(kind, fr, val, dead, uid, rem, state):
    if al_eq(kind, sym("upd-sym-axpy")):
        targ = nth(1, fr)
        a1 = nth(2, fr)
        env = nth(3, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        return xa_uq_eval(a1, symbolp(a1), env, tail(c), uid, cons([sym("upd-sym-finish"), "f64-vec-axpy", targ, env], rem), state)
    elif al_eq(kind, sym("upd-sym-finish")):
        hn = nth(1, fr)
        targ = nth(2, fr)
        env = nth(3, fr)
        cs = (
            cons(val, dead)
            if al_equal(hn, "f64-vec-axpy")
            else xa_uq_consume_any(val, env, dead, nth(3, state))
        )
        c1 = xa_uq_sym_readable_ent(str(targ), None, env, tail(cs))
        if (pairp(c1) and al_eq(head(c1), sym("uvar"))):
            cu = xa_uq_consume_any(c1, env, tail(cs), nth(3, state))
            return xa_uq_cont([sym("ufresh"), xa_uq_upd_result_base(hn, nth(1, c1))], tail(cu), uid, rem, state)
        else:
            return xa_uq_cont(sym("shared"), tail(cs), uid, rem, state)
    elif al_eq(kind, sym("upd-cmpd-axpy")):
        a1 = nth(1, fr)
        a2 = nth(2, fr)
        env = nth(3, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        bs = xa_uq_collect_ro_borrows([a1], env, None)
        return xa_uq_eval(a1, symbolp(a1), env, tail(c), uid, cons([sym("upd-cmpd-axpy2"), a2, env, bs], rem), state)
    elif al_eq(kind, sym("upd-cmpd-axpy2")):
        env = nth(2, fr)
        bs = nth(3, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        k3 = cons([sym("upd-cmpd-axpy3"), env], rem)
        return xa_uq_eval(nth(1, fr), None, env, tail(c), uid, (k3 if (bs is None) else cons([sym("chk-borrows"), bs], k3)), state)
    elif al_eq(kind, sym("upd-cmpd-axpy3")):
        env = nth(1, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        wasu = (pairp(head(c)) and al_eq(head(head(c)), sym("ufresh")))
        return xa_uq_cont(([sym("ufresh"), "f64-vec"] if al_truthy(wasu) else sym("shared")), tail(c), uid, rem, state)
    elif al_eq(kind, sym("upd-cmpd-target")):
        hn = nth(1, fr)
        rest = nth(2, fr)
        env = nth(3, fr)
        c = xa_uq_consume_any(val, env, dead, nth(3, state))
        v0 = head(c)
        resbase = (
            xa_uq_upd_result_base(hn, nth(1, v0))
            if (pairp(v0) and al_eq(head(v0), sym("ufresh")))
            else None
        )
        return xa_uq_eval_fn_args(rest, 0, None, None, env, tail(c), uid, cons([sym("upd-cmpd-done"), resbase], rem), state)
    else:
        resbase = nth(1, fr)
        return xa_uq_cont((sym("shared") if (resbase is None) else [sym("ufresh"), resbase]), dead, uid, rem, state)

# Binds all parallel `let` variables (shared or `!T`) into `vars` with fresh monotonic uids.
def xa_uq_bind_let_list(pairs, vars, ld, ad, uid):
    if (pairs is None):
        return cons(vars, uid)
    else:
        p = head(pairs)
        vn = nth(0, p)
        ub = nth(1, p)
        ent = [ub, ld, ad, uid]
        return xa_uq_bind_let_list(tail(pairs), xa_avl_put(vn, ent, vars), ld, ad, (uid + 1))

# Checks whether a function name in `utbl` declares at least one `!unique` parameter.
def xa_uq_fn_has_uparam_p(nm, utbl):
    uhit = xa_uq_utbl_get(nm, utbl)
    return (
        (xa_uq_any_nonnull_p(head(tail(uhit))) if (not (tail(uhit) is None)) else None)
        if (not (uhit is None))
        else None
    )

# Inserts `nm` and its lowercased spelling into the `(sym-map . low-map)` lookup pair for `!unique`-param functions.
def xa_uq_upset_add(nm, sm, lm):
    low = string_downcase(nm)
    sm1 = map_put(sm, string_to_symbol(nm), True)
    sm2 = (sm1 if al_equal(low, nm) else map_put(sm1, string_to_symbol(low), True))
    return cons(sm2, map_put(lm, low, True))

# Builds the `(sym-map . low-map)` pair from an explicit list of candidate `!unique`-param function names.
def xa_uq_upset_from_list(fns, utbl, sm, lm):
    if (fns is None):
        if al_num_eq(al_len(sm), 0):
            return None
        else:
            return cons(sm, lm)
    else:
        fn = head(fns)
        if al_truthy(xa_uq_fn_has_uparam_p(fn, utbl)):
            pr = xa_uq_upset_add(fn, sm, lm)
            return xa_uq_upset_from_list(tail(fns), utbl, head(pr), tail(pr))
        else:
            return xa_uq_upset_from_list(tail(fns), utbl, sm, lm)

# Fallback builder scanning all non-metadata keys of `utbl` for `!unique`-param functions.
def xa_uq_upset_from_keys(ks, utbl, sm, lm):
    if (ks is None):
        if al_num_eq(al_len(sm), 0):
            return None
        else:
            return cons(sm, lm)
    else:
        k = head(ks)
        if (stringp(k) and
            (not ((al_len(k) >= 2) and al_truthy(string_eq_at(k, 0, " ?")))) and
            al_truthy(xa_uq_fn_has_uparam_p(k, utbl))):
            pr = xa_uq_upset_add(k, sm, lm)
            return xa_uq_upset_from_keys(tail(ks), utbl, head(pr), tail(pr))
        else:
            return xa_uq_upset_from_keys(tail(ks), utbl, sm, lm)

# Builds the module's `(sym-map . low-map)` of `!unique`-param functions (or `nil` when none exist).
def xa_uq_build_upset(utbl):
    if (utbl is None):
        return None
    elif al_truthy(xa_sb_has_p(" ?saw_fnmeta", utbl)):
        return xa_uq_upset_from_list(xa_sb_get_val(" ?uq_pfns", utbl), utbl, {}, {})
    else:
        return xa_uq_upset_from_keys(map_keys(utbl), utbl, {}, {})

# Tests whether symbol `a` matches any `!unique`-param function name (exact or case-folded).
def xa_uq_sym_in_upset_p(a, sm, lm):
    if (a in sm):
        return True
    else:
        s = str(a)
        n = al_len(s)
        return (al_bool((string_downcase(s) in lm)) if al_truthy(xa_str_has_upper_p(s, 0, n)) else None)

# Spine-walking step testing whether any symbol in a non-datum expression list mentions a `!unique`-param function.
def xa_uq_mentions_spine(e, stk, sm, lm):
    if pairp(e):
        a = head(e)
        if pairp(a):
            return xa_uq_mentions_spine(tail(e), cons(a, stk), sm, lm)
        elif symbolp(a):
            if al_truthy(xa_uq_sym_in_upset_p(a, sm, lm)):
                return True
            else:
                return xa_uq_mentions_spine(tail(e), stk, sm, lm)
        else:
            return xa_uq_mentions_spine(tail(e), stk, sm, lm)
    elif (symbolp(e) and al_truthy(xa_uq_sym_in_upset_p(e, sm, lm))):
        return True
    else:
        return xa_uq_mentions_loop(stk, sm, lm)

# Explicit-stack scan testing whether an expression list mentions any `!unique`-param function (including `(quote f)`).
def xa_uq_mentions_loop(stk, sm, lm):
    if (stk is None):
        return None
    else:
        e = head(stk)
        if (pairp(e) is None):
            if (symbolp(e) and al_truthy(xa_uq_sym_in_upset_p(e, sm, lm))):
                return True
            else:
                return xa_uq_mentions_loop(tail(stk), sm, lm)
        elif al_eq(head(e), sym("quote")):
            if (pairp(tail(e)) and
                symbolp(head(tail(e))) and
                al_truthy(xa_uq_sym_in_upset_p(head(tail(e)), sm, lm))):
                return True
            else:
                return xa_uq_mentions_loop(tail(stk), sm, lm)
        elif al_eq(head(e), sym("__xa_vec_lit")):
            return xa_uq_mentions_loop(tail(stk), sm, lm)
        else:
            return xa_uq_mentions_spine(e, tail(stk), sm, lm)

# Runs affine/linear uniqueness and `with-arena` purity checking on a slice of function names, skipping functions
# proven free of `!unique` signatures, `with-arena`/`__xa_uniq`/unique lambdas, and `!unique`-param references.
def xa_uq_check_funs_fast(names, funs, utbl, globs, stypes, saw_hasu, hasu_map, upset):
    if (names is None):
        return True
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if ((frec is None) or (nth(3, frec) is None)):
            return xa_uq_check_funs_fast(tail(names), funs, utbl, globs, stypes, saw_hasu, hasu_map, upset)
        else:
            params = nth(2, frec)
            body = nth(3, frec)
            uhit = xa_uq_utbl_get(fn, utbl)
            pu = (None if ((uhit is None) or (tail(uhit) is None)) else head(tail(uhit)))
            ru = (None if ((uhit is None) or (tail(uhit) is None)) else tail(tail(uhit)))
            need = (
                True
                if (not (pu is None))
                else (
                    True
                    if (not (ru is None))
                    else al_or(
                        (
                            (al_bool((not (hasu_map is None))) and al_bool((fn in hasu_map)))
                            if al_truthy(saw_hasu)
                            else xa_uq_scan_exprs_p(body)
                        ),
                        lambda: (xa_uq_mentions_loop(body, head(upset), tail(upset)) if (not (upset is None)) else None)
                    )
                )
            )
            if (need is None):
                return xa_uq_check_funs_fast(tail(names), funs, utbl, globs, stypes, saw_hasu, hasu_map, upset)
            else:
                bp = xa_uq_bind_params(params, pu, None, 1)
                env0 = [head(bp), 0, 0, 0]
                res = xa_uq_eval_seq(body, env0, cons(None, None), tail(bp), None, [funs, utbl, globs, fn, stypes])
                _rchk = (
                    True
                    if (ru is None)
                    else xa_uq_consume_to_uniq(nth(0, res), ru, ("Uniqueness error in " + (fn + (": return must be unique !" + ru))), env0, nth(1, res))
                )
                return xa_uq_check_funs_fast(tail(names), funs, utbl, globs, stypes, saw_hasu, hasu_map, upset)

# `pmap-vec` worker entry checking uniqueness over one slice of functions (returns `t` or raises on first error).
def xa_uq_check_chunk_worker(task):
    return xa_uq_check_funs_fast(al_at(task, 0), al_at(task, 1), al_at(task, 2), al_at(task, 3), al_at(task, 4), al_at(task, 5), al_at(task, 6), al_at(task, 7))

# Builds the vector of chunk tasks for parallel `xa-uq-check-funs-par`.
def xa_uq_mk_check_tasks(chunks, funs, utbl, globs, stypes, saw_hasu, hasu_map, upset, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_uq_mk_check_tasks(tail(chunks), funs, utbl, globs, stypes, saw_hasu, hasu_map, upset, cons([head(chunks), funs, utbl, globs, stypes, saw_hasu, hasu_map, upset], acc))

# Runs uniqueness checking across `names`, parallelizing via `pmap-vec` only for large modules (>=1024 non-sandbox
# functions) so smaller compiles never pay an early multicore promotion barrier.
def xa_uq_check_funs_par(names, funs, utbl, globs, stypes, sb):
    saw_hasu = xa_sb_has_p(" ?saw_uq_hasu", utbl)
    saw_ment = xa_sb_has_p(" ?saw_uq_mentions", utbl)
    hasu_map = (xa_sb_get_val(" ?uq_hasu_funs", utbl) if al_truthy(saw_hasu) else None)
    upset = (None if al_truthy(saw_ment) else xa_uq_build_upset(utbl))
    n = xa_list_len(names)
    if ((sb is None) and (not (upset is None)) and (n >= 1024)):
        nw = 8
        chunks = xa_o2_split_names_loop(names, nw, al_wrap((n // nw)), (n % nw), None)
        tasks = xa_uq_mk_check_tasks(chunks, funs, utbl, globs, stypes, saw_hasu, hasu_map, upset, None)
        _rv = pmap_vec(xa_uq_check_chunk_worker, tasks)
        return True
    else:
        return xa_uq_check_funs_fast(names, funs, utbl, globs, stypes, saw_hasu, hasu_map, upset)

# Runs affine/linear uniqueness and `with-arena` purity checking on every function body, verifying `!T`
# return annotations.
def xa_uq_check_funs_loop(names, funs, utbl, globs, stypes):
    return xa_uq_check_funs_par(names, funs, utbl, globs, stypes, True)

# Runs affine/linear uniqueness and `with-arena` purity checking across top-level expressions.
def xa_uq_check_tops_loop(tops, funs, utbl, globs, stypes, dead, uid):
    if (tops is None):
        return True
    else:
        e = head(tops)
        res = xa_uq_eval(e, None, [None, 0, 0, 0], dead, uid, None, [funs, utbl, globs, "<top-level>", stypes])
        c = xa_uq_consume_any(nth(0, res), [None, 0, 0, 0], nth(1, res), "<top-level>")
        return xa_uq_check_tops_loop(tail(tops), funs, utbl, globs, stypes, tail(c), nth(2, res))

# Decodes an external `.xao2` ` ?xu <fn>` bitmask into a parameter-uniqueness list (`"!any"` for set bits).
def xa_uq_mask_to_pu(umask, idx, ar, acc):
    if (idx >= ar):
        return reverse(acc)
    else:
        is_u = (al_bool((not al_equal((umask & al_wrap((1 << (idx & 63)))), 0))) if (idx < 60) else None)
        return xa_uq_mask_to_pu(umask, (idx + 1), ar, cons(("!any" if al_truthy(is_u) else None), acc))

# Populates `utbl` with external `.xao2` ` ?xu <fn>` uniqueness parameter masks so cross-module calls
# enforce `!T` ownership.
def xa_uq_build_tbl_loop(ks, globs, funs, utbl):
    if (ks is None):
        return utbl
    else:
        k = head(ks)
        if ((al_len(k) >= 6) and al_equal(al_sub(k, 0, 5), " ?xu ")):
            nm = al_sub(k, 5, al_len(k))
            vhit = xa_sb_get(k, globs)
            umask = (0 if (vhit is None) else tail(vhit))
            if (numberp(umask) and (umask > 0)):
                fhit = xa_sb_get(nm, funs)
                if ((not (fhit is None)) and (xa_sb_has_p(nm, utbl) is None)):
                    ar = nth(1, tail(fhit))
                    if (ar > 0):
                        pu = xa_uq_mask_to_pu(umask, 0, ar, None)
                        ut1 = xa_sb_put(" ?has_uniq", True, xa_sb_put(nm, cons(pu, None), utbl))
                        ut2 = (
                            xa_sb_put(" ?uq_pfns", cons(nm, xa_sb_get_val(" ?uq_pfns", ut1)), ut1)
                            if al_truthy(xa_sb_has_p(" ?saw_fnmeta", ut1))
                            else ut1
                        )
                        return xa_uq_build_tbl_loop(tail(ks), globs, funs, ut2)
                    else:
                        return xa_uq_build_tbl_loop(tail(ks), globs, funs, utbl)
                else:
                    return xa_uq_build_tbl_loop(tail(ks), globs, funs, utbl)
            else:
                return xa_uq_build_tbl_loop(tail(ks), globs, funs, utbl)
        else:
            return xa_uq_build_tbl_loop(tail(ks), globs, funs, utbl)

# Augments the module's uniqueness table with external `.xao2` uniqueness metadata from `globs`.
def xa_uq_build_tbl(funs, utbl, globs):
    if ((globs is None) or al_truthy(xa_sb_has_p(" ?no_xu", utbl))):
        return utbl
    else:
        return xa_uq_build_tbl_loop(map_keys(globs), globs, funs, utbl)

# Fallback scan checking whether any entry in `utbl` holds a non-nil uniqueness signature.
def xa_uq_utbl_any_nonnil_p(ks, utbl):
    if (ks is None):
        return None
    elif (not (xa_sb_get_val(head(ks), utbl) is None)):
        return True
    else:
        return xa_uq_utbl_any_nonnil_p(tail(ks), utbl)

# Fast-path check testing whether the module has any `!T`-annotated function signatures.
def xa_uq_utbl_nonempty_p(utbl):
    if (utbl is None):
        return None
    elif (al_truthy(xa_sb_has_p(" ?saw_fnmeta", utbl)) or al_truthy(xa_sb_has_p(" ?saw_uq_scan", utbl))):
        return xa_sb_has_p(" ?has_uniq", utbl)
    else:
        return xa_uq_utbl_any_nonnil_p(map_keys(utbl), utbl)

# Checks whether a `lambda` parameter list contains any `!T` uniqueness annotation (which triggers
# uniqueness checking to reject it).
def xa_uq_ps_has_uniq_p(ps):
    if (pairp(ps) is None):
        return None
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and al_truthy(xa_type_is_unique_p(nth(1, p)))):
            return True
        else:
            return xa_uq_ps_has_uniq_p(tail(ps))

# Fast-path scan detecting whether an expression tree uses `__xa_uniq`, `with-arena`, or `!T` lambda params.
def xa_uq_scan_exprs_p(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_uq_scan_exprs_p(rem)
        else:
            hd = head(e)
            args = tail(e)
            if symbolp(hd):
                hn = str(hd)
                if al_equal(hn, "with-arena"):
                    return True
                elif al_equal(hn, "__xa_uniq"):
                    if (pairp(args) and (not (head(args) is None))):
                        return True
                    else:
                        return xa_uq_scan_exprs_p((cons(nth(1, args), rem) if pairp(tail(args)) else rem))
                elif (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_uq_scan_exprs_p(rem)
                elif al_equal(hn, "lambda"):
                    if (pairp(args) and al_truthy(xa_uq_ps_has_uniq_p(head(args)))):
                        return True
                    else:
                        lbody = (nth(4, xa_parse_lambda_hdr(args)) if pairp(args) else None)
                        return xa_uq_scan_exprs_p((cons(lbody, rem) if pairp(lbody) else rem))
                else:
                    return xa_uq_scan_exprs_p((cons(args, rem) if pairp(args) else rem))
            else:
                s1 = (cons(args, rem) if pairp(args) else rem)
                s2 = (cons(hd, s1) if pairp(hd) else s1)
                return xa_uq_scan_exprs_p(s2)

# Fast-path scan checking whether any function body in the module requires running the uniqueness/arena checker.
def xa_uq_scan_funs_uses_p(names, funs):
    if (names is None):
        return None
    else:
        frec = xa_sb_get_val(head(names), funs)
        if ((not (frec is None)) and
            (not (nth(3, frec) is None)) and
            al_truthy(xa_uq_scan_exprs_p(nth(3, frec)))):
            return True
        else:
            return xa_uq_scan_funs_uses_p(tail(names), funs)

# Top-level uniqueness (`!vec`/`!map`/`!*-vec`) and `with-arena` purity verifier, fast-skipping modules
# with no unique or arena constructs.
def xa_check_unique_mod(mod):
    "Enforce linear uniqueness (!vec/!map/!*-vec) and with-arena purity across module."
    names = xa_cmod_xcmfunord(mod)
    funs = xa_cmod_xcmfuns(mod)
    globs = xa_cmod_xcmglobs(mod)
    utbl = xa_uq_build_tbl(funs, xa_cmod_utbl(mod), globs)
    tops = xa_cmod_xcmtops(mod)
    if ((xa_uq_utbl_nonempty_p(utbl) is None) and
        al_truthy((
            al_bool((xa_sb_has_p(" ?has_uniq_use", utbl) is None))
            if al_truthy(xa_sb_has_p(" ?saw_uq_scan", utbl))
            else (
                al_bool((xa_uq_scan_funs_uses_p(names, funs) is None)) and
                al_bool((xa_uq_scan_exprs_p(tops) is None))
            )
        ))):
        return mod
    else:
        tt = xa_cmod_typtbl(mod)
        stypes = (None if (tt is None) else head(tail(tt)))
        _ok1 = xa_uq_check_funs_par(names, funs, utbl, globs, stypes, xa_cmod_sandbox_p(mod))
        _ok2 = xa_uq_check_tops_loop(tops, funs, utbl, globs, stypes, cons(None, None), 1)
        return mod

# Rest-map entry of a name: `(fixed-count . lambda-p)`, or `nil` when the name is not a variadic callee.
def xa_rstl_get(nm, rmap):
    hit = xa_sb_get(nm, rmap)
    if (hit is None):
        return None
    else:
        return tail(hit)

# Fixed-parameter count of a rest-map entry, or `-1` for a plain or shadowed name.
def xa_rstl_k(ent):
    if (ent is None):
        return -1
    else:
        return head(ent)

# Shadows a binder name so a local binding of a variadic function name never packs its call sites.
def xa_rstl_mask(nm, rmap):
    return xa_sb_put(nm, cons(-1, None), rmap)

# Shadows one binder spec (bare `x` or typed `(x T)`) in the rest map.
def xa_rstl_mask_binder(b, rmap):
    nm = xa_chk_binder_name(b)
    if (nm is None):
        return rmap
    else:
        return xa_rstl_mask(str(nm), rmap)

# Shadows every binder of a `lambda`, `bind`, or `mv-let` parameter list.
def xa_rstl_mask_binders(bs, rmap):
    if (pairp(bs) is None):
        return rmap
    else:
        return xa_rstl_mask_binders(tail(bs), xa_rstl_mask_binder(head(bs), rmap))

# Drops the `&rest` marker from a parameter list, leaving the rest binder as the final fixed parameter.
def xa_rstl_strip_loop(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    elif al_truthy(xa_rest_marker_p(head(ps))):
        return xa_rstl_strip_loop(tail(ps), acc)
    else:
        return xa_rstl_strip_loop(tail(ps), cons(head(ps), acc))

# Compiled parameter list of a variadic function or lambda: the `&rest` marker names no slot of its own.
def xa_rstl_strip_params(ps):
    if (xa_rest_marker_idx(ps, 0) < 0):
        return ps
    else:
        return xa_rstl_strip_loop(ps, None)

# Fixed-parameter count a `(lambda ...)` literal declares before `&rest`, or `-1` when it is not variadic.
def xa_rstl_lam_ridx(e):
    if (pairp(e) and
        al_truthy(xa_proper_list_p(e)) and
        symbolp(head(e)) and
        al_equal(string_downcase(str(head(e))), "lambda") and
        pairp(tail(e)) and
        al_truthy(xa_proper_list_p(nth(1, e)))):
        return xa_rest_marker_idx(nth(1, e), 0)
    else:
        return -1

# Builds the rest list of one call site: `nil` for no extra arguments, else a shadow-proof `list` call.
def xa_rstl_pack(xs):
    if (xs is None):
        return None
    else:
        return cons(sym("__xa_b_list"), xs)

# Splits a call's argument list after the `k` fixed arguments, returning `(fixed . extra)`.
def xa_rstl_split(args, k, acc):
    if ((k <= 0) or (pairp(args) is None)):
        return cons(reverse(acc), args)
    else:
        return xa_rstl_split(tail(args), (k - 1), cons(head(args), acc))

# Builds `(nth i tmp)` accessors for the fixed arguments an `apply` rest list still has to supply.
def xa_rstl_nths(tmp, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_rstl_nths(tmp, (i + 1), n, cons([sym("__xa_b_nth"), i, tmp], acc))

# Builds `(cdr (cdr ... tmp))` dropping the `n` leading elements an `apply` rest list spends on fixed arguments.
def xa_rstl_cdrs(e, n):
    if (n <= 0):
        return e
    else:
        return xa_rstl_cdrs([sym("__xa_b_cdr"), e], (n - 1))

# Rebuilds a variadic call from its final argument list: `("d" . hd)` is a direct call and
# `("f" hd . callee)` a `funcall`/`apply` head whose callee expression is already rewritten.
def xa_rstl_rebuild(shape, args):
    if al_equal(head(shape), "d"):
        return cons(tail(shape), args)
    else:
        return cons(head(tail(shape)), cons(tail(tail(shape)), args))

# True when a rewritten `apply` tail is syntactically a proper list, so the lowering can skip the runtime
# check: the shadow-proof `__xa_b_list` the packer emits, a literal `nil`, a `list` call naming the builtin
# (no local binder and no module function or global called `list`, see `xa-rstl-mask-user-builtins`), and
# a quoted proper list are the only shapes proven here.
def xa_rstl_tail_proper_p(e, rmap):
    if (e is None):
        return True
    elif (pairp(e) is None):
        return None
    elif (xa_proper_list_p(e) is None):
        return None
    elif (symbolp(head(e)) is None):
        return None
    else:
        hn = string_downcase(str(head(e)))
        if al_equal(hn, "__xa_b_list"):
            return True
        elif al_equal(hn, "quote"):
            return (xa_proper_list_p(nth(1, e)) if pairp(tail(e)) else None)
        elif al_equal(hn, "list"):
            return al_bool((xa_rstl_get("list", rmap) is None))
        else:
            return None

# Re-raises `apply`'s own diagnostic for a tail the guard has just proved is not a proper list. The packed
# call shape has no runtime `apply` op left to raise it, so the runtime one is called on a tail that is
# certain to fail, which words the error exactly as the evaluator does. `error` and `str` never run: they
# only give this branch the diverging type the call's result type needs.
def xa_rstl_apply_raise():
    return [
        sym("__xa_b_error"),
        [sym("__xa_b_str"), [sym("__xa_b_apply"), sym("__xa_b_list"), sym("__xa_rest_apply_tail")]]
    ]

# Wraps a lowered `apply` body in the proper-list guard, leaving a statically proven tail untouched.
def xa_rstl_apply_guard(body, proper):
    if al_truthy(proper):
        return body
    else:
        return [sym("if"), [sym("xa-std-proper-list-p"), sym("__xa_rest_apply_tail")], body, xa_rstl_apply_raise()]

# Rewrites `(apply f a1 ... an L)` when every fixed argument is supplied syntactically: the surplus
# leading arguments are appended in front of `L` to form the packed rest list.
def xa_rstl_apply_wide(shape, lead, k, tail_2):
    sp = xa_rstl_split(lead, k, None)
    extra = tail(sp)
    rst = (tail_2 if (extra is None) else [sym("__xa_b_append"), xa_rstl_pack(extra), tail_2])
    return xa_rstl_rebuild(shape, xa_append_fast(head(sp), [rst]))

# Temporary name holding the i-th leading argument of a narrow `apply` rewrite.
def xa_rstl_tmp_sym(i):
    return string_to_symbol(("__xa_rest_apply_a" + str(i)))

# Binds each leading `apply` argument to its own temporary, in source order, so hoisting the rest list
# out in front of them cannot reorder their side effects.
def xa_rstl_apply_bnds(lead, i, acc):
    if (pairp(lead) is None):
        return reverse(acc)
    else:
        return xa_rstl_apply_bnds(tail(lead), (i + 1), cons([xa_rstl_tmp_sym(i), head(lead)], acc))

# The temporaries standing in for the leading `apply` arguments, in order.
def xa_rstl_apply_names(lead, i, acc):
    if (pairp(lead) is None):
        return reverse(acc)
    else:
        return xa_rstl_apply_names(tail(lead), (i + 1), cons(xa_rstl_tmp_sym(i), acc))

# Diagnostic for an `apply` whose rest list is too short to cover the callee's fixed parameters, worded
# exactly as the evaluator and the runtime's own arity errors word it, trailing newline included, so an
# `xa-try` sees the same message in every mode. A tail that is not a proper list never reaches here:
# `xa-rstl-apply-guard` has already raised `apply`'s own diagnostic for it.
def xa_rstl_apply_err(shape, k, nlead):
    return [
        sym("__xa_b_error"),
        [
            sym("__xa_b_cat"),
            [
                sym("__xa_b_cat"),
                ("Arity mismatch: " + ((str(tail(shape)) if al_equal(head(shape), "d") else "function") + (" expects at least " + (str(k) + (" argument, got " if al_equal(k, 1) else " arguments, got "))))),
                [
                    sym("__xa_b_number-to-string"),
                    [sym("__xa_b_fx+"), nlead, [sym("__xa_b_len"), sym("__xa_rest_apply_tail")]]
                ]
            ],
            "\n"
        ]
    ]

# Rewrites `(apply f a1 ... an L)` when `L` still has to supply `need` fixed arguments: temporaries bind
# the leading arguments and then `L`, the proper-list guard rejects a tail `apply` would reject, a second
# guard rejects a list too short to cover the fixed parameters, and the remaining elements of `L` become
# the missing fixed arguments plus the packed rest list.
def xa_rstl_apply_narrow(shape, lead, need, tail_2, proper):
    nlead = xa_list_len(lead)
    bnds = xa_append_fast(xa_rstl_apply_bnds(lead, 0, None), [[sym("__xa_rest_apply_tail"), tail_2]])
    call = xa_rstl_rebuild(shape, xa_append_fast(
        xa_rstl_apply_names(lead, 0, None),
        xa_append_fast(
            xa_rstl_nths(sym("__xa_rest_apply_tail"), 0, need, None),
            [xa_rstl_cdrs(sym("__xa_rest_apply_tail"), need)]
        )
    ))
    short = [
        sym("if"),
        [sym("__xa_b_pairp"), xa_rstl_cdrs(sym("__xa_rest_apply_tail"), (need - 1))],
        call,
        xa_rstl_apply_err(shape, (nlead + need), nlead)
    ]
    return [sym("let*"), bnds, xa_rstl_apply_guard(short, proper)]

# Rewrites one `apply` argument list `(a1 ... an L)` against a variadic callee with `k` fixed parameters.
# A tail that is not statically a proper list is bound to a temporary and checked once before it is
# sliced or forwarded: the packed call shape replaces the runtime `apply` op, so without that check a
# non-list or dotted tail would silently land in the rest slot instead of raising.
def xa_rstl_mk_apply(shape, args, k, rmap):
    n = (xa_list_len(args) - 1)
    sp = xa_rstl_split(args, n, None)
    lead = head(sp)
    tl = head(tail(sp))
    proper = xa_rstl_tail_proper_p(tl, rmap)
    if (n < k):
        return xa_rstl_apply_narrow(shape, lead, (k - n), tl, proper)
    elif al_truthy(proper):
        return xa_rstl_apply_wide(shape, lead, k, tl)
    else:
        return [
            sym("let*"),
            xa_append_fast(xa_rstl_apply_bnds(lead, 0, None), [[sym("__xa_rest_apply_tail"), tl]]),
            xa_rstl_apply_guard(xa_rstl_apply_wide(shape, xa_rstl_apply_names(lead, 0, None), k, sym("__xa_rest_apply_tail")), None)
        ]

# Packs a direct or `funcall` variadic call site from its rewritten argument list.
def xa_rstl_mk_call(shape, args, k):
    sp = xa_rstl_split(args, k, None)
    return xa_rstl_rebuild(shape, xa_append_fast(head(sp), [xa_rstl_pack(tail(sp))]))

# Raises the diagnostic for a `&rest` function or lambda value that leaves the statically packable call
# positions. Its compiled signature is the packed `fixed + 1` one, so letting the reference escape would
# call it against the un-packed source shape.
def xa_rstl_escape_err():
    raise RuntimeError(("Type error: a &rest function or lambda must be called directly, through funcall/apply, " + "or bound by let/let*; it cannot escape as a value"))

# Rewrites a list of expressions, then hands the rebuilt list to the frame on top of the stack.
def xa_rstl_list(xs, rmap, kstk):
    if (pairp(xs) is None):
        return xa_rstl_cont(None, kstk)
    else:
        return xa_rstl_expr(head(xs), rmap, cons([0, None, tail(xs), rmap], kstk))

# Rewrites the callee of a `funcall`/`apply`, where a `&rest` lambda name or literal is a legal operand.
def xa_rstl_callee(e, rmap, kstk):
    if symbolp(e):
        return xa_rstl_cont(e, kstk)
    elif (xa_rstl_lam_ridx(e) >= 0):
        return xa_rstl_lambda(e, rmap, kstk)
    else:
        return xa_rstl_expr(e, rmap, kstk)

# Rewrites a `(lambda params . body)` literal, dropping its `&rest` marker and masking its parameters.
# The marker is validated here because stripping it runs before the typechecker sees the lambda. The
# `-> RetType` and capability prefixes are spliced back untouched: a type expression is not an expression,
# so walking it would pack or reject a type whose head happens to name a variadic function.
def xa_rstl_lambda(e, rmap, kstk):
    ps = nth(1, e)
    ridx = xa_rest_marker_idx(ps, 0)
    _sh = (True if (ridx < 0) else xa_chk_rest_tail(xa_nth_cdr_safe((ridx + 1), ps)))
    _ty = (True if (ridx < 0) else xa_chk_rest_tail_type(xa_nth_cdr_safe((ridx + 1), ps)))
    sig = xa_split_defun_sig(tail(tail(e)))
    pre0 = [head(e), xa_rstl_strip_params(ps)]
    pre1 = (xa_append_fast(pre0, [sym("->"), nth(1, sig)]) if al_truthy(head(sig)) else pre0)
    pre = (xa_append_fast(pre1, [nth(3, sig)]) if al_truthy(nth(2, sig)) else pre1)
    return xa_rstl_list(nth(4, sig), xa_rstl_mask_binders(ps, rmap), cons([1, pre], kstk))

# The `n`-th tail of a list, or `nil` when the list is shorter (used to reach a `&rest` tail).
def xa_nth_cdr_safe(n, xs):
    if (n <= 0):
        return xs
    elif pairp(xs):
        return xa_nth_cdr_safe((n - 1), tail(xs))
    else:
        return None

# Rewrites `let`/`let*` bindings left to right, threading `&rest` lambda bindings into the body scope.
def xa_rstl_let(hd, bnds, body, rmap_init, rmap_body, star, kstk):
    if (pairp(bnds) is None):
        return xa_rstl_list(body, rmap_body, cons([1, [hd, None]], kstk))
    else:
        b0 = head(bnds)
        return xa_rstl_init(nth(1, b0), rmap_init, cons(
            [2, hd, None, tail(bnds), body, rmap_init, rmap_body, star, head(b0), xa_rstl_init_ridx(nth(1, b0))],
            kstk
        ))

# Unwraps the `__xa_uniq` tag the macro rewriter puts around a typed `let`/`let*` initializer, returning
# the initializer it wraps or `nil` when the expression is not such a wrapper.
def xa_rstl_uniq_inner(e):
    if (pairp(e) and
        al_truthy(xa_proper_list_p(e)) and
        symbolp(head(e)) and
        al_equal(str(head(e)), "__xa_uniq") and
        al_equal(xa_list_len(e), 4)):
        return nth(2, e)
    else:
        return None

# Fixed-parameter count a `let`/`let*` initializer declares, seen through the `__xa_uniq` tag a typed
# binder adds, or `-1` when the initializer is not a `&rest` lambda.
def xa_rstl_init_ridx(e):
    k = xa_rstl_lam_ridx(e)
    if (k >= 0):
        return k
    else:
        return xa_rstl_lam_ridx(xa_rstl_uniq_inner(e))

# Rewrites a `let` binding initializer, where a `&rest` lambda literal is a legal right-hand side, both
# bare and inside the `__xa_uniq` tag a typed binder wraps it in.
def xa_rstl_init(e, rmap, kstk):
    inner = xa_rstl_uniq_inner(e)
    if (xa_rstl_lam_ridx(e) >= 0):
        return xa_rstl_lambda(e, rmap, kstk)
    elif (xa_rstl_lam_ridx(inner) >= 0):
        return xa_rstl_lambda(inner, rmap, cons([9, [head(e), nth(1, e)], [nth(3, e)]], kstk))
    else:
        return xa_rstl_expr(e, rmap, kstk)

# Binds one `let`/`let*` variable in the body scope: a `&rest` lambda initializer records its fixed
# count so its call sites pack, every other initializer only shadows the name.
def xa_rstl_bind_var(bvar, k, rmap):
    nm = xa_chk_binder_name(bvar)
    if (nm is None):
        return rmap
    elif (k >= 0):
        return xa_sb_put(str(nm), cons(k, True), rmap)
    else:
        return xa_rstl_mask(str(nm), rmap)

# Rewrites `case` clause bodies, keeping each clause's datum head intact.
def xa_rstl_case_cls(pfx, done, todo, rmap, kstk):
    if (pairp(todo) is None):
        return xa_rstl_cont(xa_append_fast(pfx, reverse(done)), kstk)
    else:
        cl = head(todo)
        if (pairp(cl) is None):
            return xa_rstl_case_cls(pfx, cons(cl, done), tail(todo), rmap, kstk)
        else:
            return xa_rstl_list(tail(cl), rmap, cons([5, pfx, done, tail(todo), rmap, head(cl)], kstk))

# Rewrites `cond` clauses, where the test and every body form is an ordinary expression.
def xa_rstl_cond_cls(pfx, done, todo, rmap, kstk):
    if (pairp(todo) is None):
        return xa_rstl_cont(xa_append_fast(pfx, reverse(done)), kstk)
    else:
        cl = head(todo)
        if (pairp(cl) is None):
            return xa_rstl_cond_cls(pfx, cons(cl, done), tail(todo), rmap, kstk)
        else:
            return xa_rstl_list(cl, rmap, cons([7, pfx, done, tail(todo), rmap], kstk))

# Fixed-parameter count of a `funcall`/`apply` callee expression, or `-1` when it is not variadic.
def xa_rstl_callee_k(e, rmap):
    if symbolp(e):
        return xa_rstl_k(xa_rstl_get(str(e), rmap))
    elif pairp(e):
        return xa_rstl_lam_ridx(e)
    else:
        return -1

# Call shape a rewritten variadic callee rebuilds into: a direct call for a module function named by a
# symbol, otherwise a shadow-proof `funcall` on the closure value.
def xa_rstl_callee_shape(orig, rewritten, rmap):
    ent = (xa_rstl_get(str(orig), rmap) if symbolp(orig) else None)
    if (symbolp(orig) and (not (ent is None)) and (tail(ent) is None)):
        return cons("d", orig)
    else:
        return cons("f", cons(sym("__xa_b_funcall"), rewritten))

# Rejects a `&rest` function used as a `->>` pipeline step, where the threaded value would silently
# become one more fixed argument instead of a packed rest element.
def xa_rstl_thread_chk(steps, rmap):
    if (pairp(steps) is None):
        return True
    else:
        s = head(steps)
        nm = (str(s) if symbolp(s) else (str(head(s)) if (pairp(s) and symbolp(head(s))) else None))
        if ((not (nm is None)) and (xa_rstl_k(xa_rstl_get(nm, rmap)) >= 0)):
            raise RuntimeError(("Type error: &rest function " + (nm + " cannot be a ->> pipeline step")))
        else:
            return xa_rstl_thread_chk(tail(steps), rmap)

# Rewrites one expression, packing every statically known variadic call site it contains. A `&rest`
# lambda literal in head position is an immediate application, so it packs like a `funcall` instead of
# being walked as an escaping operand.
def xa_rstl_expr(e, rmap, kstk):
    if symbolp(e):
        if (xa_rstl_k(xa_rstl_get(str(e), rmap)) >= 0):
            return xa_rstl_escape_err()
        else:
            return xa_rstl_cont(e, kstk)
    elif (pairp(e) is None):
        return xa_rstl_cont(e, kstk)
    elif (xa_proper_list_p(e) is None):
        return xa_rstl_cont(e, kstk)
    elif (xa_rstl_lam_ridx(head(e)) >= 0):
        return xa_rstl_callee(head(e), rmap, cons([8, tail(e), rmap, xa_rstl_lam_ridx(head(e)), None, head(e)], kstk))
    elif (symbolp(head(e)) is None):
        return xa_rstl_list(e, rmap, kstk)
    else:
        return xa_rstl_form(head(e), str(head(e)), tail(e), rmap, kstk)

# True when a name is bound by an enclosing binder or masked as a module definition, so a head spelled
# `funcall` or `apply` names that value instead of the builtin.
def xa_rstl_shadowed_p(nm, rmap):
    return al_bool((not (xa_sb_get(nm, rmap) is None)))

# Dispatches one compound form: `quote` and `#(...)` literals are data and stay untouched, binding forms
# rescope the rest map, an unshadowed `funcall`/`apply` resolves its callee first, and every other head
# falls through to a plain argument rewrite. A shadowed `funcall`/`apply` (a local binder, or a module
# function masked by `xa-rstl-mask-user-builtins`) names that value, not the builtin: the call is an
# ordinary call whose operands are all ordinary arguments, so a `&rest` name among them escapes exactly
# as it would into any other function.
def xa_rstl_form(hd, hn, args, rmap, kstk):
    if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
        return xa_rstl_cont(cons(hd, args), kstk)
    elif al_equal(hn, "lambda"):
        if (xa_rest_marker_idx((head(args) if pairp(args) else None), 0) >= 0):
            return xa_rstl_escape_err()
        else:
            return xa_rstl_lambda(cons(hd, args), rmap, kstk)
    elif ((al_equal(hn, "let") or al_equal(hn, "let*")) and pairp(args)):
        return xa_rstl_let(hd, head(args), tail(args), rmap, rmap, al_equal(hn, "let*"), kstk)
    elif ((al_equal(hn, "bind") or al_equal(hn, "mv-let")) and pairp(args) and pairp(tail(args))):
        return xa_rstl_expr(nth(1, args), rmap, cons([6, hd, head(args), tail(tail(args)), rmap], kstk))
    elif (al_equal(hn, "case") and pairp(args)):
        return xa_rstl_expr(head(args), rmap, cons([4, hd, tail(args), rmap], kstk))
    elif al_equal(hn, "cond"):
        return xa_rstl_cond_cls([hd], None, args, rmap, kstk)
    elif al_equal(hn, "->>"):
        _ok = xa_rstl_thread_chk((tail(args) if pairp(args) else None), rmap)
        return xa_rstl_list(args, rmap, cons([1, [hd]], kstk))
    elif ((al_equal(hn, "funcall") or al_equal(hn, "apply")) and
        pairp(args) and
        (xa_rstl_shadowed_p(hn, rmap) is None) and
        (xa_rstl_callee_k(head(args), rmap) >= 0) and
        (al_equal(hn, "funcall") or pairp(tail(args)))):
        return xa_rstl_callee(head(args), rmap, cons(
            [8, tail(args), rmap, xa_rstl_callee_k(head(args), rmap), al_equal(hn, "apply"), head(args)],
            kstk
        ))
    else:
        k = xa_rstl_k(xa_rstl_get(hn, rmap))
        if (k < 0):
            return xa_rstl_list(args, rmap, cons([1, [hd]], kstk))
        else:
            return xa_rstl_list(args, rmap, cons([3, cons("d", hd), k, None, rmap], kstk))

# Continuation handler rebuilding each rewritten form and packing the variadic call sites.
def xa_rstl_cont(val, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (pairp(todo) is None):
                return xa_rstl_cont(reverse(ndone), rem)
            else:
                return xa_rstl_expr(head(todo), nth(3, fr), cons([0, ndone, tail(todo), nth(3, fr)], rem))
        elif al_equal(kind, 1):
            return xa_rstl_cont(xa_append_fast(nth(1, fr), val), rem)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            bvar = nth(8, fr)
            ndone = cons([bvar, val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            star = nth(7, fr)
            nbody_map = xa_rstl_bind_var(bvar, nth(9, fr), nth(6, fr))
            ninit_map = (nbody_map if al_truthy(star) else nth(5, fr))
            if (pairp(btodo) is None):
                return xa_rstl_list(body, nbody_map, cons([1, [hd, reverse(ndone)]], rem))
            else:
                return xa_rstl_init(nth(1, head(btodo)), ninit_map, cons(
                    [
                        2,
                        hd,
                        ndone,
                        tail(btodo),
                        body,
                        ninit_map,
                        nbody_map,
                        star,
                        head(head(btodo)),
                        xa_rstl_init_ridx(nth(1, head(btodo)))
                    ],
                    rem
                ))
        elif al_equal(kind, 3):
            return xa_rstl_cont((
                xa_rstl_mk_call(nth(1, fr), val, nth(2, fr))
                if (nth(3, fr) is None)
                else xa_rstl_mk_apply(nth(1, fr), val, nth(2, fr), nth(4, fr))
            ), rem)
        elif al_equal(kind, 4):
            return xa_rstl_case_cls([nth(1, fr), val], None, nth(2, fr), nth(3, fr), rem)
        elif al_equal(kind, 5):
            return xa_rstl_case_cls(nth(1, fr), cons(cons(nth(5, fr), val), nth(2, fr)), nth(3, fr), nth(4, fr), rem)
        elif al_equal(kind, 6):
            return xa_rstl_list(nth(3, fr), xa_rstl_mask_binders(nth(2, fr), nth(4, fr)), cons([1, [nth(1, fr), nth(2, fr), val]], rem))
        elif al_equal(kind, 7):
            return xa_rstl_cond_cls(nth(1, fr), cons(val, nth(2, fr)), nth(3, fr), nth(4, fr), rem)
        elif al_equal(kind, 8):
            return xa_rstl_list(nth(1, fr), nth(2, fr), cons(
                [3, xa_rstl_callee_shape(nth(5, fr), val, nth(2, fr)), nth(3, fr), nth(4, fr), nth(2, fr)],
                rem
            ))
        else:
            return xa_rstl_cont(xa_append_fast(nth(1, fr), cons(val, nth(2, fr))), rem)

# Rewrites one top-level expression or function body form list.
def xa_rstl_body(body, rmap):
    return xa_rstl_list(body, rmap, None)

# Collects variadic functions as rest-map entries keyed by function name, reading the fixed-parameter
# counts `xa-scan-record-rest` (own definitions) and `xa-xif-apply-sig-if` (imported sibling signatures)
# stored under `" ?rest:<name>"`. A name already in `acc` that carries no entry is masked, so a local
# non-variadic definition shadows a same-named imported variadic one instead of packing its call sites.
def xa_rstl_collect(names, st0, acc):
    if (names is None):
        return acc
    else:
        fn = head(names)
        rhit = xa_sb_get((" ?rest:" + fn), st0)
        return xa_rstl_collect(tail(names), st0, (xa_sb_put(fn, cons(tail(rhit), None), acc) if (not (rhit is None)) else (acc if (xa_rstl_get(fn, acc) is None) else xa_rstl_mask(fn, acc))))

# Cheap structural pre-check for a `&rest` marker anywhere in code, so a module with no variadic function
# and no `&rest` lambda skips the rewrite entirely. `quote` and `#(...)` data are skipped: a datum is never a
# parameter list, and `quote` / `__xa_vec_lit` are rejected as binder names, so no parameter list starts
# with them. A `quasiquote` template is not data (its unquoted operands are code), so `xa-rstl-has-rest-qq`
# searches it whole. Atoms are tested in place by the spine walker below (the inline `eq` is
# `xa-rest-marker-p`), so the scan allocates one stack cell per nested list rather than two per cons.
def xa_rstl_has_rest_loop(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        if (pairp(e) is None):
            if al_eq(e, sym("&rest")):
                return True
            else:
                return xa_rstl_has_rest_loop(tail(stk))
        elif al_truthy(xa_rstl_datum_form_p(e)):
            return xa_rstl_has_rest_loop(tail(stk))
        elif al_eq(head(e), sym("quasiquote")):
            return xa_rstl_has_rest_qq(tail(e), None, tail(stk))
        elif (al_eq(head(e), sym("case")) and pairp(tail(e))):
            return xa_rstl_has_rest_case(tail(tail(e)), cons(head(tail(e)), tail(stk)))
        else:
            return xa_rstl_has_rest_spine(e, tail(stk))

# Searches an unexpanded `quasiquote` template for `xa-rstl-has-rest-loop`, then resumes its stack `stk`.
# The pre-check of `xa-air-rest-apply-plp-p` runs before quasiquote expansion, and a `,`/`,@` operand is code
# even inside a `quote` or `#(...)` sub-template (`` `#(,x) `` and `` `(quote ,x) `` both evaluate `x`), so
# nothing in the template is skipped as a datum: every atom is tested, and nested lists and raw vectors wait on
# the template's own worklist `qs`. A `&rest` symbol that is only template data is a harmless false positive.
def xa_rstl_has_rest_qq(e, qs, stk):
    if pairp(e):
        a = head(e)
        if (pairp(a) or vecp(a)):
            return xa_rstl_has_rest_qq(tail(e), cons(a, qs), stk)
        elif al_eq(a, sym("&rest")):
            return True
        else:
            return xa_rstl_has_rest_qq(tail(e), qs, stk)
    elif vecp(e):
        return xa_rstl_has_rest_qq(xa_qq_vec_to_list(e, (al_len(e) - 1), None), qs, stk)
    elif al_eq(e, sym("&rest")):
        return True
    elif pairp(qs):
        return xa_rstl_has_rest_qq(head(qs), tail(qs), stk)
    else:
        return xa_rstl_has_rest_loop(stk)

# Walks the clauses of a `case` form for `xa-rstl-has-rest-loop`, mirroring `xa-rstl-case-cls`: a clause head
# is a datum, possibly the symbol `quote` (a clause written `'(...)` matches the symbol `quote`), so only that
# head is skipped and every body form is pushed as code instead of the clause being skipped as a quoted list.
def xa_rstl_has_rest_case(cls, stk):
    if (pairp(cls) is None):
        if al_eq(cls, sym("&rest")):
            return True
        else:
            return xa_rstl_has_rest_loop(stk)
    elif pairp(head(cls)):
        return xa_rstl_has_rest_case(tail(cls), xa_rstl_push_forms(tail(head(cls)), stk))
    elif al_eq(head(cls), sym("&rest")):
        return True
    else:
        return xa_rstl_has_rest_case(tail(cls), stk)

# Pushes every form of a body list (and a dotted tail atom) onto the `xa-rstl-has-rest-loop` stack.
def xa_rstl_push_forms(xs, stk):
    if pairp(xs):
        return xa_rstl_push_forms(tail(xs), cons(head(xs), stk))
    elif (xs is None):
        return stk
    else:
        return cons(xs, stk)

# Walks one list spine for `xa-rstl-has-rest-loop`: an atom element or dotted tail is tested on the spot and
# every nested list is pushed for the outer loop.
def xa_rstl_has_rest_spine(e, stk):
    if pairp(e):
        a = head(e)
        if pairp(a):
            return xa_rstl_has_rest_spine(tail(e), cons(a, stk))
        elif al_eq(a, sym("&rest")):
            return True
        else:
            return xa_rstl_has_rest_spine(tail(e), stk)
    elif al_eq(e, sym("&rest")):
        return True
    else:
        return xa_rstl_has_rest_loop(stk)

# True for a `(quote ...)` or `(__xa_vec_lit ...)` literal, whose contents are data rather than code.
def xa_rstl_datum_form_p(e):
    h = head(e)
    return (al_eq(h, sym("quote")) or al_eq(h, sym("__xa_vec_lit")))

# True when any function body or top-level form still contains a `&rest` lambda.
def xa_rstl_any_lam_rest_p(names, funs, tops):
    if al_truthy(xa_rstl_has_rest_loop(tops)):
        return True
    elif (names is None):
        return None
    else:
        frec = xa_sb_get_val(head(names), funs)
        if ((not (frec is None)) and al_truthy(xa_rstl_has_rest_loop(nth(3, frec)))):
            return True
        else:
            return xa_rstl_any_lam_rest_p(tail(names), funs, tops)

# Lowers one function record: compiled parameters lose the `&rest` marker, the recorded arity becomes
# `fixed + 1`, and the body's variadic call sites pack their extra arguments.
def xa_rstl_fn_loop(names, funs, rmap):
    if (names is None):
        return funs
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if (frec is None):
            return xa_rstl_fn_loop(tail(names), funs, rmap)
        else:
            ps = xa_rstl_strip_params(nth(2, frec))
            nbody = xa_rstl_body(nth(3, frec), xa_rstl_mask_binders(nth(2, frec), rmap))
            nrec = [nth(0, frec), xa_list_len(ps), ps, nbody]
            return xa_rstl_fn_loop(tail(names), xa_sb_put(fn, nrec, funs), rmap)

# Masks one builtin name the module redefines as a function or global (a variadic user definition keeps its
# own rest-map entry).
def xa_rstl_mask_user_name(nm, funs, globs, rmap):
    if ((al_truthy(xa_sb_has_p(nm, funs)) or al_truthy(xa_sb_has_p(nm, globs))) and
        (xa_rstl_get(nm, rmap) is None)):
        return xa_rstl_mask(nm, rmap)
    else:
        return rmap

# Rest map the rewrite runs with: a module function or global named `list`, `apply` or `funcall` shadows
# the builtin, so the name is masked. `xa-rstl-tail-proper-p` then stops taking a `(list ...)` tail of
# `apply` as a proven proper list, and a call through a user `apply`/`funcall` is an ordinary call.
def xa_rstl_mask_user_builtins(funs, globs, rmap):
    return xa_rstl_mask_user_name("funcall", funs, globs, xa_rstl_mask_user_name("apply", funs, globs, xa_rstl_mask_user_name("list", funs, globs, rmap)))

# Lowers every `&rest` function, lambda and call site of a scanned module to fixed arity, leaving the
# module unchanged when it declares no variadic function, imports none, and contains no `&rest` lambda.
# Imported variadic siblings (` ?rest_ext`, filled from their XIF1 stubs) are collected first so a
# cross-unit call packs exactly like a same-file one; the module's own definitions override them. The
# pass runs once per module: `" ?rest_lowered"` records that its variadic call sites are packed, so the
# safety-net call in `xa-air-l-scan-cmod` never packs a second rest list around the first, and the soft
# `" ?rest_none"` (which `xa-typ-st-has-only-ho-p` ignores, so no typing decision changes) records that the
# scan found nothing, so that call does not rescan the module either.
def xa_rstl_lower_cmod(cmod):
    tt = xa_cmod_typtbl(cmod)
    ft = (None if (tt is None) else head(tt))
    st0 = (None if (tt is None) else head(tail(tt)))
    if (al_truthy(xa_sb_has_p(" ?rest_lowered", st0)) or al_truthy(xa_sb_has_p(" ?rest_none", st0))):
        return cmod
    else:
        names = xa_cmod_xcmfunord(cmod)
        funs = xa_cmod_xcmfuns(cmod)
        tops = xa_cmod_xcmtops(cmod)
        rmap = (
            xa_rstl_collect(names, st0, xa_rstl_collect(xa_sb_get_val(" ?rest_ext", st0), st0, None))
            if al_truthy(xa_rest_any_p(st0))
            else None
        )
        if ((not (rmap is None)) or al_truthy(xa_rstl_any_lam_rest_p(names, funs, tops))):
            rmap1 = xa_rstl_mask_user_builtins(funs, xa_cmod_xcmglobs(cmod), rmap)
            return xa_cmod_upd(
                xa_cmod_set_typtbl(cmod, [ft, xa_sb_put(" ?rest_lowered", True, st0)]),
                _funs,
                xa_rstl_fn_loop(names, funs, rmap1),
                _tops,
                xa_rstl_body(tops, rmap1)
            )
        elif (st0 is None):
            return cmod
        else:
            return xa_cmod_set_typtbl(cmod, [ft, xa_sb_put(" ?rest_none", True, st0)])

# Splits a `(trait ...)` form's arguments for `xa-check-internal-loop`: validates the header, `:super` clauses
# and body-less method headers with `xa-chk-decl-loop`, while pushing default `(def ...)` / `(defun ...)`
# members onto `rem` as top-level forms so quoted literals (`'ok`) and expressions in their bodies are checked
# as code rather than rejected as declaration binders.
def xa_chk_trait_args(args, rem):
    if (pairp(args) is None):
        return rem
    else:
        it = head(args)
        if (pairp(it) and
            symbolp(head(it)) and
            al_truthy((lambda h: (al_equal(h, "def") or al_equal(h, "defun")))(string_downcase(str(head(it)))))):
            return xa_chk_trait_args(tail(args), cons(cons(it, True), rem))
        else:
            _dok = xa_chk_decl_loop([it])
            return xa_chk_trait_args(tail(args), rem)

# Counts the `!`-prefixed effect parameters of one declaration's type-parameter list.
def xa_gtyp_ev_neff(tps, n):
    if (pairp(tps) is None):
        return n
    else:
        return xa_gtyp_ev_neff(tail(tps), (
            (n + 1)
            if (stringp(head(tps)) and (al_len(head(tps)) > 1) and al_num_eq(al_at(head(tps), 0), 33))
            else n
        ))

# Total effect parameters across every variance declaration: each changing fixpoint pass demotes at least one of
# them, so this count plus one bounds `xa-gtyp-ev-fix` without ever truncating a converging iteration.
def xa_gtyp_ev_nparams(decls, n):
    if (decls is None):
        return n
    else:
        return xa_gtyp_ev_nparams(tail(decls), xa_gtyp_ev_neff(nth(1, head(decls)), n))

# Folds one normalized operand base into the exactness class of an arithmetic or comparison call: `exact` while
# every known operand is `i64`/`int`, `f64` while every one is `f64`, nil while none is known, and `bad` on a
# `num` operand or an exact-with-float mix, both of which the runtime, `alien-verify` and Lean 4 reject.
def xa_num_exact_join(acc, t0):
    if al_eq(acc, sym("bad")):
        return sym("bad")
    elif al_equal(t0, "num"):
        return sym("bad")
    elif (al_equal(t0, "i64") or al_equal(t0, "int")):
        if ((acc is None) or al_eq(acc, sym("exact"))):
            return sym("exact")
        else:
            return sym("bad")
    elif al_equal(t0, "f64"):
        if ((acc is None) or al_eq(acc, sym("f64"))):
            return sym("f64")
        else:
            return sym("bad")
    else:
        return acc

# The one diagnostic both passes raise when an arithmetic or comparison call mixes exactness.
def xa_num_exact_err(fname, hn):
    raise RuntimeError(("Type error in " + (fname + (": operands of " + (hn + " must be all exact integers or all f64")))))

# Exactness class of a generic-pass builtin call's already-inferred argument types.
def xa_gtyp_num_fold(args, subst, acc):
    if (args is None):
        return acc
    else:
        return xa_gtyp_num_fold(tail(args), subst, xa_num_exact_join(acc, xa_gtyp_deref(head(args), subst)))

# Argument gate of the generic arithmetic and comparison builtins: the exactness rule, then the known-non-numeric
# check (`=` keeps its gradual argument contract and is held only to exactness).
def xa_gtyp_chk_num_ops(hn, args, state, dyn):
    _x = (
        xa_num_exact_err(state[0], hn)
        if al_eq(xa_gtyp_num_fold(args, head(dyn), None), sym("bad"))
        else True
    )
    if al_equal(hn, "="):
        return dyn
    else:
        return xa_gtyp_chk_num_args(hn, args, state, dyn)

# Exactness class of a Pass A builtin call's operands, read through the generic checker's base normalization.
def xa_typ_num_fold(args, env, state, acc):
    if (pairp(args) is None):
        return acc
    else:
        return xa_typ_num_fold(tail(args), env, state, xa_num_exact_join(acc, xa_gtyp_norm_base(xa_typ_infer_val(head(args), env, state))))

# Expected argument type at position `idx` of a builtin call, gated by the all-operand exactness rule of the
# arithmetic and comparison builtins: at position 0 a `num` operand or an exact-with-float mix is rejected
# before any single position is checked, because the runtime traps on both.
def xa_typ_bi_argk(hn, argc, args, idx, env, state):
    _x = (
        xa_num_exact_err(head(state), hn)
        if (al_equal(idx, 0) and
            al_truthy(xa_str_in(hn, "+", "-", "*", "/", "<", "<=", ">", ">=", "=")) and
            al_eq(xa_typ_num_fold(args, env, state, None), sym("bad")))
        else True
    )
    return xa_typ_builtin_arg_type(hn, argc, idx)

# Lowercase names of a symbol list, dropping every element that is not a symbol.
def xa_tr_lows(xs, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    else:
        return xa_tr_lows(tail(xs), (cons(string_downcase(str(head(xs))), acc) if symbolp(head(xs)) else acc))

# Constraint slot of a blanket-impl coherence record: one `("<tparam>" "<trait>" ...)` entry per constrained type
# parameter, the shape `xal-xif-impl-constraints-p` validates (an unconstrained parameter contributes none).
def xa_tr_bimpl_cons(xs, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    else:
        e = (
            xa_tr_lows(head(xs), None)
            if (pairp(head(xs)) and al_truthy(xa_proper_list_p(head(xs))))
            else None
        )
        return xa_tr_bimpl_cons(tail(xs), (cons(e, acc) if (xa_list_len(e) >= 2) else acc))

# Validates the optional constraint slot of a seeded `__xa_impl_meta` record, mirroring
# `xal-xif-impl-constraints-p` in `tools/xa_xao_linker.aln` so both ends accept the same records.
def xa_tr_valid_impl_cons_p(cs):
    if (cs is None):
        return True
    elif (pairp(cs) is None):
        return None
    elif (pairp(head(cs)) and
        al_truthy(xa_proper_list_p(head(cs))) and
        (xa_list_len(head(cs)) >= 2) and
        al_truthy(xa_tr_valid_supers_p(head(cs)))):
        return xa_tr_valid_impl_cons_p(tail(cs))
    else:
        return None

