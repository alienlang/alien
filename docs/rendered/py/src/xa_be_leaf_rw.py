# [Alien pure view (python) | 220 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Block record of the replay state: `(name params insts term attrs)` with insts a list.
def xa_be_leaf_rb_mk(name, params, insts, term, attrs):
    return [name, params, insts, term, attrs]

def xa_be_leaf_rb_name(b):
    return nth(0, b)

def xa_be_leaf_rb_params(b):
    return nth(1, b)

def xa_be_leaf_rb_insts(b):
    return nth(2, b)

def xa_be_leaf_rb_term(b):
    return nth(3, b)

def xa_be_leaf_rb_attrs(b):
    return nth(3, tail(b))

# Convert an instruction vector or list to a list.
def xa_be_leaf_rw_insts_list(insts, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_insts_list(insts, al_wrap((i + 1)), n, cons(xa_air_v_inst_at(insts, i), acc))

# Collect the blocks of AIR function blocks into `(order . blkmap)`.
def xa_be_leaf_rw_blks_of(blks, b, nb, order, m):
    if (b >= nb):
        return cons(reverse(order), m)
    else:
        blk = xa_air_v_blk_at(blks, b)
        nm = xa_air_blk_name(blk)
        is_ = xa_air_blk_insts(blk)
        return xa_be_leaf_rw_blks_of(blks, al_wrap((b + 1)), nb, cons(nm, order), map_put(m, nm, xa_be_leaf_rb_mk(nm, xa_air_blk_params(blk), xa_be_leaf_rw_insts_list(is_, 0, xa_air_v_ninsts(is_), None), xa_air_blk_term(blk), xa_air_blk_attrs(blk))))

# Filter module read-only LUT map `ro` to only labels referenced by `h.const (imm-data ...)` in `blks`.
def xa_be_leaf_rw_fn_ro_filter(blks, i, k, ro, acc):
    if (i >= xa_air_v_nblks(blks)):
        return acc
    else:
        is_ = xa_air_blk_insts(xa_air_v_blk_at(blks, i))
        if (k >= xa_air_v_ninsts(is_)):
            return xa_be_leaf_rw_fn_ro_filter(blks, al_wrap((i + 1)), 0, ro, acc)
        else:
            ins = xa_air_v_inst_at(is_, k)
            a0 = (xa_be_leaf_rw_arg(ins, 0) if al_equal(xa_be_leaf_rw_op(ins), "h.const") else None)
            nm = (str(nth(1, a0)) if (pairp(a0) and al_eq(head(a0), sym("imm-data"))) else None)
            return xa_be_leaf_rw_fn_ro_filter(blks, i, al_wrap((k + 1)), ro, (map_put(acc, nm, ro.get(nm)) if (al_truthy(nm) and (nm in ro)) else acc))

# Initial replay state `ref := fn-pre` for C parameters cps (FFI descriptors), C return type cret, and optional
# immutable module BigInt map `bigs` (`sym -> exact-int` outside 61-bit fixnum range). Maintains exact incremental
# indexes (`defm`, `uc`, `useb`, `pc`, `preds`) across all block mutations so def/use/pred lookups stay O(1).
def xa_be_leaf_rw_of_fn_ex(fn, cps, cret, bigs0):
    brp = (pairp(bigs0) and al_eq(head(bigs0), sym("bigs-ro")))
    bigs = (nth(1, bigs0) if al_truthy(brp) else bigs0)
    ro0 = (nth(2, bigs0) if al_truthy(brp) else None)
    crc_ok = (nth(3, bigs0) if (al_truthy(brp) and pairp(tail(tail(tail(bigs0))))) else None)
    f64s0 = (
        nth(4, bigs0)
        if (al_truthy(brp) and pairp(tail(tail(tail(bigs0)))) and pairp(tail(tail(tail(tail(bigs0))))))
        else None
    )
    blks = xa_air_fn_blocks(fn)
    ro = (xa_be_leaf_rw_fn_ro_filter(blks, 0, 0, ro0, {}) if (mapp(ro0) and (al_len(ro0) > 0)) else None)
    ro1 = (ro if (mapp(ro) and (al_len(ro) > 0)) else None)
    f64s = (
        xa_be_leaf_rw_fn_ro_filter(blks, 0, 0, f64s0, {})
        if (mapp(f64s0) and (al_len(f64s0) > 0))
        else None
    )
    f64s1 = (f64s if (mapp(f64s) and (al_len(f64s) > 0)) else None)
    ob = xa_be_leaf_rw_blks_of(blks, 0, xa_air_v_nblks(blks), None, {})
    r0 = xa_be_leaf_iv_puts(
        {},
        [
            "name",
            xa_air_fn_name(fn),
            "params",
            xa_air_fn_params(fn),
            "rets",
            xa_air_fn_rets(fn),
            "eff",
            xa_air_fn_effects(fn),
            "caps",
            xa_air_fn_caps(fn),
            "attrs",
            xa_air_fn_attrs(fn),
            "order",
            head(ob),
            "blk",
            tail(ob),
            "tags",
            xa_be_leaf_rw_init_tags(xa_air_fn_params(fn), cps, {}),
            "rp",
            {},
            "nz",
            {},
            "bigs",
            (bigs if mapp(bigs) else {}),
            "ro",
            ro1,
            "f64s",
            f64s1,
            "crc-ok",
            crc_ok,
            "has-alloca",
            None,
            "ro-err-blks",
            {},
            "defm",
            {},
            "uc",
            {},
            "useb",
            {},
            "pc",
            {},
            "preds",
            {},
            "tch",
            None,
            "tch-stale",
            None,
            "log",
            None,
            "an",
            None,
            "r6-an",
            None,
            "r6-tch",
            None,
            "dirty",
            True,
            "cps",
            cps,
            "cret",
            cret,
            "round",
            0,
            "fresh",
            0
        ]
    )
    return xa_be_leaf_rw_idx_init(r0, head(ob))

# Populate incremental def/use/pred indexes across initial block list ns in O(N).
def xa_be_leaf_rw_idx_init(ref, ns):
    if (ns is None):
        return ref
    else:
        return xa_be_leaf_rw_idx_init(xa_be_leaf_rw_idx_blk_delta(ref, xa_be_leaf_rw_blk(ref, head(ns)), 1), tail(ns))

# Incremental index helpers: update `uc`/`useb` for one var use, operand lists, instructions, `defm`, and `pc`/`preds`.
def xa_be_leaf_rw_idx_uop(st, bn, nm, d):
    uc = head(st)
    ub = tail(st)
    c = al_wrap(((uc.get(nm) if (nm in uc) else 0) + d))
    uc1 = (map_put(uc, nm, c) if (c > 0) else map_del(uc, nm))
    bm = (ub.get(nm) if (nm in ub) else {})
    bc = al_wrap(((bm.get(bn) if (bn in bm) else 0) + d))
    bm1 = (map_put(bm, bn, bc) if (bc > 0) else map_del(bm, bn))
    ub1 = (map_put(ub, nm, bm1) if (al_len(bm1) > 0) else map_del(ub, nm))
    return cons(uc1, ub1)

def xa_be_leaf_rw_idx_ops(st, bn, os, d):
    if (os is None):
        return st
    elif (not pairp(head(os))):
        return xa_be_leaf_rw_idx_ops(st, bn, tail(os), d)
    elif (al_eq(head(head(os)), sym("var")) and stringp(nth(1, head(os)))):
        return xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_uop(st, bn, nth(1, head(os)), d), bn, tail(os), d)
    elif al_eq(head(head(os)), sym("blk-ref")):
        return xa_be_leaf_rw_idx_ops(st, bn, xa_append_fast(nth(2, head(os)), tail(os)), d)
    elif al_eq(head(head(os)), sym("sw-arm")):
        return xa_be_leaf_rw_idx_ops(st, bn, xa_append_fast(tail(tail(head(os))), tail(os)), d)
    else:
        return xa_be_leaf_rw_idx_ops(st, bn, tail(os), d)

def xa_be_leaf_rw_idx_insts_u(st, bn, is_, d):
    if (is_ is None):
        return st
    else:
        return xa_be_leaf_rw_idx_insts_u(xa_be_leaf_rw_idx_ops(st, bn, xa_air_inst_args(head(is_)), d), bn, tail(is_), d)

def xa_be_leaf_rw_idx_defs_ps(dm, bn, ps, add_p):
    if (ps is None):
        return dm
    else:
        nm = head(head(ps))
        return xa_be_leaf_rw_idx_defs_ps((map_put(dm, nm, cons(bn, sym("param"))) if al_truthy(add_p) else map_del(dm, nm)), bn, tail(ps), add_p)

def xa_be_leaf_rw_idx_defs_ds(dm, bn, ins, ds, add_p):
    if (ds is None):
        return dm
    else:
        nm = xa_air_v_dst_name(head(ds))
        return xa_be_leaf_rw_idx_defs_ds((map_put(dm, nm, cons(bn, ins)) if al_truthy(add_p) else map_del(dm, nm)), bn, ins, tail(ds), add_p)

def xa_be_leaf_rw_idx_defs_is(dm, bn, is_, add_p):
    if (is_ is None):
        return dm
    else:
        return xa_be_leaf_rw_idx_defs_is(xa_be_leaf_rw_idx_defs_ds(dm, bn, head(is_), xa_air_inst_dsts(head(is_)), add_p), bn, tail(is_), add_p)

def xa_be_leaf_rw_idx_edges(st, bn, rs, d):
    if (rs is None):
        return st
    else:
        pc = head(st)
        pr = tail(st)
        tgt = nth(1, head(rs))
        c = al_wrap(((pc.get(tgt) if (tgt in pc) else 0) + d))
        pc1 = (map_put(pc, tgt, c) if (c > 0) else map_del(pc, tgt))
        pm = (pr.get(tgt) if (tgt in pr) else {})
        ec = al_wrap(((pm.get(bn) if (bn in pm) else 0) + d))
        pm1 = (map_put(pm, bn, ec) if (ec > 0) else map_del(pm, bn))
        pr1 = (map_put(pr, tgt, pm1) if (al_len(pm1) > 0) else map_del(pr, tgt))
        return xa_be_leaf_rw_idx_edges(cons(pc1, pr1), bn, tail(rs), d)

def xa_be_leaf_rw_idx_blk_delta(ref, b, d):
    bn = xa_be_leaf_rb_name(b)
    add_p = al_bool((d > 0))
    dm1 = xa_be_leaf_rw_idx_defs_is(xa_be_leaf_rw_idx_defs_ps(ref.get("defm"), bn, xa_be_leaf_rb_params(b), add_p), bn, xa_be_leaf_rb_insts(b), add_p)
    u0 = cons(ref.get("uc"), ref.get("useb"))
    u1 = xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_insts_u(u0, bn, xa_be_leaf_rb_insts(b), d), bn, xa_air_term_args(xa_be_leaf_rb_term(b)), d)
    e1 = xa_be_leaf_rw_idx_edges(cons(ref.get("pc"), ref.get("preds")), bn, xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), d)
    return xa_be_leaf_iv_puts(
        ref,
        ["defm", dm1, "uc", head(u1), "useb", tail(u1), "pc", head(e1), "preds", tail(e1)]
    )

# Initial representation tag of every parameter from its C type (Section 3.4); `raw-u64-mod`, `raw-bool`, and
# `raw-f64` are only reached through an R11 transaction, so `u64`/`i64`/`int` start tagged and bool/f64 untagged.
def xa_be_leaf_rw_init_tags(fps, cps, m):
    if ((fps is None) or (cps is None)):
        return m
    else:
        fty = xa_be_x64_param_fty(head(cps))
        return xa_be_leaf_rw_init_tags(tail(fps), tail(cps), map_put(m, xa_air_v_param_name(head(fps)), ("tagged-61-signed" if (al_equal(fty, "i64") or al_equal(fty, "int")) else ("tagged-60-unsigned" if al_equal(fty, "u64") else ("tagged-56-ptr" if al_equal(fty, "c-ptr") else ("raw-i32" if al_equal(fty, "i32") else ("raw-u32" if al_equal(fty, "u32") else ("val-bool-pending" if al_equal(fty, "bool") else ("f64-pending" if al_equal(fty, "f64") else "unsupported")))))))))

# Rebuild an AIR-L function from replay state ref (blocks numbered by position).
def xa_be_leaf_rw_to_fn(ref):
    bl = xa_be_leaf_rw_mk_blks(ref, ref.get("order"), 0, None)
    bv = xa_air_list_to_vec(bl)
    f0 = xa_air_mk_fn(
        ref.get("name"),
        ref.get("params"),
        ref.get("rets"),
        ref.get("eff"),
        ref.get("caps"),
        bv,
        None,
        None,
        None,
        ref.get("attrs")
    )
    return xa_air_opt_rebuild_fn(f0, bv)

def xa_be_leaf_rw_mk_blks(ref, names, i, acc):
    if (names is None):
        return reverse(acc)
    else:
        b = xa_be_leaf_rw_blk(ref, head(names))
        return xa_be_leaf_rw_mk_blks(ref, tail(names), al_wrap((i + 1)), cons(
            xa_air_mk_blk(
                i,
                xa_be_leaf_rb_name(b),
                xa_be_leaf_rb_params(b),
                xa_air_list_to_vec(xa_be_leaf_rb_insts(b)),
                xa_be_leaf_rb_term(b),
                xa_be_leaf_rb_attrs(b)
            ),
            acc
        ))

# Block record of name nm, or nil.
def xa_be_leaf_rw_blk(ref, nm):
    m = ref.get("blk")
    if (nm in m):
        return m.get(nm)
    else:
        return None

# Replace (or add) block record b, incrementally updating `defm`/`uc`/`useb`/`pc`/`preds` on changed parts only.
def xa_be_leaf_rw_put_blk(ref, b):
    bn = xa_be_leaf_rb_name(b)
    old = xa_be_leaf_rw_blk(ref, bn)
    if (old is None):
        return map_put(xa_be_leaf_rw_idx_blk_delta(ref, b, 1), "blk", map_put(ref.get("blk"), bn, b))
    else:
        p_chg = al_bool((not al_eq(xa_be_leaf_rb_params(old), xa_be_leaf_rb_params(b))))
        i_chg = al_bool((not al_eq(xa_be_leaf_rb_insts(old), xa_be_leaf_rb_insts(b))))
        t_chg = al_bool((not al_eq(xa_be_leaf_rb_term(old), xa_be_leaf_rb_term(b))))
        dm0 = ref.get("defm")
        dm1 = (
            xa_be_leaf_rw_idx_defs_ps(dm0, bn, xa_be_leaf_rb_params(old), None)
            if al_truthy(p_chg)
            else dm0
        )
        dm2 = (
            xa_be_leaf_rw_idx_defs_is(dm1, bn, xa_be_leaf_rb_insts(old), None)
            if al_truthy(i_chg)
            else dm1
        )
        dm3 = (xa_be_leaf_rw_idx_defs_ps(dm2, bn, xa_be_leaf_rb_params(b), True) if al_truthy(p_chg) else dm2)
        dm4 = (xa_be_leaf_rw_idx_defs_is(dm3, bn, xa_be_leaf_rb_insts(b), True) if al_truthy(i_chg) else dm3)
        u0 = cons(ref.get("uc"), ref.get("useb"))
        u1 = (
            xa_be_leaf_rw_idx_insts_u(xa_be_leaf_rw_idx_insts_u(u0, bn, xa_be_leaf_rb_insts(old), -1), bn, xa_be_leaf_rb_insts(b), 1)
            if al_truthy(i_chg)
            else u0
        )
        u2 = (
            xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_ops(u1, bn, xa_air_term_args(xa_be_leaf_rb_term(old)), -1), bn, xa_air_term_args(xa_be_leaf_rb_term(b)), 1)
            if al_truthy(t_chg)
            else u1
        )
        e0 = cons(ref.get("pc"), ref.get("preds"))
        e1 = (
            xa_be_leaf_rw_idx_edges(xa_be_leaf_rw_idx_edges(e0, bn, xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(old)), -1), bn, xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), 1)
            if al_truthy(t_chg)
            else e0
        )
        return xa_be_leaf_iv_puts(
            ref,
            [
                "blk",
                map_put(ref.get("blk"), bn, b),
                "defm",
                dm4,
                "uc",
                head(u2),
                "useb",
                tail(u2),
                "pc",
                head(e1),
                "preds",
                tail(e1)
            ]
        )

# Remove block record named bn and subtract its defs/uses/edges from incremental indexes (also pruning `ro-err-blks`).
def xa_be_leaf_rw_del_blk(ref, bn):
    old = xa_be_leaf_rw_blk(ref, bn)
    if (old is None):
        return ref
    else:
        r1 = map_put(xa_be_leaf_rw_idx_blk_delta(ref, old, -1), "blk", map_del(ref.get("blk"), bn))
        rb = r1.get("ro-err-blks")
        if (mapp(rb) and (bn in rb)):
            return map_put(r1, "ro-err-blks", map_del(rb, bn))
        else:
            return r1

# Mark ref dirty (its cached analysis and `touched` map must be recomputed before the next interval/PRE proof).
def xa_be_leaf_rw_dirty(ref):
    return xa_be_leaf_iv_puts(
        ref,
        ["dirty", True, "an", None, "r6-an", None, "r6-tch", None, "tch", None, "tch-stale", None]
    )

# Append a deletion/rewrite record to the accounting log.
def xa_be_leaf_rw_log(ref, e):
    return map_put(ref, "log", cons(e, ref.get("log")))

# The analysis of the current ref (recomputed when dirty), or 'fail. Seeds come from the current tags.
def xa_be_leaf_rw_an(ref):
    if ((not al_truthy(ref.get("dirty"))) and (not (ref.get("an") is None))):
        return cons(ref, ref.get("an"))
    else:
        s0 = xa_be_leaf_rw_seeds(ref, ref.get("params"), {})
        ro = ref.get("ro")
        s1 = (map_put(s0, sym("xa-leaf-ro"), ro) if (mapp(ro) and (al_len(ro) > 0)) else s0)
        an = xa_be_leaf_iv_analyze(xa_be_leaf_rw_to_fn(ref), s1)
        return cons(map_put(map_put(ref, "an", an), "dirty", None), an)

# Analysis seeds of the function parameters from their current representation tags.
def xa_be_leaf_rw_seeds(ref, ps, m):
    if (ps is None):
        return m
    else:
        pn = xa_air_v_param_name(head(ps))
        tg = ref.get("tags").get(pn)
        return xa_be_leaf_rw_seeds(ref, tail(ps), map_put(m, pn, xa_be_leaf_iv_seed(tg)))

# True when operand o is `(var nm)`.
def xa_be_leaf_rw_var_p(o, nm):
    return (pairp(o) and (al_eq(head(o), sym("var")) and al_equal(nth(1, o), nm)))

# SSA name of `(var x)` operand o, else nil.
def xa_be_leaf_rw_vname(o):
    if (pairp(o) and al_eq(head(o), sym("var")) and stringp(nth(1, o))):
        return nth(1, o)
    else:
        return None

# Count reads of nm inside operand list os (block-ref and switch-arm arguments included).
def xa_be_leaf_rw_count_ops(os, nm, n):
    if (os is None):
        return n
    elif (not pairp(head(os))):
        return xa_be_leaf_rw_count_ops(tail(os), nm, n)
    elif al_truthy(xa_be_leaf_rw_var_p(head(os), nm)):
        return xa_be_leaf_rw_count_ops(tail(os), nm, al_wrap((n + 1)))
    elif al_eq(head(head(os)), sym("blk-ref")):
        return xa_be_leaf_rw_count_ops(xa_append_fast(nth(2, head(os)), tail(os)), nm, n)
    elif al_eq(head(head(os)), sym("sw-arm")):
        return xa_be_leaf_rw_count_ops(xa_append_fast(tail(tail(head(os))), tail(os)), nm, n)
    else:
        return xa_be_leaf_rw_count_ops(tail(os), nm, n)

# Number of reads of SSA name nm anywhere in ref (O(1) via incremental `uc` index).
def xa_be_leaf_rw_nuses(ref, nm):
    uc = ref.get("uc")
    if (nm in uc):
        return uc.get(nm)
    else:
        return 0

# Use sites of nm: list of `(blkname kind inst)` with kind 'inst or 'term, scanning only blocks in `useb[nm]`.
def xa_be_leaf_rw_sites(ref, nm):
    ub = ref.get("useb")
    bm = (ub.get(nm) if (nm in ub) else None)
    if (bm is None):
        return None
    else:
        return xa_be_leaf_rw_sites_blks(ref, map_keys(bm), nm, None)

def xa_be_leaf_rw_sites_blks(ref, names, nm, acc):
    if (names is None):
        return reverse(acc)
    else:
        b = xa_be_leaf_rw_blk(ref, head(names))
        a1 = xa_be_leaf_rw_sites_insts(head(names), xa_be_leaf_rb_insts(b), nm, acc)
        a2 = (
            cons([head(names), sym("term"), xa_be_leaf_rb_term(b)], a1)
            if (xa_be_leaf_rw_count_ops(xa_air_term_args(xa_be_leaf_rb_term(b)), nm, 0) > 0)
            else a1
        )
        return xa_be_leaf_rw_sites_blks(ref, tail(names), nm, a2)

def xa_be_leaf_rw_sites_insts(bn, is_, nm, acc):
    if (is_ is None):
        return acc
    elif (xa_be_leaf_rw_count_ops(xa_air_inst_args(head(is_)), nm, 0) > 0):
        return xa_be_leaf_rw_sites_insts(bn, tail(is_), nm, cons([bn, sym("inst"), head(is_)], acc))
    else:
        return xa_be_leaf_rw_sites_insts(bn, tail(is_), nm, acc)

# Defining `(blkname . inst)` of SSA name nm, `(blkname . 'param)` for a block parameter, or nil (O(1) via `defm`).
def xa_be_leaf_rw_def(ref, nm):
    dm = ref.get("defm")
    if (al_truthy(nm) and (nm in dm)):
        return dm.get(nm)
    else:
        return None

# Defining instruction of nm or nil.
def xa_be_leaf_rw_dinst(ref, nm):
    d = xa_be_leaf_rw_def(ref, nm)
    if (pairp(d) and (not al_eq(tail(d), sym("param")))):
        return tail(d)
    else:
        return None

# Opcode string of instruction ins.
def xa_be_leaf_rw_op(ins):
    return str(xa_air_inst_op(ins))

# First destination name of ins, or nil.
def xa_be_leaf_rw_d0(ins):
    ds = xa_air_inst_dsts(ins)
    if pairp(ds):
        return xa_air_v_dst_name(head(ds))
    else:
        return None

# First destination type string of ins, or "".
def xa_be_leaf_rw_dty(ins):
    ds = xa_air_inst_dsts(ins)
    if pairp(ds):
        return str(xa_air_v_param_type(head(ds)))
    else:
        return ""

# Substitute operand o for every read of nm inside operand list os.
def xa_be_leaf_rw_subst_ops(os, nm, o):
    return xa_be_leaf_rw_subst_ops_acc(os, nm, o, None)

def xa_be_leaf_rw_subst_ops_acc(os, nm, o, acc):
    if (os is None):
        return reverse(acc)
    elif (not pairp(head(os))):
        return xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(head(os), acc))
    elif al_truthy(xa_be_leaf_rw_var_p(head(os), nm)):
        return xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(o, acc))
    elif al_eq(head(head(os)), sym("blk-ref")):
        return xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(
            [sym("blk-ref"), nth(1, head(os)), xa_be_leaf_rw_subst_flat(nth(2, head(os)), nm, o, None)],
            acc
        ))
    elif al_eq(head(head(os)), sym("sw-arm")):
        return xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(
            cons(sym("sw-arm"), cons(nth(1, head(os)), xa_be_leaf_rw_subst_ops(tail(tail(head(os))), nm, o))),
            acc
        ))
    else:
        return xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(head(os), acc))

# Substitute o for `(var nm)` in a flat operand list (block-reference arguments).
def xa_be_leaf_rw_subst_flat(os, nm, o, acc):
    if (os is None):
        return reverse(acc)
    elif al_truthy(xa_be_leaf_rw_var_p(head(os), nm)):
        return xa_be_leaf_rw_subst_flat(tail(os), nm, o, cons(o, acc))
    else:
        return xa_be_leaf_rw_subst_flat(tail(os), nm, o, cons(head(os), acc))

# Instruction ins with its operands rewritten by `(xa-be-leaf-rw-subst-ops args nm o)` (the identical record when
# it does not read nm, so instruction identity survives unrelated substitutions).
def xa_be_leaf_rw_subst_inst(ins, nm, o):
    if al_num_eq(xa_be_leaf_rw_count_ops(xa_air_inst_args(ins), nm, 0), 0):
        return ins
    else:
        return xa_be_leaf_rw_subst_inst1(ins, nm, o)

def xa_be_leaf_rw_subst_inst1(ins, nm, o):
    return xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        xa_air_inst_op(ins),
        xa_be_leaf_rw_subst_ops(xa_air_inst_args(ins), nm, o),
        xa_air_inst_facts(ins),
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
    )

# Terminator tm with operands rewritten (identical when it does not read nm).
def xa_be_leaf_rw_subst_term(tm, nm, o):
    if al_num_eq(xa_be_leaf_rw_count_ops(xa_air_term_args(tm), nm, 0), 0):
        return tm
    else:
        return xa_be_leaf_rw_subst_term1(tm, nm, o)

def xa_be_leaf_rw_subst_term1(tm, nm, o):
    return xa_air_mk_term(
        xa_air_term_op(tm),
        xa_be_leaf_rw_subst_ops(xa_air_term_args(tm), nm, o),
        xa_air_term_src(tm),
        xa_air_term_attrs(tm)
    )

# Replace every read of nm in ref by operand o, visiting only blocks in `useb[nm]`.
def xa_be_leaf_rw_subst(ref, nm, o):
    ub = ref.get("useb")
    bm = (ub.get(nm) if (nm in ub) else None)
    if (bm is None):
        return ref
    else:
        return xa_be_leaf_rw_subst_blks(ref, map_keys(bm), nm, o)

def xa_be_leaf_rw_subst_blks(ref, names, nm, o):
    if (names is None):
        return ref
    else:
        b = xa_be_leaf_rw_blk(ref, head(names))
        return xa_be_leaf_rw_subst_blks(xa_be_leaf_rw_put_blk(ref, xa_be_leaf_rb_mk(xa_be_leaf_rb_name(b), xa_be_leaf_rb_params(b), xa_be_leaf_rw_subst_is(xa_be_leaf_rb_insts(b), nm, o, None), xa_be_leaf_rw_subst_term(xa_be_leaf_rb_term(b), nm, o), xa_be_leaf_rb_attrs(b))), tail(names), nm, o)

def xa_be_leaf_rw_subst_is(is_, nm, o, acc):
    if (is_ is None):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_subst_is(tail(is_), nm, o, cons(xa_be_leaf_rw_subst_inst(head(is_), nm, o), acc))

# Delete the instruction defining nm (logged as `(rule blk dst op)`): O(1) index lookup/delta on `defm`/`uc`/`useb`,
# plus O(I) instruction-list prefix scan and rebuild via `xa-be-leaf-rw-rm-inst` (up to O(I^2) for I dead defs in one block).
def xa_be_leaf_rw_del_def(ref, nm, rule):
    d = xa_be_leaf_rw_def(ref, nm)
    if ((d is None) or al_eq(tail(d), sym("param"))):
        return ref
    else:
        bn = head(d)
        ins = tail(d)
        b = xa_be_leaf_rw_blk(ref, bn)
        nb = xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), xa_be_leaf_rw_rm_inst(xa_be_leaf_rb_insts(b), ins, None), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b))
        dm1 = xa_be_leaf_rw_idx_defs_ds(ref.get("defm"), bn, ins, xa_air_inst_dsts(ins), None)
        u1 = xa_be_leaf_rw_idx_ops(cons(ref.get("uc"), ref.get("useb")), bn, xa_air_inst_args(ins), -1)
        return xa_be_leaf_rw_log(xa_be_leaf_iv_puts(
            ref,
            ["blk", map_put(ref.get("blk"), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
        ), [rule, bn, nm, xa_be_leaf_rw_op(ins)])

def xa_be_leaf_rw_rm_inst(is_, ins, acc):
    if (is_ is None):
        return reverse(acc)
    elif al_eq(head(is_), ins):
        return xa_append_fast(reverse(acc), tail(is_))
    else:
        return xa_be_leaf_rw_rm_inst(tail(is_), ins, cons(head(is_), acc))

# Replace instruction old (by identity) with new in ref, applying the index delta only when old was found in block bn.
def xa_be_leaf_rw_repl_inst(ref, bn, old, new):
    b = xa_be_leaf_rw_blk(ref, bn)
    nis = (xa_be_leaf_rw_repl_is(xa_be_leaf_rb_insts(b), old, new, None) if al_truthy(b) else None)
    if (nis is None):
        return ref
    else:
        nb = xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), nis, xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b))
        dm1 = xa_be_leaf_rw_idx_defs_ds(xa_be_leaf_rw_idx_defs_ds(ref.get("defm"), bn, old, xa_air_inst_dsts(old), None), bn, new, xa_air_inst_dsts(new), True)
        u1 = xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_ops(cons(ref.get("uc"), ref.get("useb")), bn, xa_air_inst_args(old), -1), bn, xa_air_inst_args(new), 1)
        return xa_be_leaf_iv_puts(
            ref,
            ["blk", map_put(ref.get("blk"), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
        )

def xa_be_leaf_rw_repl_is(is_, old, new, acc):
    if (is_ is None):
        return None
    elif al_eq(head(is_), old):
        return xa_append_fast(reverse(cons(new, acc)), tail(is_))
    else:
        return xa_be_leaf_rw_repl_is(tail(is_), old, new, cons(head(is_), acc))

# Replace instruction old (by identity) with a list of instructions news in block bn of ref.
def xa_be_leaf_rw_repl_inst_many(ref, bn, old, news):
    b = xa_be_leaf_rw_blk(ref, bn)
    nb = xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), xa_be_leaf_rw_repl_is_many(xa_be_leaf_rb_insts(b), old, news, None), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b))
    dm1 = xa_be_leaf_rw_idx_defs_is(xa_be_leaf_rw_idx_defs_ds(ref.get("defm"), bn, old, xa_air_inst_dsts(old), None), bn, news, True)
    u1 = xa_be_leaf_rw_idx_insts_u(xa_be_leaf_rw_idx_ops(cons(ref.get("uc"), ref.get("useb")), bn, xa_air_inst_args(old), -1), bn, news, 1)
    return xa_be_leaf_iv_puts(
        ref,
        ["blk", map_put(ref.get("blk"), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
    )

def xa_be_leaf_rw_repl_is_many(is_, old, news, acc):
    if (is_ is None):
        return reverse(acc)
    elif al_eq(head(is_), old):
        return xa_rev_prepend(acc, xa_append_fast(news, tail(is_)))
    else:
        return xa_be_leaf_rw_repl_is_many(tail(is_), old, news, cons(head(is_), acc))

# Replace the terminator of block bn.
def xa_be_leaf_rw_set_term(ref, bn, tm):
    b = xa_be_leaf_rw_blk(ref, bn)
    return xa_be_leaf_rw_put_blk(ref, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), xa_be_leaf_rb_insts(b), tm, xa_be_leaf_rb_attrs(b)))

# Every reference `(pblk slot args)` to block nm from terminators of ref, in block order: avoids an `order` scan when
# nm has 0 or 1 distinct predecessor via `preds[nm]` (scanned predecessor terminators and returned edges still cost
# work), and scans `order` (O(V)) when nm has >= 2 distinct predecessor blocks to preserve block order.
def xa_be_leaf_rw_refs_to(ref, nm):
    pr = ref.get("preds")
    pm = (pr.get(nm) if (nm in pr) else None)
    if (pm is None):
        return None
    elif al_num_eq(al_len(pm), 1):
        return xa_be_leaf_rw_refs_to_blks(ref, map_keys(pm), nm, None)
    else:
        return xa_be_leaf_rw_refs_to_in(ref, ref.get("order"), pm, nm, None)

def xa_be_leaf_rw_refs_to_blks(ref, names, nm, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_refs_to_blks(ref, tail(names), nm, xa_be_leaf_rw_refs_match(head(names), xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, head(names)))), nm, acc))

def xa_be_leaf_rw_refs_to_in(ref, names, pm, nm, acc):
    if (names is None):
        return reverse(acc)
    elif (head(names) in pm):
        return xa_be_leaf_rw_refs_to_in(ref, tail(names), pm, nm, xa_be_leaf_rw_refs_match(head(names), xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, head(names)))), nm, acc))
    else:
        return xa_be_leaf_rw_refs_to_in(ref, tail(names), pm, nm, acc)

def xa_be_leaf_rw_refs_match(pb, rs, nm, acc):
    if (rs is None):
        return acc
    elif al_equal(nth(1, head(rs)), nm):
        return xa_be_leaf_rw_refs_match(pb, tail(rs), nm, cons([pb, nth(0, head(rs)), nth(2, head(rs))], acc))
    else:
        return xa_be_leaf_rw_refs_match(pb, tail(rs), nm, acc)

# True when block attrs carry `cold`.
def xa_be_leaf_rw_cold_p(b):
    return xa_air_v_has_attr_p(xa_be_leaf_rb_attrs(b), "cold")

# Terminator opcode string of block b.
def xa_be_leaf_rw_top(b):
    return str(xa_air_term_op(xa_be_leaf_rb_term(b)))

# True when the cached interval analysis of ref (possibly older than ref) holds a type for name nm: such a name may
# carry a stale interval there, so `xa-be-leaf-rw-fresh` never reuses it.
def xa_be_leaf_rw_an_knows_p(ref, nm):
    an = ref.get("an")
    return (
        mapp(an) and
        (
            mapp(an.get("cfg")) and
            (mapp(an.get("cfg").get("ty")) and al_bool((nm in an.get("cfg").get("ty"))))
        )
    )

# Fresh SSA/block name derived from base that is unused in ref; returns `(name . ref)`.
def xa_be_leaf_rw_fresh(ref, base):
    k = ref.get("fresh")
    nm = (base + "__lf" + str(k))
    if (al_truthy(xa_be_leaf_rw_blk(ref, nm)) or
        al_truthy(xa_be_leaf_rw_def(ref, nm)) or
        (xa_be_leaf_rw_nuses(ref, nm) > 0) or
        al_truthy(xa_be_leaf_rw_an_knows_p(ref, nm))):
        return xa_be_leaf_rw_fresh(map_put(ref, "fresh", al_wrap((k + 1))), base)
    else:
        return cons(nm, map_put(ref, "fresh", al_wrap((k + 1))))

# Retarget slot `slot` of the terminator of block pb to block name tgt (keeping its arguments).
def xa_be_leaf_rw_retarget(ref, pb, slot, tgt):
    tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, pb))
    op = str(xa_air_term_op(tm))
    ta = xa_air_term_args(tm)
    return xa_be_leaf_rw_set_term(ref, pb, xa_air_mk_term(
        xa_air_term_op(tm),
        ([xa_be_leaf_rw_rename_bref(head(ta), tgt)] if al_equal(op, "jump") else ([
            head(ta),
            (xa_be_leaf_rw_rename_bref(nth(1, ta), tgt) if al_num_eq(slot, 1) else nth(1, ta)),
            (xa_be_leaf_rw_rename_bref(nth(2, ta), tgt) if al_num_eq(slot, 2) else nth(2, ta))
        ] if al_equal(op, "br") else cons(head(ta), xa_be_leaf_rw_retarget_sw(tail(ta), 3, slot, tgt)))),
        xa_air_term_src(tm),
        xa_air_term_attrs(tm)
    ))

def xa_be_leaf_rw_rename_bref(r, tgt):
    return [sym("blk-ref"), tgt, nth(2, r)]

def xa_be_leaf_rw_retarget_sw(os, k, slot, tgt):
    return xa_be_leaf_rw_retarget_sw_acc(os, k, slot, tgt, None)

def xa_be_leaf_rw_retarget_sw_acc(os, k, slot, tgt, acc):
    if (os is None):
        return reverse(acc)
    elif (pairp(head(os)) and al_eq(head(head(os)), sym("blk-ref"))):
        return xa_be_leaf_rw_retarget_sw_acc(tail(os), al_wrap((k + 1)), slot, tgt, cons((xa_be_leaf_rw_rename_bref(head(os), tgt) if al_num_eq(k, slot) else head(os)), acc))
    elif (pairp(head(os)) and al_eq(head(head(os)), sym("sw-arm"))):
        return xa_be_leaf_rw_retarget_sw_acc(tail(os), al_wrap((k + 1)), slot, tgt, cons(
            (
                [sym("sw-arm"), nth(1, head(os)), xa_be_leaf_rw_rename_bref(nth(2, head(os)), tgt)]
                if al_num_eq(k, slot)
                else head(os)
            ),
            acc
        ))
    else:
        return xa_be_leaf_rw_retarget_sw_acc(tail(os), k, slot, tgt, cons(head(os), acc))

# Remove every block not reachable from entry in the current ref structurally (logged as `('prune blk)`).
def xa_be_leaf_rw_prune(ref):
    seen = xa_be_leaf_rw_reach(ref, [head(ref.get("order"))], {})
    dead = xa_be_leaf_rw_unseen(ref.get("order"), seen, None)
    return xa_be_leaf_rw_rm_blks(ref, dead)

def xa_be_leaf_rw_reach(ref, wl, seen):
    if (wl is None):
        return seen
    elif (head(wl) in seen):
        return xa_be_leaf_rw_reach(ref, tail(wl), seen)
    else:
        return xa_be_leaf_rw_reach(ref, xa_be_leaf_rw_ref_names(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, head(wl)))), tail(wl)), map_put(seen, head(wl), True))

def xa_be_leaf_rw_ref_names(rs, acc):
    if (rs is None):
        return acc
    else:
        return xa_be_leaf_rw_ref_names(tail(rs), cons(nth(1, head(rs)), acc))

def xa_be_leaf_rw_unseen(names, seen, acc):
    if (names is None):
        return reverse(acc)
    elif (head(names) in seen):
        return xa_be_leaf_rw_unseen(tail(names), seen, acc)
    else:
        return xa_be_leaf_rw_unseen(tail(names), seen, cons(head(names), acc))

def xa_be_leaf_rw_rm_blks(ref, dead):
    if (dead is None):
        return ref
    else:
        dm = xa_be_leaf_rw_set_add({}, dead)
        return xa_be_leaf_rw_rm_blks_log(map_put(xa_be_leaf_rw_del_blks(ref, dead), "order", xa_be_leaf_rw_unseen(ref.get("order"), dm, None)), dead)

def xa_be_leaf_rw_del_blks(ref, dead):
    if (dead is None):
        return ref
    else:
        return xa_be_leaf_rw_del_blks(xa_be_leaf_rw_del_blk(ref, head(dead)), tail(dead))

def xa_be_leaf_rw_rm_blks_log(ref, dead):
    if (dead is None):
        return ref
    else:
        return xa_be_leaf_rw_rm_blks_log(xa_be_leaf_rw_log(ref, [sym("prune"), head(dead)]), tail(dead))

def xa_be_leaf_rw_list_rm(xs, x):
    return xa_be_leaf_rw_list_rm_acc(xs, x, None)

def xa_be_leaf_rw_list_rm_acc(xs, x, acc):
    if (xs is None):
        return reverse(acc)
    elif al_equal(head(xs), x):
        return xa_rev_prepend(acc, tail(xs))
    else:
        return xa_be_leaf_rw_list_rm_acc(tail(xs), x, cons(head(xs), acc))

# Positive whitelist PRE_OPS (Section 3.5); every other opcode is NON_PRE.
def xa_be_leaf_rw_pre_op_p(op):
    return xa_set_has(
        op,
        " h.refine l.val.bits l.fix.word l.add l.sub l.mul l.and l.or l.xor l.not l.neg l.shl l.shr l.sar l.rotr32 l.bswap l.clz l.ctz l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge l.sext l.zext l.trunc l.select l.i64.to.ptr "
    )

# True when instruction ins is in PRE_OPS: `h.const` only for an in-range `imm-i` (signed 61-bit) or `imm-nil`
# (NEVER `imm-data`, an out-of-range BigInt, or an uncanonicalized `imm-t`).
def xa_be_leaf_rw_pre_inst_p(ins):
    op = xa_be_leaf_rw_op(ins)
    a = xa_air_inst_args(ins)
    if al_equal(op, "h.const"):
        return (
            (
                al_or(
                    (xa_be_leaf_iv_fix_p(nth(1, head(a))) if al_eq(head(head(a)), sym("imm-i")) else None),
                    lambda: al_eq(head(head(a)), sym("imm-nil"))
                )
                if pairp(head(a))
                else None
            )
            if pairp(a)
            else None
        )
    else:
        return xa_be_leaf_rw_pre_op_p(op)

# True when ins is a pure immutable module BigInt constant `(h.const (data sym))` with `sym` in `bigs`.
def xa_be_leaf_rw_pre_big_p(ref, ins):
    bigs = ref.get("bigs")
    a = xa_air_inst_args(ins)
    return (
        mapp(bigs) and
        (
            al_bool((al_len(bigs) > 0)) and
            (
                al_equal(xa_be_leaf_rw_op(ins), "h.const") and
                (
                    pairp(a) and
                    (
                        pairp(head(a)) and
                        (al_eq(head(head(a)), sym("imm-data")) and al_bool((str(nth(1, head(a))) in bigs)))
                    )
                )
            )
        )
    )

# True when ins is a pure immutable `.rodata` LUT constant `(h.const (data sym))` with `sym` in `ro`.
def xa_be_leaf_rw_pre_ro_p(ref, ins):
    ro = ref.get("ro")
    return (
        (
            (
                lambda a:
                    (
                        pairp(a) and
                        (
                            pairp(head(a)) and
                            (al_eq(head(head(a)), sym("imm-data")) and al_bool((str(nth(1, head(a))) in ro)))
                        )
                    )
            )(xa_air_inst_args(ins))
            if al_equal(xa_be_leaf_rw_op(ins), "h.const")
            else None
        )
        if (not (ro is None))
        else None
    )

# True when ins is a strict-PRE replayable private-stack (`l.alloca`) integer memory op with statically constant
# offset (`l.alloca`, base+disp `l.load`/`l.store`, or constant-index `l.loadx`/`l.storex`), matching MIR's
# independent `xa-be-leaf-pre-prov-mem-p` (zero caller memory, zero FP ops/flags, zero dynamic index).
def xa_be_leaf_rw_pre_mem_p(ref, an, bn, ins):
    if al_eq(an, sym("fail")):
        return None
    else:
        op = xa_be_leaf_rw_op(ins)
        a0 = xa_be_leaf_rw_arg(ins, 0)
        ity = (
            (
                (
                    lambda ty:
                        (al_equal(ty, "i8") or (al_equal(ty, "i16") or (al_equal(ty, "i32") or al_equal(ty, "i64"))))
                )(str(nth(1, a0)))
                if al_eq(head(a0), sym("imm-type"))
                else None
            )
            if pairp(a0)
            else None
        )
        if al_equal(op, "l.alloca"):
            return (
                (
                    al_equal(xa_be_leaf_rw_dty(ins), "ptr") and
                    (
                        pairp(a0) and
                        (
                            al_eq(head(a0), sym("imm-i")) and
                            (
                                numberp(nth(1, a0)) and
                                (
                                    al_bool((not f64p(nth(1, a0)))) and
                                    (al_bool((nth(1, a0) >= 1)) and al_bool((nth(1, a0) <= 2048)))
                                )
                            )
                        )
                    )
                )
                if al_truthy(ref.get("has-alloca"))
                else None
            )
        elif (al_equal(op, "l.load") or al_equal(op, "l.store")):
            return (
                (xa_be_leaf_ub_alloca_mem_ok_p(ref, an, bn, ins) if al_truthy(ity) else None)
                if al_truthy(ref.get("has-alloca"))
                else None
            )
        elif (al_equal(op, "l.loadx") or al_equal(op, "l.storex")):
            return (
                (
                    (
                        xa_be_leaf_ub_alloca_mem_ok_p(ref, an, bn, ins)
                        if al_truthy((lambda idx: (pairp(idx) and al_eq(head(idx), sym("imm-i"))))(xa_be_leaf_rw_arg(ins, 2)))
                        else None
                    )
                    if al_truthy(ity)
                    else None
                )
                if al_truthy(ref.get("has-alloca"))
                else None
            )
        else:
            return None

# True when ins is a read-only integer load (`i8`/`i16`/`i32`/`i64`, never FP, never stores) from `ptr-raw`,
# bounds-proven `.rodata`, or bounds-proven `l.alloca`: replayable strictly ahead of per-site `R8e` cold-error
# bailouts (never ahead of strict `R6`/`R8`/`R9g` bailouts).
def xa_be_leaf_rw_ro_load_p(ref, an, bn, ins):
    op = xa_be_leaf_rw_op(ins)
    a0 = xa_be_leaf_rw_arg(ins, 0)
    return (
        (
            (
                (
                    al_or(
                        xa_be_leaf_ub_ptr_p(ref, xa_be_leaf_rw_arg(ins, 1)),
                        lambda: al_or(
                            (
                                (
                                    xa_be_leaf_ub_ro_val_p(ref, an, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1)))
                                    if (not (ref.get("ro") is None))
                                    else None
                                )
                                if (not al_eq(an, sym("fail")))
                                else None
                            ),
                            lambda: (
                                (xa_be_leaf_ub_alloca_mem_ok_p(ref, an, bn, ins) if al_truthy(ref.get("has-alloca")) else None)
                                if (not al_eq(an, sym("fail")))
                                else None
                            )
                        )
                    )
                    if al_truthy((
                        lambda ty:
                            (al_equal(ty, "i8") or (al_equal(ty, "i16") or (al_equal(ty, "i32") or al_equal(ty, "i64"))))
                    )(str(nth(1, a0))))
                    else None
                )
                if al_eq(head(a0), sym("imm-type"))
                else None
            )
            if pairp(a0)
            else None
        )
        if (al_equal(op, "l.load") or al_equal(op, "l.loadx"))
        else None
    )

# True when block b contains a NON_PRE instruction under `ref` (divisions are NON_PRE here; read-only module
# BigInt and `.rodata` LUT constants are side-effect-free in PRE).
def xa_be_leaf_rw_nonpre_blk_ref_p(ref, b):
    return xa_be_leaf_rw_any_nonpre_ref_p(ref, xa_be_leaf_rb_insts(b))

def xa_be_leaf_rw_any_nonpre_ref_p(ref, is_):
    if (is_ is None):
        return None
    elif (al_truthy(xa_be_leaf_rw_pre_inst_p(head(is_))) or
        al_truthy(xa_be_leaf_rw_pre_big_p(ref, head(is_))) or
        al_truthy(xa_be_leaf_rw_pre_ro_p(ref, head(is_)))):
        return xa_be_leaf_rw_any_nonpre_ref_p(ref, tail(is_))
    else:
        return True

# True when block bn contains a NON_PRE instruction under analysis an: a 64-bit integer division (`l.sdiv`/`l.srem`/
# `l.udiv`/`l.urem`) is replayable in PRE ONLY when it already has a re-derived W1/W2 nonzero divisor witness
# (every idiv is either guarded or has a proven non-INT64_MIN dividend, and the MIR re-verifies every division `#DE`-free);
# proven private `l.alloca` and immutable `.rodata` LUT accesses are also replayable in PRE.
def xa_be_leaf_rw_nonpre_blk_at_p(ref, an, bn, b):
    return xa_be_leaf_rw_any_nonpre_at_p(ref, an, bn, xa_be_leaf_rb_insts(b))

def xa_be_leaf_rw_any_nonpre_at_p(ref, an, bn, is_):
    if (is_ is None):
        return None
    elif (al_truthy(xa_be_leaf_rw_pre_inst_p(head(is_))) or
        al_truthy(xa_be_leaf_rw_pre_big_p(ref, head(is_))) or
        al_truthy(xa_be_leaf_rw_pre_ro_p(ref, head(is_))) or
        al_truthy(xa_be_leaf_rw_pre_mem_p(ref, an, bn, head(is_)))):
        return xa_be_leaf_rw_any_nonpre_at_p(ref, an, bn, tail(is_))
    elif ((not al_eq(an, sym("fail"))) and (not (xa_be_leaf_rw_div_wit(ref, an, bn, head(is_)) is None))):
        return xa_be_leaf_rw_any_nonpre_at_p(ref, an, bn, tail(is_))
    else:
        return True

# Indexed variant of `nonpre-blk-at-p` (`wr-p = t` also permits read-only integer foreign loads for `R8e`).
def xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, wr_p, bn, is_):
    if (is_ is None):
        return None
    elif (al_truthy(xa_be_leaf_rw_pre_inst_p(head(is_))) or
        al_truthy(xa_be_leaf_rw_pre_big_p(ref, head(is_))) or
        al_truthy(xa_be_leaf_rw_pre_ro_p(ref, head(is_))) or
        al_truthy(xa_be_leaf_rw_pre_mem_p(ref, an, bn, head(is_))) or
        (al_truthy(wr_p) and al_truthy(xa_be_leaf_rw_ro_load_p(ref, an, bn, head(is_))))):
        return xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, wr_p, bn, tail(is_))
    elif ((not al_eq(an, sym("fail"))) and
        (not (xa_be_leaf_rw_div_wit_wm(ref, an, wm, bn, head(is_)) is None))):
        return xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, wr_p, bn, tail(is_))
    else:
        return True

# True when any instruction of ref is a 64-bit integer division (`l.sdiv`/`l.srem`/`l.udiv`/`l.urem`).
def xa_be_leaf_rw_has_div_p(ref):
    return xa_be_leaf_rw_has_div_ns(ref, ref.get("order"))

def xa_be_leaf_rw_has_div_ns(ref, ns):
    if (ns is None):
        return None
    elif al_truthy(xa_be_leaf_rw_has_div_is(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref, head(ns))))):
        return True
    else:
        return xa_be_leaf_rw_has_div_ns(ref, tail(ns))

def xa_be_leaf_rw_has_div_is(is_):
    if (is_ is None):
        return None
    elif al_truthy((
        lambda o:
            (
                al_equal(o, "l.sdiv") or
                (al_equal(o, "l.srem") or (al_equal(o, "l.udiv") or al_equal(o, "l.urem")))
            )
    )(xa_be_leaf_rw_op(head(is_)))):
        return True
    else:
        return xa_be_leaf_rw_has_div_is(tail(is_))

# Incremental use-count map `ssa-name -> count` across all instructions and terminators of ref (O(1) lookup).
def xa_be_leaf_rw_use_counts(ref):
    return ref.get("uc")

# Incremental incoming CFG reference count map `blk-name -> count` across all terminators of ref (O(1) lookup).
def xa_be_leaf_rw_pred_counts(ref):
    return ref.get("pc")

# Conservative cached `touched-effect` map `(ref1 . tm)` (`wr-p = nil`: strict Theorem-2 PRE; `wr-p = t`: read-only
# `wr-touched` for `R8e` terminal cold-error outlining, permitting read-only integer foreign loads).
def xa_be_leaf_rw_touched_core(ref, wr_p):
    if ((not al_truthy(wr_p)) and (not (ref.get("tch") is None))):
        return cons(ref, ref.get("tch"))
    else:
        div_p = xa_be_leaf_rw_has_div_p(ref)
        need_an = (
            div_p
            if al_truthy(div_p)
            else al_or(ref.get("has-alloca"), lambda: al_bool((not (ref.get("ro") is None))))
        )
        ra = (xa_be_leaf_rw_an(ref) if al_truthy(need_an) else cons(ref, None))
        ref1 = head(ra)
        an = tail(ra)
        wm = (
            xa_be_leaf_rw_w2_index(ref1, an)
            if (al_truthy(div_p) and (not al_eq(an, sym("fail"))))
            else None
        )
        seed = xa_be_leaf_rw_touched_seed(ref1, an, wm, wr_p, ref1.get("order"), {}, None)
        tm = xa_be_leaf_rw_touched_bfs(ref1, tail(seed), head(seed))
        return cons((ref1 if al_truthy(wr_p) else map_put(map_put(ref1, "tch", tm), "tch-stale", None)), tm)

def xa_be_leaf_rw_touched_res(ref):
    return xa_be_leaf_rw_touched_core(ref, None)

def xa_be_leaf_rw_touched(ref):
    return tail(xa_be_leaf_rw_touched_core(ref, None))

def xa_be_leaf_rw_touched_seed(ref, an, wm, wr_p, ns, tm, wl):
    if (ns is None):
        return cons(tm, wl)
    else:
        bn = head(ns)
        b = xa_be_leaf_rw_blk(ref, bn)
        np = (xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, True, bn, xa_be_leaf_rb_insts(b)) if al_truthy(wr_p) else (xa_be_leaf_rw_nonpre_blk_ref_p(ref, b) if (an is None) else xa_be_leaf_rw_any_nonpre_wm_p(ref, an, wm, None, bn, xa_be_leaf_rb_insts(b))))
        if al_truthy(np):
            st = xa_be_leaf_rw_push_succs(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), tm, wl)
            return xa_be_leaf_rw_touched_seed(ref, an, wm, wr_p, tail(ns), head(st), tail(st))
        else:
            return xa_be_leaf_rw_touched_seed(ref, an, wm, wr_p, tail(ns), tm, wl)

def xa_be_leaf_rw_touched_bfs(ref, wl, tm):
    if (wl is None):
        return tm
    else:
        b = xa_be_leaf_rw_blk(ref, head(wl))
        st = (
            xa_be_leaf_rw_push_succs(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), tm, tail(wl))
            if al_truthy(b)
            else cons(tm, tail(wl))
        )
        return xa_be_leaf_rw_touched_bfs(ref, tail(st), head(st))

def xa_be_leaf_rw_push_succs(rs, tm, wl):
    if (rs is None):
        return cons(tm, wl)
    else:
        t0 = nth(1, head(rs))
        if (t0 in tm):
            return xa_be_leaf_rw_push_succs(tail(rs), tm, wl)
        else:
            return xa_be_leaf_rw_push_succs(tail(rs), map_put(tm, t0, True), cons(t0, wl))

# True when a `(trap "leaf_bail")` terminator tm is in its canonical form (kind operand only, no extra operands).
def xa_be_leaf_rw_bail_term_p(tm):
    return (
        al_equal(str(xa_air_term_op(tm)), "trap") and
        (
            al_equal(xa_air_v_trap_kind_norm(head(xa_air_term_args(tm))), "leaf_bail") and
            al_bool((tail(xa_air_term_args(tm)) is None))
        )
    )

# The canonical bailout terminator.
def xa_be_leaf_rw_bail_term():
    return xa_air_mk_term("trap", [[sym("imm-str"), "leaf_bail"]], None, None)

# Rename every destination and block parameter of block b with suffix sfx, returning the renamed block.
def xa_be_leaf_rw_rename_blk(b, sfx):
    names = xa_append_fast(
        xa_be_x64_leaf_names(xa_be_leaf_rb_params(b), None),
        xa_be_leaf_rw_blk_dsts(xa_be_leaf_rb_insts(b), None)
    )
    b1 = xa_be_leaf_rb_mk((xa_be_leaf_rb_name(b) + sfx), xa_be_leaf_rw_rename_ps(xa_be_leaf_rb_params(b), sfx), xa_be_leaf_rw_rename_is(xa_be_leaf_rb_insts(b), sfx), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b))
    return xa_be_leaf_rw_rename_uses(b1, names, sfx)

def xa_be_leaf_rw_blk_dsts(is_, acc):
    if (is_ is None):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_blk_dsts(tail(is_), xa_rev_prepend(xa_be_x64_leaf_names(xa_air_inst_dsts(head(is_)), None), acc))

def xa_be_leaf_rw_rename_ps(ps, sfx):
    return xa_be_leaf_rw_rename_ps_acc(ps, sfx, None)

def xa_be_leaf_rw_rename_ps_acc(ps, sfx, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_rename_ps_acc(tail(ps), sfx, cons(cons((head(head(ps)) + sfx), tail(head(ps))), acc))

def xa_be_leaf_rw_rename_is(is_, sfx):
    return xa_be_leaf_rw_rename_is_acc(is_, sfx, None)

def xa_be_leaf_rw_rename_is_acc(is_, sfx, acc):
    if (is_ is None):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_rename_is_acc(tail(is_), sfx, cons(
            xa_air_mk_inst(
                xa_be_leaf_rw_rename_ps(xa_air_inst_dsts(head(is_)), sfx),
                xa_air_inst_op(head(is_)),
                xa_air_inst_args(head(is_)),
                xa_air_inst_facts(head(is_)),
                xa_air_inst_src(head(is_)),
                xa_air_inst_attrs(head(is_))
            ),
            acc
        ))

def xa_be_leaf_rw_rename_uses(b, names, sfx):
    if (names is None):
        return b
    else:
        o = [sym("var"), (head(names) + sfx)]
        return xa_be_leaf_rw_rename_uses(xa_be_leaf_rb_mk(xa_be_leaf_rb_name(b), xa_be_leaf_rb_params(b), xa_be_leaf_rw_subst_is(xa_be_leaf_rb_insts(b), head(names), o, None), xa_be_leaf_rw_subst_term(xa_be_leaf_rb_term(b), head(names), o), xa_be_leaf_rb_attrs(b)), tail(names), sfx)

# True when SSA name nm is never read outside block bn (O(1) via incremental `useb` index: dead when absent from
# `useb`, or strictly local when `useb[nm]` has exactly one entry, `bn`).
def xa_be_leaf_rw_local_name_p(ub, bn, nm):
    bm = (ub.get(nm) if (nm in ub) else None)
    return (al_bool((bm is None)) or (al_bool(al_num_eq(al_len(bm), 1)) and al_bool((bn in bm))))

def xa_be_leaf_rw_local_names_p(ref, bn, names):
    return xa_be_leaf_rw_local_names_ub(ref.get("useb"), bn, names)

def xa_be_leaf_rw_local_names_ub(ub, bn, names):
    if (names is None):
        return True
    elif al_truthy(xa_be_leaf_rw_local_name_p(ub, bn, head(names))):
        return xa_be_leaf_rw_local_names_ub(ub, bn, tail(names))
    else:
        return None

# True when no value defined in block b (parameter or destination) is read outside b (O(D) via O(1) `useb` lookups,
# zero intermediate list allocation, and early exit on the first escaping def).
def xa_be_leaf_rw_local_defs_p(ref, b):
    ub = ref.get("useb")
    bn = xa_be_leaf_rb_name(b)
    return (
        xa_be_leaf_rw_local_is_p(ub, bn, xa_be_leaf_rb_insts(b))
        if al_truthy(xa_be_leaf_rw_local_ps_p(ub, bn, xa_be_leaf_rb_params(b)))
        else None
    )

def xa_be_leaf_rw_local_ps_p(ub, bn, ps):
    if (ps is None):
        return True
    elif al_truthy(xa_be_leaf_rw_local_name_p(ub, bn, xa_air_v_param_name(head(ps)))):
        return xa_be_leaf_rw_local_ps_p(ub, bn, tail(ps))
    else:
        return None

def xa_be_leaf_rw_local_ds_p(ub, bn, ds):
    if (ds is None):
        return True
    elif al_truthy(xa_be_leaf_rw_local_name_p(ub, bn, xa_air_v_dst_name(head(ds)))):
        return xa_be_leaf_rw_local_ds_p(ub, bn, tail(ds))
    else:
        return None

def xa_be_leaf_rw_local_is_p(ub, bn, is_):
    if (is_ is None):
        return True
    elif al_truthy(xa_be_leaf_rw_local_ds_p(ub, bn, xa_air_inst_dsts(head(is_)))):
        return xa_be_leaf_rw_local_is_p(ub, bn, tail(is_))
    else:
        return None

# (R0) Split a shared `("cold")` block bn with multiple incoming references into one private copy per reference,
# each repeating the original body exactly (SSA names suffixed `__e<k>`), placed at bn's position.
def xa_be_leaf_rw_r0(ref, bn):
    b = xa_be_leaf_rw_blk(ref, bn)
    rs = (xa_be_leaf_rw_refs_to(ref, bn) if al_truthy(b) else None)
    if ((b is None) or
        (not al_truthy(xa_be_leaf_rw_cold_p(b))) or
        (xa_list_len(rs) < 2) or
        al_equal(bn, head(ref.get("order"))) or
        (not al_truthy(xa_be_leaf_rw_local_defs_p(ref, b)))):
        return sym("fail")
    else:
        return xa_be_leaf_rw_r0_copies(ref, b, rs, 0, None)

def xa_be_leaf_rw_r0_copies(ref, b, rs, k, names):
    if (rs is None):
        ord = xa_be_leaf_rw_splice(ref.get("order"), xa_be_leaf_rb_name(b), reverse(names))
        return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(map_put(xa_be_leaf_rw_del_blk(ref, xa_be_leaf_rb_name(b)), "order", ord), [sym("r0"), xa_be_leaf_rb_name(b), reverse(names)]))
    else:
        sfx = ("__e" + str(k))
        c = xa_be_leaf_rw_rename_blk(b, sfx)
        if al_truthy(xa_be_leaf_rw_blk(ref, xa_be_leaf_rb_name(c))):
            return sym("fail")
        else:
            return xa_be_leaf_rw_r0_copies(xa_be_leaf_rw_retarget(xa_be_leaf_rw_put_blk(ref, c), nth(0, head(rs)), nth(1, head(rs)), xa_be_leaf_rb_name(c)), b, tail(rs), al_wrap((k + 1)), cons(xa_be_leaf_rb_name(c), names))

def xa_be_leaf_rw_splice(order, bn, names):
    return xa_be_leaf_rw_splice_acc(order, bn, names, None)

def xa_be_leaf_rw_splice_acc(order, bn, names, acc):
    if (order is None):
        return reverse(acc)
    elif al_equal(head(order), bn):
        return xa_rev_prepend(acc, xa_append_fast(names, tail(order)))
    else:
        return xa_be_leaf_rw_splice_acc(tail(order), bn, names, cons(head(order), acc))

# (R1) Fold the `br` of block bn to a `jump` on a b1 proved constant in the post-fixpoint of the CURRENT ref (or by a
# dominating loop-versioning non-overflow sum bound for `p + i > 0`), then prune unreachable blocks via a CFG walk.
# Keeps cached `an` valid within the current round (dead edges pruned) and clears cached `tch` so subsequent R8 sees
# newly-untouched blocks immediately.
def xa_be_leaf_rw_r1(ref, bn):
    ra = xa_be_leaf_rw_an(ref)
    ref1 = head(ra)
    an = tail(ra)
    b = xa_be_leaf_rw_blk(ref1, bn)
    bi = (None if (al_eq(an, sym("fail")) or (b is None)) else xa_be_leaf_iv_bidx(an, bn))
    d0 = (
        xa_be_leaf_iv_decision(an, bi)
        if (al_truthy(bi) and al_equal(xa_be_leaf_rw_top(b), "br"))
        else None
    )
    d = (
        sym("true")
        if ((d0 is None) and
            al_truthy(bi) and
            al_equal(xa_be_leaf_rw_top(b), "br") and
            al_truthy(xa_be_leaf_rw_r1_dom_sum_p(ref1, an, bi, bn, b)))
        else d0
    )
    if (d is None):
        return sym("fail")
    else:
        ta = xa_air_term_args(xa_be_leaf_rb_term(b))
        keep = (nth(1, ta) if al_eq(d, sym("true")) else nth(2, ta))
        tm = xa_air_mk_term(
            "jump",
            [keep],
            xa_air_term_src(xa_be_leaf_rb_term(b)),
            xa_air_term_attrs(xa_be_leaf_rb_term(b))
        )
        return xa_be_leaf_iv_puts(
            xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_set_term(ref1, bn, tm), [sym("r1"), bn, d])),
            ["tch", None, "tch-stale", None]
        )

# (R1b) Constant-BigInt comparison collapse at block hn: checks structural `H -> (F, C)` + `bigs` match FIRST
# before computing/reading the post-fixpoint `an` to prove `Z(x) == true`.
def xa_be_leaf_rw_r1b(ref, hn):
    bigs = ref.get("bigs")
    m = (xa_be_leaf_rw_r1b_match(ref, bigs, hn) if (mapp(bigs) and (al_len(bigs) > 0)) else None)
    if (m is None):
        return sym("fail")
    else:
        ra = xa_be_leaf_rw_an(ref)
        ref1 = head(ra)
        an = tail(ra)
        xn = nth(3, m)
        if (al_eq(an, sym("fail")) or
            (not al_truthy(xa_be_leaf_iv_z(xa_be_leaf_rw_av(an, hn, [sym("var"), xn]))))):
            return sym("fail")
        else:
            keep = nth(0, m)
            sw = nth(1, m)
            sym_2 = nth(2, m)
            r1 = xa_be_leaf_rw_set_term(ref1, hn, xa_air_mk_term("jump", [keep], None, None))
            r2 = xa_be_leaf_rw_prune(r1)
            r3 = xa_be_leaf_rw_sweep(r2, sw)
            return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, [sym("r1b"), hn, sym_2]))

# True when every instruction in list is is pure.
def xa_be_leaf_rw_all_pure_p(is_):
    if (is_ is None):
        return True
    elif al_truthy(xa_be_leaf_rw_pure_p(head(is_))):
        return xa_be_leaf_rw_all_pure_p(tail(is_))
    else:
        return None

# Exact boolean result of comparing any 61-bit fixnum `x in [-2^60, 2^60 - 1]` against exact BigInt B outside that range.
def xa_be_leaf_rw_big_cmp_eval(rtsym, bval, swapped):
    bpos = al_bool((bval > 1152921504606846975))
    if al_equal(rtsym, "rt_b_num_eq"):
        return None
    elif (al_equal(rtsym, "rt_b_lt") or al_equal(rtsym, "rt_b_le")):
        if al_truthy(swapped):
            return al_bool((not al_truthy(bpos)))
        else:
            return bpos
    elif (al_equal(rtsym, "rt_b_gt") or al_equal(rtsym, "rt_b_ge")):
        if al_truthy(swapped):
            return bpos
        else:
            return al_bool((not al_truthy(bpos)))
    else:
        return None

# Structural match of the R1b constant-BigInt comparison diamond headed by hn: `(keep-bref sweep-names sym xname)` or nil.
def xa_be_leaf_rw_r1b_match(ref, bigs, hn):
    hb = xa_be_leaf_rw_blk(ref, hn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(hb))
        if (al_truthy(hb) and al_equal(xa_be_leaf_rw_top(hb), "br"))
        else None
    )
    c = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
    fn = (nth(1, nth(1, ta)) if al_truthy(ta) else None)
    cn = (nth(1, nth(2, ta)) if al_truthy(ta) else None)
    fb = (xa_be_leaf_rw_blk(ref, fn) if al_truthy(fn) else None)
    cb = (xa_be_leaf_rw_blk(ref, cn) if al_truthy(cn) else None)
    if (not (al_truthy(c) and
        al_truthy(fb) and
        al_truthy(cb) and
        (not al_equal(fn, cn)) and
        (nth(2, nth(1, ta)) is None) and
        (nth(2, nth(2, ta)) is None) and
        al_truthy(xa_be_leaf_rw_cold_p(cb)) and
        al_num_eq(xa_list_len(xa_be_leaf_rb_insts(cb)), 3) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, fn, hn, 1)) and
        al_truthy(xa_be_leaf_rw_single_entry_p(ref, cn, hn, 2)) and
        al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(fb))) and
        al_truthy(xa_be_leaf_rw_local_defs_p(ref, fb)) and
        al_truthy(xa_be_leaf_rw_local_defs_p(ref, cb)))):
        return None
    else:
        cis = xa_be_leaf_rb_insts(cb)
        ctm = xa_be_leaf_rb_term(cb)
        cta = (xa_air_term_args(ctm) if al_equal(xa_be_leaf_rw_top(cb), "br") else None)
        i0 = (nth(0, cis) if al_truthy(cta) else None)
        i1 = (nth(1, cis) if al_truthy(i0) else None)
        i2 = (nth(2, cis) if al_truthy(i0) else None)
        rts = (xa_be_leaf_rw_rt_sym(i0) if al_truthy(i0) else "")
        c_ok = (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_be_leaf_rw_var_p(head(cta), xa_be_leaf_rw_d0(i2))
                                    if al_truthy(al_or(
                                        (
                                            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i2, 1), 7)
                                            if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i2, 0), xa_be_leaf_rw_d0(i1)))
                                            else None
                                        ),
                                        lambda: (
                                            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i2, 0), 7)
                                            if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i2, 1), xa_be_leaf_rw_d0(i1)))
                                            else None
                                        )
                                    ))
                                    else None
                                )
                                if al_equal(xa_be_leaf_rw_op(i2), "l.ne")
                                else None
                            )
                            if al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i1, 0), xa_be_leaf_rw_d0(i0)))
                            else None
                        )
                        if al_equal(xa_be_leaf_rw_op(i1), "l.val.bits")
                        else None
                    )
                    if al_num_eq(xa_list_len(xa_air_inst_args(i0)), 3)
                    else None
                )
                if (al_equal(rts, "rt_b_lt") or
                    al_equal(rts, "rt_b_le") or
                    al_equal(rts, "rt_b_gt") or
                    al_equal(rts, "rt_b_ge") or
                    al_equal(rts, "rt_b_num_eq"))
                else None
            )
            if al_truthy(i0)
            else None
        )
        a1 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i0, 1)) if al_truthy(c_ok) else None)
        a2 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i0, 2)) if al_truthy(c_ok) else None)
        k1 = (xa_be_leaf_rw_r1b_big_sym(ref, bigs, a1) if al_truthy(a1) else None)
        k2 = (xa_be_leaf_rw_r1b_big_sym(ref, bigs, a2) if al_truthy(a2) else None)
        sw = (al_bool((k2 is None)) if al_truthy(k1) else None)
        kn = (a2 if (al_truthy(k2) and (k1 is None)) else (a1 if al_truthy(sw) else None))
        sym_2 = (k2 if (al_truthy(k2) and (k1 is None)) else (k1 if al_truthy(sw) else None))
        xn = (a1 if (al_truthy(k2) and (k1 is None)) else (a2 if al_truthy(sw) else None))
        swp = (
            xa_be_leaf_rw_r1b_tag_chain(ref, c, kn)
            if (al_truthy(kn) and al_truthy(xn) and al_equal(xa_be_leaf_rw_ty(ref, xn), "val"))
            else None
        )
        if (swp is None):
            return None
        else:
            return [
                (
                    nth(1, cta)
                    if al_truthy(xa_be_leaf_rw_big_cmp_eval(rts, bigs.get(sym_2), sw))
                    else nth(2, cta)
                ),
                xa_append_fast(swp, [kn]),
                sym_2,
                xn
            ]

# Immutable module BigInt symbol of `(h.const (data sym))` value vn when `bigs[sym]` is outside 61-bit fixnum range.
def xa_be_leaf_rw_r1b_big_sym(ref, bigs, vn):
    hi = xa_be_leaf_rw_dop(ref, vn, "h.const")
    a0 = (
        xa_be_leaf_rw_arg(hi, 0)
        if (al_truthy(hi) and al_equal(xa_be_leaf_rw_dty(hi), "val"))
        else None
    )
    sym_2 = (str(nth(1, a0)) if (pairp(a0) and al_eq(head(a0), sym("imm-data"))) else None)
    bv = (bigs.get(sym_2) if (al_truthy(sym_2) and (sym_2 in bigs)) else None)
    if (numberp(bv) and (not f64p(bv)) and (not al_truthy(xa_be_leaf_iv_fix_p(bv)))):
        return sym_2
    else:
        return None

# Verify `c = (l.eq (l.and (l.or _ wk | wk) 7) 0)` where `wk = (l.val.bits kn)`: returns dead chain names or nil.
def xa_be_leaf_rw_r1b_tag_chain(ref, c, kn):
    ci = xa_be_leaf_rw_dop(ref, c, "l.eq")
    tv = (None if (ci is None) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0)) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0)) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 1)) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 0), 0)) else None)))
    ti = xa_be_leaf_rw_dop(ref, tv, "l.and")
    mv = (None if (ti is None) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0)) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7)) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 1)) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 0), 7)) else None)))
    oi = xa_be_leaf_rw_dop(ref, mv, "l.or")
    wk = (mv if (al_truthy(mv) and al_truthy(xa_be_leaf_rw_word_of_p(ref, mv, kn))) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)) if (al_truthy(oi) and
        al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)), kn))) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)) if (al_truthy(oi) and
        al_truthy(xa_be_leaf_rw_word_of_p(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)), kn))) else None)))
    if al_truthy(wk):
        return [c, tv, mv, wk]
    else:
        return None

# (R1bt) Constant-BigInt tag-6 non-fixnum branch fold at block hn: any `(br c T F)` where `c` is
# `(l.eq (l.and (l.or _ wk | wk) 7) 0)` and `wk = (l.val.bits kn)` for an immutable out-of-fixnum module BigInt
# constant `kn` (`bigs[sym]`) is unconditionally false (tag 6 sets bits 1..2), so `hn` folds to `(jump F)`.
def xa_be_leaf_rw_r1bt(ref, hn):
    bigs = ref.get("bigs")
    hb = (xa_be_leaf_rw_blk(ref, hn) if (mapp(bigs) and (al_len(bigs) > 0)) else None)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(hb))
        if (al_truthy(hb) and al_equal(xa_be_leaf_rw_top(hb), "br"))
        else None
    )
    c = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
    m = (xa_be_leaf_rw_r1bt_match(ref, bigs, c) if al_truthy(c) else None)
    if (m is None):
        return sym("fail")
    else:
        r1 = xa_be_leaf_rw_set_term(ref, hn, xa_air_mk_term("jump", [nth(2, ta)], None, None))
        r2 = xa_be_leaf_rw_prune(r1)
        r3 = xa_be_leaf_rw_sweep(r2, tail(m))
        return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, [sym("r1bt"), hn, head(m)]))

def xa_be_leaf_rw_r1bt_match(ref, bigs, c):
    ci = xa_be_leaf_rw_dop(ref, c, "l.eq")
    tv = (None if (ci is None) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0)) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0)) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 1)) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 0), 0)) else None)))
    ti = xa_be_leaf_rw_dop(ref, tv, "l.and")
    mv = (None if (ti is None) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0)) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7)) else (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 1)) if al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 0), 7)) else None)))
    oi = xa_be_leaf_rw_dop(ref, mv, "l.or")
    hit = (None if (mv is None) else (cons(mv, xa_be_leaf_rw_r1bt_word(ref, bigs, mv)) if al_truthy(xa_be_leaf_rw_r1bt_word(ref, bigs, mv)) else (cons(
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)),
        xa_be_leaf_rw_r1bt_word(ref, bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)))
    ) if (al_truthy(oi) and
        al_truthy(xa_be_leaf_rw_r1bt_word(ref, bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0))))) else (cons(
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)),
        xa_be_leaf_rw_r1bt_word(ref, bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)))
    ) if (al_truthy(oi) and
        al_truthy(xa_be_leaf_rw_r1bt_word(ref, bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1))))) else None))))
    if al_truthy(hit):
        return cons(tail(tail(hit)), [c, tv, mv, head(hit), head(tail(hit))])
    else:
        return None

def xa_be_leaf_rw_r1bt_word(ref, bigs, w):
    wi = xa_be_leaf_rw_dop(ref, w, "l.val.bits")
    kn = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(wi, 0)) if al_truthy(wi) else None)
    sym_2 = (xa_be_leaf_rw_r1b_big_sym(ref, bigs, kn) if al_truthy(kn) else None)
    if al_truthy(sym_2):
        return cons(kn, sym_2)
    else:
        return None

# (R2) Invariant I1 sandbox fold at the `br` of block bn: ONLY `(l.tc.load i64 sandbox) == 2 -> false` and
# `!= 2 -> true` (never `== 0`, `== 3`, or a bare value use), deleting the compare and, when its only use was that
# compare, the then-dead `l.tc.load`.
def xa_be_leaf_rw_r2(ref, bn):
    b = xa_be_leaf_rw_blk(ref, bn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(b))
        if (al_truthy(b) and al_equal(xa_be_leaf_rw_top(b), "br"))
        else None
    )
    cn = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
    ci = (xa_be_leaf_rw_dinst(ref, cn) if al_truthy(cn) else None)
    cop = (xa_be_leaf_rw_op(ci) if al_truthy(ci) else "")
    tn = (xa_be_leaf_rw_sb_operand(ref, ci) if al_truthy(ci) else None)
    if ((tn is None) or
        (not (al_equal(cop, "l.eq") or al_equal(cop, "l.ne"))) or
        (not al_num_eq(xa_be_leaf_rw_nuses(ref, cn), 1))):
        return sym("fail")
    else:
        keep = (nth(2, ta) if al_equal(cop, "l.eq") else nth(1, ta))
        r1 = xa_be_leaf_rw_set_term(ref, bn, xa_air_mk_term("jump", [keep], xa_air_term_src(xa_be_leaf_rb_term(b)), None))
        r2 = xa_be_leaf_rw_del_def(r1, cn, sym("r2"))
        r3 = (xa_be_leaf_rw_del_def(r2, tn, sym("r2")) if al_num_eq(xa_be_leaf_rw_nuses(r2, tn), 0) else r2)
        return xa_be_leaf_rw_dirty(xa_be_leaf_rw_prune(xa_be_leaf_rw_log(r3, [sym("r2"), bn])))

# (R2z) Invariant I1 sandbox fold on a zext'd compare `z = (l.zext i64 (l.eq|l.ne (l.tc.load i64 sandbox) 2))`
# (emitted by `-O2` loop versioning): `== 2 -> 0`, `!= 2 -> 1`, deleting z, the compare, and the then-dead `l.tc.load`.
def xa_be_leaf_rw_r2z(ref, zn):
    zi = xa_be_leaf_rw_dop(ref, zn, "l.zext")
    zas = (xa_air_inst_args(zi) if al_truthy(zi) else None)
    cn = (
        xa_be_leaf_rw_vname(nth(1, zas))
        if (al_truthy(zi) and
            al_equal(xa_be_leaf_rw_dty(zi), "i64") and
            al_num_eq(xa_list_len(zas), 2) and
            pairp(head(zas)) and
            al_eq(head(head(zas)), sym("imm-type")) and
            al_equal(str(nth(1, head(zas))), "i64"))
        else None
    )
    ci = (xa_be_leaf_rw_dinst(ref, cn) if al_truthy(cn) else None)
    cop = (xa_be_leaf_rw_op(ci) if al_truthy(ci) else "")
    tn = (xa_be_leaf_rw_sb_operand(ref, ci) if al_truthy(ci) else None)
    if ((tn is None) or
        (not (al_equal(cop, "l.eq") or al_equal(cop, "l.ne"))) or
        (not al_num_eq(xa_be_leaf_rw_nuses(ref, cn), 1))):
        return sym("fail")
    else:
        imm = [sym("imm-i"), (0 if al_equal(cop, "l.eq") else 1)]
        r1 = xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(ref, zn, imm), zn, sym("r2"))
        r2 = xa_be_leaf_rw_del_def(r1, cn, sym("r2"))
        r3 = (xa_be_leaf_rw_del_def(r2, tn, sym("r2")) if al_num_eq(xa_be_leaf_rw_nuses(r2, tn), 0) else r2)
        return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, [sym("r2z"), zn]))

# Name of the `(l.tc.load (type i64) (sym sandbox))` operand of compare ci against the immediate 2, else nil.
def xa_be_leaf_rw_sb_operand(ref, ci):
    as_ = xa_air_inst_args(ci)
    a = (head(as_) if pairp(as_) else None)
    b = (nth(1, as_) if (pairp(as_) and pairp(tail(as_))) else None)
    vn = (xa_be_leaf_rw_vname(a) if (al_truthy(xa_be_leaf_rw_vname(a)) and al_equal(b, [sym("imm-i"), 2])) else (xa_be_leaf_rw_vname(b) if (al_truthy(xa_be_leaf_rw_vname(b)) and al_equal(a, [sym("imm-i"), 2])) else None))
    ti = (xa_be_leaf_rw_dinst(ref, vn) if al_truthy(vn) else None)
    if (al_truthy(ti) and
        al_equal(xa_be_leaf_rw_op(ti), "l.tc.load") and
        al_truthy(xa_be_leaf_rw_sb_load_p(ti))):
        return vn
    else:
        return None

def xa_be_leaf_rw_sb_load_p(ti):
    as_ = xa_air_inst_args(ti)
    return (
        al_equal(xa_be_leaf_rw_dty(ti), "i64") and
        (
            al_bool(al_num_eq(xa_list_len(as_), 2)) and
            (
                pairp(head(as_)) and
                (
                    al_eq(head(head(as_)), sym("imm-type")) and
                    (
                        al_equal(str(nth(1, head(as_))), "i64") and
                        (
                            pairp(nth(1, as_)) and
                            (al_eq(head(nth(1, as_)), sym("imm-sym")) and al_equal(str(nth(1, nth(1, as_))), "sandbox"))
                        )
                    )
                )
            )
        )
    )

# Positive purity whitelist (Sol R1 A2): the ONLY opcodes R10 and the transaction sweeps may delete once dead, and the
# only ones the Section 3.4 (b) effect trace omits. An opcode is pure only when it is listed here AND the AIR operation
# table (`xa-air-op-info`) gives it a zero effect mask, so an opcode whose AIR semantics allocate, read, write, trap,
# divide or synchronize (`l.xadd`, `l.cas`, `l.alloc.fill`, `l.sys`, `l.fence`, ...) and every unknown or future opcode
# is effectful. FP ops (status flags), `l.cvt.*` and `l.bitcast` stay effectful by design although their mask is 0.
def xa_be_leaf_rw_pure_op_p(op):
    return (
        (lambda oi: (pairp(oi) and al_equal(nth(4, oi), 0)))(xa_air_op_info(op))
        if al_truthy((
            True
            if al_equal(op, "h.const")
            else (
                True
                if al_equal(op, "l.tag")
                else (True if al_equal(op, "l.popcnt") else xa_be_leaf_rw_pre_op_p(op))
            )
        ))
        else None
    )

# Conservative effect classifier of the independent replay effect accounting (Section 3.4 (b)): every opcode outside
# the purity whitelist is traced (allocation, memory, TC, calls, divisions, FP, atomics, syscalls, unknown ops).
def xa_be_leaf_rw_effect_op_p(op):
    return al_bool((not al_truthy(xa_be_leaf_rw_pure_op_p(op))))

# True when ins is a pure instruction R10 may delete once dead (never an effect-traced op or a trap).
def xa_be_leaf_rw_pure_p(ins):
    return xa_be_leaf_rw_pure_op_p(xa_be_leaf_rw_op(ins))

# (R10) Delete the pure instruction defining nm when none of its destinations has a remaining use (O(1) `defm`/`uc`
# lookup plus O(I) instruction-list prefix rebuild via `del-def`). Preserves live values, CFG edges, and dominance
# (`an` stays valid); cached `tch` stays a conservative over-approximation (deleting a dead pure non-PRE `h.const` can
# leave a stale positive bit that only declines a subsequent R8 until round reset/invalidation, never falsely allows one).
def xa_be_leaf_rw_r10(ref, nm):
    ins = xa_be_leaf_rw_dinst(ref, nm)
    if ((ins is None) or
        (not al_truthy(xa_be_leaf_rw_pure_p(ins))) or
        (not al_truthy(xa_be_leaf_rw_all_dead_p(ref, xa_be_x64_leaf_names(xa_air_inst_dsts(ins), None))))):
        return sym("fail")
    else:
        return xa_be_leaf_rw_del_def(ref, nm, sym("r10"))

def xa_be_leaf_rw_all_dead_p(ref, ns):
    if (ns is None):
        return True
    elif al_num_eq(xa_be_leaf_rw_nuses(ref, head(ns)), 0):
        return xa_be_leaf_rw_all_dead_p(ref, tail(ns))
    else:
        return None

# (R10p) Prune unused parameter j of non-entry block bn together with the matching argument of EVERY incoming CFG
# reference, touching only predecessor blocks in `preds[bn]` (work scales with target parameter width plus the total
# inspected predecessor terminator and operand size, including multi-arm switches, not the whole CFG). Preserves
# live values, CFG edges, dominance, and conservative `an`/`tch`.
# (R10s) Substitute and remove all block parameters of non-entry block `bn` when it has exactly one incoming edge
# `(pbn slot args)` with `pbn != bn` (so `pbn` strictly dominates `bn` and every `args[j]` dominates all uses of `ps[j]`).
def xa_be_leaf_rw_r10s(ref, bn):
    b = xa_be_leaf_rw_blk(ref, bn)
    ps = (xa_be_leaf_rb_params(b) if al_truthy(b) else None)
    rs = (
        xa_be_leaf_rw_refs_to(ref, bn)
        if (al_truthy(ps) and (not al_equal(bn, head(ref.get("order")))))
        else None
    )
    if (not (pairp(rs) and
        (tail(rs) is None) and
        (not al_equal(nth(0, head(rs)), bn)) and
        al_num_eq(xa_list_len(nth(2, head(rs))), xa_list_len(ps)))):
        return sym("fail")
    else:
        pbn = nth(0, head(rs))
        as_ = nth(2, head(rs))
        r1 = xa_be_leaf_rw_r10s_subst(ref, ps, as_)
        r2 = (
            sym("fail")
            if al_eq(r1, sym("fail"))
            else xa_be_leaf_rw_r10s_drop(r1, pbn, bn, al_wrap((xa_list_len(ps) - 1)))
        )
        if al_eq(r2, sym("fail")):
            return sym("fail")
        else:
            return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r2, [sym("r10s"), bn]))

# Substitute each parameter of ps by its argument in as, checking and threading return provenance (`rp`) step by step
# as `xa-be-leaf-rw-r10m-subst` does: 'fail when a parameter's `rp` differs from its `var` argument's current one (so
# a kept unsigned `u64` join of R3 is never merged into its signed word, and one argument feeding two parameters of
# different `rp` fails at the second) or when a parameter with `rp` receives an immediate; otherwise the parameter's
# `rp` and `vb` marks carry over to the argument and the parameter's own `rp` entry is dropped.
def xa_be_leaf_rw_r10s_subst(ref, ps, as_):
    if ((ps is None) or (as_ is None)):
        return ref
    else:
        pn = xa_air_v_param_name(head(ps))
        an = xa_be_leaf_rw_vname(head(as_))
        rp = (ref.get("rp") if mapp(ref.get("rp")) else {})
        vb = ({} if (ref.get("vb") is None) else ref.get("vb"))
        prp = (rp.get(pn) if (pn in rp) else None)
        arp = (rp.get(an) if (al_truthy(an) and (an in rp)) else None)
        if ((al_truthy(prp) and (an is None)) or
            (al_truthy(prp) and al_truthy(arp) and (not al_eq(prp, arp)))):
            return sym("fail")
        else:
            r1 = xa_be_leaf_rw_subst(ref, pn, head(as_))
            m1 = (map_del((map_put(rp, an, prp) if (arp is None) else rp), pn) if al_truthy(prp) else rp)
            r2 = map_put(r1, "rp", m1)
            r3 = (map_put(r2, "vb", map_put(vb, an, True)) if (al_truthy(an) and (pn in vb)) else r2)
            return xa_be_leaf_rw_r10s_subst(r3, tail(ps), tail(as_))

def xa_be_leaf_rw_r10s_drop(ref, pbn, bn, j):
    if (j < 0):
        return ref
    else:
        b = xa_be_leaf_rw_blk(ref, bn)
        return xa_be_leaf_rw_r10s_drop(xa_be_leaf_rw_drop_arg_refs(xa_be_leaf_rw_put_blk(ref, xa_be_leaf_rb_mk(bn, xa_be_leaf_rw_drop_nth(xa_be_leaf_rb_params(b), j), xa_be_leaf_rb_insts(b), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b))), [pbn], bn, j), pbn, bn, al_wrap((j - 1)))

def xa_be_leaf_rw_r10p(ref, bn, j):
    b = xa_be_leaf_rw_blk(ref, bn)
    ps = (xa_be_leaf_rb_params(b) if al_truthy(b) else None)
    pn = (xa_air_v_param_name(nth(j, ps)) if (al_truthy(ps) and (j < xa_list_len(ps))) else None)
    if ((pn is None) or
        al_equal(bn, head(ref.get("order"))) or
        (not al_num_eq(xa_be_leaf_rw_nuses(ref, pn), 0))):
        return sym("fail")
    else:
        pr = ref.get("preds")
        pns = (map_keys(pr.get(bn)) if (bn in pr) else None)
        return xa_be_leaf_rw_log(xa_be_leaf_rw_drop_arg_refs(xa_be_leaf_rw_put_blk(ref, xa_be_leaf_rb_mk(bn, xa_be_leaf_rw_drop_nth(ps, j), xa_be_leaf_rb_insts(b), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b))), pns, bn, j), [sym("r10p"), bn, pn])

def xa_be_leaf_rw_drop_nth(xs, j):
    return xa_be_leaf_rw_drop_nth_acc(xs, j, None)

def xa_be_leaf_rw_drop_nth_acc(xs, j, acc):
    if (xs is None):
        return reverse(acc)
    elif al_num_eq(j, 0):
        return xa_rev_prepend(acc, tail(xs))
    else:
        return xa_be_leaf_rw_drop_nth_acc(tail(xs), al_wrap((j - 1)), cons(head(xs), acc))

def xa_be_leaf_rw_drop_arg_refs(ref, names, bn, j):
    if (names is None):
        return ref
    else:
        tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref, head(names)))
        return xa_be_leaf_rw_drop_arg_refs(xa_be_leaf_rw_set_term(ref, head(names), xa_air_mk_term(
            xa_air_term_op(tm),
            xa_be_leaf_rw_drop_arg_ops(xa_air_term_args(tm), bn, j),
            xa_air_term_src(tm),
            xa_air_term_attrs(tm)
        )), tail(names), bn, j)

def xa_be_leaf_rw_drop_arg_ops(os, bn, j):
    return xa_be_leaf_rw_drop_arg_acc(os, bn, j, None)

def xa_be_leaf_rw_drop_arg_acc(os, bn, j, acc):
    if (os is None):
        return reverse(acc)
    elif (pairp(head(os)) and al_eq(head(head(os)), sym("blk-ref")) and al_equal(nth(1, head(os)), bn)):
        return xa_be_leaf_rw_drop_arg_acc(tail(os), bn, j, cons([sym("blk-ref"), bn, xa_be_leaf_rw_drop_nth(nth(2, head(os)), j)], acc))
    elif (pairp(head(os)) and
        al_eq(head(head(os)), sym("sw-arm")) and
        pairp(nth(2, head(os))) and
        al_equal(nth(1, nth(2, head(os))), bn)):
        return xa_be_leaf_rw_drop_arg_acc(tail(os), bn, j, cons(
            [
                sym("sw-arm"),
                nth(1, head(os)),
                [sym("blk-ref"), bn, xa_be_leaf_rw_drop_nth(nth(2, nth(2, head(os))), j)]
            ],
            acc
        ))
    else:
        return xa_be_leaf_rw_drop_arg_acc(tail(os), bn, j, cons(head(os), acc))

# (R10m) Merge non-cold single-predecessor jump successor `tgt` into non-cold block `pn` when `pn` ends in
# `(jump tgt args)` (all block-arg values are `var`s so R6/R9 operand forms stay intact, `tgt != pn`, `tgt != entry`,
# `tgt` is non-cold and not a `trap` block, and `tgt`'s sole incoming CFG reference is `pn` slot 0). Eliminates
# trivial straight-line jump chains left behind by folded fixnum/FFI/sandbox guards before the post-unbox block cap.
def xa_be_leaf_rw_r10m(ref, pn):
    pb = xa_be_leaf_rw_blk(ref, pn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(pb))
        if (al_truthy(pb) and
            (not al_truthy(xa_be_leaf_rw_cold_p(pb))) and
            al_equal(xa_be_leaf_rw_top(pb), "jump"))
        else None
    )
    bref = (
        head(ta)
        if (pairp(ta) and pairp(head(ta)) and al_eq(head(head(ta)), sym("blk-ref")))
        else None
    )
    tgt = (nth(1, bref) if al_truthy(bref) else None)
    jargs = (nth(2, bref) if al_truthy(bref) else None)
    tb = (
        xa_be_leaf_rw_blk(ref, tgt)
        if (al_truthy(tgt) and (not al_equal(tgt, pn)) and (not al_equal(tgt, head(ref.get("order")))))
        else None
    )
    rs = (xa_be_leaf_rw_refs_to(ref, tgt) if al_truthy(tb) else None)
    tps = (xa_be_leaf_rb_params(tb) if al_truthy(tb) else None)
    cv = ref.get("conv")
    if (not (al_truthy(tb) and
        (not al_truthy(xa_be_leaf_rw_cold_p(tb))) and
        (not al_equal(xa_be_leaf_rw_top(tb), "trap")) and
        (not (mapp(cv) and ((pn in cv) or (tgt in cv)))) and
        pairp(rs) and
        (tail(rs) is None) and
        al_equal(nth(0, head(rs)), pn) and
        al_num_eq(nth(1, head(rs)), 0) and
        al_num_eq(xa_list_len(tps), xa_list_len(jargs)) and
        al_truthy(xa_be_leaf_rw_all_vars_p(jargs)) and
        (not al_truthy(xa_be_leaf_rw_names_any_p(jargs, xa_be_x64_leaf_names(tps, None)))))):
        return sym("fail")
    else:
        r1 = xa_be_leaf_rw_r10m_subst(ref, tps, jargs)
        if al_eq(r1, sym("fail")):
            return sym("fail")
        else:
            pb1 = xa_be_leaf_rw_blk(r1, pn)
            tb1 = xa_be_leaf_rw_blk(r1, tgt)
            mb = xa_be_leaf_rb_mk(pn, xa_be_leaf_rb_params(pb1), xa_append_fast(xa_be_leaf_rb_insts(pb1), xa_be_leaf_rb_insts(tb1)), xa_be_leaf_rb_term(tb1), xa_be_leaf_rb_attrs(pb1))
            r2 = map_put(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_del_blk(r1, tgt), mb), "order", xa_be_leaf_rw_list_rm(r1.get("order"), tgt))
            ex = r1.get("r8ncro-excl")
            r3 = (
                map_put(r2, "r8ncro-excl", map_put(map_put(ex, tgt, None), pn, True))
                if (mapp(ex) and al_truthy(ex.get(tgt)))
                else r2
            )
            return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, [sym("r10m"), pn, tgt]))

# True when every operand in os is a `(var nm)`.
def xa_be_leaf_rw_all_vars_p(os):
    if (os is None):
        return True
    elif al_truthy(xa_be_leaf_rw_vname(head(os))):
        return xa_be_leaf_rw_all_vars_p(tail(os))
    else:
        return None

# Substitute merged block parameters `tps` with their single-edge `var` arguments `jargs`, propagating `vb`/`rp`.
def xa_be_leaf_rw_r10m_subst(ref, tps, jargs):
    if (tps is None):
        return ref
    else:
        pnm = head(head(tps))
        anm = xa_be_leaf_rw_vname(head(jargs))
        rp = ref.get("rp")
        vb = ({} if (ref.get("vb") is None) else ref.get("vb"))
        prp = (rp.get(pnm) if (al_truthy(rp) and (pnm in rp)) else None)
        arp = (rp.get(anm) if (al_truthy(rp) and (anm in rp)) else None)
        if (al_truthy(prp) and al_truthy(arp) and (not al_eq(prp, arp))):
            return sym("fail")
        else:
            r1 = xa_be_leaf_rw_subst(ref, pnm, head(jargs))
            r2 = (map_put(r1, "rp", map_del(map_put(r1.get("rp"), anm, prp), pnm)) if al_truthy(prp) else r1)
            r3 = (map_put(r2, "vb", map_put(vb, anm, True)) if (pnm in vb) else r2)
            return xa_be_leaf_rw_r10m_subst(r3, tail(tps), tail(jargs))

# R8 footprint (Theorem 2 dead cold-boxing, Sol R1 A3, Sol R2-M1; Sections 3.4-3.5), checked over the WHOLE block:
# only PRE_OPS instructions and dead boxing (a fresh `l.alloc`, an `l.store` whose DESTINATION operand is such a box and
# whose type, offset and value operands name no box, an `l.tag` of a box) precede the single slow `call.rt`, which MUST
# be the block's LAST instruction, immediately before its `ret` / `jump` / `br` / `trap` terminator: no instruction,
# not even a pure one, follows the call. A block without a call must end in `trap`. Every box and tagged box stays
# private: read only by instructions of the block (its stores as their destination, its tag, the terminal call), never
# by a terminator or another block. Returns t or nil.
def xa_be_leaf_rw_r8_body_ok_p(ref, b):
    r = xa_be_leaf_rw_r8_scan(xa_be_leaf_rb_insts(b), None, None, None, None)
    return (
        (
            (
                xa_be_leaf_rw_local_names_p(ref, xa_be_leaf_rb_name(b), nth(3, r))
                if al_truthy(xa_be_leaf_rw_r8_private_p(ref, xa_be_leaf_rb_name(b), xa_append_fast(nth(1, r), nth(2, r))))
                else None
            )
            if al_truthy((
                xa_be_x64_leaf_in_p(xa_be_leaf_rw_top(b), ["ret", "jump", "br", "trap"])
                if al_truthy(nth(0, r))
                else al_equal(xa_be_leaf_rw_top(b), "trap")
            ))
            else None
        )
        if (not al_eq(r, sym("fail")))
        else None
    )

# Scan state `(call-p boxes tags consts)` after instructions is, or 'fail (a second call, or any instruction after the call).
def xa_be_leaf_rw_r8_scan(is_, call_p, boxes, tags, consts):
    if (is_ is None):
        return [call_p, boxes, tags, consts]
    else:
        i = head(is_)
        op = xa_be_leaf_rw_op(i)
        as_ = xa_air_inst_args(i)
        bt = xa_append_fast(boxes, tags)
        if al_truthy(call_p):
            return sym("fail")
        elif al_equal(op, "call.rt"):
            return xa_be_leaf_rw_r8_scan(tail(is_), True, boxes, tags, consts)
        elif al_truthy(xa_be_leaf_rw_pre_inst_p(i)):
            if al_truthy(xa_be_leaf_rw_names_any_p(as_, bt)):
                return sym("fail")
            else:
                return xa_be_leaf_rw_r8_scan(tail(is_), None, boxes, tags, consts)
        elif (al_equal(op, "h.const") and al_truthy(xa_be_leaf_rw_d0(i))):
            return xa_be_leaf_rw_r8_scan(tail(is_), None, boxes, tags, cons(xa_be_leaf_rw_d0(i), consts))
        elif (al_equal(op, "l.alloc") and
            (not al_truthy(xa_be_leaf_rw_names_any_p(as_, bt))) and
            al_truthy(xa_be_leaf_rw_d0(i))):
            return xa_be_leaf_rw_r8_scan(tail(is_), None, cons(xa_be_leaf_rw_d0(i), boxes), tags, consts)
        elif (al_equal(op, "l.store") and
            al_num_eq(xa_list_len(as_), 4) and
            al_truthy(xa_be_leaf_rw_vname(nth(1, as_))) and
            al_truthy(member(xa_be_leaf_rw_vname(nth(1, as_)), boxes)) and
            (not al_truthy(xa_be_leaf_rw_names_any_p([nth(0, as_), nth(2, as_), nth(3, as_)], bt)))):
            return xa_be_leaf_rw_r8_scan(tail(is_), None, boxes, tags, consts)
        elif (al_equal(op, "l.tag") and
            al_num_eq(xa_list_len(as_), 2) and
            al_truthy(xa_be_leaf_rw_vname(head(as_))) and
            al_truthy(member(xa_be_leaf_rw_vname(head(as_)), boxes)) and
            (not al_truthy(xa_be_leaf_rw_names_any_p(tail(as_), bt))) and
            al_truthy(xa_be_leaf_rw_d0(i))):
            return xa_be_leaf_rw_r8_scan(tail(is_), None, boxes, cons(xa_be_leaf_rw_d0(i), tags), consts)
        else:
            return sym("fail")

# True when some operand of os reads a name of ns.
def xa_be_leaf_rw_names_any_p(os, ns):
    if (ns is None):
        return None
    elif (xa_be_leaf_rw_count_ops(os, head(ns), 0) > 0):
        return True
    else:
        return xa_be_leaf_rw_names_any_p(os, tail(ns))

# True when every read of every name of ns is an instruction of block bn (no terminator, no other block).
def xa_be_leaf_rw_r8_private_p(ref, bn, ns):
    if (ns is None):
        return True
    elif al_truthy(xa_be_leaf_rw_r8_sites_in_p(xa_be_leaf_rw_sites(ref, head(ns)), bn)):
        return xa_be_leaf_rw_r8_private_p(ref, bn, tail(ns))
    else:
        return None

def xa_be_leaf_rw_r8_sites_in_p(ss, bn):
    if (ss is None):
        return True
    elif (al_equal(nth(0, head(ss)), bn) and al_eq(nth(1, head(ss)), sym("inst"))):
        return xa_be_leaf_rw_r8_sites_in_p(tail(ss), bn)
    else:
        return None

# (R8) Rewrite the reachable `("cold")` or trap block bn with `touched-effect[bn] == false` (strictly inside PRE)
# from its entry to the single terminator `(trap "leaf_bail")`, dropping dead boxing (pruning unreachable blocks via
# a CFG walk on success). Checks body shape FIRST before computing/reading conservative cached `tch`. Within a round,
# keeps `an` and over-approximating `tch`, marking `"tch-stale"` when `bn` had outgoing edges so any later `R8` in the
# same round hitting a positive `tch` entry refreshes `tch` once (reusing cached `an`, zero extra `iv-analyze`).
def xa_be_leaf_rw_r8(ref, bn):
    b = xa_be_leaf_rw_blk(ref, bn)
    if ((b is None) or
        al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b))) or
        (not (al_truthy(xa_be_leaf_rw_cold_p(b)) or al_equal(xa_be_leaf_rw_top(b), "trap"))) or
        (not al_truthy(xa_be_leaf_rw_r8_body_ok_p(ref, b)))):
        return sym("fail")
    else:
        rt0 = xa_be_leaf_rw_touched_res(ref)
        rt = (
            xa_be_leaf_rw_touched_res(map_put(map_put(head(rt0), "tch", None), "tch-stale", None))
            if ((bn in tail(rt0)) and al_truthy(head(rt0).get("tch-stale")))
            else rt0
        )
        ref1 = head(rt)
        tch = tail(rt)
        if (bn in tch):
            return sym("fail")
        else:
            had_out = pairp(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)))
            r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_put_blk(ref1, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), None, xa_be_leaf_rw_bail_term(), xa_be_leaf_rb_attrs(b))), [sym("r8"), bn]))
            if al_truthy(had_out):
                return map_put(r2, "tch-stale", True)
            else:
                return r2

# True when ref has at least one reachable block ending in `ret`.
def xa_be_leaf_rw_has_ret_p(ref):
    return xa_be_leaf_rw_has_ret_ns(ref, ref.get("order"))

def xa_be_leaf_rw_has_ret_ns(ref, ns):
    if (ns is None):
        return None
    elif al_equal(xa_be_leaf_rw_top(xa_be_leaf_rw_blk(ref, head(ns))), "ret"):
        return True
    else:
        return xa_be_leaf_rw_has_ret_ns(ref, tail(ns))

# True when block b contains at least one instruction not admitted by `xa-be-leaf-ub-inst-ok-an-p` or ends in a non-bail trap.
def xa_be_leaf_rw_has_irred_p(ref, b):
    return (
        True
        if (al_equal(xa_be_leaf_rw_top(b), "trap") and
            (not al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b)))))
        else (
            (
                lambda ra:
                    xa_be_leaf_rw_any_irred_is(head(ra), tail(ra), xa_be_leaf_rb_name(b), xa_be_leaf_rb_insts(b))
            )(xa_be_leaf_rw_an(ref))
            if (al_truthy(ref.get("has-alloca")) or (not (ref.get("ro") is None)))
            else xa_be_leaf_rw_any_irred_is(ref, sym("fail"), xa_be_leaf_rb_name(b), xa_be_leaf_rb_insts(b))
        )
    )

def xa_be_leaf_rw_any_irred_is(ref, an, bn, is_):
    if (is_ is None):
        return None
    elif al_truthy((
        lambda i:
            (
                lambda a0:
                    (
                        al_bool((not al_truthy(xa_be_leaf_ub_inst_ok_an_p(ref, an, bn, i)))) and
                        al_bool((not (pairp(a0) and (al_eq(head(a0), sym("imm-nil")) or al_eq(head(a0), sym("imm-t"))))))
                    )
            )((xa_be_leaf_rw_arg(i, 0) if al_equal(xa_be_leaf_rw_op(i), "h.const") else None))
    )(head(is_))):
        return True
    else:
        return xa_be_leaf_rw_any_irred_is(ref, an, bn, tail(is_))

# (R8nc) Late Theorem-2 bailout of a non-entry (possibly non-cold) block bn strictly inside PRE (`touched-effect[bn] == false`):
# replaces the whole block from its entry by `(trap "leaf_bail")` (zero instructions of bn execute before bailout), prunes
# unreachable blocks, and requires at least one `ret` block to remain reachable so no degenerate all-bailout leaf is ever emitted.
def xa_be_leaf_rw_r8nc(ref, bn):
    ord = ref.get("order")
    b = (xa_be_leaf_rw_blk(ref, bn) if (pairp(ord) and (not al_equal(bn, head(ord)))) else None)
    if ((b is None) or al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b)))):
        return sym("fail")
    else:
        rt0 = xa_be_leaf_rw_touched_res(ref)
        rt = (
            xa_be_leaf_rw_touched_res(map_put(map_put(head(rt0), "tch", None), "tch-stale", None))
            if ((bn in tail(rt0)) and al_truthy(head(rt0).get("tch-stale")))
            else rt0
        )
        ref1 = head(rt)
        tch = tail(rt)
        if (bn in tch):
            return sym("fail")
        else:
            had_out = pairp(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)))
            r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_put_blk(ref1, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), None, xa_be_leaf_rw_bail_term(), xa_be_leaf_rb_attrs(b))), [sym("r8"), bn]))
            if (not al_truthy(xa_be_leaf_rw_has_ret_p(r2))):
                return sym("fail")
            elif al_truthy(had_out):
                return map_put(r2, "tch-stale", True)
            else:
                return r2

# (R8edge) PRE-edge bailout on `br` terminator arm `slot` (1 or 2) of block `bn`: requires `touched[bn] == false` AND
# `nonpre-blk[bn] == false` (zero memory/call/FP/unwitnessed-div effects on any path through the end of `bn`), redirects
# arm `slot` to a fresh cold `(trap "leaf_bail")` block `<bn>_eb<slot>`, prunes dead blocks, and keeps >= 1 reachable `ret`.
def xa_be_leaf_rw_r8edge(ref, bn, slot):
    b = xa_be_leaf_rw_blk(ref, bn)
    tm = (xa_be_leaf_rb_term(b) if al_truthy(b) else None)
    ta = (xa_air_term_args(tm) if (al_truthy(b) and al_equal(xa_be_leaf_rw_top(b), "br")) else None)
    ok0 = (
        (
            (al_bool(al_num_eq(slot, 1)) or al_bool(al_num_eq(slot, 2))) and
            al_bool(al_num_eq(xa_list_len(ta), 3))
        )
        if al_truthy(b)
        else None
    )
    tgt = (nth(1, nth(slot, ta)) if al_truthy(ok0) else None)
    tb = (xa_be_leaf_rw_blk(ref, tgt) if al_truthy(tgt) else None)
    bail_bn = ((bn + ("_eb1" if al_num_eq(slot, 1) else "_eb2")) if al_truthy(ok0) else None)
    if ((not al_truthy(ok0)) or
        (tb is None) or
        al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(tb))) or
        (not (xa_be_leaf_rw_blk(ref, bail_bn) is None))):
        return sym("fail")
    else:
        rt0 = xa_be_leaf_rw_touched_res(ref)
        rt = (
            xa_be_leaf_rw_touched_res(map_put(map_put(head(rt0), "tch", None), "tch-stale", None))
            if ((bn in tail(rt0)) and al_truthy(head(rt0).get("tch-stale")))
            else rt0
        )
        ref1 = head(rt)
        tch = tail(rt)
        ra = (None if (bn in tch) else xa_be_leaf_rw_an(ref1))
        ref2 = (head(ra) if al_truthy(ra) else ref1)
        an = (tail(ra) if al_truthy(ra) else sym("fail"))
        if ((bn in tch) or
            al_eq(an, sym("fail")) or
            al_truthy(xa_be_leaf_rw_nonpre_blk_at_p(ref2, an, bn, b))):
            return sym("fail")
        else:
            bref = [sym("blk-ref"), bail_bn, None]
            nta = ([nth(0, ta), bref, nth(2, ta)] if al_num_eq(slot, 1) else [nth(0, ta), nth(1, ta), bref])
            ntm = xa_air_mk_term("br", nta, xa_air_term_src(tm), xa_air_term_attrs(tm))
            bblk = xa_be_leaf_rb_mk(bail_bn, None, None, xa_be_leaf_rw_bail_term(), ["cold"])
            r1 = map_put(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_set_term(ref2, bn, ntm), bblk), "order", xa_append_fast(ref2.get("order"), [bail_bn]))
            r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(r1, [sym("r8edge"), bail_bn]))
            if (not al_truthy(xa_be_leaf_rw_has_ret_p(r2))):
                return sym("fail")
            else:
                return map_put(r2, "tch-stale", True)

# List of predecessor block names of `nm` from `ref`'s incremental `preds` index.
# local
def xa_be_leaf_rw_preds(ref, nm):
    pr = ref.get("preds")
    if (nm in pr):
        return map_keys(pr.get(nm))
    else:
        return None

# Follow invariant/single-pred non-entry block-parameter copies on SSA var `v` up to `fuel` hops to canonicalize aliases.
# local
def xa_be_leaf_rw_root_val(ref, v, fuel):
    if ((fuel <= 0) or (not stringp(v))):
        return v
    else:
        dm = ref.get("defm")
        de = (dm.get(v) if (v in dm) else None)
        e0 = head(ref.get("order"))
        bn = (
            head(de)
            if (pairp(de) and al_eq(tail(de), sym("param")) and (not al_equal(head(de), e0)))
            else None
        )
        b = (xa_be_leaf_rw_blk(ref, bn) if al_truthy(bn) else None)
        ps = (xa_be_leaf_rb_params(b) if al_truthy(b) else None)
        idx = (xa_be_leaf_rw_param_pos(ps, v, 0) if al_truthy(ps) else -1)
        prs = (xa_be_leaf_rw_preds(ref, bn) if (idx >= 0) else None)
        nv = (xa_be_leaf_rw_inv_param_src(ref, bn, idx, v, prs, None) if pairp(prs) else None)
        if (al_truthy(nv) and (not al_equal(nv, v))):
            return xa_be_leaf_rw_root_val(ref, nv, al_wrap((fuel - 1)))
        else:
            return v

# Sole non-self incoming SSA var at param `idx` of block `bn` across all predecessors `prs`, else nil.
# local
def xa_be_leaf_rw_inv_param_src(ref, bn, idx, v, prs, cur):
    if (prs is None):
        return cur
    else:
        pb = xa_be_leaf_rw_blk(ref, head(prs))
        refs = (xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(pb)) if al_truthy(pb) else None)
        mref = (xa_be_leaf_rw_sole_bref(refs, bn, None) if al_truthy(refs) else None)
        arg = (
            nth(idx, nth(2, mref))
            if (al_truthy(mref) and pairp(nth(2, mref)) and (idx < xa_list_len(nth(2, mref))))
            else None
        )
        av = (xa_be_leaf_rw_vname(arg) if al_truthy(arg) else None)
        if (av is None):
            return None
        elif al_equal(av, v):
            return xa_be_leaf_rw_inv_param_src(ref, bn, idx, v, tail(prs), cur)
        elif ((cur is None) or al_equal(cur, av)):
            return xa_be_leaf_rw_inv_param_src(ref, bn, idx, v, tail(prs), av)
        else:
            return None

# Index of parameter `v` in block parameter list `ps`, or -1.
# local
def xa_be_leaf_rw_param_pos(ps, v, i: int):
    if (ps is None):
        return -1
    elif al_equal(xa_air_v_param_name(head(ps)), v):
        return i
    else:
        return xa_be_leaf_rw_param_pos(tail(ps), v, al_wrap((i + 1)))

# Sole `blk-ref` in `refs` targeting `bn`, or nil when zero or multiple refs target `bn`.
# local
def xa_be_leaf_rw_sole_bref(refs, bn, found):
    if (refs is None):
        return found
    elif al_equal(nth(1, head(refs)), bn):
        if al_truthy(found):
            return None
        else:
            return xa_be_leaf_rw_sole_bref(tail(refs), bn, head(refs))
    else:
        return xa_be_leaf_rw_sole_bref(tail(refs), bn, found)

# Canonical identity of a tagged fixnum word: `(l.val.bits v)` or `(l.shl v 3)` canonicalizes through root copies.
# local
def xa_be_leaf_rw_word_id(ref, wn):
    rw = xa_be_leaf_rw_root_val(ref, wn, 8)
    iv = xa_be_leaf_rw_dop(ref, rw, "l.val.bits")
    is_ = (None if al_truthy(iv) else xa_be_leaf_rw_dop(ref, rw, "l.shl"))
    if (al_truthy(iv) and al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(iv, 0)))):
        return cons(sym("vb"), xa_be_leaf_rw_root_val(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(iv, 0)), 8))
    elif (al_truthy(is_) and
        al_equal(xa_be_leaf_rw_arg(is_, 1), [sym("imm-i"), 3]) and
        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(is_, 0)))):
        return cons(sym("shl3"), xa_be_leaf_rw_root_val(ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(is_, 0)), 8))
    else:
        return cons(sym("raw"), rw)

# True when `tgt` is a non-entry block whose every non-backedge predecessor is `dn` via `br` arm `slot` only.
# local
def xa_be_leaf_rw_dom_arm_p(ref, an, idom, tgt, dn, slot):
    ti = xa_be_leaf_iv_bidx(an, tgt)
    db = xa_be_leaf_rw_blk(ref, dn)
    ta = (
        xa_air_term_args(xa_be_leaf_rb_term(db))
        if (al_truthy(db) and al_equal(xa_be_leaf_rw_top(db), "br"))
        else None
    )
    o_slot = (2 if al_num_eq(slot, 1) else 1)
    return (
        (
            (
                (
                    (
                        (
                            xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, xa_be_leaf_rw_preds(ref, tgt))
                            if (not al_equal(nth(1, nth(o_slot, ta)), tgt))
                            else None
                        )
                        if al_equal(nth(1, nth(slot, ta)), tgt)
                        else None
                    )
                    if al_truthy(ta)
                    else None
                )
                if (not al_equal(tgt, head(ref.get("order"))))
                else None
            )
            if (ti > 0)
            else None
        )
        if al_truthy(ti)
        else None
    )

# Verify every predecessor in `prs` is either `dn` or dominated by `ti` (a loop backedge).
# local
def xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, prs):
    if (prs is None):
        return True
    elif al_equal(head(prs), dn):
        return xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, tail(prs))
    else:
        pi = xa_be_leaf_iv_bidx(an, head(prs))
        return (
            (
                xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, tail(prs))
                if al_truthy(xa_be_leaf_iv_dom_p(idom, ti, pi))
                else None
            )
            if al_truthy(pi)
            else None
        )

# Return untagged var `u` when `wn = (l.shl u 3)` and `0 <= u <= 2^60 - 1` at `bn` (no shift wraparound), else nil.
# local
def xa_be_leaf_rw_untag_of(ref, an, bn, wn):
    i = xa_be_leaf_rw_dop(ref, wn, "l.shl")
    u = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 0))
        if (al_truthy(i) and al_equal(xa_be_leaf_rw_arg(i, 1), [sym("imm-i"), 3]))
        else None
    )
    uav = (xa_be_leaf_rw_av(an, bn, [sym("var"), u]) if al_truthy(u) else None)
    if (al_truthy(u) and
        vecp(uav) and
        (xa_be_leaf_iv_lo(uav) >= 0) and
        (xa_be_leaf_iv_hi(uav) <= 1152921504606846975)):
        return u
    else:
        return None

# Collect `(req-true . req-false)` `b1` sets implied by `b1` var `cn` being true (walking `l.ne ... 0`, `l.and`, `l.zext`, `l.eq ... 0`, `l.or`).
# local
def xa_be_leaf_rw_req_b1(ref, wl, rt, rf, fuel):
    if ((wl is None) or (fuel <= 0)):
        return cons(rt, rf)
    else:
        it = head(wl)
        mode = head(it)
        nm = tail(it)
        ins = xa_be_leaf_rw_dinst(ref, nm)
        op = (xa_be_leaf_rw_op(ins) if al_truthy(ins) else "")
        if (al_eq(mode, sym("t1")) and (nm in rt)):
            return xa_be_leaf_rw_req_b1(ref, tail(wl), rt, rf, fuel)
        elif (al_eq(mode, sym("f1")) and (nm in rf)):
            return xa_be_leaf_rw_req_b1(ref, tail(wl), rt, rf, fuel)
        elif al_eq(mode, sym("t1")):
            rt1 = map_put(rt, nm, True)
            if (al_equal(op, "l.ne") and
                al_equal(xa_be_leaf_rw_arg(ins, 1), [sym("imm-i"), 0]) and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0)))):
                return xa_be_leaf_rw_req_b1(ref, cons(cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))), tail(wl)), rt1, rf, al_wrap((fuel - 1)))
            elif (al_equal(op, "l.eq") and
                al_equal(xa_be_leaf_rw_arg(ins, 1), [sym("imm-i"), 0]) and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0)))):
                return xa_be_leaf_rw_req_b1(ref, cons(cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))), tail(wl)), rt1, rf, al_wrap((fuel - 1)))
            else:
                return xa_be_leaf_rw_req_b1(ref, tail(wl), rt1, rf, al_wrap((fuel - 1)))
        elif al_eq(mode, sym("f1")):
            return xa_be_leaf_rw_req_b1(ref, tail(wl), rt, map_put(rf, nm, True), al_wrap((fuel - 1)))
        elif al_eq(mode, sym("nz")):
            if (al_equal(op, "l.and") and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))) and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1)))):
                return xa_be_leaf_rw_req_b1(ref, cons(
                    cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))),
                    cons(cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl))
                ), rt, rf, al_wrap((fuel - 1)))
            elif (al_equal(op, "l.and") and
                al_equal(xa_be_leaf_rw_arg(ins, 0), [sym("imm-i"), 1]) and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1)))):
                return xa_be_leaf_rw_req_b1(ref, cons(cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            elif (al_equal(op, "l.and") and
                al_equal(xa_be_leaf_rw_arg(ins, 1), [sym("imm-i"), 1]) and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0)))):
                return xa_be_leaf_rw_req_b1(ref, cons(cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            elif (al_equal(op, "l.zext") and al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1)))):
                return xa_be_leaf_rw_req_b1(ref, cons(cons(sym("t1"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            else:
                return xa_be_leaf_rw_req_b1(ref, tail(wl), rt, rf, al_wrap((fuel - 1)))
        elif al_eq(mode, sym("zr")):
            if (al_equal(op, "l.or") and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))) and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1)))):
                return xa_be_leaf_rw_req_b1(ref, cons(
                    cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))),
                    cons(cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl))
                ), rt, rf, al_wrap((fuel - 1)))
            elif (al_equal(op, "l.or") and
                al_equal(xa_be_leaf_rw_arg(ins, 0), [sym("imm-i"), 0]) and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1)))):
                return xa_be_leaf_rw_req_b1(ref, cons(cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            elif (al_equal(op, "l.or") and
                al_equal(xa_be_leaf_rw_arg(ins, 1), [sym("imm-i"), 0]) and
                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0)))):
                return xa_be_leaf_rw_req_b1(ref, cons(cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            elif (al_equal(op, "l.zext") and al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1)))):
                return xa_be_leaf_rw_req_b1(ref, cons(cons(sym("f1"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            else:
                return xa_be_leaf_rw_req_b1(ref, tail(wl), rt, rf, al_wrap((fuel - 1)))
        else:
            return xa_be_leaf_rw_req_b1(ref, tail(wl), rt, rf, al_wrap((fuel - 1)))

# True when `rt`/`rf` (proven true/false `b1` vars) prove `ovf(pw' + (nw' - 8)) == 0 && (pw' + (nw' - 8)) > 0`.
# local
def xa_be_leaf_rw_req_has_sum_p(ref, rt_ks, rf, pid, nid):
    if (rt_ks is None):
        return None
    else:
        ci = xa_be_leaf_rw_dop(ref, head(rt_ks), "l.gt")
        rv = (
            xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
            if (al_truthy(ci) and al_equal(xa_be_leaf_rw_arg(ci, 1), [sym("imm-i"), 0]))
            else None
        )
        ai = (xa_be_leaf_rw_dop(ref, rv, "l.add.ovf") if al_truthy(rv) else None)
        ds = (xa_air_inst_dsts(ai) if al_truthy(ai) else None)
        o1 = (
            xa_air_v_dst_name(nth(1, ds))
            if (al_truthy(ds) and pairp(tail(ds)) and al_equal(xa_air_v_dst_name(head(ds)), rv))
            else None
        )
        a0 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 0)) if al_truthy(o1) else None)
        a1 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 1)) if al_truthy(o1) else None)
        ok = (
            (
                (
                    (
                        al_or(
                            (
                                xa_be_leaf_rw_sub8_of_p(ref, a1, nid)
                                if al_equal(xa_be_leaf_rw_word_id(ref, a0), pid)
                                else None
                            ),
                            lambda: (
                                xa_be_leaf_rw_sub8_of_p(ref, a0, nid)
                                if al_equal(xa_be_leaf_rw_word_id(ref, a1), pid)
                                else None
                            )
                        )
                        if al_truthy(a1)
                        else None
                    )
                    if al_truthy(a0)
                    else None
                )
                if (o1 in rf)
                else None
            )
            if al_truthy(o1)
            else None
        )
        if al_truthy(ok):
            return True
        else:
            return xa_be_leaf_rw_req_has_sum_p(ref, tail(rt_ks), rf, pid, nid)

# True when `xn` is `(l.sub nw' (imm-i 8))` whose `nw'` matches word-id `nid`.
# local
def xa_be_leaf_rw_sub8_of_p(ref, xn, nid):
    si = xa_be_leaf_rw_dop(ref, xn, "l.sub")
    return (
        (
            (
                lambda n0:
                    (al_equal(xa_be_leaf_rw_word_id(ref, n0), nid) if al_truthy(n0) else None)
            )(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)))
            if al_equal(xa_be_leaf_rw_arg(si, 1), [sym("imm-i"), 8])
            else None
        )
        if al_truthy(si)
        else None
    )

# Walk dominator chain from `cur` to find a strictly dominating `single-entry` true-arm `br` proving `ovf(pid + nid - 8) == 0 && > 0`.
# local
def xa_be_leaf_rw_dom_ovf_ok_p(ref, an, idom, blks, bi, cur, pid, nid, fuel):
    if ((fuel <= 0) or (not (cur in idom))):
        return None
    else:
        d = idom.get(cur)
        dn = xa_air_blk_name(xa_air_v_blk_at(blks, d))
        db = (xa_be_leaf_rw_blk(ref, dn) if al_truthy(dn) else None)
        ta = (
            xa_air_term_args(xa_be_leaf_rb_term(db))
            if (al_truthy(db) and al_equal(xa_be_leaf_rw_top(db), "br"))
            else None
        )
        cn = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
        t1 = (nth(1, nth(1, ta)) if al_truthy(ta) else None)
        hit = (
            (
                (
                    (
                        (
                            lambda rq:
                                xa_be_leaf_rw_req_has_sum_p(ref, map_keys(head(rq)), tail(rq), pid, nid)
                        )(xa_be_leaf_rw_req_b1(ref, [cons(sym("t1"), cn)], {}, {}, 64))
                        if al_truthy((
                            lambda t1i:
                                (xa_be_leaf_iv_dom_p(idom, t1i, bi) if al_truthy(t1i) else None)
                        )(xa_be_leaf_iv_bidx(an, t1)))
                        else None
                    )
                    if al_truthy(xa_be_leaf_rw_dom_arm_p(ref, an, idom, t1, dn, 1))
                    else None
                )
                if al_truthy(t1)
                else None
            )
            if al_truthy(cn)
            else None
        )
        if al_truthy(hit):
            return True
        elif al_num_eq(d, cur):
            return None
        else:
            return xa_be_leaf_rw_dom_ovf_ok_p(ref, an, idom, blks, bi, d, pid, nid, al_wrap((fuel - 1)))

# Return `word-id` of upper bound `nw` if `nw` has `Z(nw) = true` (multiple of 8) at `dn`, else nil.
# local
def xa_be_leaf_rw_tag0_nid(ref, an, dn, nw):
    nav = (xa_be_leaf_rw_av(an, dn, [sym("var"), nw]) if al_truthy(nw) else None)
    if (vecp(nav) and al_truthy(xa_be_leaf_iv_z(nav))):
        return xa_be_leaf_rw_word_id(ref, nw)
    else:
        return None

# Walk `idom` from `cur` to find a dominating strict upper bound `iw < nw` (or `iu < nw >> 3`) with `Z(nw) = true`.
# local
def xa_be_leaf_rw_dom_lt_nid(ref, an, idom, blks, bi, cur, iw, iu, fuel):
    if ((fuel <= 0) or (not (cur in idom))):
        return None
    else:
        d = idom.get(cur)
        dn = xa_air_blk_name(xa_air_v_blk_at(blks, d))
        db = (xa_be_leaf_rw_blk(ref, dn) if al_truthy(dn) else None)
        ta = (
            xa_air_term_args(xa_be_leaf_rb_term(db))
            if (al_truthy(db) and al_equal(xa_be_leaf_rw_top(db), "br"))
            else None
        )
        cn = (xa_be_leaf_rw_vname(head(ta)) if al_truthy(ta) else None)
        ci = (xa_be_leaf_rw_dinst(ref, cn) if al_truthy(cn) else None)
        cop = (xa_be_leaf_rw_op(ci) if al_truthy(ci) else "")
        t1 = (nth(1, nth(1, ta)) if al_truthy(ta) else None)
        t2 = (nth(1, nth(2, ta)) if al_truthy(ta) else None)
        t1i = (xa_be_leaf_iv_bidx(an, t1) if al_truthy(t1) else None)
        t2i = (xa_be_leaf_iv_bidx(an, t2) if al_truthy(t2) else None)
        in_t = (
            (
                xa_be_leaf_iv_dom_p(idom, t1i, bi)
                if al_truthy(xa_be_leaf_rw_dom_arm_p(ref, an, idom, t1, dn, 1))
                else None
            )
            if al_truthy(t1i)
            else None
        )
        in_f = (
            (
                xa_be_leaf_iv_dom_p(idom, t2i, bi)
                if al_truthy(xa_be_leaf_rw_dom_arm_p(ref, an, idom, t2, dn, 2))
                else None
            )
            if al_truthy(t2i)
            else None
        )
        a0 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0)) if al_truthy(ci) else None)
        a1 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 1)) if al_truthy(ci) else None)
        ub = ((xa_be_leaf_rw_tag0_nid(ref, an, dn, a1) if al_equal(a0, iw) else ((
            lambda si:
                (
                    xa_be_leaf_rw_tag0_nid(ref, an, dn, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)))
                    if (al_truthy(si) and al_equal(xa_be_leaf_rw_arg(si, 1), [sym("imm-i"), 3]))
                    else None
                )
        )(xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_root_val(ref, a1, 8), "l.sar")) if (al_truthy(iu) and al_equal(a0, iu)) else None)) if (al_truthy(a0) and
            al_truthy(a1) and
            ((al_truthy(in_t) and al_equal(cop, "l.lt")) or (al_truthy(in_f) and al_equal(cop, "l.ge")))) else ((xa_be_leaf_rw_tag0_nid(ref, an, dn, a0) if al_equal(a1, iw) else ((
            lambda si:
                (
                    xa_be_leaf_rw_tag0_nid(ref, an, dn, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)))
                    if (al_truthy(si) and al_equal(xa_be_leaf_rw_arg(si, 1), [sym("imm-i"), 3]))
                    else None
                )
        )(xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_root_val(ref, a0, 8), "l.sar")) if (al_truthy(iu) and al_equal(a1, iu)) else None)) if (al_truthy(a0) and
            al_truthy(a1) and
            ((al_truthy(in_t) and al_equal(cop, "l.gt")) or (al_truthy(in_f) and al_equal(cop, "l.le")))) else None))
        if (not (ub is None)):
            return ub
        elif al_num_eq(d, cur):
            return None
        else:
            return xa_be_leaf_rw_dom_lt_nid(ref, an, idom, blks, bi, d, iw, iu, al_wrap((fuel - 1)))

# Prove `br (l.gt (l.add pw iw) 0)` statically true when `0 < pw`, `0 <= iw < nw` (all tag0), and a dominating dispatch proved `pw + nw - 8` non-overflowing > 0.
# local
def xa_be_leaf_rw_r1_dom_sum_p(ref, an, bi, bn, b):
    ta = xa_air_term_args(xa_be_leaf_rb_term(b))
    cn = xa_be_leaf_rw_vname(head(ta))
    ci = (xa_be_leaf_rw_dop(ref, cn, "l.gt") if al_truthy(cn) else None)
    sv = (
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
        if (al_truthy(ci) and al_equal(xa_be_leaf_rw_arg(ci, 1), [sym("imm-i"), 0]))
        else None
    )
    si = (xa_be_leaf_rw_dop(ref, sv, "l.add") if al_truthy(sv) else None)
    x0 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)) if al_truthy(si) else None)
    x1 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 1)) if al_truthy(si) else None)
    if (not (al_truthy(x0) and al_truthy(x1))):
        return None
    else:
        av0 = xa_be_leaf_rw_av(an, bn, [sym("var"), x0])
        av1 = xa_be_leaf_rw_av(an, bn, [sym("var"), x1])
        ok0 = (
            ((xa_be_leaf_iv_z(av1) if vecp(av1) else None) if al_truthy(xa_be_leaf_iv_z(av0)) else None)
            if vecp(av0)
            else None
        )
        idom = an.get("idom")
        blks = an.get("cfg").get("blks")
        return (
            al_or(
                (
                    (
                        (
                            lambda nid:
                                (
                                    xa_be_leaf_rw_dom_ovf_ok_p(ref, an, idom, blks, bi, bi, xa_be_leaf_rw_word_id(ref, x0), nid, 64)
                                    if al_truthy(nid)
                                    else None
                                )
                        )(xa_be_leaf_rw_dom_lt_nid(ref, an, idom, blks, bi, bi, x1, xa_be_leaf_rw_untag_of(ref, an, bn, x1), 64))
                        if (xa_be_leaf_iv_lo(av1) >= 0)
                        else None
                    )
                    if (xa_be_leaf_iv_lo(av0) > 0)
                    else None
                ),
                lambda: (
                    (
                        (
                            lambda nid:
                                (
                                    xa_be_leaf_rw_dom_ovf_ok_p(ref, an, idom, blks, bi, bi, xa_be_leaf_rw_word_id(ref, x1), nid, 64)
                                    if al_truthy(nid)
                                    else None
                                )
                        )(xa_be_leaf_rw_dom_lt_nid(ref, an, idom, blks, bi, bi, x0, xa_be_leaf_rw_untag_of(ref, an, bn, x0), 64))
                        if (xa_be_leaf_iv_lo(av0) >= 0)
                        else None
                    )
                    if (xa_be_leaf_iv_lo(av1) > 0)
                    else None
                )
            )
            if al_truthy(ok0)
            else None
        )

# Normalized trap kind of terminator `tm` (string), or `nil` when `tm` is not a trap or has no valid kind.
def xa_be_leaf_rw_trap_kind(tm):
    if al_equal(str(xa_air_term_op(tm)), "trap"):
        as_ = xa_air_term_args(tm)
        if pairp(as_):
            return xa_air_v_trap_kind_norm(head(as_))
        else:
            return None
    else:
        return None

# True when `tm` is a non-bail, non-`div0` AIR `trap` terminator eligible for `R8e` read-only cold-error outlining
# (`"div0"` stays strictly under `R8` so division-after-read witnesses remain fail-closed).
def xa_be_leaf_rw_r8e_trap_p(tm):
    k = xa_be_leaf_rw_trap_kind(tm)
    return (
        stringp(k) and
        (al_bool((not al_equal(k, "leaf_bail"))) and al_bool((not al_equal(k, "div0"))))
    )

# True when block b is a terminal cold error/panic/trap block (zero outgoing CFG edges back to normal execution):
# rejects `"leaf_bail"` and `"div0"` up front; when `b`'s final instruction is `call.rt`, unconditionally requires
# the callee to be in the cold non-div0 error allowlist (regardless of whether `b` ends in `trap` or `ret`);
# otherwise requires a non-bail, non-`div0` `(trap ...)` terminator (e.g. `(error "msg")` or bare `(trap bounds)`).
def xa_be_leaf_rw_r8e_blk_ok_p(ref, b):
    tm = xa_be_leaf_rb_term(b)
    top = xa_be_leaf_rw_top(b)
    tk = xa_be_leaf_rw_trap_kind(tm)
    is_ = xa_be_leaf_rb_insts(b)
    last_i = (xa_be_leaf_last(is_) if pairp(is_) else None)
    call_p = (al_equal(xa_be_leaf_rw_op(last_i), "call.rt") if al_truthy(last_i) else None)
    rs = (xa_be_leaf_rw_rt_sym(last_i) if al_truthy(call_p) else "")
    return (
        (
            (
                (
                    (
                        (
                            xa_set_has(
                                rs,
                                " rt_error rt_err_user rt_err_type rt_err_not_num rt_err_not_str rt_err_i64_msg rt_prim_oob rt_prim_oob_val rt_ffi_trap_msg rt_ffi_err_int_ovf rt_ffi_sb_cap_val rt_ffi_sb_cap_i64 rt_w1d_err_not_num_val rt_w1d_err_vsz_val rt_w1d_err_not_i32v_val rt_w1d_err_not_i64v_val rt_w1d_err_not_u8v_val rt_w1d_err_not_f64v_val rt_w1d_err_i32_rng_val "
                            )
                            if (al_equal(top, "trap") or al_equal(top, "ret"))
                            else None
                        )
                        if al_truthy(call_p)
                        else xa_be_leaf_rw_r8e_trap_p(tm)
                    )
                    if al_truthy(xa_be_leaf_rw_r8_body_ok_p(ref, b))
                    else None
                )
                if al_truthy(xa_be_leaf_rw_local_defs_p(ref, b))
                else None
            )
            if (not al_equal(tk, "div0"))
            else None
        )
        if (not al_truthy(xa_be_leaf_rw_bail_term_p(tm)))
        else None
    )

# (R8e) Read-only terminal cold-error outlining: rewrites a non-entry terminal error/trap block `bn` with
# `wr-touched[bn] == false` (zero foreign stores, zero `l.memcpy`, zero FP ops, zero `l.popcnt`, zero unwitnessed
# divisions, and zero calls on any path from entry; only pure ALU, constant-offset private stack scratch, and
# read-only integer loads may precede it) to `(trap "leaf_bail")`, recording `bn` in `"ro-err-blks"` for per-exit
# AIR and dual-label MIR verification. Never touches `R6` return checks or value-returning fallbacks.
def xa_be_leaf_rw_r8e(ref, bn):
    ord = ref.get("order")
    b = (xa_be_leaf_rw_blk(ref, bn) if (pairp(ord) and (not al_equal(bn, head(ord)))) else None)
    if ((b is None) or (not al_truthy(xa_be_leaf_rw_r8e_blk_ok_p(ref, b)))):
        return sym("fail")
    else:
        rt = xa_be_leaf_rw_touched_core(ref, True)
        ref1 = head(rt)
        wt = tail(rt)
        if (bn in wt):
            return sym("fail")
        else:
            r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_put_blk(ref1, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), None, xa_be_leaf_rw_bail_term(), xa_be_leaf_rb_attrs(b))), [sym("r8"), bn]))
            if (not al_truthy(xa_be_leaf_rw_has_ret_p(r2))):
                return sym("fail")
            else:
                return xa_be_leaf_rw_dirty(map_put(r2, "ro-err-blks", map_put(r2.get("ro-err-blks"), bn, True)))

# True when runtime symbol `rs` is a scalar FFI read/write/ptr-add fallback (must be proved by R1/R3/R3w or
# remain strict `R8` under Theorem 2 Test #5, never outlined by `R8ncro`).
def xa_be_leaf_rw_scalar_ffi_fb_p(rs):
    return (
        (
            xa_set_has(
                rs,
                " rt_ffi_read_u8 rt_ffi_read_u16 rt_ffi_read_i32 rt_ffi_read_u32 rt_ffi_read_u32_be rt_ffi_read_i64 rt_ffi_read_i64_fx rt_ffi_read_u64 rt_ffi_read_u64_be rt_ffi_read_f32 rt_ffi_read_f64 rt_ffi_read_f32_u rt_ffi_read_f64_u rt_ffi_write_u8 rt_ffi_write_u16 rt_ffi_write_i32 rt_ffi_write_u32_be rt_ffi_write_i64 rt_ffi_write_u64_be rt_ffi_write_f32 rt_ffi_write_f64 rt_ffi_write_f32_u rt_ffi_write_f64_u rt_ffi_ptr_add "
            )
            if al_truthy(string_eq_at(rs, 0, "rt_ffi_"))
            else None
        )
        if (al_len(rs) > 11)
        else None
    )

# True when decoded runtime callee name `rs` is `rt_div_zero` or a scalar FFI fallback.
def xa_be_leaf_rw_excl_rt_p(rs):
    return (
        (True if al_equal(rs, "rt_div_zero") else xa_be_leaf_rw_scalar_ffi_fb_p(rs))
        if stringp(rs)
        else None
    )

# True when instruction list `is` contains a scalar FFI fallback call or `rt_div_zero` (any `xa-air-v-callee-name` encoding).
def xa_be_leaf_rw_has_excl_call_p(is_):
    if (is_ is None):
        return None
    elif (al_equal(xa_be_leaf_rw_op(head(is_)), "call.rt") and
        al_truthy(xa_be_leaf_rw_excl_rt_p(xa_air_v_callee_name(xa_air_inst_args(head(is_)))))):
        return True
    else:
        return xa_be_leaf_rw_has_excl_call_p(tail(is_))

# True when terminator `tm` is an `R8ncro`-excluded `"div0"` trap or `tailcall.rt` targeting `rt_div_zero`/scalar FFI.
def xa_be_leaf_rw_excl_term_p(tm):
    return (
        True
        if al_equal(xa_be_leaf_rw_trap_kind(tm), "div0")
        else (
            xa_be_leaf_rw_excl_rt_p(xa_air_v_callee_name(xa_air_term_args(tm)))
            if al_equal(str(xa_air_term_op(tm)), "tailcall.rt")
            else None
        )
    )

# True when block `b` carries an `R8ncro`-excluded `div0` trap, `rt_div_zero`, or scalar FFI fallback call/tailcall.
def xa_be_leaf_rw_r8ncro_excl_blk_p(b):
    return (
        al_or(
            xa_be_leaf_rw_excl_term_p(xa_be_leaf_rb_term(b)),
            lambda: xa_be_leaf_rw_has_excl_call_p(xa_be_leaf_rb_insts(b))
        )
        if al_truthy(b)
        else None
    )

# Collect into `acc` (`bn -> t`) every block in `order` carrying an `R8ncro`-excluded `div0`/scalar-FFI site.
def xa_be_leaf_rw_excl_blks(ref, order, acc):
    if (order is None):
        return acc
    else:
        bn = head(order)
        b = xa_be_leaf_rw_blk(ref, bn)
        return xa_be_leaf_rw_excl_blks(ref, tail(order), (map_put(acc, bn, True) if al_truthy(xa_be_leaf_rw_r8ncro_excl_blk_p(b)) else acc))

# Propagate `"r8ncro-excl"` across a block split (`bn` -> prefix `bn` + continuation `cn` in `R9g`/`R5aloop`/`R17`).
def xa_be_leaf_rw_excl_split(ref, bn, cn):
    ex = ref.get("r8ncro-excl")
    if (not (mapp(ex) and al_truthy(ex.get(bn)))):
        return ref
    else:
        bk = xa_be_leaf_rw_r8ncro_excl_blk_p(xa_be_leaf_rw_blk(ref, bn))
        ck = xa_be_leaf_rw_r8ncro_excl_blk_p(xa_be_leaf_rw_blk(ref, cn))
        return map_put(ref, "r8ncro-excl", map_put(map_put(ex, bn, (True if al_truthy(bk) else None)), cn, (True if (al_truthy(ck) or (not al_truthy(bk))) else None)))

# True when any active block name in `ex` (`bn -> t`) has been deleted from `ref`.
def xa_be_leaf_rw_excl_missing_p(ref, ex):
    if (not mapp(ex)):
        return None
    else:
        return xa_be_leaf_rw_excl_missing_ks(ref, ex, map_keys(ex))

def xa_be_leaf_rw_excl_missing_ks(ref, ex, ks):
    if (ks is None):
        return None
    elif (al_truthy(ex.get(head(ks))) and (xa_be_leaf_rw_blk(ref, head(ks)) is None)):
        return True
    else:
        return xa_be_leaf_rw_excl_missing_ks(ref, ex, tail(ks))

# (R8ncro) Read-only general cold-arm bailout: rewrites a non-entry block `bn` with `wr-touched[bn] == false`
# (only pure ALU, constant-offset private stack scratch, and read-only GPR integer loads may precede `bn`; zero
# foreign stores, `l.memcpy`, FP ops, `l.popcnt`, unwitnessed divisions, or calls) to `(trap "leaf_bail")` and
# records `bn` in `"ro-err-blks"` for per-exit AIR and dual-label MIR 3-state lattice verification. Unconditionally
# refuses any block (or pruned dominated subgraph) containing `"div0"`, `rt_div_zero`, or a scalar FFI fallback,
# and unions all live excluded block names into `"r8ncro-excl"` so downstream replay/shared-prefix steps reject
# any transitive pruning of excluded blocks across resumed rounds.
def xa_be_leaf_rw_r8nc_ro(ref, bn):
    ord = ref.get("order")
    b = (xa_be_leaf_rw_blk(ref, bn) if (pairp(ord) and (not al_equal(bn, head(ord)))) else None)
    tm = (xa_be_leaf_rb_term(b) if al_truthy(b) else None)
    if ((b is None) or
        al_truthy(xa_be_leaf_rw_bail_term_p(tm)) or
        al_truthy(xa_be_leaf_rw_r8ncro_excl_blk_p(b))):
        return sym("fail")
    else:
        rt = xa_be_leaf_rw_touched_core(ref, True)
        ref1 = head(rt)
        wt = tail(rt)
        if (bn in wt):
            return sym("fail")
        else:
            ex0 = ref1.get("r8ncro-excl")
            ex1 = xa_be_leaf_rw_excl_blks(ref1, ref1.get("order"), (ex0 if mapp(ex0) else {}))
            r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_put_blk(ref1, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), None, xa_be_leaf_rw_bail_term(), xa_be_leaf_rb_attrs(b))), [sym("r8"), bn]))
            if ((not al_truthy(xa_be_leaf_rw_has_ret_p(r2))) or
                al_truthy(xa_be_leaf_rw_excl_missing_p(r2, ex1))):
                return sym("fail")
            else:
                return xa_be_leaf_rw_dirty(map_put(map_put(r2, "ro-err-blks", map_put(r2.get("ro-err-blks"), bn, True)), "r8ncro-excl", ex1))

# Exact Castagnoli (0x82F63B78 = 2197175160) 256-entry CRC32C table as an immutable `.rodata` `'i32v` entry.
def xa_be_leaf_crc32c_loop(i, c, k, acc):
    if (k > 0):
        return xa_be_leaf_crc32c_loop(i, ((c >> 1) ^ (2197175160 if al_num_eq((c & 1), 1) else 0)), al_wrap((k - 1)), acc)
    elif (i >= 256):
        return [sym("i32v"), 256, reverse(acc)]
    else:
        return xa_be_leaf_crc32c_loop(al_wrap((i + 1)), al_wrap((i + 1)), 8, cons(c, acc))

# Instruction-list effect trace for R17 replay logging.
def xa_be_leaf_rw_r17_is_effs(is_, acc):
    if (is_ is None):
        return reverse(acc)
    elif al_truthy(xa_be_leaf_rw_effect_op_p(xa_be_leaf_rw_op(head(is_)))):
        return xa_be_leaf_rw_r17_is_effs(tail(is_), cons(cons(xa_be_leaf_rw_op(head(is_)), xa_be_leaf_rw_d0(head(is_))), acc))
    else:
        return xa_be_leaf_rw_r17_is_effs(tail(is_), acc)

# AV of `o` at `bn`, meeting with the refined AV of `w` when `o = (l.fix.word w)` with `Z(w)` (same 64-bit word).
def xa_be_leaf_rw_r17_av(ref, an, bn, o):
    a0 = xa_be_leaf_rw_av(an, bn, o)
    fi = xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(o), "l.fix.word")
    wo = (xa_be_leaf_rw_arg(fi, 0) if al_truthy(fi) else None)
    a1 = (xa_be_leaf_rw_av(an, bn, wo) if al_truthy(wo) else None)
    if (vecp(a0) and vecp(a1) and al_truthy(xa_be_leaf_iv_z(a1))):
        return xa_be_leaf_iv_meet(a0, a1)
    else:
        return a0

# Shared bounds & AIR-builder helpers for R17 expansions (each expansion uses one fresh prefix `p` from `fresh`).
def xa_be_leaf_rw_r17_avs(ref, an, bn, xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_be_leaf_rw_r17_avs(ref, an, bn, tail(xs), cons(xa_be_leaf_rw_r17_av(ref, an, bn, head(xs)), acc))

def xa_be_leaf_rw_r17_fix_in_p(av, lo, hi):
    return (
        (
            (al_bool((xa_be_leaf_iv_lo(av) >= lo)) and al_bool((xa_be_leaf_iv_hi(av) <= hi)))
            if al_truthy(xa_be_leaf_iv_z(av))
            else None
        )
        if vecp(av)
        else None
    )

def xa_be_leaf_rw_r17_span_ok_p(ap, ao, anv):
    return (
        (
            (
                al_bool((((xa_be_leaf_iv_hi(ap) + xa_be_leaf_iv_hi(ao)) + xa_be_leaf_iv_hi(anv)) <= (xa_be_leaf_iv_smax() - 8)))
                if al_truthy(xa_be_leaf_rw_r17_fix_in_p(anv, 0, 2147483648))
                else None
            )
            if al_truthy(xa_be_leaf_rw_r17_fix_in_p(ao, 0, 2147483648))
            else None
        )
        if al_truthy(xa_be_leaf_rw_r17_fix_in_p(ap, 8, (xa_be_leaf_iv_smax() - 2147483656)))
        else None
    )

# Compact R17 template interpreter: `(d op . args)` defaults dst type to `"i64"` (use `b1`/`val`/`ptr`/`i8`/`i32`
# shorthand opcodes `vb`/`fw`/`i2p`/`ld8`/`ld32`/`ld64`/`st8`/`st64`/`st64m`/`z64`/`t8`/`hc`/`crt`/`+`/`-`/`*`/`&`/`|`/`^`/`~`/`<<`/`>>`/`>>s`/`==`/`!=`/`<`/`<=`/`>`/`>=`/`u<`/`u<=`/`u>`/`u>=`/`ctz`/`neg`)
# so all 14 R17 templates fit in ~3.5 KiB total in `.data` with 0 B static cons `.bss`.
def xa_be_leaf_rw_r17_eas(p, env, as_, acc):
    if (as_ is None):
        return reverse(acc)
    else:
        a = head(as_)
        return xa_be_leaf_rw_r17_eas(p, env, tail(as_), cons(
            ([sym("imm-i"), a] if numberp(a) else ([sym("var"), (p + a)] if stringp(a) else ([sym("imm-t")] if al_eq(a, True) else ([sym("imm-nil")] if al_eq(a, None) else ((lambda __xar_k: ([sym("imm-i"), -7046029288634856825] if al_equal(__xar_k, sym("kp1")) else ([sym("imm-i"), -4417276706812531889] if al_equal(__xar_k, sym("kp2")) else ([sym("imm-i"), 1609587929392839161] if al_equal(__xar_k, sym("kp3")) else ([sym("imm-i"), -8796714831421723037] if al_equal(__xar_k, sym("kp4")) else ([sym("imm-i"), 2870177450012600261] if al_equal(__xar_k, sym("kp5")) else ([sym("imm-i"), 72340172838076673] if al_equal(__xar_k, sym("km01")) else ([sym("imm-i"), -9187201950435737472] if al_equal(__xar_k, sym("km80")) else (env.get(a) if (a in env) else [sym("var"), (p + str(a))])))))))))(a) if symbolp(a) else ([sym("imm-type"), str(nth(1, a))] if al_eq(head(a), sym("ty")) else ([sym("imm-sym"), str(nth(1, a))] if al_eq(head(a), sym("sym")) else [sym("imm-data"), str(nth(1, a))]))))))),
            acc
        ))

# Decode compact R17 op alias `s` to AIR-L opcode string (zero static cons pairs in `.data`).
def xa_be_leaf_rw_r17_op(s):
    __xar_case_k = s
    if al_equal(__xar_case_k, sym("vb")):
        return "l.val.bits"
    elif al_equal(__xar_case_k, sym("fw")):
        return "l.fix.word"
    elif al_equal(__xar_case_k, sym("i2p")):
        return "l.i64.to.ptr"
    elif al_equal(__xar_case_k, sym("hc")):
        return "h.const"
    elif al_equal(__xar_case_k, sym("crt")) or al_equal(__xar_case_k, sym("crti")):
        return "call.rt"
    elif al_equal(__xar_case_k, sym("+")):
        return "l.add"
    elif al_equal(__xar_case_k, sym("-")):
        return "l.sub"
    elif al_equal(__xar_case_k, sym("*")):
        return "l.mul"
    elif al_equal(__xar_case_k, sym("&")):
        return "l.and"
    elif al_equal(__xar_case_k, sym("bor")):
        return "l.or"
    elif al_equal(__xar_case_k, sym("^")):
        return "l.xor"
    elif al_equal(__xar_case_k, sym("~")):
        return "l.not"
    elif al_equal(__xar_case_k, sym("neg")):
        return "l.neg"
    elif al_equal(__xar_case_k, sym("<<")):
        return "l.shl"
    elif al_equal(__xar_case_k, sym(">>")):
        return "l.shr"
    elif al_equal(__xar_case_k, sym(">>s")):
        return "l.sar"
    elif al_equal(__xar_case_k, sym("ctz")):
        return "l.ctz"
    elif al_equal(__xar_case_k, sym("z64")):
        return "l.zext"
    elif al_equal(__xar_case_k, sym("t8")):
        return "l.trunc"
    elif al_equal(__xar_case_k, sym("==")):
        return "l.eq"
    elif al_equal(__xar_case_k, sym("!=")):
        return "l.ne"
    elif al_equal(__xar_case_k, sym("<")):
        return "l.lt"
    elif al_equal(__xar_case_k, sym("<=")):
        return "l.le"
    elif al_equal(__xar_case_k, sym(">")):
        return "l.gt"
    elif al_equal(__xar_case_k, sym(">=")):
        return "l.ge"
    elif al_equal(__xar_case_k, sym("u<")):
        return "l.ult"
    elif al_equal(__xar_case_k, sym("u<=")):
        return "l.ule"
    elif al_equal(__xar_case_k, sym("u>")):
        return "l.ugt"
    elif al_equal(__xar_case_k, sym("u>=")):
        return "l.uge"
    elif al_equal(__xar_case_k, sym("ld8")) or al_equal(__xar_case_k, sym("ld32")) or al_equal(__xar_case_k, sym("ld64")):
        return "l.loadx"
    elif al_equal(__xar_case_k, sym("st8")) or al_equal(__xar_case_k, sym("st64")):
        return "l.storex"
    elif al_equal(__xar_case_k, sym("st64m")):
        return "l.store"
    else:
        return None

def xa_be_leaf_rw_r17_eis(p, env, ss, acc):
    if (ss is None):
        return reverse(acc)
    else:
        s = head(ss)
        d = nth(0, s)
        so = nth(1, s)
        if al_eq(so, sym("rol")):
            dn = (p + str(d))
            xv = head(xa_be_leaf_rw_r17_eas(p, env, [nth(2, s)], None))
            k = nth(3, s)
            i0 = xa_be_leaf_rw_mk((dn + "a"), "i64", "l.shl", [xv, [sym("imm-i"), k]])
            i1 = xa_be_leaf_rw_mk((dn + "b"), "i64", "l.shr", [xv, [sym("imm-i"), al_wrap((64 - k))]])
            i2 = xa_be_leaf_rw_mk(dn, "i64", "l.or", [[sym("var"), (dn + "a")], [sym("var"), (dn + "b")]])
            return xa_be_leaf_rw_r17_eis(p, env, tail(ss), cons(i2, cons(i1, cons(i0, acc))))
        else:
            mop = xa_be_leaf_rw_r17_op(so)
            op = (mop if al_truthy(mop) else str(nth(2, s)))
            ty = (
                str(so)
                if (mop is None)
                else (lambda __xar_k: ("val" if al_equal(__xar_k, sym("fw")) or al_equal(__xar_k, sym("hc")) or al_equal(__xar_k, sym("crt")) else ("ptr" if al_equal(__xar_k, sym("i2p")) else ("i8" if al_equal(__xar_k, sym("t8")) or al_equal(__xar_k, sym("ld8")) else ("i32" if al_equal(__xar_k, sym("ld32")) else ("b1" if al_equal(__xar_k, sym("==")) or al_equal(__xar_k, sym("!=")) or al_equal(__xar_k, sym("<")) or al_equal(__xar_k, sym("<=")) or al_equal(__xar_k, sym(">")) or al_equal(__xar_k, sym(">=")) or al_equal(__xar_k, sym("u<")) or al_equal(__xar_k, sym("u<=")) or al_equal(__xar_k, sym("u>")) or al_equal(__xar_k, sym("u>=")) else "i64"))))))(so)
            )
            eas0 = xa_be_leaf_rw_r17_eas(p, env, (tail(tail(s)) if al_truthy(mop) else tail(tail(tail(s)))), None)
            eas = (xa_append_fast(eas0, [[sym("imm-i"), 1], [sym("imm-i"), 0]]) if (al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("ld8")) or al_equal(__xar_k, sym("ld32")) or al_equal(__xar_k, sym("ld64")) else None))(so)) and
                al_num_eq(xa_list_len(eas0), 2)) else ([nth(0, eas0), nth(1, eas0), [sym("imm-i"), 1], [sym("imm-i"), 0], nth(2, eas0)] if (al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("st8")) or al_equal(__xar_k, sym("st64")) else None))(so)) and
                al_num_eq(xa_list_len(eas0), 3)) else eas0))
            as_ = (lambda __xar_k: (cons([sym("imm-type"), "i64"], eas) if al_equal(__xar_k, sym("z64")) or al_equal(__xar_k, sym("ld64")) or al_equal(__xar_k, sym("st64")) or al_equal(__xar_k, sym("st64m")) else (cons([sym("imm-type"), "i32"], eas) if al_equal(__xar_k, sym("ld32")) else (cons([sym("imm-type"), "i8"], eas) if al_equal(__xar_k, sym("t8")) or al_equal(__xar_k, sym("ld8")) or al_equal(__xar_k, sym("st8")) else eas))))(so)
            return xa_be_leaf_rw_r17_eis(p, env, tail(ss), cons(
                (xa_air_mk_inst(None, op, as_, None, None, None) if (d is None) else (xa_air_mk_inst([[(p + str(d)), "ptr"]], op, as_, None, None, [["cap", "ffi"]]) if al_equal(op, "l.i64.to.ptr") else xa_be_leaf_rw_mk((p + str(d)), ty, op, as_))),
                acc
            ))

def xa_be_leaf_rw_r17_etm(p, env, tm):
    if al_eq(head(tm), sym("j")):
        return xa_air_mk_term(
            "jump",
            [[sym("blk-ref"), (p + str(nth(1, tm))), xa_be_leaf_rw_r17_eas(p, env, nth(2, tm), None)]],
            None,
            None
        )
    else:
        return xa_air_mk_term(
            "br",
            [
                [sym("var"), (p + str(nth(1, tm)))],
                [sym("blk-ref"), (p + str(nth(2, tm))), xa_be_leaf_rw_r17_eas(p, env, nth(3, tm), None)],
                [sym("blk-ref"), (p + str(nth(4, tm))), xa_be_leaf_rw_r17_eas(p, env, nth(5, tm), None)]
            ],
            None,
            None
        )

# Instantiate R17 template block parameter list `ps` under fresh prefix `p` (defaulting untyped params to `i64`).
def xa_be_leaf_rw_r17_eps(p, ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        e = head(ps)
        return xa_be_leaf_rw_r17_eps(p, tail(ps), cons(([(p + str(head(e))), str(nth(1, e)), None] if pairp(e) else [(p + str(e)), "i64", None]), acc))

def xa_be_leaf_rw_r17_ebs(p, env, bs, acc):
    if (bs is None):
        return reverse(acc)
    else:
        b = head(bs)
        at = (nth(4, b) if pairp(tail(tail(tail(tail(b))))) else None)
        return xa_be_leaf_rw_r17_ebs(p, env, tail(bs), cons(
            xa_be_leaf_rb_mk((p + str(nth(0, b))), xa_be_leaf_rw_r17_eps(p, nth(1, b), None), xa_be_leaf_rw_r17_eis(p, env, nth(2, b), None), xa_be_leaf_rw_r17_etm(p, env, nth(3, b)), at),
            acc
        ))

# Splice expanded blocks `(pre-extra pre-term new-blks jn jty bail-or-nil)` into block `bn` at `(pre . post)` for `dn`.
def xa_be_leaf_rw_r17_commit(ref, bn, b, pre, post, dn, pre_is, pre_tm, new_blks, jn, jty, bail):
    r1 = xa_be_leaf_rw_put_blk(ref, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), xa_append_fast(pre, pre_is), pre_tm, xa_be_leaf_rb_attrs(b)))
    pb = xa_be_leaf_rw_r17_put_bs(r1, new_blks, None, None)
    r3 = xa_be_leaf_rw_put_blk(nth(0, pb), xa_be_leaf_rb_mk(jn, [[dn, jty, None]], post, xa_be_leaf_rb_term(b), None))
    r4 = xa_be_leaf_rw_excl_split(map_put(r3, "order", xa_be_leaf_rw_splice(r3.get("order"), bn, xa_append_fast(cons(bn, nth(1, pb)), [jn]))), bn, jn)
    return xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r4, [sym("r17"), bn, jn, dn, xa_be_leaf_rw_r17_is_effs(pre_is, None), nth(2, pb), bail]))

def xa_be_leaf_rw_r17_put_bs(ref, bs, nms, effs):
    if (bs is None):
        return [ref, reverse(nms), reverse(effs)]
    else:
        b = head(bs)
        return xa_be_leaf_rw_r17_put_bs(xa_be_leaf_rw_put_blk(ref, b), tail(bs), cons(xa_be_leaf_rb_name(b), nms), cons(cons(xa_be_leaf_rb_name(b), xa_be_leaf_rw_r17_is_effs(xa_be_leaf_rb_insts(b), None)), effs))

# Parse a flat-string R17 template `(pre-tpl tm-tpl blks-tpl)` on demand (zero static cons/GC-root bloat in `.data`/`.bss`).
def xa_be_leaf_rw_r17_p(s, bp):
    xs = xa_std_parse_lisp(s)
    return [nth(0, xs), nth(1, xs), nth(2, xs), bp]

# Single-engine R17 template expansion: `(pre-tpl tm-tpl blks-tpl bail-p)` -> 1 shared `fresh`/`eis`/`ebs`/`commit`.
def xa_be_leaf_rw_r17_spec(ref, an, bn, rs, args, avs, pre):
    z0 = xa_be_leaf_iv_const(0)
    na = xa_list_len(args)
    pse = "((pw vb a1)(pb >> pw 3)(pp i2p pb)(sw vb a2)(sv >>s sw 3)(ew vb a3)(ev >>s ew 3)"
    if (al_equal(rs, "rt_ffi_crc32c") and
        al_num_eq(na, 3) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(1, avs)))):
        bp = (
            (
                xa_be_leaf_rw_r9g_pre_ok_p(ref, an, bn, pre)
                if (not (bn in xa_be_leaf_rw_touched(ref)))
                else None
            )
            if (xa_be_leaf_iv_hi(nth(1, avs)) > 2048)
            else None
        )
        return xa_be_leaf_rw_r17_p(("((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(tb hc (dt __leaf_crc32c_t0))" + ("(g u<= nv 32))(b g h (0 4294967295) _bl nil)" if al_truthy(bp) else ")(j h (0 4294967295))") + "((h (i c)((lc < i nv))(b lc b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(xr ^ c bz)(ix & xr 255)(t3 ld32 tb ix 4 11)(tz z64 t3)(cs >> c 8)(c1 ^ cs tz)(i1 + i 1))(j h (i1 c1)))(d nil((fx ^ c 4294967295)(fa & fx 4294967295)(fs << fa 3)(f fw fs))(j _j (f))))"), bp)
    elif (al_equal(rs, "rt_ffi_find_byte") and
        al_num_eq(na, 5) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs))) and
        al_truthy(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax())) and
        al_truthy(xa_be_leaf_rw_r17_fix_in_p(nth(3, avs), 0, 2040)) and
        al_truthy(xa_be_leaf_rw_r17_le_dom_p(ref, an, bn, nth(2, args), nth(3, args)))):
        return xa_be_leaf_rw_r17_p((pse + "(bw vb a4)(bv >>s bw 3)(rp * bv km01)(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(x ^ w rp)(x1 - x km01)(nx ~ x)(m0 & x1 nx)(m & m0 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(ce == bz bv))(b ce h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((m1 hc -1))(j _j (m1))))"), None)
    elif (al_equal(rs, "rt_ffi_memeq") and
        al_num_eq(na, 6) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), nth(1, avs), nth(4, avs))) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(2, avs), nth(3, avs), nth(4, avs)))):
        return xa_be_leaf_rw_r17_p("((w1 vb a1)(b1 >> w1 3)(o1 vb a2)(v1 >>s o1 3)(q1 + b1 v1)(p1 i2p q1)(w2 vb a3)(b2 >> w2 3)(o2 vb a4)(v2 >>s o2 3)(q2 + b2 v2)(p2 i2p q2)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((u1 ld64 p1 i)(u2 ld64 p2 i)(ce == u1 u2))(b ce sn nil nq nil))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil eq nil))(tb nil((x1 ld8 p1 ti)(z1 z64 x1)(x2 ld8 p2 ti)(z2 z64 x2)(cb == z1 z2))(b cb tn nil nq nil))(tn nil((t1 + ti 1))(j th (t1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))", None)
    elif (al_equal(rs, "rt_ffi_memset") and
        al_num_eq(na, 4) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs))) and
        al_truthy(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, 2040))):
        return xa_be_leaf_rw_r17_p("((dw vb a1)(db >> dw 3)(dp i2p db)(bw vb a2)(bv >>s bw 3)(b8 t8 bv)(rp * bv km01)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((nil st64 dp i rp)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (a3)))(tb nil((nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))", None)
    elif ((al_equal(rs, "rt_ffi_memcpy") and
            al_num_eq(na, 4) and
            al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs))) and
            al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(1, avs), z0, nth(2, avs)))) or
        (al_equal(rs, "rt_ffi_copy_at") and
            al_num_eq(na, 6) and
            al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), nth(1, avs), nth(4, avs))) and
            al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(2, avs), nth(3, avs), nth(4, avs))))):
        cat_p = al_bool(al_num_eq(na, 6))
        return xa_be_leaf_rw_r17_p(((
            "((dw vb a1)(db >> dw 3)(do vb a2)(dv >>s do 3)(da + db dv)(dp i2p da)(sw vb a3)(sb >> sw 3)(so vb a4)(sv >>s so 3)(sa + sb sv)(sp i2p sa)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))"
            if al_truthy(cat_p)
            else "((dw vb a1)(db >> dw 3)(dp i2p db)(sw vb a2)(sb >> sw 3)(sp i2p sb)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))"
        ) + "(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 sp i)(nil st64 dp i w)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (" + ("a5" if al_truthy(cat_p) else "a3") + ")))(tb nil((b8 ld8 sp ti)(nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))"), None)
    else:
        return xa_be_leaf_rw_r17_spec_b(ref, an, bn, rs, args, avs, pse)

# Generate one XXH64 stripe round (`m-p = nil`) or lane-merge round (`m-p = t`) template string for lane `j`.
def xa_be_leaf_rw_r17_xxh_s(m_p, j, a):
    k = str(j)
    if al_truthy(m_p):
        return ("(t" + k + " * v" + k + " kp2)(u" + k + "c rol t" + k + " 31)(u" + k + " * u" + k + "c kp1)(x" + k + " ^ " + a + " u" + k + ")(y" + k + " * x" + k + " kp1)(z" + k + " + y" + k + " kp4)")
    else:
        return ("(w" + k + " ld64 pp si 1 " + str(a) + ")(m" + k + " * w" + k + " kp2)(q" + k + " + v" + k + " m" + k + ")(r" + k + " rol q" + k + " 31)(n" + k + " * r" + k + " kp1)")

# Exact upstream XXH64 R17 template (`rt_ffi_xxh64`, 4-lane stripe + 8/4/1 tail + avalanche).
def xa_be_leaf_rw_r17_xxh64(raw_seed_p):
    return xa_be_leaf_rw_r17_p(((
        "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3))(j kj (a3))("
        if al_truthy(raw_seed_p)
        else "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(kw vb a3)(kt & kw 7)(kf == kt 0))(b kf kfx nil kcl nil)((kfx nil((k0 >>s kw 3))(j kj (k0)))(kcl nil((k1 crti (sym rt_w1d_val_to_low_u64) a3))(j kj (k1))(\"cold\"))"
    ) + "(kj (kv)((g32 >= nv 32))(b g32 s0 nil sm nil))(s0 nil((v1a + kv kp1)(v10 + v1a kp2)(v20 + kv kp2)(v40 - kv kp1)(l32 - nv 32))(j sl (0 v10 v20 kv v40)))(sl (si v1 v2 v3 v4)((sc <= si l32))(b sc sb nil sd nil))(sb nil(" + xa_be_leaf_rw_r17_xxh_s(None, 1, 0) + xa_be_leaf_rw_r17_xxh_s(None, 2, 8) + xa_be_leaf_rw_r17_xxh_s(None, 3, 16) + xa_be_leaf_rw_r17_xxh_s(None, 4, 24) + "(si2 + si 32))(j sl (si2 n1 n2 n3 n4)))(sd nil((c1 rol v1 1)(c2 rol v2 7)(c3 rol v3 12)(c4 rol v4 18)(h0a + c1 c2)(h0b + c3 c4)(h00 + h0a h0b)" + xa_be_leaf_rw_r17_xxh_s(True, 1, "h00") + xa_be_leaf_rw_r17_xxh_s(True, 2, "z1") + xa_be_leaf_rw_r17_xxh_s(True, 3, "z2") + xa_be_leaf_rw_r17_xxh_s(True, 4, "z3") + ")(j ta (si z4)))(sm nil((hs + kv kp5))(j ta (0 hs)))(ta (ti h0)((h1 + h0 nv)(l8 - nv 8))(j t8h (ti h1)))(t8h (i8 h8)((c8 <= i8 l8))(b c8 t8b nil t4 nil))(t8b nil((w8 ld64 pp i8)(p8 * w8 kp2)(q8 rol p8 31)(k8 * q8 kp1)(x8 ^ h8 k8)(d8 rol x8 27)(e8 * d8 kp1)(h8n + e8 kp4)(i8n + i8 8))(j t8h (i8n h8n)))(t4 nil((l4 - nv 4)(c40 <= i8 l4))(b c40 t4b nil t1h (i8 h8)))(t4b nil((w40 ld32 pp i8)(w4z z64 w40)(k4 * w4z kp1)(x40 ^ h8 k4)(d4 rol x40 23)(e4 * d4 kp2)(h4n + e4 kp3)(i4n + i8 4))(j t1h (i4n h4n)))(t1h (i1 h1a)((c10 < i1 nv))(b c10 t1b nil av nil))(t1b nil((b10 ld8 pp i1)(b1z z64 b10)(k10 * b1z kp5)(x10 ^ h1a k10)(d1 rol x10 11)(h1n * d1 kp1)(i1n + i1 1))(j t1h (i1n h1n)))(av nil((av1 >> h1a 33)(av2 ^ h1a av1)(av3 * av2 kp2)(av4 >> av3 29)(av5 ^ av3 av4)(av6 * av5 kp3)(av7 >> av6 32)(hf ^ av6 av7)(rv crt (sym rt_w1d_u64_to_val) hf))(j _j (rv))))"), None)

# R17 template builder for LEB128/ZigZag read (`zz-p = nil/t`) and write (`zz-p = nil/t`).
def xa_be_leaf_rw_r17_read_leb(zz_p, pse):
    return xa_be_leaf_rw_r17_p((pse + "(ow vb a4)(ob >> ow 3)(fw vb a5)(fv >>s fw 3)(oa + ob fv)(op i2p oa)(ce >= sv ev))(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((b0 ld8 pp sv)(z0 z64 b0)(c0 < z0 128)(p1 + sv 1))(b c0 st (z0 p1) lp0 nil))(lp0 nil((q0 & z0 127))(j lh (p1 q0 7)))(lh (p ac sh)((cs < sh 63))(b cs lb nil b9c nil))(lb nil((cp >= p ev))(b cp er nil lb2 nil))(lb2 nil((bi ld8 pp p)(bz z64 bi)(p2 + p 1)(bm & bz 127)(bs << bm sh)(q2 bor ac bs)(hi & bz 128)(cd == hi 0)(sh2 + sh 7))(b cd st (q2 p2) lh (p2 q2 sh2)))(b9c nil((cp9 >= p ev))(b cp9 er nil b9 nil))(b9 nil((b98 ld8 pp p)(b9z z64 b98)(ov9 u> b9z 1)(b9s << b9z 63)(q9 bor ac b9s)(p9 + p 1))(b ov9 er nil st (q9 p9)))" + (
        "(st (rv0 rp)((zs >> rv0 1)(za & rv0 1)(zn neg za)(zv ^ zs zn)(nil st64m op 0 zv)(rs << rp 3)(rw fw rs))(j _j (rw))))"
        if al_truthy(zz_p)
        else "(st (rv0 rp)((nil st64m op 0 rv0)(rs << rp 3)(rw fw rs))(j _j (rw))))"
    )), None)

# Build R17 LEB128/ZigZag write template string (`zz-p` = zigzag, `raw-u-p` = untagged `raw-u64-mod` input).
def xa_be_leaf_rw_r17_write_leb(zz_p, raw_u_p, pse):
    return xa_be_leaf_rw_r17_p((pse + ("(vw vb a4)(vs >>s vw 3)(vl << vs 1)(vr >>s vs 63)(u0 ^ vl vr)(ce >= sv ev))" if al_truthy(zz_p) else ("(u0 + a4 0)(ce >= sv ev))" if al_truthy(raw_u_p) else "(vw vb a4)(u0 >> vw 3)(ce >= sv ev))")) + "(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((c1 u< u0 128))(b c1 f1 nil ch (u0 1)))(f1 nil((b0 t8 u0)(nil st8 pp sv b0)(p1 + sv 1)(s1 << p1 3)(w1 fw s1))(j _j (w1)))(ch (tt nd)((ct u>= tt 128))(b ct cb nil ck nil))(cb nil((t2 >> tt 7)(n2 + nd 1))(j ch (t2 n2)))(ck nil((pe + sv nd)(ov > pe ev))(b ov er nil wh (sv u0)))(wh (wp wv)((cw2 u>= wv 128))(b cw2 wb nil wd nil))(wb nil((wm & wv 127)(wo bor wm 128)(w8 t8 wo)(nil st8 pp wp w8)(wp2 + wp 1)(wv2 >> wv 7))(j wh (wp2 wv2)))(wd nil((wf8 t8 wv)(nil st8 pp wp wf8)(wpf + wp 1)(ws << wpf 3)(ww fw ws))(j _j (ww))))"), None)

# Second half of R17 specs (XXH64, JSON WS/special SWAR, `.rodata` span_eq, LEB128/ZigZag read/write).
def xa_be_leaf_rw_r17_spec_b(ref, an, bn, rs, args, avs, pse):
    z0 = xa_be_leaf_iv_const(0)
    na = xa_list_len(args)
    if (al_equal(rs, "rt_ffi_xxh64") and
        al_num_eq(na, 4) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(1, avs)))):
        sn = xa_be_leaf_rw_vname(nth(3, args))
        stg = (ref.get("tags").get(sn) if al_truthy(sn) else None)
        raw_p = (
            (al_equal(xa_be_leaf_rw_ty(ref, sn), "i64") and al_equal(stg, "raw-u64-mod"))
            if al_truthy(sn)
            else None
        )
        ok = (
            raw_p
            if al_truthy(raw_p)
            else al_or(
                (xa_be_leaf_iv_z(nth(2, avs)) if vecp(nth(2, avs)) else None),
                lambda: (al_equal(stg, "tagged-60-unsigned") or al_equal(stg, "tagged-61-signed"))
            )
        )
        if al_truthy(ok):
            return xa_be_leaf_rw_r17_xxh64(raw_p)
        else:
            return None
    elif (al_equal(rs, "rt_ffi_skip_json_ws") and
        al_num_eq(na, 4) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs))) and
        al_truthy(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax())) and
        al_truthy(xa_be_leaf_rw_r17_le_dom_p(ref, an, bn, nth(2, args), nth(3, args)))):
        return xa_be_leaf_rw_r17_p((pse + ")(j h (sv))((h (i)((c < i ev))(b c b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(cg > bz 32))(b cg d nil b2 nil))(b2 nil((sh >> 4294977024 bz)(m & sh 1)(cw != m 0)(i1 + i 1))(b cw h (i1) d nil))(d nil((fs << i 3)(f fw fs))(j _j (f))))"), None)
    elif (al_equal(rs, "rt_ffi_find_json_special") and
        al_num_eq(na, 4) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs))) and
        al_truthy(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax())) and
        al_truthy(xa_be_leaf_rw_r17_le_dom_p(ref, an, bn, nth(2, args), nth(3, args)))):
        return xa_be_leaf_rw_r17_p((pse + "(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(q ^ w 2459565876494606882)(b ^ w 6655295901103053916)(w0 - w 2314885530818453536)(lo bor w w0)(q1 - q km01)(nq ~ q)(mq & q1 nq)(b1 - b km01)(nb ~ b)(mb & b1 nb)(m0 bor mq mb)(m1 bor lo m0)(m & m1 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(bd - bz 32)(s1 u> bd 95))(b s1 h2 nil tb2 nil))(tb2 nil((s3 == bz 34))(b s3 h2 nil tb3 nil))(tb3 nil((s4 == bz 92))(b s4 h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((es << ev 3)(ew2 fw es))(j _j (ew2))))"), None)
    elif (al_equal(rs, "rt_ffi_span_eq") and al_num_eq(na, 4)):
        ro = ref.get("ro")
        hi = (xa_be_leaf_rw_dop(ref, xa_be_leaf_rw_vname(nth(3, args)), "h.const") if mapp(ro) else None)
        a0 = (
            xa_be_leaf_rw_arg(hi, 0)
            if (al_truthy(hi) and al_equal(xa_be_leaf_rw_dty(hi), "val"))
            else None
        )
        re = (
            ro.get(str(nth(1, a0)))
            if (pairp(a0) and al_eq(head(a0), sym("imm-data")) and (str(nth(1, a0)) in ro))
            else None
        )
        sl = (nth(1, re) if (al_truthy(re) and al_eq(head(re), sym("str"))) else None)
        if (al_truthy(sl) and
            al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), nth(1, avs), xa_be_leaf_iv_const((sl * 8))))):
            return xa_be_leaf_rw_r17_p(("((pw vb a1)(pb >> pw 3)(ow vb a2)(ov >>s ow 3)(pa + pb ov)(pp i2p pa))(j h (0))((h (i)((c < i " + str(sl) + "))(b c b nil eq nil))(b nil((x1 ld8 pp i)(z1 z64 x1)(x2 ld8 a3 i 1 14)(z2 z64 x2)(ce == z1 z2))(b ce n nil nq nil))(n nil((i1 + i 1))(j h (i1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))"), None)
        else:
            return None
    elif ((al_equal(rs, "rt_ffi_read_leb128_to") or al_equal(rs, "rt_ffi_read_zigzag_to")) and
        al_num_eq(na, 6) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs))) and
        al_truthy(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax())) and
        al_truthy(xa_be_leaf_rw_r17_le_dom_p(ref, an, bn, nth(2, args), nth(3, args))) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(3, avs), nth(4, avs), xa_be_leaf_iv_const(64)))):
        return xa_be_leaf_rw_r17_read_leb(al_equal(rs, "rt_ffi_read_zigzag_to"), pse)
    elif ((al_equal(rs, "rt_ffi_write_leb128") or al_equal(rs, "rt_ffi_write_zigzag")) and
        al_num_eq(na, 5) and
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs))) and
        al_truthy(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax())) and
        al_truthy(xa_be_leaf_rw_r17_le_dom_p(ref, an, bn, nth(2, args), nth(3, args)))):
        zz_p = al_equal(rs, "rt_ffi_write_zigzag")
        vn = xa_be_leaf_rw_vname(nth(4, args))
        raw_p = (
            (
                (
                    al_equal(xa_be_leaf_rw_ty(ref, vn), "i64") and
                    al_equal(ref.get("tags").get(vn), "raw-u64-mod")
                )
                if al_truthy(vn)
                else None
            )
            if (not al_truthy(zz_p))
            else None
        )
        vok = ((xa_be_leaf_iv_z(nth(3, avs)) if vecp(nth(3, avs)) else None) if al_truthy(zz_p) else (True if al_truthy(raw_p) else xa_be_leaf_rw_r17_fix_in_p(nth(3, avs), 0, xa_be_leaf_iv_smax())))
        if al_truthy(vok):
            return xa_be_leaf_rw_r17_write_leb(zz_p, raw_p, pse)
        else:
            return None
    else:
        return None

# True when `so <= eo` is proven at block `bn` by intervals or a strictly dominating single-entry compare edge.
def xa_be_leaf_rw_r17_le_dom_p(ref, an, bn, so, eo):
    return (
        True
        if (xa_be_leaf_iv_hi(xa_be_leaf_rw_av(an, bn, so)) <= xa_be_leaf_iv_lo(xa_be_leaf_rw_av(an, bn, eo)))
        else (
            lambda bi, cfg, sk, ek:
                (
                    (
                        (
                            xa_be_leaf_rw_r17_le_walk(ref, cfg, an.get("idom"), bi, sk, ek, ref.get("order"))
                            if al_truthy(ek)
                            else None
                        )
                        if al_truthy(sk)
                        else None
                    )
                    if al_truthy(bi)
                    else None
                )
        )(xa_be_leaf_iv_bidx(an, bn), an.get("cfg"), (
                xa_be_leaf_iv_ckey(an.get("cfg"), nth(1, so))
                if (pairp(so) and al_eq(head(so), sym("var")))
                else None
            ), (
                xa_be_leaf_iv_ckey(an.get("cfg"), nth(1, eo))
                if (pairp(eo) and al_eq(head(eo), sym("var")))
                else None
            ))
    )

def xa_be_leaf_rw_r17_le_walk(ref, cfg, idom, bi, sk, ek, ns):
    if (ns is None):
        return None
    else:
        pn = head(ns)
        b = xa_be_leaf_rw_blk(ref, pn)
        ta = (
            xa_air_term_args(xa_be_leaf_rb_term(b))
            if (al_truthy(b) and al_equal(xa_be_leaf_rw_top(b), "br"))
            else None
        )
        ci = (xa_be_leaf_rw_dinst(ref, xa_be_leaf_rw_vname(head(ta))) if al_truthy(ta) else None)
        op = (xa_be_leaf_rw_op(ci) if al_truthy(ci) else "")
        a0 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0)) if al_truthy(ci) else None)
        a1 = (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 1)) if al_truthy(ci) else None)
        k0 = (xa_be_leaf_iv_ckey(cfg, a0) if al_truthy(a0) else None)
        k1 = (xa_be_leaf_iv_ckey(cfg, a1) if al_truthy(a1) else None)
        lt_p = (al_equal(op, "l.lt") or al_equal(op, "l.le"))
        gt_p = (al_equal(op, "l.gt") or al_equal(op, "l.ge"))
        slot = ((1 if al_truthy(lt_p) else (2 if al_truthy(gt_p) else 0)) if (al_equal(k0, sk) and al_equal(k1, ek)) else ((1 if al_truthy(gt_p) else (2 if al_truthy(lt_p) else 0)) if (al_equal(k0, ek) and al_equal(k1, sk)) else 0))
        tn = (nth(1, nth(slot, ta)) if (slot > 0) else None)
        tbi = (cfg.get("bidx").get(tn) if al_truthy(tn) else None)
        if (al_truthy(tbi) and
            al_truthy(xa_be_leaf_rw_single_entry_p(ref, tn, pn, slot)) and
            al_truthy(xa_be_leaf_iv_dom_p(idom, tbi, bi))):
            return True
        else:
            return xa_be_leaf_rw_r17_le_walk(ref, cfg, idom, bi, sk, ek, tail(ns))

# True when runtime symbol `rs` is one of the 14 pure borrowed-slice FFI routines expanded by R17.
def xa_be_leaf_rw_r17_sym_p(rs):
    return (
        (
            (
                xa_set_has(
                    rs,
                    " rt_ffi_crc32c rt_ffi_find_byte rt_ffi_memeq rt_ffi_memset rt_ffi_memcpy rt_ffi_copy_at rt_ffi_xxh64 rt_ffi_skip_json_ws rt_ffi_find_json_special rt_ffi_span_eq rt_ffi_read_leb128_to rt_ffi_read_zigzag_to rt_ffi_write_leb128 rt_ffi_write_zigzag "
                )
                if al_truthy(string_eq_at(rs, 0, "rt_ffi_"))
                else None
            )
            if (al_len(rs) >= 12)
            else None
        )
        if stringp(rs)
        else None
    )

# (R17) Checked borrowed-slice FFI call expansion for `dn = (call.rt (sym rt_ffi_*) ...)`.
def xa_be_leaf_rw_r17(ref, dn):
    d = xa_be_leaf_rw_def(ref, dn)
    bn = (head(d) if (al_truthy(d) and (not al_eq(tail(d), sym("param")))) else None)
    ci = (tail(d) if al_truthy(bn) else None)
    rs = (xa_be_leaf_rw_rt_sym(ci) if al_truthy(ci) else "")
    args = (xa_air_inst_args(ci) if al_truthy(ci) else None)
    cap_ok = xa_air_cap_allowed_p(xa_air_cap_bit("ffi"), (lambda c: (0 if (c is None) else c))(ref.get("caps")))
    if (not (al_truthy(cap_ok) and
        al_truthy(xa_be_leaf_rw_r17_sym_p(rs)) and
        ((not al_equal(rs, "rt_ffi_crc32c")) or al_truthy(ref.get("crc-ok"))))):
        return sym("fail")
    else:
        ra = xa_be_leaf_rw_an(ref)
        ref1 = head(ra)
        an = tail(ra)
        b = xa_be_leaf_rw_blk(ref1, bn)
        sp = (
            xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(b), ci, None)
            if (al_truthy(b) and (not al_eq(an, sym("fail"))))
            else None
        )
        spec = (
            xa_be_leaf_rw_r17_spec(ref1, an, bn, rs, args, xa_be_leaf_rw_r17_avs(ref1, an, bn, tail(args), None), head(sp))
            if al_truthy(sp)
            else None
        )
        if (spec is None):
            return sym("fail")
        else:
            fr = xa_be_leaf_rw_fresh(ref1, (dn + "_r"))
            p = head(fr)
            r0 = (
                (
                    lambda ro0:
                        map_put(tail(fr), "ro", map_put((ro0 if mapp(ro0) else {}), "__leaf_crc32c_t0", [sym("i32v"), 256, None]))
                )(tail(fr).get("ro"))
                if al_equal(rs, "rt_ffi_crc32c")
                else tail(fr)
            )
            env = xa_be_leaf_rw_r17_env([sym("a1"), sym("a2"), sym("a3"), sym("a4"), sym("a5")], tail(args), {})
            pre_is = xa_be_leaf_rw_r17_eis(p, env, nth(0, spec), None)
            pre_tm = xa_be_leaf_rw_r17_etm(p, env, nth(1, spec))
            bs0 = xa_be_leaf_rw_r17_ebs(p, env, nth(2, spec), None)
            bp = nth(3, spec)
            blks = (
                cons(xa_be_leaf_rb_mk((p + "_bl"), None, None, xa_be_leaf_rw_bail_term(), ["cold"]), bs0)
                if al_truthy(bp)
                else bs0
            )
            return xa_be_leaf_rw_r17_commit(r0, bn, b, head(sp), tail(tail(sp)), dn, pre_is, pre_tm, blks, (p + "_j"), "val", ((p + "_bl") if al_truthy(bp) else None))

def xa_be_leaf_rw_r17_env(ks, xs, m):
    if ((ks is None) or (xs is None)):
        return m
    else:
        return xa_be_leaf_rw_r17_env(tail(ks), tail(xs), map_put(m, head(ks), head(xs)))

