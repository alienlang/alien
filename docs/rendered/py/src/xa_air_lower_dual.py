# [Alien pure view (python) | 83 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True when dual entries may be built: not for an `.xao` unit (other units call its names directly), the sandbox (its
# step budget counts calls), `--profile` (counters are kept per name) or `--check-contracts`.
def xa_air_l_dual_on_p(cmod):
    op = xa_cmod_xcmobjpfx(cmod)
    return (
        (al_bool((op is None)) or al_equal(al_len(op), 0)) and
        (
            al_bool((xa_cmod_xcmprof(cmod) is None)) and
            (
                al_bool((not al_truthy(xa_cmod_sandbox_p(cmod)))) and
                al_bool((not al_truthy(xa_cmod_contracts_p(cmod))))
            )
        )
    )

# Name of the raw worker of dual-entry function `nm`.
def xa_air_l_dual_wname(nm):
    return ("__air_lam_" + (nm + "_f64"))

# Worker the signature `sig` of a dual-entry function sends direct calls to (slots 6..7 `'dual W`), else nil.
def xa_air_l_dual_target(sig):
    if al_eq(xa_air_l_nth_or_nil(sig, 6), sym("dual")):
        return xa_air_l_nth_or_nil(sig, 7)
    else:
        return None

# Lambda-lifting root of definition `fname`: a dual-entry worker lifts its lambdas as its wrapper's own, so they get
# the wrapper's labels and backtrace name.
def xa_air_l_dual_root(fname, fn_sigs):
    o = (xa_air_lam_owner(fname) if stringp(fname) else None)
    if (stringp(o) and al_equal(xa_air_l_dual_target(xa_sb_get_val(o, fn_sigs)), fname)):
        return o
    else:
        return fname

# True when definition `d` is a dual-entry candidate: visible outside its module, neither the entry, a main
# definition nor a runtime hook, with an `f64` parameter guard or a single `f64` return guard, string parameter names,
# a worker name free both as a definition and as a parameter (the wrapper's call of the worker would reach the
# parameter), no local binding of an f64 builtin name (xa-air-l-dual-shadow-p), and not an -O2 inlinable struct field
# accessor (7c inlines those instead).
def xa_air_l_dual_cand_p(d, locals, exports, fn_sigs, cmod, tfn):
    nm = nth(0, d)
    rg = nth(7, d)
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool((not al_truthy(xa_sb_has_p(xa_air_l_dual_wname(nm), fn_sigs)))) and
                                    (
                                        al_bool((not al_truthy(xa_sb_has_p(
                                            xa_air_l_dual_wname(nm),
                                            xa_air_l_dual_bind_names(nth(9, d), xa_air_l_dual_bind_names(nth(1, d), {}))
                                        )))) and
                                        (
                                            al_bool((not al_truthy(xa_air_l_dual_shadow_p(d)))) and
                                            al_bool((not (al_truthy(xa_cmod_o2_p(cmod)) and
                                                (not (xa_cmod_typtbl(cmod) is None)) and
                                                (not (xa_air_l_sacc_entry(d, fn_sigs, cmod) is None)))))
                                        )
                                    )
                                )
                                if al_truthy(xa_air_l_dual_names_p(nth(9, d), xa_list_len(nth(1, d))))
                                else None
                            )
                            if al_truthy(al_or(
                                xa_air_l_dual_f64_p(nth(6, d)),
                                lambda: (
                                    al_equal(nth(2, d), 1) and
                                    (pairp(rg) and (al_bool((tail(rg) is None)) and al_equal(head(rg), "f64")))
                                )
                            ))
                            else None
                        )
                        if (not al_truthy(xa_air_l_cw_hook_name_p(nm)))
                        else None
                    )
                    if al_truthy((True if (not al_truthy(xa_sb_get_val(nm, locals))) else xa_sb_has_p(nm, exports)))
                    else None
                )
                if (not al_equal(nm, tfn))
                else None
            )
            if (nth(5, d) is None)
            else None
        )
        if stringp(nm)
        else None
    )

# True when `d` binds the name of an f64 builtin the unboxed convention reads as an unboxed use
# (xa-air-l-rcc-f64-op-class) as a parameter, a `let`/`let*`/`bind`/`mv-let`/`lambda` binder or a `match` pattern
# variable: a call of that local would get a raw parameter re-boxed, a new object in place of the caller's.
def xa_air_l_dual_shadow_p(d):
    return al_or(
        xa_air_l_dual_binders_op_p(nth(9, d)),
        lambda: al_or(
            xa_air_l_dual_binders_op_p(nth(1, d)),
            lambda: xa_air_l_dual_shadow_scan((nth(4, d) if pairp(nth(4, d)) else None))
        )
    )

# True when a symbol or string anywhere in the worklist `stk` (a `match` pattern, deep) names an f64 builtin.
def xa_air_l_dual_op_names_p(stk):
    if (stk is None):
        return None
    elif pairp(head(stk)):
        return xa_air_l_dual_op_names_p(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    elif al_truthy(xa_air_l_dual_op_name_p(head(stk))):
        return True
    else:
        return xa_air_l_dual_op_names_p(tail(stk))

# True when binder `b` (a string or symbol) names an f64 builtin the unboxed convention reads as an unboxed use.
def xa_air_l_dual_op_name_p(b):
    h = (xa_bi_name(b) if stringp(b) else (xa_bi_name(symbol_to_string(b)) if (symbolp(b) and (not (b is None))) else None))
    return (
        stringp(h) and
        (
            al_bool((xa_air_l_rcc_f64_op_class(h, None) > 0)) or
            (
                al_equal(h, "f64-vec-set") or
                (al_equal(h, "f32-vec-set") or (al_equal(h, "ffi-write-f64") or al_equal(h, "ffi-write-f32")))
            )
        )
    )

# True when a form of the worklist `stk` binds an f64 builtin name (xa-air-l-dual-shadow-p).
def xa_air_l_dual_shadow_scan(stk):
    if (stk is None):
        return None
    elif (not pairp(head(stk))):
        return xa_air_l_dual_shadow_scan(tail(stk))
    else:
        e = head(stk)
        h = (symbol_to_string(head(e)) if (symbolp(head(e)) and (not (head(e) is None))) else "")
        if ((al_equal(h, "let") or
                al_equal(h, "let*") or
                al_equal(h, "bind") or
                al_equal(h, "mv-let") or
                al_equal(h, "lambda")) and
            pairp(tail(e)) and
            al_truthy(xa_air_l_dual_binders_op_p(nth(1, e)))):
            return True
        elif (al_equal(h, "match") and
            al_truthy(xa_air_l_dual_patterns_op_p((tail(tail(e)) if pairp(tail(e)) else None)))):
            return True
        else:
            return xa_air_l_dual_shadow_scan(xa_air_l_dual_push_all(e, tail(stk)))

# True when a binder list `bs` (names, `(name init)` or `((name type) init)` forms) names an f64 builtin.
def xa_air_l_dual_binders_op_p(bs):
    if (not pairp(bs)):
        return xa_air_l_dual_op_name_p(bs)
    elif al_truthy(xa_air_l_dual_op_name_p((head(bs) if (not pairp(head(bs))) else (head(head(head(bs))) if pairp(head(head(bs))) else head(head(bs)))))):
        return True
    else:
        return xa_air_l_dual_binders_op_p(tail(bs))

# True when the pattern of a `match` clause of `cls` holds an f64 builtin name (a pattern variable).
def xa_air_l_dual_patterns_op_p(cls):
    if (not pairp(cls)):
        return None
    elif (pairp(head(cls)) and al_truthy(xa_air_l_dual_op_names_p([head(head(cls))]))):
        return True
    else:
        return xa_air_l_dual_patterns_op_p(tail(cls))

# Worklist `stk` plus the elements of the (possibly improper) list `xs`.
def xa_air_l_dual_push_all(xs, stk):
    if pairp(xs):
        return xa_air_l_dual_push_all(tail(xs), cons(head(xs), stk))
    else:
        return stk

# True when a guard list holds an `f64` scalar guard.
def xa_air_l_dual_f64_p(gs):
    if (not pairp(gs)):
        return None
    elif al_equal(head(gs), "f64"):
        return True
    else:
        return xa_air_l_dual_f64_p(tail(gs))

# True when `names` is a list of exactly `n` strings.
def xa_air_l_dual_names_p(names, n):
    if (names is None):
        return al_bool(al_num_eq(n, 0))
    elif ((not pairp(names)) or (not stringp(head(names)))):
        return None
    else:
        return xa_air_l_dual_names_p(tail(names), al_wrap((n - 1)))

# Dual-entry candidates of `defs` (none in `cands`, the closed-world candidates), each mapped to its guard kinds as
# xa-air-l-cw-cands maps a candidate.
def xa_air_l_dual_cands(defs, locals, exports, fn_sigs, cmod, tfn, cands, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        return xa_air_l_dual_cands(tail(defs), locals, exports, fn_sigs, cmod, tfn, cands, (
            xa_sb_put(nth(0, d), xa_air_l_cw_guards(d), acc)
            if (stringp(nth(0, d)) and
                (not al_truthy(xa_sb_has_p(nth(0, d), cands))) and
                (not al_truthy(xa_sb_has_p(nth(0, d), acc))) and
                al_truthy(xa_air_l_dual_cand_p(d, locals, exports, fn_sigs, cmod, tfn)))
            else acc
        ))

# Map `m` with the entries of `src` named by `ks` added.
def xa_air_l_dual_merge(ks, src, m):
    if (ks is None):
        return m
    else:
        return xa_air_l_dual_merge(tail(ks), src, xa_sb_put(head(ks), xa_sb_get_val(head(ks), src), m))

# Set `acc` plus each key of `ks` that set `b` holds (`in-p` true) or lacks (`in-p` nil).
def xa_air_l_dual_filter(ks, b, in_p, acc):
    if (ks is None):
        return acc
    else:
        return xa_air_l_dual_filter(tail(ks), b, in_p, (
            xa_sb_put(head(ks), True, acc)
            if al_eq(al_bool((not al_truthy(xa_sb_has_p(head(ks), b)))), al_bool((not al_truthy(in_p))))
            else acc
        ))

# Closed-world context `ctx` with escaped set (slot 3) `esc`, boxed-return set (slot 13) `noraw` and set (slot 14)
# `skip` of the functions only ever entered from outside (xa-air-l-rcc-tail-map).
def xa_air_l_dual_ctx(ctx, esc, noraw, skip):
    return [
        ctx[0],
        ctx[1],
        ctx[2],
        esc,
        ctx[4],
        ctx[5],
        ctx[6],
        ctx[7],
        ctx[8],
        ctx[9],
        ctx[10],
        ctx[11],
        ctx[12],
        noraw,
        skip
    ]

# True when context `ctx` keeps dual-entry candidate `nm` boxed-return (used as a value, or not always fresh).
def xa_air_l_dual_noraw_p(nm, ctx):
    return (xa_sb_has_p(nm, ctx[13]) if (al_len(ctx) > 13) else None)

# The set of functions only ever entered from outside that context `ctx` carries (slot 14), else nil.
def xa_air_l_dual_skip(ctx):
    if (al_len(ctx) > 14):
        return ctx[14]
    else:
        return None

# Representations and rewritten definitions for the closed-world scan result `sr` (`(ctx . body-kinds)`) with the
# dual-entry candidates of `dset` that have a direct call live (one only ever entered from outside gains nothing and,
# when fresh, constrains no raw return, xa-air-l-rcc-tail-map), each one given a raw position split into its wrapper
# and worker. A possibly shared definition that a candidate reaches through tail calls (`tr`) keeps a boxed return, as
# the boxed candidate's tail call forces without dual entries. `sqs` are the definitions' setq sets
# (xa-cwh-apply-defs). Returns `(fn-sigs defs)`.
def xa_air_l_dual_finish(defs, sqs, sr, dset, fn_sigs, cmod, tfn):
    ctx = head(sr)
    esc = ctx[3]
    rel = xa_air_l_dual_relevant(defs, map_keys(dset))
    sh = xa_air_l_dual_shared_set(rel)
    tr = xa_air_l_dual_tail_reach(map_keys(dset), xa_air_l_dual_tail_callees(rel, fn_sigs, {}), {})
    eu = xa_air_l_dual_filter(map_keys(dset), esc, None, esc)
    live = xa_air_l_dual_filter(map_keys(dset), ctx[12], True, {})
    outer = xa_air_l_dual_filter(map_keys(xa_air_l_dual_filter(map_keys(dset), ctx[12], None, {})), esc, None, {})
    fs = xa_air_l_rcc_apply(
        defs,
        xa_air_l_dual_ctx(ctx, xa_air_l_dual_filter(map_keys(eu), live, None, {}), xa_air_l_dual_filter(map_keys(tr), sh, True, xa_air_l_dual_filter(map_keys(live), sh, True, xa_air_l_dual_filter(map_keys(esc), live, True, {}))), xa_air_l_dual_filter(map_keys(outer), sh, None, {})),
        xa_air_l_rcc_fp_cap(cmod),
        fn_sigs
    )
    duals = xa_air_l_dual_chosen(map_keys(live), fs, {})
    wctx = xa_air_l_dual_ctx(ctx, xa_air_l_dual_filter(map_keys(eu), duals, None, {}), {}, {})
    rdefs = xa_cwh_apply_defs(
        xa_air_l_cw_rewrite_defs(defs, wctx, tail(sr), cmod, tfn, None),
        sqs,
        ctx[10],
        None
    )
    if al_num_eq(al_len(duals), 0):
        return [fs, rdefs]
    else:
        return [xa_air_l_dual_sigs(map_keys(duals), fs), xa_air_l_dual_split(defs, rdefs, duals, cmod, None)]

# Map of each string definition name of `defs` to the set of definitions its body tail-calls (xa-air-l-rcc-tails).
def xa_air_l_dual_tail_callees(defs, fn_sigs, acc):
    if (defs is None):
        return acc
    else:
        nm = nth(0, head(defs))
        return xa_air_l_dual_tail_callees(tail(defs), fn_sigs, (
            xa_sb_put(
                nm,
                xa_air_l_rcc_tails(xa_air_l_rcc_push_last(nth(4, head(defs)), None), fn_sigs, {}),
                acc
            )
            if stringp(nm)
            else acc
        ))

# Set `seen` plus the names of worklist `ks` and, transitively, the definitions they tail-call (`tm`,
# xa-air-l-dual-tail-callees).
def xa_air_l_dual_tail_reach(ks, tm, seen):
    if (ks is None):
        return seen
    elif al_truthy(xa_sb_has_p(head(ks), seen)):
        return xa_air_l_dual_tail_reach(tail(ks), tm, seen)
    else:
        cs = xa_sb_get_val(head(ks), tm)
        return xa_air_l_dual_tail_reach((tail(ks) if (cs is None) else xa_append_fast(map_keys(cs), tail(ks))), tm, xa_sb_put(head(ks), True, seen))

# The names among `ks` that the representation table `fs` gives a raw parameter or return, as a set.
def xa_air_l_dual_chosen(ks, fs, acc):
    if (ks is None):
        return acc
    else:
        return xa_air_l_dual_chosen(tail(ks), fs, (acc if (xa_air_l_rcc_of(head(ks), fs) is None) else xa_sb_put(head(ks), True, acc)))

# Signatures with each dual-entry function `nm` of `ks` boxed again, its slots 6..7 (`'dual W`) sending direct calls
# to the worker `W`, which carries `nm`'s representation.
def xa_air_l_dual_sigs(ks, fs):
    if (ks is None):
        return fs
    else:
        nm = head(ks)
        sig = xa_sb_get_val(nm, fs)
        w = xa_air_l_dual_wname(nm)
        return xa_air_l_dual_sigs(tail(ks), xa_sb_put(
            nm,
            [nth(0, sig), nth(1, sig), nth(2, sig), nth(3, sig), nth(4, sig), None, sym("dual"), w],
            xa_sb_put(w, sig, fs)
        ))

# Definitions `rdefs` (rewritten from `defs`, in order) with each dual-entry function replaced by its wrapper and then
# its worker, so the worker's code directly follows the wrapper's; the worker passes the shared W13-C guard-elision hook.
def xa_air_l_dual_split(defs, rdefs, duals, cmod, acc):
    if (defs is None):
        return reverse(acc)
    else:
        d = head(defs)
        nd = head(rdefs)
        return xa_air_l_dual_split(tail(defs), tail(rdefs), duals, cmod, (
            cons(
                xa_air_l_worker_drop_guards(cons(xa_air_l_dual_wname(nth(0, d)), tail(nd))),
                cons(xa_air_l_dual_wrapper(d, cmod), acc)
            )
            if (stringp(nth(0, d)) and al_truthy(xa_sb_has_p(nth(0, d), duals)))
            else cons(nd, acc)
        ))

# Boxed wrapper of dual-entry definition `d`: its parameters and scalar guards, its struct guards (field 12) around one
# call of the worker, and no return guard (the worker's result is checked or proven; a raw one is boxed here).
def xa_air_l_dual_wrapper(d, cmod):
    call = [cons(string_to_symbol(xa_air_l_dual_wname(nth(0, d))), xa_air_l_dual_syms(nth(9, d), None))]
    sgi = (nth(12, d) if (xa_list_len(d) > 12) else None)
    body = (
        call
        if (sgi is None)
        else xa_air_l_cw_rewrap_body([call, nth(1, sgi), nth(2, sgi), nth(3, sgi), nth(4, sgi)], None, cmod)
    )
    return xa_dws_def_keep(
        d,
        [
            nth(0, d),
            nth(1, d),
            nth(2, d),
            nth(3, d),
            body,
            None,
            nth(6, d),
            None,
            nth(8, d),
            nth(9, d),
            None,
            None
        ]
    )

# Symbols of parameter names, in order.
def xa_air_l_dual_syms(names, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_air_l_dual_syms(tail(names), cons(string_to_symbol(head(names)), acc))

# Set of the definitions of `defs` whose result may be an existing object (class not empty): the least fixpoint of the
# classes, so a cycle of definitions with fresh leaves stays fresh. When the fuel runs out every definition counts.
def xa_air_l_dual_shared_set(defs):
    dn = xa_air_l_dual_def_set(defs, {})
    lk = xa_air_l_dual_leak_map(defs, dn, {})
    cls = xa_air_l_dual_class_fix(defs, dn, lk, {}, al_wrap((al_wrap((2 * xa_list_len(defs))) + 4)))
    return xa_air_l_dual_filter(map_keys(cls), cls, True, {})

# The definitions of `defs` whose classes those of the definitions named `ks` can depend on: those and, transitively,
# every definition whose name occurs in their bodies.
def xa_air_l_dual_relevant(defs, ks):
    dm = xa_air_l_dual_body_map(defs, {})
    return xa_air_l_dual_keep_defs(defs, xa_air_l_dual_reach(ks, dm, {}), None)

# Map of each string definition name of `defs` to the list of its bodies (a name may be defined twice).
def xa_air_l_dual_body_map(defs, acc):
    if (defs is None):
        return acc
    elif stringp(nth(0, head(defs))):
        return xa_air_l_dual_body_map(tail(defs), xa_sb_put(nth(0, head(defs)), cons(nth(4, head(defs)), xa_sb_get_val(nth(0, head(defs)), acc)), acc))
    else:
        return xa_air_l_dual_body_map(tail(defs), acc)

# Set `seen` plus the names of worklist `ks` and, transitively, every definition name of `dm` in their bodies.
def xa_air_l_dual_reach(ks, dm, seen):
    if (ks is None):
        return seen
    elif (al_truthy(xa_sb_has_p(head(ks), seen)) or (not al_truthy(xa_sb_has_p(head(ks), dm)))):
        return xa_air_l_dual_reach(tail(ks), dm, seen)
    else:
        return xa_air_l_dual_reach(xa_air_l_dual_names_in(xa_sb_get_val(head(ks), dm), dm, seen, tail(ks)), dm, xa_sb_put(head(ks), True, seen))

# Worklist `ks` plus each definition name of `dm` not yet `seen` that occurs anywhere in the forms of worklist `stk`.
def xa_air_l_dual_names_in(stk, dm, seen, ks):
    if (stk is None):
        return ks
    elif pairp(head(stk)):
        return xa_air_l_dual_names_in(xa_air_l_dual_push_all(head(stk), tail(stk)), dm, seen, ks)
    elif (symbolp(head(stk)) and (not (head(stk) is None))):
        n = symbol_to_string(head(stk))
        return xa_air_l_dual_names_in(tail(stk), dm, seen, (
            cons(n, ks)
            if (al_truthy(xa_sb_has_p(n, dm)) and (not al_truthy(xa_sb_has_p(n, seen))))
            else ks
        ))
    else:
        return xa_air_l_dual_names_in(tail(stk), dm, seen, ks)

# The definitions of `defs` named in set `keep`, in order.
def xa_air_l_dual_keep_defs(defs, keep, acc):
    if (defs is None):
        return reverse(acc)
    elif (stringp(nth(0, head(defs))) and al_truthy(xa_sb_has_p(nth(0, head(defs)), keep))):
        return xa_air_l_dual_keep_defs(tail(defs), keep, cons(head(defs), acc))
    else:
        return xa_air_l_dual_keep_defs(tail(defs), keep, acc)

# Set of the string names of `defs`.
def xa_air_l_dual_def_set(defs, acc):
    if (defs is None):
        return acc
    elif stringp(nth(0, head(defs))):
        return xa_air_l_dual_def_set(tail(defs), xa_sb_put(nth(0, head(defs)), True, acc))
    else:
        return xa_air_l_dual_def_set(tail(defs), acc)

# Iterate xa-air-l-dual-class-round over `defs` (names `dn`, leaky parameters `lk`) until no class `cls` (name ->
# non-empty index list or `'all`) grows.
def xa_air_l_dual_class_fix(defs, dn, lk, cls, fuel):
    r = xa_air_l_dual_class_round(defs, dn, lk, cls, None)
    if (tail(r) is None):
        return head(r)
    elif (fuel <= 0):
        return xa_air_l_dual_all_map(map_keys(dn), {})
    else:
        return xa_air_l_dual_class_fix(defs, dn, lk, head(r), al_wrap((fuel - 1)))

# Map of every name of `ks` to `'all`.
def xa_air_l_dual_all_map(ks, acc):
    if (ks is None):
        return acc
    else:
        return xa_air_l_dual_all_map(tail(ks), xa_sb_put(head(ks), sym("all"), acc))

# One round: reclass each definition of `defs` from the classes `cls` (`'all` for one that binds an f64 builtin name,
# which the use counts of xa-air-l-dual-clear-p would misread). Returns `(cls . changed)`.
def xa_air_l_dual_class_round(defs, dn, lk, cls, changed):
    if (defs is None):
        return cons(cls, changed)
    else:
        d = head(defs)
        nm = nth(0, d)
        old = (xa_sb_get_val(nm, cls) if stringp(nm) else None)
        new = (old if ((not stringp(nm)) or al_eq(old, sym("all"))) else (sym("all") if ((not al_equal(nth(3, d), 0)) or al_truthy(xa_air_l_dual_shadow_p(d))) else xa_air_l_dual_unleaked(xa_air_l_dual_class_p(xa_air_l_dual_tail_items(d), dn, cls, old), xa_sb_get_val(nm, lk))))
        grew = al_bool((not al_equal(new, old)))
        return xa_air_l_dual_class_round(tail(defs), dn, lk, (xa_sb_put(nm, new, cls) if al_truthy(grew) else cls), (changed if al_truthy(changed) else grew))

# Class `c`, or `'all` when it may hand back a parameter of `leaky` (indices, xa-air-l-dual-leak-map).
def xa_air_l_dual_unleaked(c, leaky):
    if (pairp(c) and al_truthy(xa_air_l_dual_any_ix_p(c, leaky))):
        return sym("all")
    else:
        return c

# True when an index of list `xs` is in list `ys`.
def xa_air_l_dual_any_ix_p(xs, ys):
    if (xs is None):
        return None
    elif al_truthy(xa_air_l_dual_has_ix_p(head(xs), ys)):
        return True
    else:
        return xa_air_l_dual_any_ix_p(tail(xs), ys)

# Map of each string definition name of `defs` to the indices of the parameters its body may keep or pass on (a use
# that is neither a tail result, an unboxed f64 operand nor an argument of a tail call of a definition of `dn`).
def xa_air_l_dual_leak_map(defs, dn, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        nm = nth(0, d)
        return xa_air_l_dual_leak_map(tail(defs), dn, (
            xa_sb_put(
                nm,
                xa_air_l_dual_leaky(nth(9, d), (nth(4, d) if pairp(nth(4, d)) else None), dn, 0, xa_sb_get_val(nm, acc)),
                acc
            )
            if stringp(nm)
            else acc
        ))

# Indices from `i` of the names of `names` with another use in the forms `body` (xa-air-l-dual-leak-map), onto `acc`.
def xa_air_l_dual_leaky(names, body, dn, i, acc):
    if (not pairp(names)):
        return acc
    else:
        return xa_air_l_dual_leaky(tail(names), body, dn, al_wrap((i + 1)), (
            cons(i, acc)
            if (stringp(head(names)) and
                (not al_num_eq(xa_air_l_dual_occ(body, head(names), 0), al_wrap((xa_air_l_dual_safe(body, head(names), dn, 0) + al_wrap((xa_air_l_dual_tailc(xa_air_l_dual_push_last(body, None), head(names), 0) + xa_air_l_dual_tailargs(xa_air_l_dual_push_last(body, None), head(names), dn, 0))))))))
            else acc
        ))

# Arguments that are the symbol named `n` of the calls of definitions of `dn` in the tail positions of worklist `stk`
# that end the function (not a `cond` test or an `and`/`or` operand before the last), onto `acc`: such a call hands
# the argument back only as its callee's class says.
def xa_air_l_dual_tailargs(stk, n, dn, acc):
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        h = (
            symbol_to_string(head(e))
            if (pairp(e) and symbolp(head(e)) and (not (head(e) is None)))
            else ""
        )
        args = (tail(e) if pairp(e) else None)
        if (not pairp(e)):
            return xa_air_l_dual_tailargs(rem, n, dn, acc)
        elif al_equal(h, "if"):
            return xa_air_l_dual_tailargs(xa_air_l_dual_push_all((tail(args) if pairp(args) else None), rem), n, dn, acc)
        elif al_equal(h, "cond"):
            return xa_air_l_dual_tailargs(xa_air_l_dual_body_lasts(args, rem), n, dn, acc)
        elif al_equal(h, "case"):
            return xa_air_l_dual_tailargs(xa_air_l_dual_body_lasts((tail(args) if pairp(args) else None), rem), n, dn, acc)
        elif (al_equal(h, "progn") or al_equal(h, "and") or al_equal(h, "or")):
            return xa_air_l_dual_tailargs(xa_air_l_dual_push_last(args, rem), n, dn, acc)
        elif (al_equal(h, "when") or al_equal(h, "unless") or al_equal(h, "let") or al_equal(h, "let*")):
            return xa_air_l_dual_tailargs(xa_air_l_dual_push_last((tail(args) if pairp(args) else None), rem), n, dn, acc)
        elif (al_equal(h, "mv-let") or al_equal(h, "bind")):
            return xa_air_l_dual_tailargs(xa_air_l_dual_push_last((tail(tail(args)) if (pairp(args) and pairp(tail(args))) else None), rem), n, dn, acc)
        elif al_truthy(xa_sb_has_p(h, dn)):
            return xa_air_l_dual_tailargs(rem, n, dn, xa_air_l_dual_occ_args(args, n, acc))
        else:
            return xa_air_l_dual_tailargs(rem, n, dn, acc)

# Worklist `stk` plus the last form of each clause of `cls` that has a body (a test-only `cond` clause has none).
def xa_air_l_dual_body_lasts(cls, stk):
    if (not pairp(cls)):
        return stk
    elif (pairp(head(cls)) and pairp(tail(head(cls)))):
        return xa_air_l_dual_body_lasts(tail(cls), cons(head(reverse(head(cls))), stk))
    else:
        return xa_air_l_dual_body_lasts(tail(cls), stk)

# Worklist `((form . bound))` of definition `d`: its last body form, with each parameter bound to `(index . guard)`.
def xa_air_l_dual_tail_items(d):
    if pairp(nth(4, d)):
        return [
            cons(
                head(reverse(nth(4, d))),
                xa_air_l_dual_param_guards(nth(9, d), nth(6, d), 0, xa_air_l_dual_bind_names(nth(1, d), {}))
            )
        ]
    else:
        return None

# Map `acc` plus each parameter name of `names` (from index `i`) bound to `(i . guard)` (guard `t` when it has none).
def xa_air_l_dual_param_guards(names, gs, i, acc):
    if (not pairp(names)):
        return acc
    else:
        return xa_air_l_dual_param_guards(tail(names), (tail(gs) if pairp(gs) else None), al_wrap((i + 1)), (
            xa_sb_put(head(names), cons(i, (head(gs) if (pairp(gs) and stringp(head(gs))) else True)), acc)
            if stringp(head(names))
            else acc
        ))

# Map `acc` plus the binder names of `xs` (strings, symbols, `(name init)` or `((name type) init)` forms) bound to `t`.
def xa_air_l_dual_bind_names(xs, acc):
    if (not pairp(xs)):
        return acc
    else:
        return xa_air_l_dual_bind_names(tail(xs), xa_air_l_dual_bind_one(head(xs), acc))

# Map `acc` plus the name binder `b` introduces.
def xa_air_l_dual_bind_one(b, acc):
    if stringp(b):
        return xa_sb_put(b, True, acc)
    elif (symbolp(b) and (not (b is None))):
        return xa_sb_put(symbol_to_string(b), True, acc)
    elif pairp(b):
        return xa_air_l_dual_bind_one(head(b), acc)
    else:
        return acc

# Class of the values the worklist `stk` of `(form . bound)` items may return, joined onto `acc` (an index list, or
# `'all`), given the definition names `dn` and the classes `cls`; `bound` maps the names in scope (a parameter to
# `(index . guard)`, a clear `let` local to `('let init . bound)` (xa-air-l-dual-let-binds), any other binder to `t`),
# which also shadow call heads.
def xa_air_l_dual_class_p(stk, dn, cls, acc):
    if ((stk is None) or al_eq(acc, sym("all"))):
        return acc
    else:
        e = head(head(stk))
        bd = tail(head(stk))
        hd = (
            symbol_to_string(head(e))
            if (pairp(e) and symbolp(head(e)) and (not (head(e) is None)))
            else None
        )
        bn = (None if (hd is None) else xa_bi_name(hd))
        if (numberp(e) or f64p(e)):
            return sym("all")
        elif symbolp(e):
            v = (None if (e is None) else xa_sb_get_val(symbol_to_string(e), bd))
            if (pairp(v) and numberp(head(v))):
                return xa_air_l_dual_class_p(tail(stk), dn, cls, xa_air_l_dual_add_ix(head(v), acc))
            elif (pairp(v) and al_eq(head(v), sym("let"))):
                return xa_air_l_dual_class_p(cons(tail(v), tail(stk)), dn, cls, acc)
            else:
                return sym("all")
        elif ((hd is None) or al_truthy(xa_sb_has_p(hd, bd))):
            return sym("all")
        elif al_truthy(xa_sb_has_p(hd, dn)):
            c = xa_sb_get_val(hd, cls)
            if al_eq(c, sym("all")):
                return sym("all")
            else:
                return xa_air_l_dual_class_p(xa_air_l_dual_arg_items(c, tail(e), bd, tail(stk)), dn, cls, acc)
        elif al_truthy(xa_air_l_dual_fresh_op_p(bn)):
            return xa_air_l_dual_class_p(tail(stk), dn, cls, acc)
        elif al_equal(bn, "f64"):
            return xa_air_l_dual_class_p((
                tail(stk)
                if al_truthy(xa_air_l_dual_int_p(xa_air_l_nth_or_nil(e, 1), bd, dn))
                else cons(cons(xa_air_l_nth_or_nil(e, 1), bd), tail(stk))
            ), dn, cls, acc)
        else:
            ks = xa_air_l_dual_tails(e, bn, bd, dn)
            if al_eq(ks, sym("bad")):
                return sym("all")
            else:
                return xa_air_l_dual_class_p(xa_append_fast(ks, tail(stk)), dn, cls, acc)

# Index list `acc` with `i` added.
def xa_air_l_dual_add_ix(i, acc):
    if al_truthy(xa_air_l_dual_has_ix_p(i, acc)):
        return acc
    else:
        return cons(i, acc)

# True when index `i` is in list `xs`.
def xa_air_l_dual_has_ix_p(i, xs):
    if (xs is None):
        return None
    elif al_num_eq(head(xs), i):
        return True
    else:
        return xa_air_l_dual_has_ix_p(i, tail(xs))

# Worklist `stk` plus an item for each argument of `args` at an index of `ix` (a callee may hand those back).
def xa_air_l_dual_arg_items(ix, args, bd, stk):
    if (ix is None):
        return stk
    else:
        return xa_air_l_dual_arg_items(tail(ix), args, bd, cons(cons(xa_air_l_nth_or_nil(args, head(ix)), bd), stk))

# True for a builtin whose every result is a newly boxed float, or that never returns (`error`).
def xa_air_l_dual_fresh_op_p(bn):
    return (
        stringp(bn) and
        (
            al_equal(bn, "f64+") or
            (
                al_equal(bn, "f64-") or
                (
                    al_equal(bn, "f64*") or
                    (
                        al_equal(bn, "f64/") or
                        (
                            al_equal(bn, "f64sqrt") or
                            (
                                al_equal(bn, "f64-vec-ref") or
                                (
                                    al_equal(bn, "f32-vec-ref") or
                                    (
                                        al_equal(bn, "f64-vec-dot") or
                                        (
                                            al_equal(bn, "f32-vec-dot") or
                                            (
                                                al_equal(bn, "f32-vec-dot-at") or
                                                (
                                                    al_equal(bn, "f64-vec-sum") or
                                                    (
                                                        al_equal(bn, "f32-vec-sum") or
                                                        (
                                                            al_equal(bn, "__xa_raw_f64_ref") or
                                                            (
                                                                al_equal(bn, "bits->f64") or
                                                                (
                                                                    al_equal(bn, "bytes-f64-at") or
                                                                    (
                                                                        al_equal(bn, "ffi-read-f64") or
                                                                        (al_equal(bn, "ffi-read-f32") or (al_equal(bn, "ffi-f64-dot-ptr") or al_equal(bn, "error")))
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when `x` is never a float (so `(f64 x)` boxes a new one rather than returning `x`): an integer literal, a
# parameter guarded as an integer, or a fixnum builtin call (no local or user definition `dn` of that name).
def xa_air_l_dual_int_p(x, bd, dn):
    if numberp(x):
        return True
    elif symbolp(x):
        v = (None if (x is None) else xa_sb_get_val(symbol_to_string(x), bd))
        return (
            pairp(v) and
            (
                numberp(head(v)) and
                (al_equal(tail(v), "i64") or (al_equal(tail(v), "fix") or al_equal(tail(v), "int")))
            )
        )
    elif (pairp(x) and
        symbolp(head(x)) and
        (not (head(x) is None)) and
        (not al_truthy(xa_sb_has_p(symbol_to_string(head(x)), bd))) and
        (al_truthy(xa_bi_alias_p(symbol_to_string(head(x)))) or
            (not al_truthy(xa_sb_has_p(symbol_to_string(head(x)), dn))))):
        h = xa_bi_name(symbol_to_string(head(x)))
        return (
            al_equal(h, "fx+") or
            (
                al_equal(h, "fx-") or
                (al_equal(h, "fx*") or (al_equal(h, "fx/") or (al_equal(h, "fxmod") or al_equal(h, "len"))))
            )
        )
    else:
        return None

# Worklist items for the values form `e` (builtin head name `bn`, bound names `bd`, definition names `dn`) may return,
# or `'bad` for a form this walk does not follow.
def xa_air_l_dual_tails(e, bn, bd, dn):
    if al_equal(bn, "if"):
        if al_num_eq(xa_list_len(e), 4):
            return [cons(nth(2, e), bd), cons(nth(3, e), bd)]
        else:
            return sym("bad")
    elif al_equal(bn, "cond"):
        return xa_air_l_dual_clause_tails(tail(e), bd, True, None)
    elif al_equal(bn, "case"):
        return xa_air_l_dual_clause_tails((tail(tail(e)) if pairp(tail(e)) else None), bd, None, None)
    elif al_equal(bn, "progn"):
        return xa_air_l_dual_last(tail(e), bd)
    elif (al_equal(bn, "when") or al_equal(bn, "unless")):
        return xa_air_l_dual_last((tail(tail(e)) if pairp(tail(e)) else None), bd)
    elif (al_equal(bn, "let") or al_equal(bn, "let*")):
        body = (tail(tail(e)) if pairp(tail(e)) else None)
        return xa_air_l_dual_last(body, xa_air_l_dual_let_binds(nth(1, e), body, al_equal(bn, "let*"), bd, bd, dn))
    elif (al_equal(bn, "mv-let") or al_equal(bn, "bind")):
        return xa_air_l_dual_last((tail(tail(tail(e))) if (xa_list_len(e) >= 3) else None), xa_air_l_dual_bind_names(nth(1, e), bd))
    elif (al_equal(bn, "and") or al_equal(bn, "or")):
        return xa_air_l_dual_items(tail(e), bd, None)
    elif al_equal(bn, "->>"):
        if (not pairp(tail(e))):
            return sym("bad")
        elif (tail(tail(e)) is None):
            return [cons(nth(1, e), bd)]
        else:
            s = head(reverse(e))
            return [cons(([s] if symbolp(s) else s), bd)]
    else:
        return sym("bad")

# Items for the last forms of `cond` (`test-p`: a clause without a body yields its test) or `case` clauses `cls`.
def xa_air_l_dual_clause_tails(cls, bd, test_p, acc):
    if (cls is None):
        return acc
    elif ((not pairp(head(cls))) or ((not al_truthy(test_p)) and (not pairp(tail(head(cls)))))):
        return sym("bad")
    else:
        return xa_air_l_dual_clause_tails(tail(cls), bd, test_p, cons(cons(head(reverse(head(cls))), bd), acc))

# One item for the last form of body `forms`, or `'bad` when it is empty.
def xa_air_l_dual_last(forms, bd):
    if pairp(forms):
        return [cons(head(reverse(forms)), bd)]
    else:
        return sym("bad")

# Items for every form of `xs` (each operand of `and`/`or` may be its value).
def xa_air_l_dual_items(xs, bd, acc):
    if pairp(xs):
        return xa_air_l_dual_items(tail(xs), bd, cons(cons(head(xs), bd), acc))
    else:
        return acc

# Bound map for the body `body` of a `let` (or, with `star`, a `let*`) with binders `bs`, extending `bd` (`bd0` is the
# map outside the form): a binder clear in its scope (xa-air-l-dual-clear-p) maps to `('let init . bound)`, so a
# result through it is its initial form's, any other to `t`.
def xa_air_l_dual_let_binds(bs, body, star, bd0, bd, dn):
    if (not pairp(bs)):
        return bd
    else:
        b = head(bs)
        n = xa_air_l_dual_binder_name(b)
        v = (
            cons(sym("let"), cons(nth(1, b), (bd if al_truthy(star) else bd0)))
            if (stringp(n) and
                pairp(b) and
                pairp(tail(b)) and
                (tail(tail(b)) is None) and
                al_truthy(xa_air_l_dual_clear_p(n, xa_append_fast(tail(bs), body), body, dn)))
            else True
        )
        return xa_air_l_dual_let_binds(tail(bs), body, star, bd0, (xa_sb_put(n, v, bd) if stringp(n) else bd), dn)

# Name a binder (`name`, `(name init)` or `((name type) init)`) introduces, or nil.
def xa_air_l_dual_binder_name(b):
    if stringp(b):
        return b
    elif (symbolp(b) and (not (b is None))):
        return symbol_to_string(b)
    elif pairp(b):
        return xa_air_l_dual_binder_name(head(b))
    else:
        return None

# True when every occurrence of the variable named `n` in the forms `scope` (the later binders and the body) is a
# tail result of `body` or a direct operand of an unboxed f64 builtin, so its object can leave only as the result. Any
# other use, a rebinding included, counts against it.
def xa_air_l_dual_clear_p(n, scope, body, dn):
    return al_bool(al_num_eq(xa_air_l_dual_occ(scope, n, 0), al_wrap((xa_air_l_dual_safe(scope, n, dn, 0) + xa_air_l_dual_tailc(xa_air_l_dual_push_last(body, None), n, 0)))))

# Occurrences of the symbol named `n` anywhere in the forms of worklist `stk`, onto `acc`.
def xa_air_l_dual_occ(stk, n, acc):
    if (stk is None):
        return acc
    elif pairp(head(stk)):
        return xa_air_l_dual_occ(xa_air_l_dual_push_all(head(stk), tail(stk)), n, acc)
    elif al_truthy(xa_air_l_dual_sym_is_p(head(stk), n)):
        return xa_air_l_dual_occ(tail(stk), n, al_wrap((acc + 1)))
    else:
        return xa_air_l_dual_occ(tail(stk), n, acc)

# Occurrences of the symbol named `n` in the forms of worklist `stk` as a direct operand of an f64 builtin that the
# unboxed convention consumes unboxed (xa-air-l-rcc-f64-op-class) and that neither keeps nor returns it.
def xa_air_l_dual_safe(stk, n, dn, acc):
    if (stk is None):
        return acc
    elif (not pairp(head(stk))):
        return xa_air_l_dual_safe(tail(stk), n, dn, acc)
    else:
        e = head(stk)
        hd = (symbol_to_string(head(e)) if (symbolp(head(e)) and (not (head(e) is None))) else None)
        k = (
            xa_air_l_dual_occ_args(tail(e), n, 0)
            if (stringp(hd) and
                (not al_truthy(xa_sb_has_p(hd, dn))) and
                (xa_air_l_rcc_f64_op_class(xa_bi_name(hd), None) > 0))
            else 0
        )
        return xa_air_l_dual_safe(xa_air_l_dual_push_all(e, tail(stk)), n, dn, al_wrap((acc + k)))

# Elements of `xs` that are the symbol named `n`, onto `acc`.
def xa_air_l_dual_occ_args(xs, n, acc):
    if (not pairp(xs)):
        return acc
    else:
        return xa_air_l_dual_occ_args(tail(xs), n, (al_wrap((acc + 1)) if al_truthy(xa_air_l_dual_sym_is_p(head(xs), n)) else acc))

# True when `x` is the symbol named `n`.
def xa_air_l_dual_sym_is_p(x, n):
    return (symbolp(x) and (al_bool((not (x is None))) and al_equal(symbol_to_string(x), n)))

# Tail results of the forms of worklist `stk` that are the symbol named `n`, onto `acc` (the tail positions of
# xa-air-l-dual-tails).
def xa_air_l_dual_tailc(stk, n, acc):
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        h = (
            symbol_to_string(head(e))
            if (pairp(e) and symbolp(head(e)) and (not (head(e) is None)))
            else ""
        )
        args = (tail(e) if pairp(e) else None)
        if (not pairp(e)):
            return xa_air_l_dual_tailc(rem, n, (al_wrap((acc + 1)) if al_truthy(xa_air_l_dual_sym_is_p(e, n)) else acc))
        elif al_equal(h, "if"):
            return xa_air_l_dual_tailc(xa_air_l_dual_push_all((tail(args) if pairp(args) else None), rem), n, acc)
        elif al_equal(h, "cond"):
            return xa_air_l_dual_tailc(xa_air_l_dual_clause_lasts(args, rem), n, acc)
        elif al_equal(h, "case"):
            return xa_air_l_dual_tailc(xa_air_l_dual_clause_lasts((tail(args) if pairp(args) else None), rem), n, acc)
        elif al_equal(h, "progn"):
            return xa_air_l_dual_tailc(xa_air_l_dual_push_last(args, rem), n, acc)
        elif (al_equal(h, "when") or al_equal(h, "unless") or al_equal(h, "let") or al_equal(h, "let*")):
            return xa_air_l_dual_tailc(xa_air_l_dual_push_last((tail(args) if pairp(args) else None), rem), n, acc)
        elif (al_equal(h, "mv-let") or al_equal(h, "bind")):
            return xa_air_l_dual_tailc(xa_air_l_dual_push_last((tail(tail(args)) if (pairp(args) and pairp(tail(args))) else None), rem), n, acc)
        elif (al_equal(h, "and") or al_equal(h, "or")):
            return xa_air_l_dual_tailc(xa_air_l_dual_push_all(args, rem), n, acc)
        elif (al_equal(h, "->>") and pairp(args) and (tail(args) is None)):
            return xa_air_l_dual_tailc(cons(head(args), rem), n, acc)
        else:
            return xa_air_l_dual_tailc(rem, n, acc)

# Worklist `stk` plus the last form of each clause of `cls` (its test when it has no body).
def xa_air_l_dual_clause_lasts(cls, stk):
    if (not pairp(cls)):
        return stk
    elif pairp(head(cls)):
        return xa_air_l_dual_clause_lasts(tail(cls), cons(head(reverse(head(cls))), stk))
    else:
        return xa_air_l_dual_clause_lasts(tail(cls), stk)

# Worklist `stk` plus the last form of `forms`.
def xa_air_l_dual_push_last(forms, stk):
    if pairp(forms):
        return cons(head(reverse(forms)), stk)
    else:
        return stk

# GPR argument registers the direct conventions fill before TC `extra-args` (8 on AArch64, 6 on x86-64).
def xa_air_int_gpr_arg_count(target):
    if (vecp(target) and al_equal(xa_air_ra_tgt_name(target), "aarch64")):
        return 8
    else:
        return 6

# FP argument registers the direct conventions fill before TC `extra-args`: the first 8 FP registers of `target`, or
# all of them when it has fewer (6 on Win64).
def xa_air_int_fp_arg_count(target):
    n = xa_list_len(xa_air_ra_tgt_fp(target))
    if (n < 8):
        return n
    else:
        return 8

# Argument entries `(gpr I)`, `(fp REG)` or `(extra E RK)` of the ordered reps `reps`, onto `acc` (reversed).
def xa_air_int_arg_entries(reps, target, gidx, fidx, eidx, acc):
    if (reps is None):
        return acc
    else:
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(head(reps)))
        fp_p = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        if (al_truthy(fp_p) and (fidx < xa_air_int_fp_arg_count(target))):
            return xa_air_int_arg_entries(tail(reps), target, gidx, al_wrap((fidx + 1)), eidx, cons([sym("fp"), nth(fidx, xa_air_ra_tgt_fp(target))], acc))
        elif al_truthy(fp_p):
            return xa_air_int_arg_entries(tail(reps), target, gidx, al_wrap((fidx + 1)), al_wrap((eidx + (2 if al_eq(rk, sym("simd")) else 1))), cons([sym("extra"), eidx, rk], acc))
        elif (gidx < xa_air_int_gpr_arg_count(target)):
            return xa_air_int_arg_entries(tail(reps), target, al_wrap((gidx + 1)), fidx, eidx, cons([sym("gpr"), gidx], acc))
        else:
            return xa_air_int_arg_entries(tail(reps), target, al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), cons([sym("extra"), eidx, sym("gpr")], acc))

# Result entries `(gpr R)`, `(fp REG)` or `(mv-root K)` of the ordered result reps `reps`, onto `acc` (reversed).
def xa_air_int_ret_entries(reps, target, gidx, fidx, acc):
    if (reps is None):
        return acc
    else:
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(head(reps)))
        fp_p = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        trets = xa_air_ra_tgt_rets(target)
        if al_truthy(fp_p):
            return xa_air_int_ret_entries(tail(reps), target, gidx, al_wrap((fidx + 1)), cons(
                (
                    [sym("fp"), nth(fidx, xa_air_ra_tgt_fp(target))]
                    if (fidx < xa_air_int_fp_arg_count(target))
                    else [sym("fp-overflow"), fidx]
                ),
                acc
            ))
        elif (gidx < xa_list_len(trets)):
            return xa_air_int_ret_entries(tail(reps), target, al_wrap((gidx + 1)), fidx, cons([sym("gpr"), nth(gidx, trets)], acc))
        else:
            return xa_air_int_ret_entries(tail(reps), target, al_wrap((gidx + 1)), fidx, cons([sym("mv-root"), al_wrap((gidx - xa_list_len(trets)))], acc))

# Layout `(args-vec rets-vec (n-fp-reg m-tier2 n-fp-ret))` of a signature under convention `conv` (`legacy`,
# `raw-f64-v2`, `raw-mv`); the stub ignores `conv` and returns today's layout for every convention.
def xa_air_int_arg_layout(target, conv, preps, rreps):
    return [
        xa_air_list_to_vec(reverse(xa_air_int_arg_entries(preps, target, 0, 0, 0, None))),
        xa_air_list_to_vec(reverse(xa_air_int_ret_entries(rreps, target, 0, 0, None))),
        [8, 0, 8]
    ]

# Argument entry of position `pos` in layout `lay`.
def xa_air_int_arg_slot(lay, pos):
    return al_vec_ref(nth(0, lay), pos)

# Result entry of position `pos` in layout `lay`.
def xa_air_int_ret_slot(lay, pos):
    return al_vec_ref(nth(1, lay), pos)

# True when the `fidx`-th FP/SIMD-class argument travels in an FP register under layout `lay` (nil: today's rule).
def xa_air_int_fp_arg_reg_p(lay, fidx) -> bool:
    return al_bool((fidx < (8 if (lay is None) else nth(0, nth(2, lay)))))

# True when the `fidx`-th FP/SIMD-class result returns in an FP register under layout `lay` (nil: today's rule).
def xa_air_int_fp_ret_reg_p(lay, fidx) -> bool:
    return al_bool((fidx < (8 if (lay is None) else nth(2, nth(2, lay)))))

# Layout a call-side consumer derives from the call instruction `ins` alone (its reserved `(abi ...)` clause), or nil
# for today's convention. No instruction carries the clause until W13-B, so the stub always answers nil.
def xa_air_int_call_layout(ins, target):
    return None

# Declared types of the AIR parameters `params` (untyped ones as "val"), onto `acc` (reversed).
def xa_air_int_param_types(params, acc):
    if (params is None):
        return acc
    else:
        pty = xa_air_v_param_type(head(params))
        return xa_air_int_param_types(tail(params), cons(("val" if (pty is None) else pty), acc))

# Representations of the entry-block parameter vreg ids `params` in `vregs` (unknown ones as "val"), onto `acc`.
def xa_air_int_mfn_param_reps(vregs, params, acc):
    if (params is None):
        return acc
    else:
        rep = xa_air_ra_vid_rep(vregs, head(params))
        return xa_air_int_mfn_param_reps(vregs, tail(params), cons(("val" if (rep is None) else rep), acc))

# Layout of the own signature of `fn` (an AIR function: parameters and results; an RA `ra-mfn`: its entry-block
# parameters) under `target`, read by entry, return and RA-preference consumers; nil without a function or target.
# The stub derives today's legacy layout, so every consumer keeps its current registers.
def xa_air_int_fn_layout(fn, target):
    if (not vecp(target)):
        return None
    elif (pairp(fn) and al_eq(head(fn), sym("air-fn"))):
        return xa_air_int_arg_layout(target, sym("legacy"), reverse(xa_air_int_param_types(xa_air_fn_params(fn), None)), xa_air_fn_rets(fn))
    elif (vecp(fn) and (al_len(fn) > 3) and al_eq(fn[0], sym("ra-mfn"))):
        blks = fn[3]
        return xa_air_int_arg_layout(target, sym("legacy"), (reverse(xa_air_int_mfn_param_reps(fn[2], blks[0][3], None)) if (al_len(blks) > 0) else None), None)
    else:
        return None

# Layout a block terminator `tm` (op `tm-op`) passes its operands under: the function's own layout `fn-lay` for `ret`,
# the call layout for `tailcall` / `tailcall.u`, else nil (today's convention).
def xa_air_int_term_layout(tm, tm_op, fn_lay, target):
    if al_equal(tm_op, "ret"):
        return fn_lay
    elif (al_equal(tm_op, "tailcall") or al_equal(tm_op, "tailcall.u")):
        return xa_air_int_call_layout(tm, target)
    else:
        return None

# XAO object `obj` (XAO1 text or XAO7 bytes per `xao7-p`) of module `cmod` extended with one `(abi-desc ...)` record per
# finalized guard-eliding worker of the AIR-L module `lmod` (ordered params and rets with rep, class and location, and
# the dropped guards), called through xa-xao-abi-desc-emit. No worker exists yet, so `obj` is returned unchanged.
def xa_air_dual_abi_desc(cmod, lmod, xao7_p, obj):
    return obj

