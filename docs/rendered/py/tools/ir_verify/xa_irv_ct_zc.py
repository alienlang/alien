# [Alien pure view (python) | 192 fns, 0 structs | 0 effectful]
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
def al_map_fold(fn, init, m):  # unordered fold calling fn(acc, k, v) for each entry
    if not callable(fn): raise TypeError("map-fold: expected function")
    if not isinstance(m, dict): raise TypeError("map-fold: expected map")
    acc = init
    for k, v in m.items(): acc = fn(acc, k, v)
    return acc
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Build a field-tracked raw C-ABI struct/array region at byte offsets 0, 8, 16, ... (untagged pointer, po = 0).
# Undeclared offsets read as secret fail-closed (`ms = t, cs = t`). Returns `(values c ptr-av)`.
def xct_entry_c_struct(c: XaiCfgMap, fs: list[Any], id: str):
    c2, m = xct_entry_c_fields(c, fs, id, 0, 0, {})
    return (xct_fld_init(map_put(xct_rg_put(c2, id, True, True, None, "obj"), "sspec", True), id, m), xct_with_po(xct_mk(None, 0, 0, None, None, map_put({}, id, True), None), 0))

# Populate field-map slots at 8-byte offsets `off` for raw C struct fields `fs`: `(values c slots)`.
# local
def xct_entry_c_fields(c: XaiCfgMap, fs: list[Any], id: str, off: int, k: int, m: XctAmap):
    if (fs is None):
        return (c, m)
    else:
        c2, v = xct_entry_c_field(c, head(fs), (id + "." + str(k)))
        return xct_entry_c_fields(c2, tail(fs), id, al_wrap((off + 8)), al_wrap((k + 1)), map_put(m, off, v))

# Abstract value of one raw C-struct field spec (`p` public i64, `x` secret i64, `b` borrowed secret raw buffer,
# `B` borrowed public raw buffer, integer `N` exact public constant, or nested `c[...]`): `(values c av)`.
# local
def xct_entry_c_field(c: XaiCfgMap, f, id: str):
    if pairp(f):
        return xct_entry_c_struct(c, nth(1, f), id)
    elif numberp(f):
        return (c, xct_const(f))
    elif al_equal(f, "p"):
        return (c, xct_pub())
    elif al_equal(f, "x"):
        return (c, xct_sec())
    elif al_equal(f, "b"):
        return xct_entry_av(c, "rawbuf-s", id, True)
    elif al_equal(f, "B"):
        return xct_entry_av(c, "rawbuf-p", id, None)
    else:
        return (c, xct_top())

# True when an override map entry is an explicit borrowed-span declaration `('span kind cap)` or `('fspan kind sz)`.
def xct_span_entry_p(v) -> bool:
    return (pairp(v) and (al_eq(head(v), sym("span")) or al_eq(head(v), sym("fspan"))))

# Parse `<p|P>=<cap-idx>` or `<p|P>@<min-bytes>` at offset `i` of spec string `s` for pointer index `acc`:
# returns `(cons ('span kind cap) next)`, `(cons ('fspan kind sz) next)`, or `'bad`.
def xct_parse_span_cap(s: str, i: int, acc: int):
    k = xct_suffix_kind(al_at(s, i))
    sep = al_at(s, al_wrap((i + 1)))
    e = xct_digits_end(s, al_wrap((i + 2)))
    nd = al_wrap((e - al_wrap((i + 2))))
    if ((not stringp(k)) or (nd <= 0) or (not (al_num_eq(e, al_len(s)) or al_num_eq(al_at(s, e), 44)))):
        return sym("bad")
    elif al_num_eq(sep, 61):
        if (nd > 6):
            return sym("bad")
        else:
            cap = xct_digits_val(s, al_wrap((i + 2)), e, 0)
            if al_num_eq(cap, acc):
                return sym("bad")
            else:
                return cons([sym("span"), k, cap], e)
    elif al_num_eq(sep, 64):
        if (nd > 10):
            return sym("bad")
        else:
            sz = xct_digits_val(s, al_wrap((i + 2)), e, 0)
            if ((sz > 0) and (sz <= 1073741824)):
                return cons([sym("fspan"), k, sz], e)
            else:
                return sym("bad")
    else:
        return sym("bad")

# Validate explicit borrowed-span preconditions in `ovr`: each `('span kind cap)` target must be unique and not in `idxs`/`ovr`,
# and each `('fspan kind sz)` byte capacity must be in `1..1073741824`.
def xct_span_ovr_ok_p(idxs: list[Any], ovr: XctAmap) -> bool:
    return head(xav_list_fold(
        (lambda st, k: (
            st
            if (not al_truthy(head(st)))
            else (
                lambda v:
                    ((
                        lambda cap:
                            (
                                cons(None, tail(st))
                                if (al_num_eq(cap, k) or
                                    (cap in tail(st)) or
                                    (cap in ovr) or
                                    al_truthy(xav_list_any_p((lambda j: al_bool(al_num_eq(j, cap))), idxs)))
                                else cons(True, map_put(tail(st), cap, True))
                            )
                    )(nth(2, v)) if (pairp(v) and al_eq(head(v), sym("span"))) else ((
                        st
                        if (al_truthy(fixnump(nth(2, v))) and (nth(2, v) > 0) and (nth(2, v) <= 1073741824))
                        else cons(None, tail(st))
                    ) if (pairp(v) and al_eq(head(v), sym("fspan"))) else st))
            )(ovr.get(k))
        )),
        cons(True, {}),
        map_keys(ovr)
    ))

# Build O(1) lookup set of secret parameter indices from `idxs`.
# local
def xct_idx_set(idxs: list[Any]) -> XctAmap:
    return xav_list_fold((lambda m, j: map_put(m, j, True)), {}, idxs)

# Validate every explicit `('span kind cap)` and `('fspan kind sz)` declaration against parameter `kinds`, `idxs`, and `ovr`.
# Returns an explicit spec error string on any out-of-range, duplicate, secret, or non-boxed/non-fixnum binding, or nil.
def xct_span_bind_err(name: str, kinds: XaiStrList, idxs: list[Any], ovr: XctAmap) -> str | None:
    kv = (vec(*kinds) if pairp(kinds) else [])
    n = al_len(kv)
    iset = xct_idx_set(idxs)
    return head(xav_list_fold(
        (lambda st, i: (
            st
            if (not (head(st) is None))
            else (
                lambda oi:
                    ((
                        lambda sz:
                            (
                                lambda ki:
                                    (
                                        lambda err:
                                            (st if (err is None) else cons(err, tail(st)))
                                    )(((name + ": invalid borrowed-span pointer index " + str(i) + " out of range (arity " + str(n) + ")") if ((i < 0) or (i >= n)) else ((name + ": invalid fixed context capacity " + str(sz) + " on parameter " + str(i)) if ((not al_truthy(fixnump(sz))) or (sz <= 0) or (sz > 1073741824)) else ((name + ": invalid borrowed-span pointer parameter " + str(i) + " (expected boxed fix/val, got " + ki + ")") if (not (al_equal(ki, "fix") or al_equal(ki, "val"))) else None))))
                            )((al_at(kv, i) if ((i >= 0) and (i < n)) else ""))
                    )(nth(2, oi)) if (pairp(oi) and al_eq(head(oi), sym("fspan"))) else ((
                        lambda cap:
                            (
                                lambda ki:
                                    (
                                        lambda kc:
                                            (
                                                lambda err:
                                                    (cons(None, map_put(tail(st), cap, True)) if (err is None) else cons(err, tail(st)))
                                            )(((name + ": invalid borrowed-span pointer index " + str(i) + " out of range (arity " + str(n) + ")") if ((i < 0) or (i >= n)) else ((name + ": invalid borrowed-span capacity index " + str(cap) + " out of range (arity " + str(n) + ")") if ((cap < 0) or (cap >= n)) else ((name + ": invalid borrowed-span self-capacity on parameter " + str(i)) if al_num_eq(cap, i) else ((name + ": duplicate borrowed-span capacity parameter " + str(cap)) if (cap in tail(st)) else ((name + ": invalid borrowed-span capacity parameter " + str(cap) + " is secret or overridden") if ((cap in ovr) or (cap in iset)) else ((name + ": invalid borrowed-span pointer parameter " + str(i) + " (expected boxed fix/val, got " + ki + ")") if (not (al_equal(ki, "fix") or al_equal(ki, "val"))) else ((name + ": invalid borrowed-span capacity parameter " + str(cap) + " (expected boxed fixnum, got " + kc + ")") if (not al_equal(kc, "fix")) else None))))))))
                                    )((al_at(kv, cap) if ((cap >= 0) and (cap < n)) else ""))
                            )((al_at(kv, i) if ((i >= 0) and (i < n)) else ""))
                    )(nth(2, oi)) if (pairp(oi) and al_eq(head(oi), sym("span"))) else st))
            )(ovr.get(i))
        )),
        cons(None, {}),
        map_keys(ovr)
    ))

# Shared bitwise-and core: preserves pointer region attribution only when `keep-ptr` holds (exact `-8` untagging);
# every other pointer-derived mask marks the result unattributed (`"unk"` in `rs`, `po = nil`).
def xct_and_raw(a, b, keep_ptr: bool):
    hz = al_or(xct_hz(a), lambda: xct_hz(b))
    nfx = al_or(
        (xct_fx(a) if al_truthy(xct_nn(a)) else None),
        lambda: (xct_fx(b) if al_truthy(xct_nn(b)) else None)
    )
    rs0 = xct_rs_union(xct_mem_rs(a), xct_mem_rs(b))
    rs = (rs0 if ((rs0 is None) or al_truthy(keep_ptr)) else xct_rs_add_unk(rs0))
    r = xct_mk(
        al_or(xct_s(a), lambda: xct_s(b)),
        (xct_kz(a) | xct_kz(b)),
        (xct_ko(a) & xct_ko(b)),
        hz,
        (
            hz
            if al_truthy(hz)
            else (nfx if al_truthy(nfx) else (xct_fx(b) if al_truthy(xct_fx(a)) else None))
        ),
        rs,
        None
    )
    r1 = (xct_with_nn(r) if (al_truthy(xct_nn(a)) or al_truthy(xct_nn(b))) else r)
    ua = (
        xct_uub(a)
        if (al_truthy(xct_nn(a)) and al_truthy(xct_scalar_p(a)) and al_truthy(xct_scalar_p(b)))
        else None
    )
    ub = (
        xct_uub(b)
        if (al_truthy(xct_nn(b)) and al_truthy(xct_scalar_p(a)) and al_truthy(xct_scalar_p(b)))
        else None
    )
    u = ((ua if (ua < ub) else ub) if (numberp(ua) and numberp(ub)) else (ua if numberp(ua) else (ub if numberp(ub) else None)))
    if (numberp(u) and (not al_truthy(xct_known_p(r1)))):
        return map_put(r1, 12, u)
    else:
        return r1

# Data-dependent scalar result whose pointer provenance is invalidated (`"unk"` added to any non-empty region set).
def xct_data_unattr(avs: list[Any]):
    r = xct_data(avs)
    rs = xct_rs(r)
    if (rs is None):
        return r
    else:
        return xct_with_rs(r, xct_rs_add_unk(rs), None)

# Global address pointer for MIR `lea`/`adr-lbl`: string literals (`xstr_*`) start at byte offset 0 so `+ 2` yields `po = 2`.
def xcb_gptr_av(lbl):
    p = xct_ptr_av(("g:" + str(lbl)), "obj")
    if (stringp(lbl) and al_truthy(xav_str_starts_with_p(lbl, "xstr_"))):
        return xct_with_po(p, 0)
    else:
        return p

# True when an `h.const` form is an explicit string literal or a `(data ...)` reference carrying `(facts (kind string))`.
def xct_hconst_str_p(x, cls) -> bool:
    return (
        True
        if (pairp(x) and al_equal(xav_air_id(head(x)), "str"))
        else (
            (
                (
                    xav_list_any_p(
                        (lambda cl: (
                            (xct_facts_kind_p(tail(cl), "string") if al_equal(xav_air_id(head(cl)), "facts") else None)
                            if pairp(cl)
                            else None
                        )),
                        cls
                    )
                    if pairp(cls)
                    else None
                )
                if al_equal(xav_air_id(head(x)), "data")
                else None
            )
            if pairp(x)
            else None
        )
    )

# Build `(vec ptr-ok cap->pid fspan-ok)` maps from explicit `('span kind cap)` and `('fspan kind sz)` preconditions.
# local
def xct_span_bind_maps(kinds: XaiStrList, iset: XctAmap, ovr: XctAmap):
    kv = (vec(*kinds) if pairp(kinds) else [])
    n = al_len(kv)
    return al_map_fold((lambda st, i, oi: ((
        lambda cap:
            (
                lambda ki:
                    (
                        lambda kc:
                            (
                                lambda ok:
                                    (
                                        [map_put(al_at(st, 0), i, True), map_put(al_at(st, 1), cap, ("arg" + str(i))), al_at(st, 2)]
                                        if al_truthy(ok)
                                        else st
                                    )
                            )((
                                    (al_equal(ki, "fix") or al_equal(ki, "val")) and
                                    (al_equal(kc, "fix") and (al_bool((not (cap in ovr))) and al_bool((not (cap in iset)))))
                                ))
                    )((al_at(kv, cap) if ((cap >= 0) and (cap < n)) else ""))
            )((al_at(kv, i) if ((i >= 0) and (i < n)) else ""))
    )(nth(2, oi)) if (pairp(oi) and al_eq(head(oi), sym("span"))) else ((
        lambda sz:
            (
                lambda ki:
                    (
                        [al_at(st, 0), al_at(st, 1), map_put(al_at(st, 2), i, sz)]
                        if ((al_equal(ki, "fix") or al_equal(ki, "val")) and
                            al_truthy(fixnump(sz)) and
                            (sz > 0) and
                            (sz <= 1073741824))
                        else st
                    )
            )((al_at(kv, i) if ((i >= 0) and (i < n)) else ""))
    )(nth(2, oi)) if (pairp(oi) and al_eq(head(oi), sym("fspan"))) else st))), [{}, {}, {}], ovr)

# Extract concrete AIR parameter fact kind ("fix", or K from `(kind K)`), or "" when absent.
# local
def xct_param_fact_kind(fs) -> str:
    if (not pairp(fs)):
        return ""
    elif al_truthy(xct_facts_has_p(fs, "fix")):
        return "fix"
    else:
        return xav_list_fold(
            (lambda acc, f: (
                (lambda k: (k if stringp(k) else ""))(xav_air_id(nth(1, f)))
                if (al_num_eq(al_len(acc), 0) and
                    pairp(f) and
                    al_equal(xav_air_id(head(f)), "kind") and
                    pairp(tail(f)))
                else acc
            )),
            "",
            fs
        )

# Extract integer immediate `K` from AIR operand `(i K)`, or -1 when absent.
# local
def xct_imm_i_val(op) -> int:
    if (pairp(op) and
        al_equal(xav_air_id(head(op)), "i") and
        pairp(tail(op)) and
        al_truthy(fixnump(nth(1, op)))):
        return nth(1, op)
    else:
        return -1

# Extract `(var-name . imm-K)` from binary `(op a (i K))` or `(op (i K) a)` operand list, or nil.
# local
def xct_bin_var_imm(args):
    if (not (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None))):
        return None
    else:
        a = nth(0, args)
        b = nth(1, args)
        if (symbolp(a) and (xct_imm_i_val(b) >= 0)):
            return cons(str(a), xct_imm_i_val(b))
        elif (symbolp(b) and (xct_imm_i_val(a) >= 0)):
            return cons(str(b), xct_imm_i_val(a))
        else:
            return None

# Match an entry-dominator tag/header trap condition `cond-nm` against SSA `defs` and param aliases `pals`:
# returns `(list param-name tag-or--1 hdr-or--1)` or nil.
# local
def xct_match_guard_cond(cond_nm: str, want_op: str, defs: XctAmap, pals: XctAmap):
    ci = defs.get(cond_nm)
    if (not (pairp(ci) and al_equal(nth(1, ci), want_op))):
        return None
    else:
        vi = xct_bin_var_imm(nth(2, ci))
        if (vi is None):
            return None
        else:
            ai = defs.get(head(vi))
            k = tail(vi)
            if (not (pairp(ai) and al_equal(nth(1, ai), "l.and"))):
                return None
            else:
                mi = xct_bin_var_imm(nth(2, ai))
                if (mi is None):
                    return None
                elif (al_num_eq(tail(mi), 7) and (k >= 0) and (k <= 7)):
                    bi = defs.get(head(mi))
                    if (pairp(bi) and
                        al_equal(nth(1, bi), "l.val.bits") and
                        pairp(nth(2, bi)) and
                        symbolp(head(nth(2, bi)))):
                        pn = pals.get(str(head(nth(2, bi))))
                        if stringp(pn):
                            return [pn, k, -1]
                        else:
                            return None
                    else:
                        return None
                elif (al_num_eq(tail(mi), 248) and (k >= 0) and (k <= 255)):
                    li = defs.get(head(mi))
                    if (pairp(li) and
                        al_equal(nth(1, li), "l.load") and
                        (xav_list_len(nth(2, li)) >= 3) and
                        symbolp(nth(1, nth(2, li))) and
                        al_equal(nth(2, nth(2, li)), [sym("i"), -5])):
                        pn = pals.get(str(nth(1, nth(2, li))))
                        if stringp(pn):
                            return [pn, 5, k]
                        else:
                            return None
                    else:
                        return None
                else:
                    return None

# True when block `bname` in `bmap` terminates unconditionally in `(trap ...)` or `(unreachable)` (noreturn error block).
# local
def xct_guard_trap_blk_p(bmap: XaiCfgMap, bname: str) -> bool:
    b = bmap.get(bname)
    return (
        al_bool((not (b is None))) and
        (
            pairp(al_at(b, 3)) and
            (al_equal(nth(1, al_at(b, 3)), "trap") or al_equal(nth(1, al_at(b, 3)), "unreachable"))
        )
    )

# Block target name of a `br`/`jump` arm operand (`blk` or `(blk args...)`).
# local
def xct_guard_arm_name(x) -> str:
    s = xav_air_id((head(x) if pairp(x) else x))
    if stringp(s):
        return s
    else:
        return ""

# Block argument list carried by a `br`/`jump` arm operand (`(blk args...)` -> `args`, bare `blk` -> `nil`).
# local
def xct_guard_arm_args(x) -> list[Any]:
    if pairp(x):
        return tail(x)
    else:
        return None

# Bind parallel target block arguments `jargs` onto block `tnm` parameters in `pals` (clearing overwritten non-aliases).
# local
def xct_guard_edge_pals(bmap: XaiCfgMap, tnm: str, jargs: list[Any], pals: XctAmap) -> XctAmap:
    tb = bmap.get(tnm)
    if ((not (tb is None)) and al_num_eq(xav_list_len(al_at(tb, 1)), xav_list_len(jargs))):
        return xct_guard_bind_jargs(al_at(tb, 1), jargs, pals, pals)
    else:
        return pals

# Walk straight-line entry-dominator trap guards in parsed AIR-L function `pf` (O(|blocks|) bounded by `vis`, no arbitrary cap).
# local
def xct_entry_guards_walk(bmap: XaiCfgMap, bnm: str, defs: XctAmap, pals: XctAmap, vis: XctAmap, eg: XctAmap) -> XctAmap:
    b = (None if (bnm in vis) else bmap.get(bnm))
    if (b is None):
        return eg
    else:
        vis1 = map_put(vis, bnm, True)
        dp = xav_list_fold(
            (lambda st, ins: (
                lambda ds:
                    (
                        lambda op:
                            (
                                lambda as_:
                                    (
                                        lambda dn:
                                            (
                                                lambda d1:
                                                    (
                                                        lambda p1:
                                                            cons(d1, p1)
                                                    )((
                                                            (
                                                                lambda pn:
                                                                    (map_put(tail(st), dn, pn) if stringp(pn) else tail(st))
                                                            )(tail(st).get(str(head(as_))))
                                                            if (stringp(dn) and
                                                                pairp(as_) and
                                                                symbolp(head(as_)) and
                                                                (al_equal(op, "h.refine") or
                                                                    al_equal(op, "l.copy") or
                                                                    al_equal(op, "h.copy") or
                                                                    al_equal(op, "l.mov")))
                                                            else tail(st)
                                                        ))
                                            )((map_put(head(st), dn, ins) if stringp(dn) else head(st)))
                                    )((head(head(ds)) if (pairp(ds) and pairp(head(ds))) else None))
                            )(nth(2, ins))
                    )(nth(1, ins))
            )(nth(0, ins))),
            cons(defs, pals),
            al_at(b, 2)
        )
        d1 = head(dp)
        p1 = tail(dp)
        tm = al_at(b, 3)
        top = nth(1, tm)
        tas = nth(2, tm)
        if (al_equal(top, "jump") and pairp(tas)):
            tnm = xct_guard_arm_name(head(tas))
            jargs = (tail(head(tas)) if pairp(head(tas)) else tail(tas))
            return xct_entry_guards_walk(bmap, tnm, d1, xct_guard_edge_pals(bmap, tnm, jargs, p1), vis1, eg)
        elif (al_equal(top, "br") and (xav_list_len(tas) >= 3) and symbolp(nth(0, tas))):
            cn = str(nth(0, tas))
            t_arm = nth(1, tas)
            f_arm = nth(2, tas)
            t_nm = xct_guard_arm_name(t_arm)
            f_nm = xct_guard_arm_name(f_arm)
            t_tr = xct_guard_trap_blk_p(bmap, t_nm)
            f_tr = xct_guard_trap_blk_p(bmap, f_nm)
            if (al_truthy(f_tr) and (not al_truthy(t_tr))):
                g = xct_match_guard_cond(cn, "l.eq", d1, p1)
                return xct_entry_guards_walk(bmap, t_nm, d1, xct_guard_edge_pals(bmap, t_nm, xct_guard_arm_args(t_arm), p1), vis1, xct_guard_rec(eg, g))
            elif (al_truthy(t_tr) and (not al_truthy(f_tr))):
                g = xct_match_guard_cond(cn, "l.ne", d1, p1)
                return xct_entry_guards_walk(bmap, f_nm, d1, xct_guard_edge_pals(bmap, f_nm, xct_guard_arm_args(f_arm), p1), vis1, xct_guard_rec(eg, g))
            else:
                return eg
        else:
            return eg

# Parallel bind of edge arguments `jargs` onto target block parameter aliases in `acc`, reading original aliases from `p0`.
def xct_guard_bind_jargs(bps: list[Any], jargs: list[Any], p0: XctAmap, acc: XctAmap) -> XctAmap:
    if ((bps is None) or (jargs is None)):
        return acc
    else:
        bp = head(bps)
        a = head(jargs)
        anm = (str(a) if symbolp(a) else None)
        return xct_guard_bind_jargs(tail(bps), tail(jargs), p0, (map_put(acc, bp, p0.get(anm)) if (stringp(anm) and (anm in p0)) else map_del(acc, bp)))

# Record matched guard `(param-name tag hdr)` into `eg` map `param-name -> (tag . hdr)`.
# local
def xct_guard_rec(eg: XctAmap, g) -> XctAmap:
    if (g is None):
        return eg
    else:
        pn = nth(0, g)
        tg = nth(1, g)
        hd = nth(2, g)
        old = al_map_get_or(eg, pn, cons(-1, -1))
        return map_put(eg, pn, cons((tg if (tg >= 0) else head(old)), (hd if (hd >= 0) else tail(old))))

# Extract parameter identifier from either a typed formal `(name ty ...)` or bare symbol `name`.
# local
def xct_formal_name(fp) -> str | None:
    nm = (xav_air_id(head(fp)) if pairp(fp) else xav_air_id(fp))
    if stringp(nm):
        return nm
    else:
        return None

# Pass 1 of entry parameter seeding: map every function formal `fn-p[i] -> fn-p[i]` (handling bare-symbol formals).
# local
def xct_guard_seed_fps(fps: list[Any], acc: XctAmap) -> XctAmap:
    if (fps is None):
        return acc
    else:
        fnm = xct_formal_name(head(fps))
        return xct_guard_seed_fps(tail(fps), (map_put(acc, fnm, fnm) if stringp(fnm) else acc))

# Pass 2 of entry parameter seeding: overlay positional entry-block aliases `blk-p[i] -> fn-p[i]` without swapped-name clobber.
# local
def xct_guard_seed_eps(fps: list[Any], eps: list[Any], acc: XctAmap) -> XctAmap:
    if ((fps is None) or (eps is None)):
        return acc
    else:
        fnm = xct_formal_name(head(fps))
        ep = head(eps)
        enm = (ep if stringp(ep) else xct_formal_name(ep))
        return xct_guard_seed_eps(tail(fps), tail(eps), (map_put(acc, enm, fnm) if (stringp(fnm) and stringp(enm)) else acc))

# Collect straight-line entry-dominator type guards (`param-name -> (tag . hdr)`) of AIR-L function form `f`.
def xct_entry_guards(f) -> XctAmap:
    pf = xct_parse_func(f)
    if (stringp(pf) or (al_at(pf, 2) is None)):
        return {}
    else:
        eb = head(al_at(pf, 2))
        fps = nth(2, f)
        pals = xct_guard_seed_eps(fps, al_at(eb, 1), xct_guard_seed_fps(fps, {}))
        return xct_entry_guards_walk(al_at(pf, 3), al_at(eb, 0), {}, pals, {}, {})

# Human-readable label of an override spec entry `oi`.
# local
def xct_spec_label(oi) -> str:
    if al_equal(oi, "str"):
        return "s (str)"
    elif al_equal(oi, "i64vec"):
        return "v (i64-vec)"
    elif al_equal(oi, "i64fix"):
        return "n (i64-vec fixnum)"
    elif al_equal(oi, "fix"):
        return "x (fixnum)"
    elif al_equal(oi, "rawbuf-s"):
        return "p (rawbuf)"
    elif al_equal(oi, "rawbuf-p"):
        return "P (rawbuf)"
    elif (pairp(oi) and al_eq(head(oi), sym("span"))):
        return (("p=" if al_equal(nth(1, oi), "rawbuf-s") else "P=") + str(nth(2, oi)))
    elif (pairp(oi) and al_eq(head(oi), sym("fspan"))):
        return (("p@" if al_equal(nth(1, oi), "rawbuf-s") else "P@") + str(nth(2, oi)))
    elif (pairp(oi) and al_eq(head(oi), sym("c"))):
        return "c[...] (C struct)"
    elif (pairp(oi) and al_eq(head(oi), True)):
        return "r[...] (raw struct)"
    elif pairp(oi):
        return "[...] (boxed struct)"
    else:
        return str(oi)

# Validate one override entry `oi` on parameter `#i` (`pnm`, AIR type `pty`, fact `fkind`, entry guard `(gtag . ghdr)`).
# local
def xct_spec_one_err(name: str, i: int, pnm: str, pty: str, fkind: str, gtag: int, ghdr: int, oi) -> str | None:
    pfx = (name + ": incompatible --ct-check spec '" + xct_spec_label(oi) + "' on parameter #" + str(i) + " (" + pnm + "): ")
    raw_ptr_p = (al_equal(pty, "ptr") or al_equal(pty, "i64"))
    val_p = al_equal(pty, "val")
    tvec_fact_p = (al_equal(fkind, "i64-vec") or (al_equal(fkind, "i32-vec") or al_equal(fkind, "u8-vec")))
    tvec_hdr_p = (
        al_bool(al_num_eq(ghdr, 136)) or
        (al_bool(al_num_eq(ghdr, 184)) or al_bool(al_num_eq(ghdr, 248)))
    )
    if al_equal(oi, "str"):
        if (not al_truthy(val_p)):
            return (pfx + "unboxed " + pty + " parameter cannot hold a tagged string")
        elif ((al_len(fkind) > 0) and (not al_equal(fkind, "string"))):
            return (pfx + "AIR parameter fact is " + fkind + ", not string")
        elif ((gtag >= 0) and (not al_num_eq(gtag, 2))):
            return (pfx + "entry guard requires tag " + str(gtag) + ", not string (tag 2)")
        else:
            return None
    elif (al_equal(oi, "i64vec") or al_equal(oi, "i64fix")):
        if (not al_truthy(val_p)):
            return (pfx + "unboxed " + pty + " parameter cannot hold a tagged typed vector")
        elif ((al_len(fkind) > 0) and (not al_truthy(tvec_fact_p))):
            return (pfx + "AIR parameter fact is " + fkind + ", not i64-vec/i32-vec/u8-vec")
        elif ((gtag >= 0) and (not al_num_eq(gtag, 5))):
            return (pfx + "entry guard requires tag " + str(gtag) + ", not typed vector (tag 5)")
        elif ((ghdr >= 0) and (not al_truthy(tvec_hdr_p))):
            return (pfx + "entry guard requires header " + str(ghdr) + ", not i64-vec/i32-vec/u8-vec")
        else:
            return None
    elif al_equal(oi, "fix"):
        if (not al_truthy(val_p)):
            return (pfx + "unboxed " + pty + " parameter cannot use tagged fixnum suffix x (omit suffix for raw scalar)")
        elif ((al_len(fkind) > 0) and (not al_equal(fkind, "fix"))):
            return (pfx + "AIR parameter fact is " + fkind + ", not fix")
        elif ((gtag >= 0) and (not al_num_eq(gtag, 0))):
            return (pfx + "entry guard requires tag " + str(gtag) + ", not fixnum (tag 0)")
        else:
            return None
    elif (al_equal(oi, "rawbuf-s") or
        al_equal(oi, "rawbuf-p") or
        (pairp(oi) and
            (al_eq(head(oi), sym("c")) or al_eq(head(oi), sym("span")) or al_eq(head(oi), sym("fspan"))))):
        if ((not al_truthy(val_p)) and (not al_truthy(raw_ptr_p))):
            return (pfx + "unboxed " + pty + " parameter cannot hold a raw buffer/C-struct pointer")
        elif (al_truthy(val_p) and (al_len(fkind) > 0) and (not al_equal(fkind, "fix"))):
            return (pfx + "AIR parameter fact is " + fkind + ", not fix")
        elif (al_truthy(val_p) and (gtag >= 0) and (not al_num_eq(gtag, 0))):
            return (pfx + "entry guard requires tag " + str(gtag) + ", not fixnum (tag 0)")
        else:
            return None
    elif (pairp(oi) and al_eq(head(oi), True)):
        if (not al_truthy(val_p)):
            return (pfx + "unboxed " + pty + " parameter cannot hold a raw Alien struct")
        elif ((al_len(fkind) > 0) and (not (al_equal(fkind, "raw-i64-struct") or al_equal(fkind, "vec")))):
            return (pfx + "AIR parameter fact is " + fkind + ", not raw-i64-struct/vec")
        elif ((gtag >= 0) and (not al_num_eq(gtag, 5))):
            return (pfx + "entry guard requires tag " + str(gtag) + ", not raw struct (tag 5)")
        elif ((ghdr >= 0) and (not al_num_eq(ghdr, 152))):
            return (pfx + "entry guard requires header " + str(ghdr) + ", not raw-i64-struct (152)")
        else:
            return None
    elif pairp(oi):
        if (not al_truthy(val_p)):
            return (pfx + "unboxed " + pty + " parameter cannot hold a boxed Alien struct")
        elif ((al_len(fkind) > 0) and (not al_equal(fkind, "vec"))):
            return (pfx + "AIR parameter fact is " + fkind + ", not vec (boxed struct)")
        elif ((gtag >= 0) and (not al_num_eq(gtag, 5))):
            return (pfx + "entry guard requires tag " + str(gtag) + ", not boxed struct (tag 5)")
        elif ((ghdr >= 0) and (not al_num_eq(ghdr, 104))):
            return (pfx + "entry guard requires header " + str(ghdr) + ", not boxed struct (104)")
        else:
            return None
    else:
        return None

# Fail-closed validation of all explicit parameter kind overrides `ovr` against AIR-L function form `f`
# (checking unboxed AIR parameter types, AIR `(fix)`/`(kind K)` facts, and straight-line entry-dominator trap guards).
# Iterates `ovr` in sorted parameter-index order so diagnostics are independent of HAMT hash layout.
def xct_spec_compat_err(name: str, f, ovr: XctAmap) -> str | None:
    if ((f is None) or al_num_eq(al_len(ovr), 0)):
        return None
    else:
        ps = nth(2, f)
        pv = (vec(*ps) if pairp(ps) else [])
        n = al_len(pv)
        eg = xct_entry_guards(f)
        return xav_list_fold(
            (lambda err, i: (err if (not (err is None)) else ((name + ": secret parameter index " + str(i) + " out of range (arity " + str(n) + ")") if ((i < 0) or (i >= n)) else (
                lambda p:
                    (
                        lambda pnm0:
                            (
                                lambda pnm:
                                    (
                                        lambda pty:
                                            (
                                                lambda fs:
                                                    (
                                                        lambda fkind:
                                                            (
                                                                lambda g:
                                                                    xct_spec_one_err(name, i, pnm, pty, fkind, head(g), tail(g), ovr.get(i))
                                                            )(al_map_get_or(eg, pnm, cons(-1, -1)))
                                                    )(xct_param_fact_kind(fs))
                                            )((nth(2, p) if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))) else None))
                                    )((xav_air_type_str(nth(1, p)) if (pairp(p) and pairp(tail(p))) else "val"))
                            )((pnm0 if stringp(pnm0) else ("#" + str(i))))
                    )(xct_formal_name(p))
            )(al_at(pv, i))))),
            None,
            map_keys(ovr)
        )

# Build entry argument values, stamping `"p:arg<i>"`/`"c:arg<i>"` ONLY for explicit `p=<cap>`/`P=<cap>` preconditions
# and `"ctx:arg<i>:<sz>"` ONLY for validated boxed `p@<sz>`/`P@<sz>` fixed-capacity context preconditions.
# Records `"kspec" t` whenever any explicit kind override is active so trap-only non-returning runs fail closed.
def xct_entry_args_zc(c: XaiCfgMap, kinds: XaiStrList, i: int, idxs: list[Any], ovr: XctAmap, prev_id, acc: list[Any]):
    iset = xct_idx_set(idxs)
    bm = (xct_span_bind_maps(kinds, iset, ovr) if (prev_id is None) else prev_id)
    c0 = (map_put(c, "kspec", True) if (al_len(ovr) > 0) else c)
    return xct_entry_args_zc_loop(c0, kinds, i, iset, ovr, al_at(bm, 0), al_at(bm, 1), al_at(bm, 2), acc)

# Tail loop of `xct-entry-args-zc` applying validated explicit `(pok, c2p, fpok)` borrowed-span bindings in O(P).
# Guards tagged `"fix"` override against unboxed `"raw"` parameters (defense in depth: never stamp `kz=7` on raw scalars).
# local
def xct_entry_args_zc_loop(c: XaiCfgMap, kinds: XaiStrList, i: int, iset: XctAmap, ovr: XctAmap, pok: XctAmap, c2p: XctAmap, fpok: XctAmap, acc: list[Any]):
    if (kinds is None):
        return (c, reverse(acc))
    else:
        ki = head(kinds)
        oi = ovr.get(i)
        span_p = (pairp(oi) and al_eq(head(oi), sym("span")))
        fspan_p = (pairp(oi) and al_eq(head(oi), sym("fspan")))
        k = (nth(1, oi) if (al_truthy(span_p) or al_truthy(fspan_p)) else (ki if (oi is None) else ("raw" if (al_equal(oi, "fix") and al_equal(ki, "raw")) else oi)))
        sec = al_bool((i in iset))
        c2, av0 = xct_entry_arg(c, k, i, sec)
        av = (map_put(av0, 13, ("p:arg" + str(i))) if (al_truthy(span_p) and (i in pok)) else (map_put(av0, 13, ("ctx:arg" + str(i) + ":" + str(fpok.get(i)))) if (al_truthy(fspan_p) and (i in fpok)) else (map_put(av0, 13, ("c:" + c2p.get(i))) if (i in c2p) else av0)))
        return xct_entry_args_zc_loop(c2, tail(kinds), al_wrap((i + 1)), iset, ovr, pok, c2p, fpok, cons(av, acc))

# Pop one SCC rooted at `u` from Tarjan stack `tstk`, clearing `onstk` (`arr[2*n + x]`) in place, then tail-resuming `xct-tarjan-run`.
# local
# !unique: arr: !i64-vec
def xct_tarjan_pop(u: int, i: int, n: int, nbrs: list[Any], nmv: list[Any], self: list[int], rest: list[Any], arr: list[int], tmr: int, tstk: list[Any], rec: XctAmap, comp: list[Any], cnt: int) -> XctAmap:
    x = head(tstk)
    ts1 = tail(tstk)
    a1: list[int] = i64_vec_set(arr, al_wrap((al_wrap((2 * n)) + x)), 0)  # !unique
    c1 = cons(x, comp)
    n1 = al_wrap((cnt + 1))
    if al_num_eq(x, u):
        rec1 = (
            xav_list_fold((lambda m, id: map_put(m, al_at(nmv, id), True)), rec, c1)
            if ((n1 > 1) or al_num_eq(al_at(self, u), 1))
            else rec
        )
        return xct_tarjan_run(i, n, nbrs, nmv, self, rest, a1, tmr, ts1, rec1)
    else:
        return xct_tarjan_pop(u, i, n, nbrs, nmv, self, rest, a1, tmr, ts1, rec, c1, n1)

# Iterative Tarjan SCC over explicit DFS stack `cstk` using one affine `!i64-vec` (`[0..n)=disc`, `[n..2n)=low`, `[2n..3n)=onstk`), strict O(F + E).
# local
# !unique: arr: !i64-vec
def xct_tarjan_run(i: int, n: int, nbrs: list[Any], nmv: list[Any], self: list[int], cstk: list[Any], arr: list[int], tmr: int, tstk: list[Any], rec: XctAmap) -> XctAmap:
    if (cstk is None):
        if (i >= n):
            return rec
        elif (al_at(arr, i) >= 0):
            return xct_tarjan_run(al_wrap((i + 1)), n, nbrs, nmv, self, None, arr, tmr, tstk, rec)
        else:
            a1: list[int] = i64_vec_set(arr, i, tmr)  # !unique
            a2: list[int] = i64_vec_set(a1, al_wrap((n + i)), tmr)  # !unique
            a3: list[int] = i64_vec_set(a2, al_wrap((al_wrap((2 * n)) + i)), 1)  # !unique
            return xct_tarjan_run(al_wrap((i + 1)), n, nbrs, nmv, self, [cons(i, al_at(nbrs, i))], a3, al_wrap((tmr + 1)), cons(i, tstk), rec)
    else:
        top = head(cstk)
        u = head(top)
        rem = tail(top)
        rest = tail(cstk)
        if pairp(rem):
            w = head(rem)
            cstk1 = cons(cons(u, tail(rem)), rest)
            dw = al_at(arr, w)
            if (dw < 0):
                a1: list[int] = i64_vec_set(arr, w, tmr)  # !unique
                a2: list[int] = i64_vec_set(a1, al_wrap((n + w)), tmr)  # !unique
                a3: list[int] = i64_vec_set(a2, al_wrap((al_wrap((2 * n)) + w)), 1)  # !unique
                return xct_tarjan_run(i, n, nbrs, nmv, self, cons(cons(w, al_at(nbrs, w)), cstk1), a3, al_wrap((tmr + 1)), cons(w, tstk), rec)
            elif al_num_eq(al_at(arr, al_wrap((al_wrap((2 * n)) + w))), 1):
                lu = al_at(arr, al_wrap((n + u)))
                return xct_tarjan_run(i, n, nbrs, nmv, self, cstk1, (i64_vec_set(arr, al_wrap((n + u)), dw) if (dw < lu) else arr), tmr, tstk, rec)
            else:
                return xct_tarjan_run(i, n, nbrs, nmv, self, cstk1, arr, tmr, tstk, rec)
        else:
            lu = al_at(arr, al_wrap((n + u)))
            du = al_at(arr, u)
            a1: list[int] = (
                (
                    lambda p:
                        (
                            lambda lp:
                                (i64_vec_set(arr, al_wrap((n + p)), lu) if (lu < lp) else arr)
                        )(al_at(arr, al_wrap((n + p))))
                )(head(head(rest)))
                if pairp(rest)
                else arr
            )  # !unique
            if al_num_eq(lu, du):
                return xct_tarjan_pop(u, i, n, nbrs, nmv, self, rest, a1, tmr, tstk, rec, None, 0)
            else:
                return xct_tarjan_run(i, n, nbrs, nmv, self, rest, a1, tmr, tstk, rec)

# Build dense integer adjacency vector and self-loop flags from call graph `adj` (`fn -> callee-set-map`) in O(F + E).
# local
# !unique: nbrs: (!vec any), self: !i64-vec
def xct_cg_build_dense(i: int, n: int, nmv: list[Any], id_m: XctAmap, adj: XctAmap, nbrs: list[Any], self: list[int]) -> tuple[list[Any], list[int]]:
    if (i >= n):
        return (nbrs, self)
    else:
        cs = adj.get(al_at(nmv, i))
        st = (
            al_map_fold((lambda acc, c, _v: (
                (
                    lambda ci:
                        (cons(head(acc), True) if al_num_eq(ci, i) else cons(cons(ci, head(acc)), tail(acc)))
                )(id_m.get(c))
                if (c in id_m)
                else acc
            )), cons(None, None), cs)
            if mapp(cs)
            else cons(None, None)
        )
        return xct_cg_build_dense(al_wrap((i + 1)), n, nmv, id_m, adj, vec_set(nbrs, i, head(st)), (i64_vec_set(self, i, 1) if al_truthy(tail(st)) else self))

# Return the set of functions in call graph `adj` (`fn -> callee-set-map`) lying on any directed cycle (`u ->+ u`) in O(F + E).
# local
def xct_cg_rec_fns(adj: XctAmap) -> XctAmap:
    n = al_len(adj)
    if al_num_eq(n, 0):
        return {}
    else:
        st = al_map_fold((lambda acc, u, _cs: (
            lambda k:
                [al_wrap((k + 1)), map_put(al_at(acc, 1), u, k), cons(u, al_at(acc, 2))]
        )(al_at(acc, 0))), [0, {}, None], adj)
        id_m = al_at(st, 1)
        nmv = vec(*(reverse(al_at(st, 2))))
        nbrs, self = xct_cg_build_dense(0, n, nmv, id_m, adj, ([None] * n), ([0] * n))
        return xct_tarjan_run(0, n, nbrs, nmv, self, None, ([-1] * (al_wrap((3 * n)))), 0, None, {})

# Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` in O(F + E).
def xct_precompute_rec_fns(fns: XaiCfgMap, rt_mode: bool) -> XctAmap:
    adj = al_map_fold((lambda acc, fn, f: (
        lambda bs:
            map_put(acc, fn, xct_air_cg_blks(bs, fns, rt_mode, {}))
    )((tail(tail(tail(f))) if (pairp(f) and (xav_list_len(f) >= 4)) else None))), {}, fns)
    return xct_cg_rec_fns(adj)

# Collect direct module-callee names from AIR-L blocks `bs` into deduplicated set `seen`.
# local
def xct_air_cg_blks(bs, fns: XaiCfgMap, rt_mode: bool, seen: XctAmap) -> XctAmap:
    if (bs is None):
        return seen
    else:
        b = head(bs)
        if (pairp(b) and al_equal(xav_air_id(head(b)), "block") and (xav_list_len(b) >= 4)):
            return xct_air_cg_blks(tail(bs), fns, rt_mode, xct_air_cg_forms(tail(tail(tail(b))), fns, rt_mode, seen))
        else:
            return xct_air_cg_blks(tail(bs), fns, rt_mode, seen)

# Collect direct module-callee names from one AIR-L block's instructions and terminator into `seen`.
# local
def xct_air_cg_forms(forms, fns: XaiCfgMap, rt_mode: bool, seen: XctAmap) -> XctAmap:
    if (not pairp(forms)):
        return seen
    else:
        fm = head(forms)
        if (pairp(fm) and al_equal(xav_air_id(head(fm)), "attrs")):
            return xct_air_cg_forms(tail(forms), fns, rt_mode, seen)
        else:
            ok, p, _err = xav_air_parse_inst(fm)
            op = (nth(1, p) if al_truthy(ok) else "")
            args = (nth(2, p) if al_truthy(ok) else None)
            call_p = (
                (
                    True
                    if al_equal(op, "call")
                    else (
                        True
                        if al_equal(op, "tailcall")
                        else (
                            True
                            if al_equal(op, "call.u")
                            else (
                                True
                                if al_equal(op, "tailcall.u")
                                else ((al_equal(op, "call.rt") or al_equal(op, "tailcall.rt")) if al_truthy(rt_mode) else None)
                            )
                        )
                    )
                )
                if al_truthy(ok)
                else None
            )
            tgt = (xct_sym_name(head(args)) if (al_truthy(call_p) and pairp(args)) else None)
            seen2 = (map_put(seen, tgt, True) if (stringp(tgt) and (tgt in fns)) else seen)
            return xct_air_cg_forms(tail(forms), fns, rt_mode, seen2)

# Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns` in O(F + E).
def xcb_precompute_rec_fns(mfns: XaiCfgMap, a64_p: bool) -> XctAmap:
    adj = al_map_fold((lambda acc, lbl, ent: (
        lambda insts:
            map_put(acc, lbl, xcb_mir_cg_insts(insts, mfns, a64_p, {}))
    )((nth(4, ent) if (pairp(ent) and (xav_list_len(ent) >= 5)) else None))), {}, mfns)
    return xct_cg_rec_fns(adj)

# Collect direct module-function call and tail-transfer targets from MIR instruction list `insts` into `seen`.
# local
def xcb_mir_cg_insts(insts, mfns: XaiCfgMap, a64_p: bool, seen: XctAmap) -> XctAmap:
    if (not pairp(insts)):
        return seen
    else:
        ins = head(insts)
        op = (head(ins) if pairp(ins) else None)
        al = (xav_list_len(ins) if pairp(ins) else 0)
        tgt = (None if (not pairp(ins)) else ((nth(1, ins) if ((al_eq(op, sym("bl")) or al_eq(op, sym("b"))) and (al >= 2)) else (nth(2, ins) if ((al_eq(op, sym("bcond")) or al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))) and (al >= 3)) else (nth(3, ins) if ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and (al >= 4)) else None))) if al_truthy(a64_p) else (nth(1, ins) if (numberp(op) and (al_num_eq(op, 9) or al_num_eq(op, 7)) and (al >= 2)) else (nth(2, ins) if (numberp(op) and (al_num_eq(op, 5) or al_num_eq(op, 6)) and (al >= 3)) else None))))
        seen2 = (map_put(seen, tgt, True) if (stringp(tgt) and (tgt in mfns)) else seen)
        return xcb_mir_cg_insts(tail(insts), mfns, a64_p, seen2)

# Extract the explicit `(ev ... (air-fn NAME))` tag from MIR entry `fe`, or nil when absent.
def xcb_mir_air_tag(fe) -> str | None:
    ev = (nth(6, fe) if (pairp(fe) and (xav_list_len(fe) >= 7)) else None)
    if (pairp(ev) and al_eq(head(ev), sym("ev"))):
        return xav_t2_find_air_fn_tag(ev)
    else:
        return None

# True when every byte of `s` in `[i, n)` is an ASCII digit `'0'..'9'`.
# local
def xcb_digits_p(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((lambda c: (al_bool((c >= 48)) and al_bool((c <= 57))))(al_at(s, i))):
        return xcb_digits_p(s, al_wrap((i + 1)), n)
    else:
        return None

# True when `lbl` has the compiler-generated numbered MIR label form `xfn_<digits>`.
def xcb_gen_mir_lbl_p(lbl: str) -> bool:
    return (
        (xcb_digits_p(lbl, 4, al_len(lbl)) if al_truthy(xav_str_starts_with_p(lbl, "xfn_")) else None)
        if (al_len(lbl) > 4)
        else None
    )

# True when untagged MIR label `lbl` may bind by exact name (`all-in-fns` or non-generated symbol name).
def xcb_exact_lbl_ok_p(lbl: str, all_in_fns: bool) -> bool:
    return (all_in_fns if al_truthy(all_in_fns) else al_bool((not al_truthy(xcb_gen_mir_lbl_p(lbl)))))

# Resolve AIR-L function matching MIR entry `fe`: `(values f err)`. Rejects unresolved or conflicting explicit
# `(air-fn NAME)` tags when AIR-L is present, and consults validated `mnames[lbl]` when selecting a raw MIR label.
def xcb_mir_air_fn(fns: XaiCfgMap, mnames: XaiCfgMap, by_air, fe, lbl: str):
    anm = xcb_mir_air_tag(fe)
    if stringp(anm):
        if (not (anm in fns)):
            return (None, (lbl + ": MIR air-fn tag '" + anm + "' names absent AIR-L function"))
        elif ((not (by_air is None)) and (not al_equal(anm, by_air))):
            return (None, (lbl + ": MIR air-fn tag '" + anm + "' disagrees with AIR function '" + by_air + "'"))
        else:
            return (fns.get(anm), None)
    elif (not (by_air is None)):
        return (fns.get(by_air), None)
    else:
        mair = mnames.get(lbl)
        if (stringp(mair) and (mair in fns)):
            return (fns.get(mair), None)
        else:
            return (None, None)

# Priority of MIR label `l` matching AIR name `by-air`: 3 = explicit `air-fn` tag, 2 = exact name matching `mnames`, 1 = positional, 0 = none.
def xcb_mir_bind_prio(mfns: XaiCfgMap, mnames: XaiCfgMap, l: str, by_air: str, all_in_fns: bool) -> int:
    tag = xcb_mir_air_tag(mfns.get(l))
    if stringp(tag):
        if al_equal(tag, by_air):
            return 3
        else:
            return 0
    elif (al_truthy(xcb_exact_lbl_ok_p(l, all_in_fns)) and
        al_equal(l, by_air) and
        al_equal(mnames.get(l), by_air)):
        return 2
    elif al_equal(mnames.get(l), by_air):
        return 1
    else:
        return 0

# Return the byte index of the last `/` in `fn` in `O(L)` time, or `-1` when `fn` contains no `/`.
# local
def xct_air_last_slash(fn: str, pos: int, last: int) -> int:
    k = string_find(fn, "/", pos)
    if (k < 0):
        return last
    else:
        return xct_air_last_slash(fn, al_wrap((k + 1)), k)

# Index the bare leaf name after the last `/` of `fn` into `smap` (`leaf -> list of matching full names`) in `O(L)`.
# local
def xct_air_idx_one(fn: str, smap: XctAmap) -> XctAmap:
    k = xct_air_last_slash(fn, 0, -1)
    if (k < 0):
        return smap
    else:
        leaf = al_sub(fn, al_wrap((k + 1)), al_len(fn))
        return map_put(smap, leaf, cons(fn, al_map_get_or(smap, leaf, None)))

# Build O(1) bare-leaf lookup index `leaf -> list of matching full names` across AIR-L function list `names` in `O(sum L)`.
def xct_build_air_idx(names: list[Any]) -> XctAmap:
    return xav_list_fold((lambda m, fn: xct_air_idx_one(fn, m)), {}, names)

# Resolve requested AIR-L function `want` in O(1) for exact and bare-leaf names via `fns` + `aidx`, falling back to
# `xct-resolve-name-ex` only when `want` itself contains `/` (or `aidx` is nil).
def xct_resolve_name_idx(fns: XaiCfgMap, names: list[Any], aidx, want: str, exact_p: bool):
    if (want in fns):
        return (want, None)
    elif al_truthy(exact_p):
        return (None, ("function not found: " + want))
    elif (mapp(aidx) and (string_find(want, "/", 0) < 0)):
        hits = al_map_get_or(aidx, want, None)
        if (hits is None):
            return (None, ("function not found: " + want))
        elif (tail(hits) is None):
            return (head(hits), None)
        else:
            return (None, ("ambiguous function name " + want + ": " + str(hits)))
    else:
        return xct_resolve_name_ex(names, want, None)

# Build O(1) MIR label resolution index `by-air -> (vec prio lbl tied)` once per dump in O(F).
def xcb_build_mir_idx(mfns: XaiCfgMap, mnames: XaiCfgMap, labels: list[Any], all_in_fns: bool) -> XctAmap:
    return xav_list_fold(
        (lambda acc, l: (
            lambda tag:
                (
                    lambda mn:
                        (
                            lambda p:
                                (
                                    acc
                                    if (al_num_eq(p, 0) or (not stringp(mn)))
                                    else (
                                        lambda old:
                                            (map_put(acc, mn, [p, l, None]) if ((old is None) or (p > al_at(old, 0))) else (map_put(acc, mn, [p, al_at(old, 1), True]) if al_num_eq(p, al_at(old, 0)) else acc))
                                    )(acc.get(mn))
                                )
                        )((3 if stringp(tag) else (2 if (stringp(mn) and al_truthy(xcb_exact_lbl_ok_p(l, all_in_fns)) and al_equal(l, mn)) else (1 if stringp(mn) else 0))))
                )((tag if stringp(tag) else mnames.get(l)))
        )(xcb_mir_air_tag(mfns.get(l)))),
        {},
        labels
    )

# Resolve the unique highest-priority MIR label matching AIR name `by-air` using precomputed `midx` (O(1)) or fallback scan.
def xcb_resolve_mir_lbl(mfns: XaiCfgMap, mnames: XaiCfgMap, labels: list[Any], midx, by_air: str, all_in_fns: bool):
    if mapp(midx):
        e = midx.get(by_air)
        if (e is None):
            return (None, None)
        elif al_truthy(al_at(e, 2)):
            return (None, ("ambiguous MIR binding for AIR function " + by_air))
        else:
            return (al_at(e, 1), None)
    else:
        return xcb_resolve_mir_lbl_loop(mfns, mnames, labels, by_air, all_in_fns, 0, None, None)

# Pick the unique MIR label for `want`/`by-air` in O(1) via precomputed `midx` (`nil` falls back to scan).
def xcb_pick_mir_lbl(fns: XaiCfgMap, mfns: XaiCfgMap, mnames: XaiCfgMap, labels: list[Any], midx, by_air, want: str, exact_p: bool, all_in_fns: bool):
    if (not (by_air is None)):
        rl, re = xcb_resolve_mir_lbl(mfns, mnames, labels, midx, by_air, all_in_fns)
        if (not (re is None)):
            return (None, re)
        elif (not (rl is None)):
            return (rl, None)
        elif ((not al_truthy(exact_p)) and (want in mfns)):
            anm = xcb_mir_air_tag(mfns.get(want))
            if stringp(anm):
                return (None, (
                    (want + ": MIR air-fn tag '" + anm + "' names absent AIR-L function")
                    if (not (anm in fns))
                    else (want + ": MIR air-fn tag '" + anm + "' disagrees with AIR function '" + by_air + "'")
                ))
            else:
                return (None, None)
        else:
            return (None, None)
    elif ((not al_truthy(exact_p)) and (want in mfns)):
        return (want, None)
    else:
        return (None, None)

# Tail loop scanning `labels` for the unique highest-priority MIR binding to `by-air`.
# local
def xcb_resolve_mir_lbl_loop(mfns: XaiCfgMap, mnames: XaiCfgMap, labels: list[Any], by_air: str, all_in_fns: bool, bp: int, bl, tied: bool):
    if (labels is None):
        if al_truthy(tied):
            return (None, ("ambiguous MIR binding for AIR function " + by_air))
        else:
            return (bl, None)
    else:
        l = head(labels)
        p = xcb_mir_bind_prio(mfns, mnames, l, by_air, all_in_fns)
        if (p > bp):
            return xcb_resolve_mir_lbl_loop(mfns, mnames, tail(labels), by_air, all_in_fns, p, l, None)
        elif ((p > 0) and al_num_eq(p, bp)):
            return xcb_resolve_mir_lbl_loop(mfns, mnames, tail(labels), by_air, all_in_fns, bp, bl, True)
        else:
            return xcb_resolve_mir_lbl_loop(mfns, mnames, tail(labels), by_air, all_in_fns, bp, bl, tied)

# Tail helper for `xcb-mir-pos-order-ok-p`: checks equal length, no contradicting `(air-fn NAME)` tag, no untagged
# `fns` label contradicting its positional `lnames` entry, and strictly increasing IDs across untagged `xfn_<digits>` labels.
# local
def xcb_mir_pos_order_loop(mir: list[Any], lnames: list[Any], fns: XaiCfgMap, prev_id: int) -> bool:
    if ((mir is None) and (lnames is None)):
        return True
    elif ((mir is None) or (lnames is None)):
        return None
    else:
        e = head(mir)
        tag = xcb_mir_air_tag(e)
        lbl = (nth(0, e) if pairp(e) else None)
        if (stringp(tag) and (not al_equal(tag, head(lnames)))):
            return None
        elif ((tag is None) and stringp(lbl) and (lbl in fns) and (not al_equal(lbl, head(lnames)))):
            return None
        elif ((tag is None) and stringp(lbl) and al_truthy(xcb_gen_mir_lbl_p(lbl))):
            id = xcb_digits(al_sub(lbl, 4, al_len(lbl)), 0, 0)
            if (numberp(id) and (id > prev_id)):
                return xcb_mir_pos_order_loop(tail(mir), tail(lnames), fns, id)
            else:
                return None
        else:
            return xcb_mir_pos_order_loop(tail(mir), tail(lnames), fns, prev_id)

# True when `mir` and `lnames` have equal length, no explicit `(air-fn NAME)` tag or untagged `fns` label contradicts
# its positional `lnames` entry, and untagged generated `xfn_<digits>` labels are strictly increasing.
def xcb_mir_pos_order_ok_p(mir: list[Any], lnames: list[Any], fns: XaiCfgMap) -> bool:
    return xcb_mir_pos_order_loop(mir, lnames, fns, -1)

# True when every untagged MIR entry label in `mir` matches a function name in `fns` (pure name-matched dump).
def xcb_mir_all_untagged_in_fns_p(mir: list[Any], fns: XaiCfgMap) -> bool:
    if (mir is None):
        return True
    elif al_truthy((
        lambda e:
            (
                lambda lbl:
                    (al_bool((not stringp(lbl))) or (stringp(xcb_mir_air_tag(e)) or al_bool((lbl in fns))))
            )((nth(0, e) if pairp(e) else None))
    )(head(mir))):
        return xcb_mir_all_untagged_in_fns_p(tail(mir), fns)
    else:
        return None

# True when `mir` contains any untagged compiler-generated numbered label `xfn_<digits>`.
def xcb_mir_has_untagged_gen_p(mir: list[Any]) -> bool:
    if (mir is None):
        return None
    elif al_truthy((
        lambda e:
            (
                lambda lbl:
                    ((xcb_gen_mir_lbl_p(lbl) if (xcb_mir_air_tag(e) is None) else None) if stringp(lbl) else None)
            )((nth(0, e) if pairp(e) else None))
    )(head(mir))):
        return True
    else:
        return xcb_mir_has_untagged_gen_p(tail(mir))

# Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
# (`all-in-fns` with positional order, or non-`xfn_<digits>` label in a purely symbolic untagged dump), else positional `lnames`.
def xcb_mir_put_name(nm: XaiCfgMap, lbl: str, fe, fns: XaiCfgMap, lnames: list[Any], all_in_fns: bool) -> XaiCfgMap:
    tag = xcb_mir_air_tag(fe)
    if stringp(tag):
        return map_put(nm, lbl, tag)
    elif (al_truthy(all_in_fns) and
        (lbl in fns) and
        (pairp(lnames) or (not al_truthy(xcb_gen_mir_lbl_p(lbl))))):
        return map_put(nm, lbl, lbl)
    elif pairp(lnames):
        return map_put(nm, lbl, head(lnames))
    else:
        return nm

# True when function `fn` lies on a static or observed recursive call cycle (direct or mutual).
def xct_fn_rec_p(c: XaiCfgMap, fn: str) -> bool:
    return al_bool((fn in al_map_get_or(c, "rec-fns", {})))

# True when `l.alloca` region `id` belongs to a recursive function (definite-init and `fld` must fail closed).
def xct_alloca_rec_p(c: XaiCfgMap, id: str) -> bool:
    ow = (al_map_get_or(c, "alown", {})).get(id)
    return (xct_fn_rec_p(c, ow) if stringp(ow) else None)

# If `fn` is already in `c["act-stack"]`, mark `fn` and every function in the active cycle sticky in `c["rec-fns"]`.
def xct_rec_mark(c: XaiCfgMap, fn: str) -> XaiCfgMap:
    stk = c.get("act-stack")
    if (not al_truthy(xav_list_any_p((lambda s: al_equal(s, fn)), stk))):
        return c
    else:
        return xct_rec_mark_loop(c, stk, fn)

# Mark active stack frames down to cycle target `stop` in `c["rec-fns"]`, bumping `sver` on any new entry.
# local
def xct_rec_mark_loop(c: XaiCfgMap, stk: list[Any], stop: str) -> XaiCfgMap:
    if (stk is None):
        return c
    else:
        s = head(stk)
        rf = al_map_get_or(c, "rec-fns", {})
        c1 = (
            c
            if (s in rf)
            else map_put(map_put(c, "rec-fns", map_put(rf, s, True)), "sver", al_wrap((al_map_get_or(c, "sver", 0) + 1)))
        )
        if al_equal(s, stop):
            return c1
        else:
            return xct_rec_mark_loop(c1, tail(stk), stop)

# Level A transfer for `l.alloca (i N)`: creates a fresh field-tracked stack region with exact requested byte size
# `alsz[site] = N` whose unwritten bytes read as secret (`ms = t, cs = t`, empty `fld` map, zero definite-init facts).
# Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
def xct_eval_alloca(c: XaiCfgMap, dst: str, args: list[Any]) -> XaiCfgMap:
    n = (xct_imm(head(args)) if pairp(args) else None)
    fn = c.get("fn")
    site = (fn + "@al@" + dst)
    if ((n is None) or (n < 1) or (n > 65536)):
        return xct_viol(c, (xct_where(c) + ": invalid l.alloca size (fail closed)"))
    else:
        c0 = xct_rg_put(c, site, True, True, None, "obj")
        c1 = (xct_fld_kill(c0, site) if al_truthy(xct_fn_rec_p(c0, fn)) else xct_fld_init(c0, site, {}))
        c2 = map_put(map_put(c1, "alsz", map_put(al_map_get_or(c1, "alsz", {}), site, n)), "alown", map_put(al_map_get_or(c1, "alown", {}), site, fn))
        pfx = ("di:" + site + ":")
        f1 = xav_list_fold(
            (lambda acc, k: (map_del(acc, k) if al_truthy(xav_str_starts_with_p(k, pfx)) else acc)),
            c2.get("facts"),
            map_keys(c2.get("facts"))
        )
        return xct_def(
            map_put(c2, "facts", f1),
            dst,
            xct_with_po(xct_mk(None, 0, 0, None, None, map_put({}, site, True), None), 0)
        )

# True when `kind` is one of the trusted `--ct-leaf`-audited HW leaf summary kinds that may never be shadowed by a stub.
def xct_rt_hw_leaf_kind_p(kind) -> bool:
    return (
        stringp(kind) and
        (
            al_equal(kind, "hw-probe") or
            (
                al_equal(kind, "zc-gcm-hw") or
                (
                    al_equal(kind, "zc-cc-hw") or
                    (
                        al_equal(kind, "zc-cc-blk-hw") or
                        (al_equal(kind, "zc-cc-xor-hw") or al_equal(kind, "zc-shani"))
                    )
                )
            )
        )
    )

# Level A `l.alloca` span check for scalar/vector access `[base + disp (+ idx*sc)]` of width `w`: `(values oerr widen-p)`.
def xct_alloca_access_check(c: XaiCfgMap, ids: XaiStrList, base, indexed: bool, idx, sc, disp, raw_orel, w: int):
    alsz = c.get("alsz")
    if ((alsz is None) or (not al_truthy(xav_list_any_p((lambda id: al_bool((id in alsz))), ids)))):
        return (None, None)
    elif ((not al_truthy(fixnump(w))) or (w <= 0) or (w > 65536)):
        return ("invalid access width on l.alloca region (fail closed)", True)
    else:
        po = xct_po(base)
        d = (disp if numberp(disp) else None)
        exact_off = (raw_orel if ((not al_truthy(indexed)) and numberp(raw_orel)) else ((
            lambda k:
                (
                    lambda p1:
                        (
                            None
                            if ((p1 is None) or (k < -67108864) or (k > 67108864))
                            else xcb_fx_add(p1, al_wrap((k * sc)))
                        )
                )(xcb_fx_add(po, d))
        )(xct_ko(idx)) if (al_truthy(indexed) and
            numberp(po) and
            numberp(d) and
            numberp(sc) and
            (sc >= 0) and
            (sc <= 1024) and
            (not (idx is None)) and
            al_truthy(xct_known_p(idx))) else None))
        bnd_hi = (None if (not (exact_off is None)) else (xcb_fx_add(tail(raw_orel), w) if ((not al_truthy(indexed)) and
            pairp(raw_orel) and
            numberp(tail(raw_orel)) and
            (head(raw_orel) >= 0)) else ((
            lambda lo1:
                (
                    lambda hi1:
                        (
                            lambda sw:
                                (
                                    xcb_fx_add(hi1, sw)
                                    if ((not (lo1 is None)) and (lo1 >= 0) and (not (hi1 is None)) and (not (sw is None)))
                                    else None
                                )
                        )(xcb_fx_add(al_wrap((xct_max_of(idx) * sc)), w))
                )(xcb_fx_add(xct_po_ub(po), d))
        )(xcb_fx_add(xct_po_lb(po), d)) if (al_truthy(indexed) and
            numberp(xct_po_lb(po)) and
            numberp(xct_po_ub(po)) and
            numberp(d) and
            numberp(sc) and
            (sc >= 0) and
            (sc <= 1024) and
            (not (idx is None)) and
            al_truthy(xct_nn(idx)) and
            numberp(xct_max_of(idx)) and
            (xct_max_of(idx) <= 67108864)) else None)))
        return xcb_alloca_chk_ids(alsz, ids, exact_off, bnd_hi, w, None, None)

# Exact set equality for `rs`, `ln`, or definite-init maps (`nil`, `'bot`, or `map -> t`) without `map-keys`.
def xct_set_eq_p(a, b) -> bool:
    if al_eq(a, b):
        return True
    elif ((a is None) or (b is None) or al_eq(a, sym("bot")) or al_eq(b, sym("bot"))):
        return None
    elif (not al_num_eq(al_len(a), al_len(b))):
        return None
    else:
        return al_map_fold((lambda ok, k, _v: (al_bool((k in b)) if al_truthy(ok) else None)), True, a)

# Exact structural equality of two abstract values (direct O(1)/O(|rs|+|ln|) zero-alloc check).
def xct_same_p(a, b) -> bool:
    if al_eq(a, b):
        return True
    elif ((a is None) or (b is None)):
        return None
    else:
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
                                                    (
                                                        (xct_set_eq_p(xct_ln(a), xct_ln(b)) if al_truthy(xct_set_eq_p(xct_rs(a), xct_rs(b))) else None)
                                                        if al_equal(xct_zct(a), xct_zct(b))
                                                        else None
                                                    )
                                                    if al_equal(xct_uub(a), xct_uub(b))
                                                    else None
                                                )
                                                if al_equal(xct_lb(a), xct_lb(b))
                                                else None
                                            )
                                            if al_equal(xct_po(a), xct_po(b))
                                            else None
                                        )
                                        if al_equal(xct_so(a), xct_so(b))
                                        else None
                                    )
                                    if al_eq(al_bool((not (xct_sm(a) is None))), al_bool((not (xct_sm(b) is None))))
                                    else None
                                )
                                if al_eq(al_bool((not (xct_nn(a) is None))), al_bool((not (xct_nn(b) is None))))
                                else None
                            )
                            if al_eq(al_bool((not (xct_fx(a) is None))), al_bool((not (xct_fx(b) is None))))
                            else None
                        )
                        if al_eq(al_bool((not (xct_hz(a) is None))), al_bool((not (xct_hz(b) is None))))
                        else None
                    )
                    if al_num_eq(xct_ko(a), xct_ko(b))
                    else None
                )
                if al_num_eq(xct_kz(a), xct_kz(b))
                else None
            )
            if al_eq(al_bool((not (xct_s(a) is None))), al_bool((not (xct_s(b) is None))))
            else None
        )

# Push `,xct-ser(v)` for each abstract argument `v` in `avs` into `!strbuf` `sb` in O(N).
# local
# !unique: sb: !strbuf
def xct_ser_list_push(avs: list[Any], sb: Strbuf) -> str:
    if (avs is None):
        return strbuf_to_str(sb)
    else:
        return xct_ser_list_push(tail(avs), strbuf_push_str_bang(strbuf_push_byte_bang(sb, 44), xct_ser(head(avs))))

# Serialize an argument list into a context key suffix in O(N) via affine `!strbuf`.
def xct_ser_list(avs: list[Any]) -> str:
    if (avs is None):
        return ""
    else:
        return xct_ser_list_push(avs, strbuf_new(128))

# Exact structural equality of two Level B register/slot maps (zero serialization, zero `map-keys` sort).
def xcb_map_eq_p(a: XctAmap, b: XctAmap) -> bool:
    if al_eq(a, b):
        return True
    elif (not al_num_eq(al_len(a), al_len(b))):
        return None
    else:
        return al_map_fold((lambda ok, k, va: (
            (
                (
                    xct_set_eq_p(va, b.get(k))
                    if (al_equal(k, "di") or al_equal(k, "diz"))
                    else xct_same_p(va, b.get(k))
                )
                if (k in b)
                else None
            )
            if al_truthy(ok)
            else None
        )), True, a)

# Exact structural equality of two Level B machine states (matching `xcb-ser` semantics with zero allocation).
def xcb_st_eq_p(a, b) -> bool:
    if al_eq(a, b):
        return True
    elif ((a is None) or (b is None)):
        return None
    else:
        fa = al_at(a, 1)
        fb = al_at(b, 1)
        return (
            (
                (
                    xcb_map_eq_p(al_at(a, 2), al_at(b, 2))
                    if al_truthy(xcb_map_eq_p(al_at(a, 0), al_at(b, 0)))
                    else None
                )
                if al_equal(al_at(fa, 1), al_at(fb, 1))
                else None
            )
            if al_equal(al_at(fa, 0), al_at(fb, 0))
            else None
        )

# Exact structural equality of two GPR equality maps (zero serialization, zero `map-keys` sort).
def xcb_eq_map_eq_p(a: XctAmap, b: XctAmap) -> bool:
    if al_eq(a, b):
        return True
    elif (not al_num_eq(al_len(a), al_len(b))):
        return None
    else:
        return al_map_fold((lambda ok, k, va: ((al_bool((k in b)) and al_equal(va, b.get(k))) if al_truthy(ok) else None)), True, a)

# Prepend region IDs of `v` onto `acc` via `map-fold` (no `map-keys` sort, no `append`).
def xct_add_base_ids(v, acc: list[Any]) -> list[Any]:
    rs = xct_rs(v)
    if (rs is None):
        return cons("unk", acc)
    else:
        return al_map_fold((lambda a, id, _v: cons(id, a)), acc, rs)

# Pre-index one parsed dump once across all specs in `xcb-run-dump-opts` (O(M + S) instead of O(S * M)).
# Returns `#(okd lmod mir derr arch okv verr okf fns lnames errf rec-a okl lerr mlbls mfns mnames labels exact-ok rec-b aidx midx n-lnames n-labels)`.
def xcb_prep_dump(form, level: str, rt_mode: bool) -> list[Any]:
    okd, lmod, mir, derr, arch = xcb_split_dump(form)
    okv, verr, _nfv = (
    xav_air_verify_mod_ex(lmod, None, rt_mode)
    if (al_truthy(okd) and (not (lmod is None)))
    else (True, "OK", 0)
)
    if ((not al_truthy(okd)) or (not al_truthy(okv))):
        return [
            okd,
            lmod,
            mir,
            derr,
            arch,
            okv,
            verr,
            None,
            {},
            None,
            None,
            {},
            None,
            None,
            {},
            {},
            {},
            None,
            None,
            {},
            None,
            None,
            0,
            0
        ]
    else:
        okf, fns, lnames, errf = (
    (None, {}, None, None)
    if (lmod is None)
    else xct_index_funcs((tail(lmod) if pairp(lmod) else None), {}, None)
)
        rec_a = (
            xct_precompute_rec_fns(fns, rt_mode)
            if (al_truthy(okf) and (not al_equal(level, "b")))
            else {}
        )
        aidx = (xct_build_air_idx(lnames) if al_truthy(okf) else None)
        n_ln = (xav_list_len(lnames) if al_truthy(okf) else 0)
        if ((mir is None) or al_equal(level, "a")):
            return [
                okd,
                lmod,
                mir,
                derr,
                arch,
                okv,
                verr,
                okf,
                fns,
                lnames,
                errf,
                rec_a,
                True,
                None,
                {},
                {},
                {},
                None,
                None,
                {},
                aidx,
                None,
                n_ln,
                0
            ]
        else:
            okl, lerr, mlbls = xcb_admit_mir_labels_opts(mir, arch, rt_mode)
            if (okl is None):
                return [
                    okd,
                    lmod,
                    mir,
                    derr,
                    arch,
                    okv,
                    verr,
                    okf,
                    fns,
                    lnames,
                    errf,
                    rec_a,
                    None,
                    lerr,
                    mlbls,
                    {},
                    {},
                    None,
                    None,
                    {},
                    aidx,
                    None,
                    n_ln,
                    0
                ]
            else:
                pos_ln = (lnames if (al_truthy(okf) and al_truthy(xcb_mir_pos_order_ok_p(mir, lnames, fns))) else None)
                exact_ok = (
                    xcb_mir_all_untagged_in_fns_p(mir, fns)
                    if (not (pos_ln is None))
                    else al_bool((not al_truthy(xcb_mir_has_untagged_gen_p(mir))))
                )
                mfns, mnames, labels = xcb_index_mir(mir, (fns if al_truthy(okf) else {}), pos_ln, exact_ok, {}, {}, None)
                return [
                    okd,
                    lmod,
                    mir,
                    derr,
                    arch,
                    okv,
                    verr,
                    okf,
                    fns,
                    lnames,
                    errf,
                    rec_a,
                    True,
                    None,
                    mlbls,
                    mfns,
                    mnames,
                    labels,
                    exact_ok,
                    xcb_precompute_rec_fns(mfns, al_equal(arch, "a64")),
                    aidx,
                    xcb_build_mir_idx(mfns, mnames, labels, exact_ok),
                    n_ln,
                    xav_list_len(labels)
                ]

# Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots).
def xct_di_inter(a, b):
    if (a is None):
        return b
    elif (b is None):
        return a
    elif al_eq(a, b):
        return a
    elif (al_num_eq(al_len(a), 0) or al_num_eq(al_len(b), 0)):
        return {}
    else:
        return al_map_fold((lambda acc, k, _v: (map_put(acc, k, True) if (k in b) else acc)), {}, a)

# Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`).
def xct_di_union(dst, src) -> XctAmap:
    d = (dst if mapp(dst) else {})
    if (not mapp(src)):
        return d
    else:
        return al_map_fold((lambda acc, k, _v: map_put(acc, k, True)), d, src)

# Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map).
def xct_di_only(fm) -> XctAmap:
    if (not mapp(fm)):
        return {}
    else:
        return al_map_fold((lambda acc, k, _v: (map_put(acc, k, True) if al_truthy(xav_str_starts_with_p(k, "di:")) else acc)), {}, fm)

# Tighten exclusive unsigned upper bound (slot 12) on `v` from any `"u:<U>:<name>"` fact in `ks` (intersecting, never widening).
def xct_refine_u_facts(ks: XaiStrList, n: str, vn: str, v):
    if (ks is None):
        return v
    else:
        k = head(ks)
        if al_truthy(xav_str_starts_with_p(k, "u:")):
            c2 = string_find(k, ":", 2)
            if ((c2 > 2) and
                (al_equal(al_sub(k, al_wrap((c2 + 1)), al_len(k)), n) or
                    al_equal(al_sub(k, al_wrap((c2 + 1)), al_len(k)), vn))):
                u = xcb_digits(al_sub(k, 2, c2), 0, 0)
                old = xct_uub(v)
                nv0 = (map_put(v, 12, u) if (numberp(u) and (u > 0) and ((not numberp(old)) or (u < old))) else v)
                nu = xct_uub(nv0)
                nv = (map_put(map_put(xct_with_nn(nv0), 3, True), 4, True) if (numberp(nu) and (nu <= 65536)) else (map_put(xct_with_nn(nv0), 4, True) if (numberp(nu) and (nu <= 2147483649)) else nv0))
                return xct_refine_u_facts(tail(ks), n, vn, nv)
            else:
                return xct_refine_u_facts(tail(ks), n, vn, v)
        else:
            return xct_refine_u_facts(tail(ks), n, vn, v)

# True when no terminator in parsed AIR-L function `pf` targets its entry block (entry parameters are immutable).
# local
def xct_entry_untargeted_p(pf) -> bool:
    bs = al_at(pf, 2)
    ename = al_at(head(bs), 0)
    return xav_list_all_p(
        (lambda b: (
            lambda tm:
                (
                    lambda op:
                        (
                            lambda args:
                                (al_bool((not al_equal(xav_air_id(head(args)), ename))) if al_equal(op, "jump") else ((
                                    lambda o1, r1, _e1:
                                        (
                                            lambda o2, r2, _e2:
                                                (
                                                    (
                                                        (al_bool((not al_equal(head(r1), ename))) and al_bool((not al_equal(head(r2), ename))))
                                                        if al_truthy(o2)
                                                        else None
                                                    )
                                                    if al_truthy(o1)
                                                    else None
                                                )
                                        )(*(xav_air_parse_blk_ref(nth(2, args))))
                                )(*(xav_air_parse_blk_ref(nth(1, args)))) if al_equal(op, "br") else ((
                                    lambda ok, tgts, _vs, _e:
                                        (
                                            xav_list_all_p((lambda tg: al_bool((not al_equal(head(tg), ename)))), tgts)
                                            if al_truthy(ok)
                                            else None
                                        )
                                )(*(xav_air_term_info(tm))) if al_equal(op, "switch") else True)))
                        )(nth(2, tm))
                )(nth(1, tm))
        )(al_at(b, 3))),
        bs
    )

# Augment `ret == 0` definite-init map `di` with proven entry-parameter upper bounds `"au:<idx>:<U>"` for Level A.
def xct_ret_diz_facts(c: XaiCfgMap, di: XctAmap) -> XctAmap:
    pf = c.get("pf")
    fks = (None if (pf is None) else map_keys(c.get("facts")))
    if ((pf is None) or
        (not al_truthy(xav_list_any_p((lambda k: xav_str_starts_with_p(k, "u:")), fks))) or
        (not al_truthy(xct_entry_untargeted_p(pf)))):
        return di
    else:
        return xct_ret_diz_au_loop(c, al_at(head(al_at(pf, 2)), 1), 0, fks, di)

# Scan entry parameters `ps` at `ret == 0` recording all proven `"au:<j>:<U>"` bounds into `acc`.
# local
def xct_ret_diz_au_loop(c: XaiCfgMap, ps: list[Any], j: int, fks: XaiStrList, acc: XctAmap) -> XctAmap:
    if (ps is None):
        return acc
    else:
        pn = str(head(ps))
        pv = xct_tag0_refine(c, pn, c.get("vals").get(pn))
        if ((not (pv is None)) and
            (not al_truthy(xct_s(pv))) and
            al_truthy(xct_scalar_p(pv)) and
            al_truthy(xct_nn(pv))):
            u = xct_uub_of(pv)
            a1 = (
                map_put(acc, ("au:" + str(j) + ":" + str(u)), True)
                if (numberp(u) and (u > 0) and (u <= 2147483649))
                else acc
            )
            a2 = xav_list_fold(
                (lambda m, fk: (
                    (
                        lambda c2:
                            (
                                map_put(m, ("au:" + str(j) + ":" + al_sub(fk, 2, c2)), True)
                                if ((c2 > 2) and al_equal(al_sub(fk, al_wrap((c2 + 1)), al_len(fk)), pn))
                                else m
                            )
                    )(string_find(fk, ":", 2))
                    if al_truthy(xav_str_starts_with_p(fk, "u:"))
                    else m
                )),
                a1,
                fks
            )
            return xct_ret_diz_au_loop(c, tail(ps), al_wrap((j + 1)), fks, a2)
        else:
            return xct_ret_diz_au_loop(c, tail(ps), al_wrap((j + 1)), fks, acc)

# Translate callee `"au:<j>:<U>"` keys in `cdefs["diz:<dst>"]` into caller `"<arg>"` + `"u:<U>:<arg>"` facts.
def xct_resolve_diz_au(c: XaiCfgMap, dst: str, arg_exprs: list[Any]) -> XaiCfgMap:
    dk = ("diz:" + dst)
    m = (c.get("cdefs").get(dk) if (al_len(dst) > 0) else None)
    if (not mapp(m)):
        return c
    else:
        m2 = xav_list_fold(
            (lambda acc, k: (
                map_put(acc, k, True)
                if (not al_truthy(xav_str_starts_with_p(k, "au:")))
                else (
                    lambda c2:
                        (
                            lambda j:
                                (
                                    lambda us:
                                        (
                                            lambda u:
                                                (
                                                    lambda ae:
                                                        (
                                                            (
                                                                lambda nm:
                                                                    (
                                                                        lambda vn:
                                                                            (
                                                                                lambda a1:
                                                                                    (
                                                                                        map_put(map_put(a1, vn, True), ("u:" + us + ":" + vn), True)
                                                                                        if ((not (vn is None)) and (not al_equal(vn, nm)))
                                                                                        else a1
                                                                                    )
                                                                            )(map_put(map_put(acc, nm, True), ("u:" + us + ":" + nm), True))
                                                                    )(xct_vn(c, ae))
                                                            )(str(ae))
                                                            if (numberp(u) and
                                                                (u > 0) and
                                                                (u <= 2147483649) and
                                                                symbolp(ae) and
                                                                (not (ae is None)) and
                                                                (not al_eq(ae, True)))
                                                            else acc
                                                        )
                                                )((nth(j, arg_exprs) if (numberp(j) and (j >= 0) and (j < xav_list_len(arg_exprs))) else None))
                                        )((xcb_digits(us, 0, 0) if (al_len(us) > 0) else None))
                                )((al_sub(k, al_wrap((c2 + 1)), al_len(k)) if (c2 > 3) else ""))
                        )((xcb_digits(al_sub(k, 3, c2), 0, 0) if (c2 > 3) else None))
                )(string_find(k, ":", 3))
            )),
            {},
            map_keys(m)
        )
        return map_put(c, "cdefs", map_put(c.get("cdefs"), dk, m2))

# Apply a memoized callee summary `(list r rdi rdz)` back into caller `c` (updating `facts` and `cdefs["diz:<dst>"]`).
def xct_apply_call_sum(c: XaiCfgMap, sum_2, dst: str):
    if (sum_2 is None):
        return (c, None)
    else:
        r = nth(0, sum_2)
        rdi = nth(1, sum_2)
        rdz = nth(2, sum_2)
        c1 = (map_put(c, "facts", xct_di_union(c.get("facts"), rdi)) if mapp(rdi) else c)
        c2 = (
            map_put(c1, "cdefs", map_put(c1.get("cdefs"), ("diz:" + dst), rdz))
            if ((al_len(dst) > 0) and mapp(rdz) and (al_len(rdz) > 0))
            else c1
        )
        return (c2, r)

# Exact value of an aligned word load at objrel through regions ids, requiring definite initialization on non-recursive
# `alloca` sites via `di-m` (Level B `"di"` map) or `c["facts"]` (Level A `"di:<site>:<off>"`).
def xct_fld_load_di(c: XaiCfgMap, ids: XaiStrList, objrel, w: int, di_m):
    alsz = c.get("alsz")
    if (al_truthy(xct_fld_word_p(objrel, w)) and
        al_truthy(xav_list_all_p(
            (lambda id: (
                (
                    (
                        True
                        if (alsz is None)
                        else (
                            True
                            if (not (id in alsz))
                            else (
                                (
                                    al_bool(((id + ":" + str(objrel)) in di_m))
                                    if mapp(di_m)
                                    else (lambda fs: (mapp(fs) and al_bool((("di:" + id + ":" + str(objrel)) in fs))))(c.get("facts"))
                                )
                                if (not al_truthy(xct_alloca_rec_p(c, id)))
                                else None
                            )
                        )
                    )
                    if (objrel in c.get("fld").get(id))
                    else None
                )
                if al_truthy(xct_fld_live_p(c, id))
                else None
            )),
            ids
        ))):
        return xav_list_fold((lambda acc, id: xct_join(acc, c.get("fld").get(id).get(objrel))), None, ids)
    else:
        return None

# Largest ladder boundary `<= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}` for non-negative `n`.
# local
def xct_po_floor_lad(n: int) -> int:
    if (n >= 4096):
        return 4096
    elif (n >= 2048):
        return 2048
    elif (n >= 1024):
        return 1024
    elif (n >= 512):
        return 512
    elif (n >= 256):
        return 256
    elif (n >= 128):
        return 128
    elif (n >= 64):
        return 64
    elif (n >= 32):
        return 32
    elif (n >= 16):
        return 16
    elif (n >= 8):
        return 8
    else:
        return 0

# Smallest ladder boundary `>= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}`, or `-1` when `n > 4096`.
# local
def xct_po_ceil_lad(n: int) -> int:
    if (n <= 0):
        return 0
    elif (n <= 8):
        return 8
    elif (n <= 16):
        return 16
    elif (n <= 32):
        return 32
    elif (n <= 64):
        return 64
    elif (n <= 128):
        return 128
    elif (n <= 256):
        return 256
    elif (n <= 512):
        return 512
    elif (n <= 1024):
        return 1024
    elif (n <= 2048):
        return 2048
    elif (n <= 4096):
        return 4096
    else:
        return -1

# Join two object positions as a commutative, associative, idempotent semilattice over intervals `[lo, hi]`
# (`lo < 0` widens to `nil`, non-negative finite intervals with `hi <= 4096` merge to `(lo . hi)`, else `(list lo)`).
def xct_po_join(a, b):
    if ((a is None) or (b is None)):
        return None
    elif al_equal(a, b):
        return a
    else:
        lo = (xct_po_lb(a) if (xct_po_lb(a) < xct_po_lb(b)) else xct_po_lb(b))
        ua = xct_po_ub(a)
        ub = xct_po_ub(b)
        if (lo < 0):
            return None
        elif (numberp(ua) and numberp(ub)):
            hi = (ua if (ua > ub) else ub)
            if (hi <= 4096):
                return cons(lo, hi)
            else:
                return [lo]
        else:
            return [lo]

# Cousot-Cousot widening of object position `old` -> `nw` along `{0, 8, 16, ..., 4096}`: untouched when an endpoint
# did not expand, snapping strictly-shrinking `lo` down and strictly-growing `hi` up so loops converge in `<= 12` steps.
def xct_po_widen(old, nw):
    if ((old is None) or (nw is None) or al_equal(old, nw)):
        return nw
    else:
        lo0 = xct_po_lb(old)
        lo1 = xct_po_lb(nw)
        hi0 = xct_po_ub(old)
        hi1 = xct_po_ub(nw)
        if (lo1 < 0):
            return None
        else:
            lo = (xct_po_floor_lad(lo1) if (lo1 < lo0) else lo1)
            if (numberp(hi0) and numberp(hi1)):
                if (hi1 > hi0):
                    ch = xct_po_ceil_lad(hi1)
                    if (ch >= 0):
                        return cons(lo, ch)
                    else:
                        return [lo]
                elif ((not pairp(nw)) and al_num_eq(lo, lo1)):
                    return nw
                else:
                    return cons(lo, hi1)
            else:
                return [lo]

# Widen only the object-position slot of joined abstract value `nv` against prior `old` (no-op when `po` is unchanged).
def xct_av_widen_po(old, nv):
    if ((old is None) or (nv is None)):
        return nv
    else:
        p0 = xct_po(old)
        p1 = xct_po(nv)
        if al_equal(p0, p1):
            return nv
        else:
            return xct_with_po(nv, xct_po_widen(p0, p1))

# Pointwise widen object positions across Level B register/slot map `nm` against prior `om`.
def xcb_widen_po_map(om: XctAmap, nm: XctAmap) -> XctAmap:
    return al_map_fold((lambda acc, k, nv: (
        acc
        if (al_equal(k, "di") or al_equal(k, "diz") or (not (k in om)))
        else (
            lambda ov:
                (
                    acc
                    if ((ov is None) or (nv is None) or al_equal(xct_po(ov), xct_po(nv)))
                    else map_put(acc, k, xct_av_widen_po(ov, nv))
                )
        )(om.get(k))
    )), nm, nm)

# Pointwise widen object positions on a Level B machine state `nst` against prior `old` on repeated loop-header merges.
def xcb_widen_po_st(old, nst):
    if ((old is None) or (nst is None)):
        return nst
    else:
        return [
            xcb_widen_po_map(al_at(old, 0), al_at(nst, 0)),
            al_at(nst, 1),
            xcb_widen_po_map(al_at(old, 2), al_at(nst, 2)),
            al_at(nst, 3)
        ]

# Add two fixnums, returning nil if either operand or the sum leaves [-2^58, 2^58] so object positions stay below 2^63.
def xct_po_sum(a: int, b: int):
    lim = 288230376151711744
    if ((a < al_wrap((0 - lim))) or (a > lim) or (b < al_wrap((0 - lim))) or (b > lim)):
        return None
    else:
        s = al_wrap((a + b))
        if ((s < al_wrap((0 - lim))) or (s > lim)):
            return None
        else:
            return s

# Shift an object position by a constant (preserving exact integers and `(lo . hi)` intervals).
def xct_po_add(p, k: int):
    if (p is None):
        return None
    else:
        s = xct_po_sum(xct_po_lb(p), k)
        u = xct_po_ub(p)
        if (s is None):
            return None
        elif (not pairp(p)):
            return s
        elif numberp(u):
            su = xct_po_sum(u, k)
            if (su is None):
                return [s]
            else:
                return cons(s, su)
        else:
            return [s]

# Position of a + b (or a - b): pointer plus a known constant shifts it; a pointer with a known upper bound plus a
# bounded non-negative scalar keeps an exact `(lo . hi)` interval; an exact pointer plus an unbounded nn scalar
# keeps a lower bound `(lo)` (chaining a second unbounded nn offset fails closed against 2^64 wrap).
def xct_po_addsub(a, b, sub_p: bool):
    pa = xct_po(a)
    pb = xct_po(b)
    if ((not (pa is None)) and (pb is None) and al_truthy(xct_known_p(b))):
        return xct_po_add(pa, (al_wrap((0 - xct_ko(b))) if al_truthy(sub_p) else xct_ko(b)))
    elif ((not (pa is None)) and
        (pb is None) and
        (not al_truthy(sub_p)) and
        al_truthy(xct_nn(b)) and
        (xct_rs(b) is None)):
        ua = xct_po_ub(pa)
        mb = xct_max_of(b)
        lbb = xct_lb_of(b)
        if (numberp(ua) and numberp(mb) and (mb <= 67108864)):
            lo0 = (xct_po_sum(xct_po_lb(pa), lbb) if (numberp(lbb) and (lbb >= 0)) else xct_po_lb(pa))
            lo = (xct_po_lb(pa) if (lo0 is None) else lo0)
            hi = xct_po_sum(ua, mb)
            if (hi is None):
                return [lo]
            else:
                return cons(lo, hi)
        elif numberp(pa):
            return [pa]
        else:
            return None
    elif ((not al_truthy(sub_p)) and (not (pb is None)) and (pa is None) and al_truthy(xct_known_p(a))):
        return xct_po_add(pb, xct_ko(a))
    elif ((not al_truthy(sub_p)) and
        (not (pb is None)) and
        (pa is None) and
        al_truthy(xct_nn(a)) and
        (xct_rs(a) is None)):
        ub = xct_po_ub(pb)
        ma = xct_max_of(a)
        lba = xct_lb_of(a)
        if (numberp(ub) and numberp(ma) and (ma <= 67108864)):
            lo0 = (xct_po_sum(xct_po_lb(pb), lba) if (numberp(lba) and (lba >= 0)) else xct_po_lb(pb))
            lo = (xct_po_lb(pb) if (lo0 is None) else lo0)
            hi = xct_po_sum(ub, ma)
            if (hi is None):
                return [lo]
            else:
                return cons(lo, hi)
        elif numberp(pb):
            return [pb]
        else:
            return None
    else:
        return None

# Push `;k` for each sorted key `k` of `ks` into `!strbuf` `sb` in O(N).
# local
# !unique: sb: !strbuf
def xct_di_ser_push(ks: list[Any], sb: Strbuf) -> str:
    if (ks is None):
        return strbuf_to_str(sb)
    else:
        return xct_di_ser_push(tail(ks), strbuf_push_str_bang(strbuf_push_byte_bang(sb, 59), head(ks)))

# Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom).
def xct_di_ser(m) -> str:
    if (m is None):
        return "_"
    elif al_eq(m, sym("bot")):
        return "!"
    elif al_num_eq(al_len(m), 0):
        return ""
    else:
        return xct_di_ser_push(map_keys(m), strbuf_new(al_wrap((16 * al_len(m)))))

# Level B helper: read the definite-init map stored under `"di"` in `st`'s register map.
def xcb_di(st) -> XctAmap:
    m = (al_at(st, 0)).get("di")
    if mapp(m):
        return m
    else:
        return {}

# Level B helper: read the conditional `r0 == 0` definite-init map (`nil` when `'bot` = no `r0 == 0` path reaches `st`).
def xcb_diz(st):
    m = (al_at(st, 0)).get("diz")
    if al_eq(m, sym("bot")):
        return None
    elif mapp(m):
        return m
    else:
        return xcb_di(st)

# Level B helper: return `st` with `"di"` updated to `dm` (also updating `"diz"` unless `'bot`).
def xcb_set_di(st, dm: XctAmap):
    rm = map_put(al_at(st, 0), "di", dm)
    oz = rm.get("diz")
    rm2 = (rm if al_eq(oz, sym("bot")) else (map_put(rm, "diz", xct_di_union(oz, dm)) if mapp(oz) else rm))
    return [rm2, al_at(st, 1), al_at(st, 2), al_at(st, 3)]

# Level B helper: join two `"diz"` entries across a CFG merge (`'bot` is bottom; absent defaults to sibling `"di"`).
def xcb_join_diz(a, b):
    xa = (a.get("diz") if ("diz" in a) else (lambda d: (d if mapp(d) else {}))(a.get("di")))
    xb = (b.get("diz") if ("diz" in b) else (lambda d: (d if mapp(d) else {}))(b.get("di")))
    if (al_eq(xa, sym("bot")) and al_eq(xb, sym("bot"))):
        return sym("bot")
    elif al_eq(xa, sym("bot")):
        return xb
    elif al_eq(xb, sym("bot")):
        return xa
    elif (mapp(xa) and mapp(xb)):
        return xct_di_inter(xa, xb)
    else:
        return {}

# Level B helper: mark exact aligned word `(id, off)` definitely initialized in `st` when `id` is a non-recursive `l.alloca` region.
def xcb_mark_di(c: XaiCfgMap, st, ids: XaiStrList, objrel, w: int):
    alsz = c.get("alsz")
    if ((not (alsz is None)) and
        al_num_eq(xav_list_len(ids), 1) and
        al_truthy(xct_fld_word_p(objrel, w)) and
        (head(ids) in alsz) and
        (not al_truthy(xct_alloca_rec_p(c, head(ids))))):
        return xcb_set_di(st, map_put(xcb_di(st), (head(ids) + ":" + str(objrel)), True))
    else:
        return st

# Remove all definite-init keys starting with prefix `pfx` from map `m` (preserving `'bot` / non-maps).
def xcb_di_drop_pfx(m, pfx: str):
    if (not mapp(m)):
        return m
    else:
        return xav_list_fold(
            (lambda acc, k: (map_del(acc, k) if al_truthy(xav_str_starts_with_p(k, pfx)) else acc)),
            m,
            map_keys(m)
        )

# Drop all `di` and `diz` entries matching prefix `pfx` (and callee-private `"au:"` bounds) from register map `regs`.
def xcb_regs_drop_di_pfx(regs: XctAmap, pfx: str) -> XctAmap:
    r1 = (
        map_put(regs, "di", xcb_di_drop_pfx(xcb_di_drop_pfx(regs.get("di"), pfx), "au:"))
        if ("di" in regs)
        else regs
    )
    r2 = (
        map_put(r1, "diz", xcb_di_drop_pfx(xcb_di_drop_pfx(r1.get("diz"), pfx), "au:"))
        if ("diz" in r1)
        else r1
    )
    return r2

# True when any register in `st` holding VN `vn` is a public scalar satisfying `(or (not need-nn) (xct-nn v))`.
# local
def xcb_vn_refinable_p(st, vn: str, need_nn: bool) -> bool:
    return xav_list_any_p(
        (lambda k: (
            (
                (
                    lambda v:
                        (
                            ((True if (not al_truthy(need_nn)) else xct_nn(v)) if al_truthy(xct_scalar_p(v)) else None)
                            if (not al_truthy(xct_s(v)))
                            else None
                        )
                )(xcb_reg(st, k))
                if al_equal((al_at(st, 3)).get(k), vn)
                else None
            )
            if numberp(k)
            else None
        )),
        map_keys(al_at(st, 3))
    )

# Record `"au:<r>:<u>"` in `st1`'s `"di"` map when `xcb-uub-refine` refined an entry-register VN `"e0r<r>"`.
def xcb_record_au_di(st, st1, vn, u: int, need_nn: bool):
    if (stringp(vn) and
        al_truthy(xav_str_starts_with_p(vn, "e0r")) and
        (u > 0) and
        (u <= 2147483649) and
        al_truthy(xcb_vn_refinable_p(st, vn, need_nn))):
        r = xcb_digits(al_sub(vn, 3, al_len(vn)), 0, 0)
        if (numberp(r) and (r >= 0) and (r <= 30)):
            return xcb_set_di(st1, map_put(xcb_di(st1), ("au:" + str(r) + ":" + str(u)), True))
        else:
            return st1
    else:
        return st1

# Scan pure-leaf MIR callee `fe` (zero stores, zero calls, zero external branches); return `(cons ok written-gprs)`.
# Returns `(cons nil nil)` fail-closed if any instruction may write memory, transfer externally, or is unrecognized.
# local
def xcb_leaf_written_gprs(insts, a64_p: bool, w: XctAmap):
    if (not pairp(insts)):
        return cons(True, w)
    else:
        ins = head(insts)
        op = (head(ins) if pairp(ins) else None)
        if (not pairp(ins)):
            return cons(None, None)
        elif al_truthy(a64_p):
            if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("cmp-i")) or al_equal(__xar_k, sym("cmp-r")) or al_equal(__xar_k, sym("ccmp-i")) or al_equal(__xar_k, sym("tst-bm")) or al_equal(__xar_k, sym("tst-r")) or al_equal(__xar_k, sym("ret")) else None))(op)):
                return xcb_leaf_written_gprs(tail(insts), True, w)
            elif (al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("b")) else None))(op)) and
                numberp(nth((1 if al_eq(op, sym("b")) else 2), ins))):
                return xcb_leaf_written_gprs(tail(insts), True, w)
            elif ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and numberp(nth(3, ins))):
                return xcb_leaf_written_gprs(tail(insts), True, w)
            elif (al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("movz")) or al_equal(__xar_k, sym("movn")) or al_equal(__xar_k, sym("movk")) or al_equal(__xar_k, sym("mov-rr")) or al_equal(__xar_k, sym("add-i")) or al_equal(__xar_k, sym("add-r")) or al_equal(__xar_k, sym("sub-i")) or al_equal(__xar_k, sym("sub-r")) or al_equal(__xar_k, sym("and-bm")) or al_equal(__xar_k, sym("and-bm0")) or al_equal(__xar_k, sym("orr-bm")) or al_equal(__xar_k, sym("orr-bm0")) or al_equal(__xar_k, sym("eor-bm")) or al_equal(__xar_k, sym("eor-bm0")) or al_equal(__xar_k, sym("and-r")) or al_equal(__xar_k, sym("orr-r")) or al_equal(__xar_k, sym("eor-r")) or al_equal(__xar_k, sym("ubfm")) or al_equal(__xar_k, sym("sbfm")) or al_equal(__xar_k, sym("csel")) else None))(op)) and
                numberp(nth(1, ins))):
                return xcb_leaf_written_gprs(tail(insts), True, map_put(w, nth(1, ins), True))
            else:
                return cons(None, None)
        elif (not numberp(op)):
            return cons(None, None)
        elif (al_num_eq(op, 0) or
            al_num_eq(op, 10) or
            al_num_eq(op, 13) or
            al_num_eq(op, 21) or
            al_num_eq(op, 22) or
            al_num_eq(op, 28)):
            return xcb_leaf_written_gprs(tail(insts), None, w)
        elif ((al_num_eq(op, 5) or al_num_eq(op, 7)) and numberp(nth((1 if al_num_eq(op, 7) else 2), ins))):
            return xcb_leaf_written_gprs(tail(insts), None, w)
        elif (al_num_eq(op, 76) and numberp(nth(2, ins))):
            return xcb_leaf_written_gprs(tail(insts), None, map_put(w, nth(2, ins), True))
        elif ((al_num_eq(op, 1) or
                al_num_eq(op, 4) or
                al_num_eq(op, 11) or
                al_num_eq(op, 12) or
                al_num_eq(op, 14) or
                al_num_eq(op, 23) or
                al_num_eq(op, 24) or
                al_num_eq(op, 25) or
                al_num_eq(op, 26) or
                al_num_eq(op, 27) or
                al_num_eq(op, 31) or
                al_num_eq(op, 32) or
                al_num_eq(op, 33) or
                al_num_eq(op, 34) or
                al_num_eq(op, 35) or
                al_num_eq(op, 36) or
                al_num_eq(op, 148) or
                al_num_eq(op, 163)) and
            numberp(nth(1, ins))):
            return xcb_leaf_written_gprs(tail(insts), None, map_put(w, nth(1, ins), True))
        else:
            return cons(None, None)

# True when GPR `r` may survive across a pure-leaf call (excludes r0, SP, AArch64 x30 via `gmax`, AArch64 IP0/IP1
# linker-veneer scratch `x16`/`x17`, and any register written by the callee).
# local
def xcb_auz_gpr_ok_p(r: int, spk: int, gmax: int, a64_p: bool, wr: XctAmap) -> bool:
    return (
        al_bool((r > 0)) and
        (
            al_bool((r < gmax)) and
            (
                al_bool((not al_num_eq(r, spk))) and
                (
                    al_bool((not (al_truthy(a64_p) and (al_num_eq(r, 16) or al_num_eq(r, 17))))) and
                    al_bool((not (r in wr)))
                )
            )
        )
    )

# Propagate post-call VN `cvn` to every unmodified GPR (excluding r0, sp, and AArch64 x16/x17/x30) and active aligned
# pure-public-scalar stack slot holding pre-call VN `avn`: returns `(values any-bound-p loc-add)`.
# local
def xcb_call_auz_locs(lks: list[Any], st, wr: XctAmap, loc: XctAmap, spk: int, sp, gmax: int, a64_p: bool, avn: str, cvn: str, any_p: bool, ladd: XctAmap):
    if (lks is None):
        return (any_p, ladd)
    else:
        lk = head(lks)
        if (numberp(lk) and
            al_truthy(xcb_auz_gpr_ok_p(lk, spk, gmax, a64_p, wr)) and
            al_equal(loc.get(lk), avn)):
            v = xcb_reg(st, lk)
            if ((not al_truthy(xct_s(v))) and al_truthy(xct_scalar_p(v))):
                return xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, True, map_put(ladd, lk, cvn))
            else:
                return xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, any_p, ladd)
        elif (stringp(lk) and al_truthy(xav_str_starts_with_p(lk, "sv"))):
            e = loc.get(lk)
            if (pairp(e) and
                al_equal(tail(e), avn) and
                numberp(head(e)) and
                al_truthy(xcb_active_slot_p(sp, head(e)))):
                v = xcb_slot(st, sp, head(e))
                if ((not al_truthy(xct_s(v))) and al_truthy(xct_scalar_p(v))):
                    return xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, True, map_put(ladd, lk, cons(head(e), cvn)))
                else:
                    return xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, any_p, ladd)
            else:
                return xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, any_p, ladd)
        else:
            return xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, any_p, ladd)

# Loop over `ex-diz` keys recording `"au:<rj>:<u>"` postconditions with one compact `"auv:<idx>:<seq>"` ID per distinct incoming VN.
# local
def xcb_call_auz_loop(dks: list[Any], st, wr: XctAmap, loc: XctAmap, spk: int, sp, gmax: int, a64_p: bool, lks: list[Any], idx: int, seq: int, vmap: XctAmap, auz: list[Any], ladd: XctAmap):
    if (dks is None):
        return (auz, ladd)
    else:
        k = head(dks)
        if (not al_truthy(xav_str_starts_with_p(k, "au:"))):
            return xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, auz, ladd)
        else:
            c2 = string_find(k, ":", 3)
            rj = (xcb_digits(al_sub(k, 3, c2), 0, 0) if (c2 > 3) else None)
            u = (xcb_digits(al_sub(k, al_wrap((c2 + 1)), al_len(k)), 0, 0) if (c2 > 3) else None)
            avn = (xcb_vn(st, rj) if numberp(rj) else None)
            if ((not numberp(rj)) or
                (al_truthy(a64_p) and (al_num_eq(rj, 16) or al_num_eq(rj, 17))) or
                (u is None) or
                (u <= 0) or
                (u > 2147483649)):
                return xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, auz, ladd)
            elif stringp(avn):
                ex = vmap.get(avn)
                if stringp(ex):
                    return xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, (cons(cons(ex, u), auz) if (al_len(ex) > 0) else auz), ladd)
                else:
                    cvn = ("auv:" + str(idx) + ":" + str(seq))
                    any_p, ladd2 = xcb_call_auz_locs(lks, st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, None, ladd)
                    return xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, al_wrap((seq + 1)), map_put(vmap, avn, (cvn if al_truthy(any_p) else "")), (cons(cons(cvn, u), auz) if al_truthy(any_p) else auz), ladd2)
            else:
                rv = xcb_reg(st, rj)
                if (al_truthy(xcb_auz_gpr_ok_p(rj, spk, gmax, a64_p, wr)) and
                    (not al_truthy(xct_s(rv))) and
                    al_truthy(xct_scalar_p(rv))):
                    ex = vmap.get(rj)
                    if stringp(ex):
                        return xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, cons(cons(ex, u), auz), ladd)
                    else:
                        cvn = ("auv:" + str(idx) + ":" + str(seq))
                        return xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, al_wrap((seq + 1)), map_put(vmap, rj, cvn), cons(cons(cvn, u), auz), map_put(ladd, rj, cvn))
                else:
                    return xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, auz, ladd)

# Collect surviving `(cvn . U)` refinements and preserved post-call `loc` VN bindings after a pure-leaf call.
# local
def xcb_call_auz_bind(c: XaiCfgMap, st, lbl: str, idx: int, ex_diz: XctAmap):
    dks = map_keys(ex_diz)
    has_au = xav_list_any_p((lambda k: xav_str_starts_with_p(k, "au:")), dks)
    a64_p = al_equal(c.get("arch"), "a64")
    fe = (c.get("mfns").get(lbl) if al_truthy(has_au) else None)
    insts = (nth(4, fe) if (pairp(fe) and (xav_list_len(fe) >= 5)) else None)
    lw = (
        xcb_leaf_written_gprs(insts, a64_p, {})
        if (al_truthy(has_au) and
            (not (insts is None)) and
            (not al_truthy(c.get("unkwr"))) and
            (not al_truthy(c.get("unkst"))) and
            (not al_truthy(c.get("unkstk"))))
        else cons(None, None)
    )
    if (not al_truthy(head(lw))):
        return (None, {})
    else:
        wr = (map_put(map_put(tail(lw), 16, True), 17, True) if al_truthy(a64_p) else tail(lw))
        loc = al_at(st, 3)
        spk = al_map_get_or(c, "spreg", 4)
        sp = xct_so(xcb_reg(st, spk))
        gmax = (30 if al_truthy(a64_p) else 16)
        lks = map_keys(loc)
        return xcb_call_auz_loop(dks, st, wr, loc, spk, sp, gmax, a64_p, lks, idx, 0, {}, None, {})

# Build post-call `loc0` for `xcb-user-call`, binding `diz:<rvn>` (without `"au:"`), `auz:<rvn>`, and surviving `"auv:..."` VNs.
def xcb_call_loc0(c: XaiCfgMap, st, lbl: str, tail_p: bool, idx: int, ex_diz, cpfx: str) -> XctAmap:
    if (al_truthy(tail_p) or (not mapp(ex_diz)) or al_num_eq(al_len(ex_diz), 0)):
        return {}
    else:
        rvn = xcb_fresh(idx)
        edz0 = xcb_di_drop_pfx(ex_diz, cpfx)
        edz = xcb_di_drop_pfx(edz0, "au:")
        auz, ladd = xcb_call_auz_bind(c, st, lbl, idx, edz0)
        m0 = (map_put(ladd, 0, rvn) if ((al_len(edz) > 0) or pairp(auz)) else {})
        m1 = (map_put(m0, ("diz:" + rvn), edz) if (al_len(edz) > 0) else m0)
        if pairp(auz):
            return map_put(m1, ("auz:" + rvn), auz)
        else:
            return m1

# True when register `x30` currently holds the uncorrupted incoming return address on AArch64.
def xcb_a64_lr_reg_p(st) -> bool:
    v = (al_at(st, 0)).get("lr-reg")
    return (
        (al_bool(al_num_eq(xct_ko(v), 1)) if al_truthy(xct_known_p(v)) else None)
        if (not (v is None))
        else None
    )

# Record explicit saved-link-register (`x30`) provenance for AArch64 stack slot `entry_sp - 8`.
def xcb_a64_mark_lr_slot(st):
    return [map_put(al_at(st, 0), "lr-slot", xct_const(1)), al_at(st, 1), al_at(st, 2), al_at(st, 3)]

# True when AArch64 stack slot `entry_sp - 8` is active, public, and holds explicit saved-`x30` provenance.
def xcb_a64_lr_saved_p(c: XaiCfgMap, st, sp) -> bool:
    lv = (al_at(st, 0)).get("lr-slot")
    return (
        (
            (
                (
                    (
                        (
                            (al_bool(al_num_eq(xct_ko(lv), 1)) if al_truthy(xct_known_p(lv)) else None)
                            if (not (lv is None))
                            else None
                        )
                        if (not al_truthy(xct_s((al_at(st, 2)).get(-8))))
                        else None
                    )
                    if (-8 in al_at(st, 2))
                    else None
                )
                if (sp <= -16)
                else None
            )
            if numberp(sp)
            else None
        )
        if al_equal(c.get("arch"), "a64")
        else None
    )

# Preserve AArch64 saved-`x30` slot `entry_sp - 8` ONLY when `disjoint-p` proves the call's write spans
# cannot overlap the saved-LR slot AND explicit `lr-slot` provenance holds.
def xcb_restore_a64_lr(c: XaiCfgMap, st, st2, sp, disjoint_p: bool):
    if (al_truthy(disjoint_p) and al_truthy(xcb_a64_lr_saved_p(c, st, sp))):
        return xcb_a64_mark_lr_slot(xcb_set_slot(st2, sp, -8, xct_pub()))
    else:
        return st2

# True when `v` is a public, non-stack pointer attributed exclusively to external borrowed `"rawbuf"` region(s)
# at exact zero offset (`po == 0`, never a shifted/interval pointer that could escape its borrowed buffer).
def xct_zc_rawbuf_ptr_p(c: XaiCfgMap, v) -> bool:
    rs = xct_rs(v)
    alsz = c.get("alsz")
    return (
        (
            (
                (
                    (
                        al_map_fold((lambda ok, id, _v: (
                            (
                                al_bool((not al_equal(id, "unk"))) and
                                (
                                    al_bool((not al_equal(id, "tcb"))) and
                                    (
                                        (al_bool((alsz is None)) or al_bool((not (id in alsz)))) and
                                        al_equal(al_at(xct_rg_get(c, id), 3), "rawbuf")
                                    )
                                )
                            )
                            if al_truthy(ok)
                            else None
                        )), True, rs)
                        if al_equal(xct_po(v), 0)
                        else None
                    )
                    if (not (rs is None))
                    else None
                )
                if (xct_so(v) is None)
                else None
            )
            if (not al_truthy(xct_s(v)))
            else None
        )
        if (not (v is None))
        else None
    )

# True when `(pv, cv)` is an exact unmodified entry borrowed-span pair (`"p:arg<i>"` + fixnum `"c:arg<i>"` on single
# `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_{u64,i64}` decode a caller-owned disjoint span.
# local
def xcb_zc_ffi_span_ok_p(c: XaiCfgMap, pv, cv) -> bool:
    pz = (None if (pv is None) else xct_zct(pv))
    cz = (None if (cv is None) else xct_zct(cv))
    rs = (None if (pv is None) else xct_rs(pv))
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
                                                lambda id:
                                                    (
                                                        al_equal(al_sub(cz, 2, al_len(cz)), id) and
                                                        (al_bool(al_num_eq(al_len(rs), 1)) and al_bool((id in rs)))
                                                    )
                                            )(al_sub(pz, 2, al_len(pz)))
                                            if al_truthy(xav_str_starts_with_p(cz, "c:"))
                                            else None
                                        )
                                        if al_truthy(xav_str_starts_with_p(pz, "p:"))
                                        else None
                                    )
                                    if stringp(cz)
                                    else None
                                )
                                if stringp(pz)
                                else None
                            )
                            if al_truthy(xct_fixnum_p(cv))
                            else None
                        )
                        if (xct_rs(cv) is None)
                        else None
                    )
                    if (xct_so(cv) is None)
                    else None
                )
                if (not al_truthy(xct_s(cv)))
                else None
            )
            if (not (cv is None))
            else None
        )
        if al_truthy(xct_zc_rawbuf_ptr_p(c, pv))
        else None
    )

# Fixed byte capacity written by a context `_init` or `_wipe` `rt_ffi_zc_*` wrapper, or 0 (fail closed).
# local
def xcb_zc_ffi_ctx_need(name: str) -> int:
    if (al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_init") or
        al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_wipe")):
        return 256
    elif (al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_init") or
        al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_wipe")):
        return 320
    elif (al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_init") or
        al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_wipe") or
        al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_init") or
        al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_wipe")):
        return 2048
    else:
        return 0

# True when `pv` is an exact, unmodified boxed entry parameter carrying validated fixed-capacity context provenance
# `"ctx:arg<i>:<sz>"` on single `"rawbuf"` region `arg<i>` at `po == 0` with attested capacity `sz >= need`.
# local
def xcb_zc_ffi_ctx_ok_p(c: XaiCfgMap, pv, need: int) -> bool:
    pz = (None if (pv is None) else xct_zct(pv))
    rs = (None if (pv is None) else xct_rs(pv))
    return (
        (
            (
                (
                    (
                        lambda k:
                            (
                                (
                                    (
                                        lambda id:
                                            (
                                                lambda e:
                                                    (
                                                        lambda nd:
                                                            (
                                                                al_bool(al_num_eq(e, al_len(pz))) and
                                                                (
                                                                    al_bool((nd > 0)) and
                                                                    (
                                                                        al_bool((nd <= 10)) and
                                                                        (
                                                                            al_bool((xct_digits_val(pz, al_wrap((k + 1)), e, 0) >= need)) and
                                                                            (al_bool(al_num_eq(al_len(rs), 1)) and al_bool((id in rs)))
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                    )(al_wrap((e - al_wrap((k + 1)))))
                                            )(xct_digits_end(pz, al_wrap((k + 1))))
                                    )(al_sub(pz, 4, k))
                                    if (al_wrap((k + 1)) < al_len(pz))
                                    else None
                                )
                                if (k > 7)
                                else None
                            )
                    )(string_find(pz, ":", 4))
                    if al_truthy(xav_str_starts_with_p(pz, "ctx:arg"))
                    else None
                )
                if stringp(pz)
                else None
            )
            if al_truthy(xct_zc_rawbuf_ptr_p(c, pv))
            else None
        )
        if (need > 0)
        else None
    )

# Exact output destination argument index list for each of the 38 `rt_ffi_zc_*` wrappers (matching `xcb-zc-ffi-disjoint-p`).
# local
def xcb_zc_ffi_out_idxs(name: str) -> list[int]:
    if al_equal(name, "rt_ffi_zc_sha256"):
        return [2]
    elif (al_truthy(xav_str_ends_with_p(name, "_ctx_init")) or
        al_truthy(xav_str_ends_with_p(name, "_ctx_wipe"))):
        return [0]
    elif (al_truthy(xav_str_ends_with_p(name, "_ctx_encrypt_block")) or
        al_truthy(xav_str_ends_with_p(name, "_ctx_hp_mask"))):
        return [3]
    elif (al_equal(name, "rt_ffi_zc_hmac_sha256") or
        al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") or
        al_equal(name, "rt_ffi_zc_aes128_ecb_block") or
        al_equal(name, "rt_ffi_zc_aes256_ecb_block") or
        al_equal(name, "rt_ffi_zc_chacha20_hp_mask") or
        al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") or
        al_equal(name, "rt_ffi_zc_hkdf_sha256_expand")):
        return [4]
    elif al_equal(name, "rt_ffi_zc_chacha20_block"):
        return [5]
    elif al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label"):
        return [6]
    elif al_equal(name, "rt_ffi_zc_chacha20_xor"):
        return [7]
    elif al_truthy(xav_str_ends_with_p(name, "_ctx_seal")):
        return [7, 9]
    elif (al_truthy(xav_str_ends_with_p(name, "_ctx_open")) or
        al_truthy(xav_str_ends_with_p(name, "_ctx_open_noclobb"))):
        return [9]
    elif al_truthy(xav_str_ends_with_p(name, "_seal")):
        return [8, 10]
    elif (al_truthy(xav_str_ends_with_p(name, "_open")) or
        al_truthy(xav_str_ends_with_p(name, "_open_noclobb"))):
        return [10]
    else:
        return None

# True when any declared output destination pointer argument of `rt_ffi_zc_*` helper `name` carries TCB provenance
# (strictly bounded to `name`'s ABI output slots, never scanning unused argument registers).
def xcb_zc_ffi_out_has_tc_p(name: str, args: list[Any]) -> bool:
    n = xav_list_len(args)
    return xav_list_any_p(
        (lambda idx: (xca_tc_p(xct_arg(args, idx)) if (idx < n) else None)),
        xcb_zc_ffi_out_idxs(name)
    )

# Value a runtime helper writes through its first argument (an element set, a strbuf push, an in-place vector
# transform or the in-place `strbuf-to-str` retag), or nil when it writes nothing through it.
def xcb_rt_write_av(name: str, args: list[Any]):
    kind = xct_rt_kind(name)
    if al_equal(kind, "vset"):
        return xct_arg(args, 2)
    elif al_equal(kind, "sbpush"):
        return xct_arg(args, 1)
    elif (al_truthy(xav_str_starts_with_p(name, "rt_fbip_")) and
        (al_equal(kind, "vntt") or
            al_equal(kind, "vpqmul") or
            al_equal(kind, "vecc") or
            al_equal(kind, "sbstr") or
            al_equal(kind, "sbpush-str") or
            al_equal(kind, "sbpush-slice") or
            al_equal(kind, "argon2-fill") or
            al_equal(kind, "sslot-seal-into") or
            al_equal(kind, "sslot-open-into") or
            al_equal(kind, "sslot-ecb-into") or
            al_equal(kind, "sslot-quic-seal") or
            al_equal(kind, "sslot-quic-open"))):
        return xct_sec()
    else:
        return None

# Level B write-effect transfer for `rt_ffi_zc_*`: preserves active stack-slot facts and `tcself` when every output
# span is proven disjoint; otherwise invalidates all stack slots, AArch64 saved LR, and x86-64 `tcself` (`xcb-unk-store`).
def xcb_rt_zc_ffi_unk_write(c: XaiCfgMap, st, name: str, args: list[Any], where: str):
    d = xct_mk(True, 0, 0, None, None, xct_unk_rs(), None)
    has_tc = xcb_zc_ffi_out_has_tc_p(name, args)
    disj = (xcb_zc_ffi_disjoint_p(c, name, args) if (not al_truthy(has_tc)) else None)
    if al_truthy(disj):
        return (xcb_sticky(c, "unkptr", True), xcb_drop_sv(st))
    elif al_truthy(has_tc):
        return xcb_unk_store(xcb_tc_store_check(c, None, 8, d, where), st, d)
    else:
        return xcb_unk_store(c, st, d)

# True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
# entry borrowed-buffer parameter pair (or fixed-capacity context parameter `>= need`), proven disjoint from stack/TCB.
def xcb_zc_ffi_disjoint_p(c: XaiCfgMap, name: str, args: list[Any]) -> bool:
    if al_equal(name, "rt_ffi_zc_sha256"):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 2), xct_arg(args, 3))
    elif (al_truthy(xav_str_ends_with_p(name, "_ctx_init")) or
        al_truthy(xav_str_ends_with_p(name, "_ctx_wipe"))):
        return xcb_zc_ffi_ctx_ok_p(c, xct_arg(args, 0), xcb_zc_ffi_ctx_need(name))
    elif (al_truthy(xav_str_ends_with_p(name, "_ctx_encrypt_block")) or
        al_truthy(xav_str_ends_with_p(name, "_ctx_hp_mask"))):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 3), xct_arg(args, 4))
    elif (al_equal(name, "rt_ffi_zc_hmac_sha256") or
        al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") or
        al_equal(name, "rt_ffi_zc_aes128_ecb_block") or
        al_equal(name, "rt_ffi_zc_aes256_ecb_block") or
        al_equal(name, "rt_ffi_zc_chacha20_hp_mask") or
        al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") or
        al_equal(name, "rt_ffi_zc_hkdf_sha256_expand")):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 4), xct_arg(args, 5))
    elif al_equal(name, "rt_ffi_zc_chacha20_block"):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 5), xct_arg(args, 6))
    elif al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label"):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 6), xct_arg(args, 7))
    elif al_equal(name, "rt_ffi_zc_chacha20_xor"):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 7), xct_arg(args, 8))
    elif al_truthy(xav_str_ends_with_p(name, "_ctx_seal")):
        return (
            xcb_zc_ffi_span_ok_p(c, xct_arg(args, 9), xct_arg(args, 10))
            if al_truthy(xcb_zc_ffi_span_ok_p(c, xct_arg(args, 7), xct_arg(args, 8)))
            else None
        )
    elif (al_truthy(xav_str_ends_with_p(name, "_ctx_open")) or
        al_truthy(xav_str_ends_with_p(name, "_ctx_open_noclobb"))):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 9), xct_arg(args, 10))
    elif al_truthy(xav_str_ends_with_p(name, "_seal")):
        return (
            xcb_zc_ffi_span_ok_p(c, xct_arg(args, 10), xct_arg(args, 11))
            if al_truthy(xcb_zc_ffi_span_ok_p(c, xct_arg(args, 8), xct_arg(args, 9)))
            else None
        )
    elif (al_truthy(xav_str_ends_with_p(name, "_open")) or
        al_truthy(xav_str_ends_with_p(name, "_open_noclobb"))):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 10), xct_arg(args, 11))
    else:
        return None

# True when any entry in `mnames` (MIR-label -> AIR-fn-name map) has value `want`.
def xcb_mnames_has_val_p(m: XctAmap, want: str) -> bool:
    return (xav_list_any_p((lambda k: al_equal(m.get(k), want)), map_keys(m)) if mapp(m) else None)

# Tighten public scalar `v` with proven non-negative exclusive upper bound `u` (never widening existing `uub`).
# local
def xcb_tighten_uub(v, u: int):
    if ((not (v is None)) and (not al_truthy(xct_s(v))) and al_truthy(xct_scalar_p(v))):
        old = xct_uub(v)
        nu = (old if (numberp(old) and (old < u)) else u)
        v1 = map_put(xct_with_nn(v), 12, nu)
        if (nu <= 2147483649):
            return map_put(v1, 4, True)
        else:
            return v1
    else:
        return v

# Level B helper: apply conditional zero-return `diz:<vn>` definite-init and `auz:<vn>` VN-checked bounds onto `st`.
def xcb_apply_diz(st, sp, vn):
    if (vn is None):
        return st
    else:
        diz = (al_at(st, 3)).get(("diz:" + str(vn)))
        st1 = (xcb_set_di(st, xct_di_union(xcb_di(st), diz)) if (mapp(diz) and (al_len(diz) > 0)) else st)
        auz = (al_at(st1, 3)).get(("auz:" + str(vn)))
        if (not pairp(auz)):
            return st1
        else:
            return xav_list_fold(
                (lambda acc, e: (
                    lambda cvn, u:
                        (
                            xcb_vn_map(acc, sp, cvn, (lambda v: xcb_tighten_uub(v, u)))
                            if (stringp(cvn) and numberp(u))
                            else acc
                        )
                )(head(e), tail(e))),
                st1,
                auz
            )

# Byte width of a supported AIR-L vector type `(type (v T N))` or `(type (vec T N))` (8, 16, 32, or 64 bytes),
# or 0 (fail closed) on invalid element type, non-fixnum/out-of-range lane count, or unsupported vector width.
# local
def xct_vtype_bytes(tform) -> int:
    if (pairp(tform) and al_equal(xav_air_id(head(tform)), "type") and pairp(tail(tform))):
        vt = head(tail(tform))
        vk = (xav_air_id(head(vt)) if pairp(vt) else "")
        if (pairp(vt) and
            (al_equal(vk, "v") or al_equal(vk, "vec")) and
            al_num_eq(xav_list_len(vt), 3) and
            al_truthy(fixnump(nth(2, vt))) and
            (nth(2, vt) > 0) and
            (nth(2, vt) <= 64)):
            el = xav_air_id(nth(1, vt))
            eb = (1 if (al_equal(el, "i8") or al_equal(el, "u8")) else (2 if (al_equal(el, "i16") or al_equal(el, "u16")) else (4 if (al_equal(el, "i32") or al_equal(el, "u32") or al_equal(el, "f32")) else (8 if (al_equal(el, "i64") or
                al_equal(el, "u64") or
                al_equal(el, "f64") or
                al_equal(el, "val") or
                al_equal(el, "ptr")) else 0))))
            w = (al_wrap((eb * nth(2, vt))) if (eb > 0) else 0)
            if (al_num_eq(w, 8) or al_num_eq(w, 16) or al_num_eq(w, 32) or al_num_eq(w, 64)):
                return w
            else:
                return 0
        else:
            return 0
    else:
        return 0

# Level A transfer for `v.load ((type V) base off)`: checks base, offset, and `l.alloca` span bounds, reading vector width.
def xct_eval_vload(c: XaiCfgMap, dsts: list[Any], args: list[Any]) -> XaiCfgMap:
    if (xav_list_len(args) < 3):
        return xct_viol(c, (xct_where(c) + ": malformed v.load arity (fail closed)"))
    else:
        base = xct_opnd(c, nth(1, args))
        off = xct_opnd(c, nth(2, args))
        w = xct_vtype_bytes(nth(0, args))
        if (not al_truthy(xct_all_p([base, off]))):
            return c
        elif (w <= 0):
            return xct_viol(c, (xct_where(c) + ": unrecognized vector type in v.load (fail closed)"))
        else:
            c1 = xct_addr_check(c, "v.load", base, xct_const(0), off)
            ids0 = xct_base_ids(base)
            disp = xct_disp_of(nth(2, args))
            dyn_d = al_bool((disp is None))
            raw = xct_objrel(base, disp, None, None)
            orel = xct_orel_w(raw, w)
            oerr, alw = xct_alloca_access_check(c1, ids0, base, dyn_d, (off if al_truthy(dyn_d) else None), 1, (0 if al_truthy(dyn_d) else disp), raw, w)
            c1b = (c1 if (oerr is None) else xct_viol(c1, (xct_where(c1) + ": " + oerr)))
            rids = (cons("unk", xcb_alloca_all_ids(c1b, ids0)) if al_truthy(alw) else ids0)
            s, _fx = xct_rg_read_loop(c1b, rids, (None if al_truthy(alw) else orel), None, True)
            return xct_def_dsts(c1b, dsts, xct_mk(s, 0, 0, None, None, None, None))

# Level A transfer for `v.store ((type V) base off val)`: checks base, offset, and `l.alloca` span bounds, joining val taint.
def xct_eval_vstore(c: XaiCfgMap, args: list[Any]) -> XaiCfgMap:
    if (xav_list_len(args) < 4):
        return xct_viol(c, (xct_where(c) + ": malformed v.store arity (fail closed)"))
    else:
        base = xct_opnd(c, nth(1, args))
        off = xct_opnd(c, nth(2, args))
        val = xct_opnd(c, nth(3, args))
        w = xct_vtype_bytes(nth(0, args))
        if (not al_truthy(xct_all_p([base, off, val]))):
            return c
        elif (w <= 0):
            return xct_viol(c, (xct_where(c) + ": unrecognized vector type in v.store (fail closed)"))
        else:
            c1 = xct_addr_check(c, "v.store", base, xct_const(0), off)
            ids0 = xct_base_ids(base)
            disp = xct_disp_of(nth(2, args))
            dyn_d = al_bool((disp is None))
            raw = xct_objrel(base, disp, None, None)
            orel = xct_orel_w(raw, w)
            oerr, alw = xct_alloca_access_check(c1, ids0, base, dyn_d, (off if al_truthy(dyn_d) else None), 1, (0 if al_truthy(dyn_d) else disp), raw, w)
            c1b = (c1 if (oerr is None) else xct_viol(c1, (xct_where(c1) + ": " + oerr)))
            wids = (cons("unk", xcb_alloca_all_ids(c1b, ids0)) if al_truthy(alw) else ids0)
            return xct_rg_write_loop(c1b, wids, (None if al_truthy(alw) else orel), xct_store_taint(c1b, val), None)

# Exact public-only summary for OS capability probes (`getenv`, `getauxval`) in `--ct-rt` mode only:
# rejects any secret, stack, or unattributed pointer passed to `getenv`, and fails closed on every other symbol.
def xct_rt_ext_probe_apply(c: XaiCfgMap, name: str, args: list[Any], where: str):
    if (not al_truthy(c.get("rt-mode"))):
        return (xct_viol(c, (where + ": external C call " + name + " forbidden outside --ct-rt (fail closed)")), xct_top(), None)
    elif al_equal(name, "getenv"):
        a0 = xct_arg(args, 0)
        c1 = xct_need_pub(c, a0, "name pointer passed to getenv", where)
        c2 = (xct_viol(c1, (where + ": stack pointer passed to getenv (fail closed)")) if (not (xct_so(a0) is None)) else (xct_viol(c1, (where + ": unattributed pointer passed to getenv (fail closed)")) if (not al_truthy(xct_zc_attr_ptr_p(a0))) else (xct_viol(c1, (where + ": secret string content passed to getenv (fail closed)")) if al_truthy(xct_reach_secret_p(c1, a0)) else c1)))
        return (c2, xct_ptr_av("const", "obj"), True)
    elif al_equal(name, "getauxval"):
        a0 = xct_arg(args, 0)
        c1 = xct_need_pub(c, a0, "type passed to getauxval", where)
        c2 = (
            xct_viol(c1, (where + ": secret input passed to getauxval (fail closed)"))
            if al_truthy(xct_reach_secret_p(c1, a0))
            else c1
        )
        return (c2, xct_pub(), True)
    else:
        return (xct_viol(c, (where + ": unaudited external C call " + name + " (fail closed)")), xct_top(), None)

# Level A transfer for `call.ext.raw ((sym NAME) (i nfixed) args...)` in `--ct-rt` mode.
def xct_eval_ext_raw(c: XaiCfgMap, dsts: list[Any], args: list[Any]) -> XaiCfgMap:
    name = xct_sym_name(head(args))
    avs = xct_opnds(c, tail(tail(args)))
    where = xct_where(c)
    if (not al_truthy(xct_all_p(avs))):
        return c
    elif (name is None):
        return xct_viol(c, (where + ": indirect call.ext.raw (fail closed)"))
    else:
        c2, r, _h = xct_rt_ext_probe_apply(c, name, avs, where)
        return xct_def_dsts(c2, dsts, r)

# True when `v` is a non-stack pointer whose every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
# local
def xct_zc_attr_ptr_p(v) -> bool:
    rs = (None if (v is None) else xct_rs(v))
    return (
        (
            (
                xav_list_all_p(
                    (lambda id: (al_bool((not al_equal(id, "unk"))) and al_bool((not al_equal(id, "tcb"))))),
                    map_keys(rs)
                )
                if (not (rs is None))
                else None
            )
            if (xct_so(v) is None)
            else None
        )
        if (not (v is None))
        else None
    )

# True when `v` is an attributed non-stack pointer whose tracked offset `po` survived address computation with finite
# non-negative bounds (`0 <= lb(po) <= ub(po)`), rejecting bitwise-mangled, negative, or unbounded pointers.
# local
def xct_zc_proven_ptr_p(v) -> bool:
    po = (None if (v is None) else xct_po(v))
    lo = xct_po_lb(po)
    hi = xct_po_ub(po)
    return (
        (numberp(lo) and (al_bool((lo >= 0)) and numberp(hi)))
        if al_truthy(xct_zc_attr_ptr_p(v))
        else None
    )

# Proven non-negative inclusive byte/count upper bound of scalar `v` in `[0, lim]`, or nil when unproved.
# local
def xct_zc_len_ub(v, lim: int):
    if (v is None):
        return None
    elif (al_truthy(xct_known_p(v)) and (xct_ko(v) >= 0) and (xct_ko(v) <= lim)):
        return xct_ko(v)
    elif (al_truthy(xct_nn(v)) and
        al_truthy(xct_scalar_p(v)) and
        numberp(xct_max_of(v)) and
        (xct_max_of(v) >= 0) and
        (xct_max_of(v) <= lim)):
        return xct_max_of(v)
    else:
        return None

# True when `pv` has surviving provenance (`xct-zc-proven-ptr-p`) and `nbytes` is a proven non-negative upper bound
# whose span end `ub(po) + nbytes` does not overflow 61-bit offsets.
# local
def xct_zc_span_bound_p(pv, nbytes) -> bool:
    return (
        (
            (al_bool((nbytes >= 0)) and al_bool((not (xcb_fx_add(xct_po_ub(xct_po(pv)), nbytes) is None))))
            if al_truthy(fixnump(nbytes))
            else None
        )
        if al_truthy(xct_zc_proven_ptr_p(pv))
        else None
    )

# Read exact aligned 8-byte `ctx` slot `off` from `ids`, verifying it exists in `fld` and is public: `(values c av ok)`.
# local
def xct_zc_ctx_word(c: XaiCfgMap, ids: XaiStrList, off: int, name: str, where: str):
    fv = xct_fld_load(c, ids, off, 8)
    if (fv is None):
        return (xct_viol(
            c,
            (where + ": unverified or missing ctx[" + str(off) + "] word passed to " + name + " (fail closed)")
        ), xct_top(), None)
    elif al_truthy(xct_s(fv)):
        return (xct_viol(
            c,
            (where + ": secret ctx[" + str(off) + "] metadata word passed to " + name + " (fail closed)")
        ), fv, None)
    else:
        return (c, fv, True)

# Verify all `offs` in `ctx` are present and public, returning `(values c words-map ok)`.
# local
def xct_zc_ctx_check(c: XaiCfgMap, ids: XaiStrList, offs: list[Any], name: str, where: str, wm: XctAmap, ok: bool):
    if (offs is None):
        return (c, wm, ok)
    else:
        c1, v, wok = xct_zc_ctx_word(c, ids, head(offs), name, where)
        return xct_zc_ctx_check(c1, ids, tail(offs), name, where, map_put(wm, head(offs), v), (wok if al_truthy(ok) else None))

# True when `fn` is one of the audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
# single `--ct-leaf`-audited MAC verdict branch.
# local
def xct_zc_hw_open_owner_p(fn: str) -> bool:
    return (
        al_equal(fn, "rt_zc_aes_gcm_open_k") or
        (
            al_equal(fn, "rt_zc_aes128_gcm_open_ctx") or
            (
                al_equal(fn, "rt_zc_aes256_gcm_open_ctx") or
                (
                    al_equal(fn, "rt_zc_aes_gcm_open_noclobb_k") or
                    (
                        al_equal(fn, "rt_zc_aes128_gcm_open_noclobb_ctx") or
                        (
                            al_equal(fn, "rt_zc_aes256_gcm_open_noclobb_ctx") or
                            (
                                al_equal(fn, "rt_zc_aes_gcm_ctx_open_k") or
                                (
                                    al_equal(fn, "rt_zc_aes128_gcm_ctx_open_ctx") or
                                    (
                                        al_equal(fn, "rt_zc_aes256_gcm_ctx_open_ctx") or
                                        (
                                            al_equal(fn, "rt_zc_aes_gcm_ctx_open_noclobb_k") or
                                            (
                                                al_equal(fn, "rt_zc_aes128_gcm_ctx_open_noclobb_ctx") or
                                                (
                                                    al_equal(fn, "rt_zc_aes256_gcm_ctx_open_noclobb_ctx") or
                                                    (
                                                        al_equal(fn, "rt_zc_cc_aead_hw") or
                                                        (
                                                            al_equal(fn, "rt_zc_chacha20_poly1305_open_ctx") or
                                                            al_equal(fn, "rt_zc_chacha20_poly1305_open_noclobb_ctx")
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

# Fail-closed `l.alloca` size check for a buffer pointer `pv` accessed for up to `nbytes` bytes: returns error suffix or nil.
def xct_zc_buf_alloca_err(c: XaiCfgMap, pv, nbytes, role: str, name: str) -> str | None:
    alsz = c.get("alsz")
    if ((alsz is None) or (xct_rs(pv) is None)):
        return None
    else:
        po = xct_po(pv)
        lo = xct_po_lb(po)
        hi = xct_po_ub(po)
        return xav_list_fold(
            (lambda acc, id: (
                acc
                if (not (acc is None))
                else (
                    lambda sz:
                        (None if (not numberp(sz)) else (
                            lambda hi_end:
                                (
                                    (role + " buffer into l.alloca region " + id + " (size " + str(sz) + ") not proven in-bounds in " + name + " (fail closed)")
                                    if ((not numberp(lo)) or (lo < 0) or (hi_end is None) or (hi_end > sz))
                                    else None
                                )
                        )((
                                xcb_fx_add(hi, nbytes)
                                if (numberp(hi) and al_truthy(fixnump(nbytes)) and (nbytes >= 0))
                                else None
                            )))
                )(alsz.get(id))
            )),
            None,
            map_keys(xct_rs(pv))
        )

# Enumerate all possible values in `0..7` of public value `cmv`, or nil if not proven strictly within `{0, 2, 3, 6}`.
# local
def xct_zc_ecb_modes(cmv):
    if (al_truthy(xct_s(cmv)) or
        (not al_truthy(xct_hz(cmv))) or
        (not al_num_eq((xct_kz(cmv) & 65528), 65528))):
        return None
    else:
        kz = xct_kz(cmv)
        ko = xct_ko(cmv)
        poss = xav_list_fold(
            (lambda acc, m: (cons(m, acc) if (al_num_eq((m & kz), 0) and al_num_eq((m & ko), ko)) else acc)),
            None,
            [7, 6, 5, 4, 3, 2, 1, 0]
        )
        if ((not (poss is None)) and
            al_truthy(xav_list_all_p(
                (lambda m: (
                    al_bool(al_num_eq(m, 0)) or
                    (al_bool(al_num_eq(m, 2)) or (al_bool(al_num_eq(m, 3)) or al_bool(al_num_eq(m, 6))))
                )),
                poss
            ))):
            return poss
        else:
            return None

# True when every target region of `pv` has a proven byte bound >= `need` (`l.alloca` with `ub(po)+need <= sz`,
# or exact unmodified fixed-capacity context parameter `ctx:arg<i>:<sz>` with `sz >= need`).
# local
def xct_zc_src_span_proven_p(c: XaiCfgMap, pv, need: int) -> bool:
    return (
        al_or(
            xcb_zc_ffi_ctx_ok_p(c, pv, need),
            lambda: (
                lambda alsz, hi:
                    (
                        (
                            (
                                lambda hend:
                                    (
                                        xav_list_all_p(
                                            (lambda id: (lambda sz: (numberp(sz) and al_bool((hend <= sz))))(alsz.get(id))),
                                            map_keys(xct_rs(pv))
                                        )
                                        if (not (hend is None))
                                        else None
                                    )
                            )(xcb_fx_add(hi, need))
                            if numberp(hi)
                            else None
                        )
                        if (not (alsz is None))
                        else None
                    )
            )(c.get("alsz"), xct_po_ub(xct_po(pv)))
        )
        if al_truthy(xct_zc_span_bound_p(pv, need))
        else None
    )

# Append all `al:...` region ids in `c["alsz"]` except `excl` onto `ids` (keeps pre-call `ctx` `fld` live so
# fixpoint round 2 preserves the root-cause `l.alloca` violation while widening every other stack buffer).
# local
def xct_zc_widen_other_allocas(c: XaiCfgMap, ids: XaiStrList, excl: XaiStrList) -> XaiStrList:
    alsz = c.get("alsz")
    if (alsz is None):
        return ids
    else:
        return xav_list_fold(
            (lambda acc, id: (acc if (not (member(id, excl) is None)) else cons(id, acc))),
            ids,
            map_keys(alsz)
        )

# Exact CT summary for the `--ct-leaf`-audited AES-128/256-ECB HW leaves (`rt_aead_aes{128,256}_ecb_hw`) in `--ct-rt`.
# Supports exact or public-joined subsets of `cmode` in `{0 (uncached 16B), 2 (HIT 16B), 3 (init-only), 6 (HIT 5B HP)}`.
def xct_rt_zc_ecb_hw(c: XaiCfgMap, name: str, args: list[Any], where: str):
    ctx = xct_arg(args, 0)
    c1 = xct_need_pub(c, ctx, ("ctx pointer passed to " + name), where)
    ctx_ok = (xct_zc_attr_ptr_p(ctx) if al_equal(xct_po(ctx), 0) else None)
    ctx_ae = (xct_zc_buf_alloca_err(c1, ctx, 40, "ctx", name) if al_truthy(ctx_ok) else None)
    c2 = (xct_viol(c1, (where + ": unattributed or misaligned ctx passed to " + name + " (fail closed)")) if (not al_truthy(ctx_ok)) else (xct_viol(c1, (where + ": " + ctx_ae)) if (not (ctx_ae is None)) else c1))
    if ((not al_truthy(ctx_ok)) or (not (ctx_ae is None))):
        return (c2, xct_sec())
    else:
        c3, wm, ok = xct_zc_ctx_check(c2, xct_base_ids(ctx), [0, 8, 16, 24, 32], name, where, {}, True)
        if (not al_truthy(ok)):
            return (c3, xct_sec())
        else:
            kp = wm.get(0)
            ip = wm.get(8)
            op = wm.get(16)
            cep = wm.get(24)
            cmv = wm.get(32)
            ms = xct_zc_ecb_modes(cmv)
            klen = (32 if al_equal(name, "rt_aead_aes256_ecb_hw") else 16)
            csz = (304 if al_equal(name, "rt_aead_aes256_ecb_hw") else 240)
            if (ms is None):
                return (xct_viol(
                    c3,
                    (where + ": unsupported or non-constant cache_mode passed to " + name + " (fail closed)")
                ), xct_sec())
            else:
                has0 = al_bool((not (member(0, ms) is None)))
                has2 = al_bool((not (member(2, ms) is None)))
                has3 = al_bool((not (member(3, ms) is None)))
                has6 = al_bool((not (member(6, ms) is None)))
                has_enc = (has0 if al_truthy(has0) else (has2 if al_truthy(has2) else has6))
                has_c = (has2 if al_truthy(has2) else (has3 if al_truthy(has3) else has6))
                has_k = (has0 if al_truthy(has0) else has3)
                out_n = (16 if (al_truthy(has0) or al_truthy(has2)) else 5)
                o_ok = (True if (not al_truthy(has_enc)) else xct_zc_span_bound_p(op, out_n))
                i_ok = (True if (not al_truthy(has_enc)) else xct_zc_span_bound_p(ip, 16))
                c_ok = (True if (not al_truthy(has_c)) else xct_zc_span_bound_p(cep, csz))
                k_ok = (True if (not al_truthy(has_k)) else xct_zc_span_bound_p(kp, klen))
                o_ae = (xct_zc_buf_alloca_err(c3, op, out_n, "out", name) if al_truthy(has_enc) else None)
                i_ae = (xct_zc_buf_alloca_err(c3, ip, 16, "in", name) if al_truthy(has_enc) else None)
                c_ae = (xct_zc_buf_alloca_err(c3, cep, csz, "cache", name) if al_truthy(has_c) else None)
                k_ae = (xct_zc_buf_alloca_err(c3, kp, klen, "key", name) if al_truthy(has_k) else None)
                c4a = (
                    c3
                    if al_truthy(o_ok)
                    else xct_viol(c3, (where + ": unattributed out pointer in ctx passed to " + name + " (fail closed)"))
                )
                c4b = (
                    c4a
                    if al_truthy(c_ok)
                    else xct_viol(c4a, (where + ": unattributed cache_ptr in ctx passed to " + name + " (fail closed)"))
                )
                c4c = (
                    c4b
                    if al_truthy(k_ok)
                    else xct_viol(c4b, (where + ": unattributed key pointer in ctx passed to " + name + " (fail closed)"))
                )
                c4d = (
                    c4c
                    if al_truthy(i_ok)
                    else xct_viol(c4c, (where + ": unattributed in pointer in ctx passed to " + name + " (fail closed)"))
                )
                c4e = (c4d if (o_ae is None) else xct_viol(c4d, (where + ": " + o_ae)))
                c4f = (c4e if (i_ae is None) else xct_viol(c4e, (where + ": " + i_ae)))
                c4g = (c4f if (c_ae is None) else xct_viol(c4f, (where + ": " + c_ae)))
                c4 = (c4g if (k_ae is None) else xct_viol(c4g, (where + ": " + k_ae)))
                k_span = (
                    (xct_zc_src_span_proven_p(c4, kp, klen) if (k_ae is None) else None)
                    if al_truthy(k_ok)
                    else None
                )
                k_ids = (
                    xct_base_ids(kp)
                    if (al_truthy(k_ok) and (k_ae is None))
                    else cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(kp)))
                )
                ctx_ids = xct_base_ids(ctx)
                c_wids = (cons("unk", xct_zc_widen_other_allocas(c4, xct_base_ids(cep), ctx_ids)) if (not al_truthy(c_ok)) else (xct_zc_widen_other_allocas(c4, xct_base_ids(cep), ctx_ids) if (not (c_ae is None)) else xct_base_ids(cep)))
                ks0, _kfx = (xct_rg_read_loop(c4, k_ids, None, None, True) if al_truthy(has3) else (None, None))
                c5 = (
                    xct_rg_write_loop(c4, c_wids, None, (True if (not al_truthy(k_span)) else ks0), None)
                    if al_truthy(has3)
                    else c4
                )
                if (not al_truthy(has_enc)):
                    return (c5, xct_const(0))
                else:
                    src_ok = (
                        (
                            (
                                (True if (not al_truthy(has0)) else (al_bool((k_ae is None)) if al_truthy(k_ok) else None))
                                if al_truthy((
                                    True
                                    if (not (al_truthy(has2) or al_truthy(has6)))
                                    else (al_bool((c_ae is None)) if al_truthy(c_ok) else None)
                                ))
                                else None
                            )
                            if (i_ae is None)
                            else None
                        )
                        if al_truthy(i_ok)
                        else None
                    )
                    src_span = (
                        (
                            (
                                (True if (not al_truthy(has0)) else xct_zc_src_span_proven_p(c5, kp, klen))
                                if al_truthy((True if (not (al_truthy(has2) or al_truthy(has6))) else xct_zc_src_span_proven_p(c5, cep, csz)))
                                else None
                            )
                            if al_truthy(xct_zc_src_span_proven_p(c5, ip, 16))
                            else None
                        )
                        if al_truthy(src_ok)
                        else None
                    )
                    in_ids0 = append(
                        xct_base_ids(ip),
                        append(
                            (xct_base_ids(cep) if (al_truthy(has2) or al_truthy(has6)) else None),
                            (xct_base_ids(kp) if al_truthy(has0) else None)
                        )
                    )
                    in_ids = (in_ids0 if al_truthy(src_ok) else cons("unk", xcb_alloca_all_ids(c5, in_ids0)))
                    o_wids = (cons("unk", xct_zc_widen_other_allocas(c5, xct_base_ids(op), ctx_ids)) if (not al_truthy(o_ok)) else (xct_zc_widen_other_allocas(c5, xct_base_ids(op), ctx_ids) if (not (o_ae is None)) else xct_base_ids(op)))
                    cs0, _cfx = xct_rg_read_loop(c5, in_ids, None, None, True)
                    return (xct_rg_write_loop(c5, o_wids, None, (True if (not al_truthy(src_span)) else cs0), None), xct_const(0))

# Exact CT summary for the `--ct-leaf`-audited GCM HW leaves (`rt_aead_aes{128,256}_gcm{,_fast}_hw`) and
# ChaCha20-Poly1305 HW leaves (`rt_aead_chacha20_avx{2,512}`) in `--ct-rt` mode only.
# Supports `cmode = 0` (uncached), `2` (pre-expanded HIT, required + `nlen=12` for `*_fast_hw`), and `3` (init-only).
def xct_rt_zc_aead_hw(c: XaiCfgMap, gcm_p: bool, name: str, args: list[Any], where: str):
    ctx = xct_arg(args, 0)
    c1 = xct_need_pub(c, ctx, ("ctx pointer passed to " + name), where)
    ctx_ok = (xct_zc_attr_ptr_p(ctx) if al_equal(xct_po(ctx), 0) else None)
    ctx_sz = (112 if al_truthy(gcm_p) else 88)
    ctx_ae = (xct_zc_buf_alloca_err(c1, ctx, ctx_sz, "ctx", name) if al_truthy(ctx_ok) else None)
    c2 = (xct_viol(c1, (where + ": unattributed or misaligned ctx passed to " + name + " (fail closed)")) if (not al_truthy(ctx_ok)) else (xct_viol(c1, (where + ": " + ctx_ae)) if (not (ctx_ae is None)) else c1))
    offs = (
        [0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80, 88, 96, 104]
        if al_truthy(gcm_p)
        else [0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80]
    )
    if ((not al_truthy(ctx_ok)) or (not (ctx_ae is None))):
        return (c2, xct_sec())
    else:
        c3, wm, ok = xct_zc_ctx_check(c2, xct_base_ids(ctx), offs, name, where, {}, True)
        if (not al_truthy(ok)):
            return (c3, xct_sec())
        else:
            kp = wm.get(0)
            np = wm.get(8)
            ap = wm.get(16)
            alen = wm.get(24)
            inp = wm.get(32)
            ilen = wm.get(40)
            outp = wm.get(48)
            tagp = wm.get(56)
            isdec = wm.get(64)
            cep = (wm.get(88) if al_truthy(gcm_p) else None)
            cmv = (wm.get(96) if al_truthy(gcm_p) else None)
            cm = (xct_ko(cmv) if (al_truthy(gcm_p) and al_truthy(xct_known_p(cmv))) else 0)
            fast_leaf = (al_equal(name, "rt_aead_aes128_gcm_fast_hw") or al_equal(name, "rt_aead_aes256_gcm_fast_hw"))
            klen = (
                16
                if (al_equal(name, "rt_aead_aes128_gcm_hw") or al_equal(name, "rt_aead_aes128_gcm_fast_hw"))
                else 32
            )
            dec_known = (
                (
                    True
                    if al_num_eq(xct_ko(isdec), 0)
                    else (
                        True
                        if al_num_eq(xct_ko(isdec), 1)
                        else (al_bool(al_num_eq(xct_ko(isdec), 2)) if al_truthy(gcm_p) else None)
                    )
                )
                if al_truthy(xct_known_p(isdec))
                else None
            )
            aux_ok = (
                (
                    (
                        (
                            ((
                                (
                                    (al_bool(al_num_eq(xct_ko(wm.get(80)), 12)) if al_truthy(xct_known_p(wm.get(80))) else None)
                                    if al_truthy(xct_zc_attr_ptr_p(cep))
                                    else None
                                )
                                if al_num_eq(cm, 2)
                                else None
                            ) if al_truthy(fast_leaf) else ((al_bool(al_num_eq(xct_ko(cep), 0)) if al_truthy(xct_known_p(cep)) else None) if al_num_eq(cm, 0) else (xct_zc_attr_ptr_p(cep) if (al_num_eq(cm, 2) or al_num_eq(cm, 3)) else None)))
                            if al_truthy(xct_known_p(cmv))
                            else None
                        )
                        if al_num_eq(xct_ko(wm.get(104)), 0)
                        else None
                    )
                    if al_truthy(xct_known_p(wm.get(104)))
                    else None
                )
                if al_truthy(gcm_p)
                else (al_bool(al_num_eq(xct_ko(wm.get(72)), 0)) if al_truthy(xct_known_p(wm.get(72))) else None)
            )
            if (al_truthy(gcm_p) and al_truthy(aux_ok) and al_num_eq(cm, 3)):
                c_ok = xct_zc_span_bound_p(cep, 1600)
                k_ok = xct_zc_span_bound_p(kp, klen)
                c_ae = xct_zc_buf_alloca_err(c3, cep, 1600, "cache", name)
                k_ae = xct_zc_buf_alloca_err(c3, kp, klen, "key", name)
                c4a = (
                    c3
                    if al_truthy(c_ok)
                    else xct_viol(c3, (where + ": unattributed cache pointer in ctx passed to " + name + " (fail closed)"))
                )
                c4b = (
                    c4a
                    if al_truthy(k_ok)
                    else xct_viol(c4a, (where + ": unattributed key pointer in ctx passed to " + name + " (fail closed)"))
                )
                ck_ae = (c_ae if al_truthy(c_ae) else k_ae)
                c4 = (c4b if (ck_ae is None) else xct_viol(c4b, (where + ": " + ck_ae)))
                k_ids = (
                    xct_base_ids(kp)
                    if (al_truthy(k_ok) and (k_ae is None))
                    else cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(kp)))
                )
                c_ids = (cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(cep))) if (not al_truthy(c_ok)) else (xcb_alloca_all_ids(c4, xct_base_ids(cep)) if (not (c_ae is None)) else xct_base_ids(cep)))
                cs, _cfx = xct_rg_read_loop(c4, k_ids, None, None, True)
                return (xct_rg_write_loop(c4, c_ids, None, cs, None), xct_const(1))
            else:
                c4a = (
                    c3
                    if al_truthy(dec_known)
                    else xct_viol(
                        c3,
                        (where + ": non-constant or out-of-range isdec in ctx passed to " + name + " (fail closed)")
                    )
                )
                c4 = (
                    c4a
                    if al_truthy(aux_ok)
                    else xct_viol(
                        c4a,
                        (where + ": non-zero auxiliary ctx slot outside exact ZC fast path in " + name + " (fail closed)")
                    )
                )
                use_cache = (al_bool(al_num_eq(cm, 2)) if al_truthy(gcm_p) else None)
                nlen = (xct_zc_len_ub(wm.get(80), 1073741824) if al_truthy(gcm_p) else 12)
                an = xct_zc_len_ub(alen, 1073741824)
                in_n = xct_zc_len_ub(ilen, 1073741824)
                zero_a = (al_bool(al_num_eq(xct_ko(alen), 0)) if al_truthy(xct_known_p(alen)) else None)
                zero_in = (al_bool(al_num_eq(xct_ko(ilen), 0)) if al_truthy(xct_known_p(ilen)) else None)
                dst_ok = (xct_zc_span_bound_p(tagp, 16) if al_truthy(xct_zc_span_bound_p(outp, in_n)) else None)
                src_ok = (
                    (
                        (
                            (zero_in if al_truthy(zero_in) else xct_zc_span_bound_p(inp, in_n))
                            if al_truthy((zero_a if al_truthy(zero_a) else xct_zc_span_bound_p(ap, an)))
                            else None
                        )
                        if al_truthy(xct_zc_span_bound_p(np, nlen))
                        else None
                    )
                    if al_truthy((xct_zc_span_bound_p(cep, 1600) if al_truthy(use_cache) else xct_zc_span_bound_p(kp, klen)))
                    else None
                )
                dst_ae = al_or(
                    xct_zc_buf_alloca_err(c4, outp, in_n, "out", name),
                    lambda: xct_zc_buf_alloca_err(c4, tagp, 16, "tag", name)
                )
                src_ae = al_or(
                    (
                        xct_zc_buf_alloca_err(c4, cep, 1600, "cache", name)
                        if al_truthy(use_cache)
                        else xct_zc_buf_alloca_err(c4, kp, klen, "key", name)
                    ),
                    lambda: al_or(
                        xct_zc_buf_alloca_err(c4, np, nlen, "nonce", name),
                        lambda: al_or(
                            (None if al_truthy(zero_a) else xct_zc_buf_alloca_err(c4, ap, an, "aad", name)),
                            lambda: (None if al_truthy(zero_in) else xct_zc_buf_alloca_err(c4, inp, in_n, "in", name))
                        )
                    )
                )
                buf_ae = (dst_ae if al_truthy(dst_ae) else src_ae)
                c5a = (
                    c4
                    if al_truthy(dst_ok)
                    else xct_viol(c4, (where + ": unattributed out/tag pointer in ctx passed to " + name + " (fail closed)"))
                )
                c5b = (
                    c5a
                    if al_truthy(src_ok)
                    else xct_viol(c5a, (where + ": unattributed source pointer in ctx passed to " + name + " (fail closed)"))
                )
                c5 = (c5b if (buf_ae is None) else xct_viol(c5b, (where + ": " + buf_ae)))
                k_ids = (xct_base_ids(cep) if al_truthy(use_cache) else xct_base_ids(kp))
                in_ids0 = append(
                    k_ids,
                    append(
                        xct_base_ids(np),
                        append(
                            (None if al_truthy(zero_a) else xct_base_ids(ap)),
                            append((None if al_truthy(zero_in) else xct_base_ids(inp)), xct_base_ids(tagp))
                        )
                    )
                )
                in_ids = (
                    in_ids0
                    if (al_truthy(src_ok) and (src_ae is None))
                    else cons("unk", xcb_alloca_all_ids(c5, in_ids0))
                )
                out_ids = (cons("unk", xcb_alloca_all_ids(c5, xct_base_ids(outp))) if (not al_truthy(dst_ok)) else (xcb_alloca_all_ids(c5, xct_base_ids(outp)) if (not (dst_ae is None)) else xct_base_ids(outp)))
                tag_ids = (cons("unk", xcb_alloca_all_ids(c5, xct_base_ids(tagp))) if (not al_truthy(dst_ok)) else (xcb_alloca_all_ids(c5, xct_base_ids(tagp)) if (not (dst_ae is None)) else xct_base_ids(tagp)))
                cs, _cfx = xct_rg_read_loop(c5, in_ids, None, None, True)
                c6 = xct_rg_write_loop(c5, out_ids, None, cs, None)
                open_only = (
                    (al_bool(al_num_eq(xct_ko(isdec), 1)) or al_bool(al_num_eq(xct_ko(isdec), 2)))
                    if al_truthy(dec_known)
                    else None
                )
                c7 = (c6 if al_truthy(open_only) else xct_rg_write_loop(c6, tag_ids, None, cs, None))
                fn = c.get("fn")
                pub_open = (
                    al_or(
                        xct_declass_p(c, fn),
                        lambda: (xct_zc_hw_open_owner_p(fn) if al_truthy(c.get("rt-mode")) else None)
                    )
                    if al_truthy(open_only)
                    else None
                )
                ret = (xct_const(1) if (al_truthy(dec_known) and al_num_eq(xct_ko(isdec), 0)) else (xct_mk(None, 65534, 0, True, True, None, None) if al_truthy(pub_open) else xct_mk(True, 65534, 0, True, True, None, None)))
                return (c7, ret)

# Exact CT summary for `--ct-leaf`-audited void leaf `rt_sha256_blocks_shani(st, blk, nblks)` (`--ct-rt` only):
# requires all 3 args public, `st` attributed and `alloca`-bounded; joins `st` + `blk` taints into `st`.
# Returns `(xct-sec)` because the void leaf leaves `rax`/`x0` unmodified (preventing laundering and branch pruning).
def xct_rt_zc_shani(c: XaiCfgMap, name: str, args: list[Any], where: str):
    st = xct_arg(args, 0)
    blk = xct_arg(args, 1)
    nblks = xct_arg(args, 2)
    c1 = xct_need_pub(
        xct_need_pub(
            xct_need_pub(c, st, ("state pointer passed to " + name), where),
            blk,
            ("block pointer passed to " + name),
            where
        ),
        nblks,
        ("block count passed to " + name),
        where
    )
    st_ok = xct_zc_span_bound_p(st, 32)
    zero_b = (al_bool(al_num_eq(xct_ko(nblks), 0)) if al_truthy(xct_known_p(nblks)) else None)
    nb_ub = xct_zc_len_ub(nblks, 16777216)
    blk_n = (None if (nb_ub is None) else al_wrap((nb_ub * 64)))
    blk_ok = (zero_b if al_truthy(zero_b) else xct_zc_span_bound_p(blk, blk_n))
    st_ae = (xct_zc_buf_alloca_err(c1, st, 32, "state", name) if al_truthy(st_ok) else None)
    blk_ae = (None if al_truthy(zero_b) else xct_zc_buf_alloca_err(c1, blk, blk_n, "block", name))
    c2a = (
        c1
        if al_truthy(st_ok)
        else xct_viol(c1, (where + ": unattributed state pointer passed to " + name + " (fail closed)"))
    )
    c2b = (
        c2a
        if al_truthy(blk_ok)
        else xct_viol(c2a, (where + ": unattributed block pointer passed to " + name + " (fail closed)"))
    )
    c2 = (xct_viol(c2b, (where + ": " + st_ae)) if (not (st_ae is None)) else (xct_viol(c2b, (where + ": " + blk_ae)) if (not (blk_ae is None)) else c2b))
    rids0 = (xct_base_ids(st) if al_truthy(zero_b) else append(xct_base_ids(st), xct_base_ids(blk)))
    rids = (
        rids0
        if (al_truthy(st_ok) and al_truthy(blk_ok) and (st_ae is None) and (blk_ae is None))
        else cons("unk", xcb_alloca_all_ids(c2, rids0))
    )
    wids = (
        xct_base_ids(st)
        if (al_truthy(st_ok) and (st_ae is None))
        else cons("unk", xcb_alloca_all_ids(c2, xct_base_ids(st)))
    )
    cs, _cfx = xct_rg_read_loop(c2, rids, None, None, True)
    return (xct_rg_write_loop(c2, wids, None, cs, None), xct_sec())

# True when every region targeted by `rawbuf` pointer `v` has proven public header metadata (`ms == nil`).
# local
def xct_zc_rawbuf_hdr_pub_p(c: XaiCfgMap, v) -> bool:
    return (
        xav_list_all_p((lambda id: al_bool((al_at(xct_rg_get(c, id), 0) is None))), map_keys(xct_rs(v)))
        if al_truthy(xct_zc_rawbuf_ptr_p(c, v))
        else None
    )

# True when `name` is one of the 4 audited context-init FFI wrappers that write public header metadata [0..24)
# and secret key material [32..) into validated `0P@<sz>` arg #0.
# local
def xct_zc_ffi_ctx_init_p(name: str) -> bool:
    return (
        al_equal(name, "rt_ffi_zc_aes128_ecb_ctx_init") or
        (
            al_equal(name, "rt_ffi_zc_aes256_ecb_ctx_init") or
            (
                al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_init") or
                al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_init")
            )
        )
    )

# Single `"rawbuf"` region id of arg #0 whose public header bit `ms == nil` survives `rt_ffi_zc_*` `name`, or nil.
# Sound against cross-parameter aliasing (`a = b + 32`): ONLY arg #0 itself is preserved, and ONLY when either
# (a) `name` is an audited `*_ctx_init` with `disj` (writes public header `[0..24)` directly into validated `0P@<sz>` arg #0),
# or (b) `name` is a read-only context consumer whose runtime kernel enforces `overlaps(out, ctx) == 0` and no declared
# output targets arg #0's region; every other `"rawbuf"` region fails closed (`ms = t`).
# local
def xct_zc_ffi_keep_ctx_id(c: XaiCfgMap, name: str, args: list[Any], disj: bool) -> str | None:
    if ((not pairp(args)) or
        (not ((al_truthy(disj) and al_truthy(xct_zc_ffi_ctx_init_p(name))) or
            al_truthy(xct_zc_ffi_ctx_read_p(name))))):
        return None
    else:
        a0 = xct_arg(args, 0)
        if (not al_truthy(xct_zc_rawbuf_hdr_pub_p(c, a0))):
            return None
        else:
            ks = map_keys(xct_rs(a0))
            if (not (pairp(ks) and (tail(ks) is None))):
                return None
            else:
                cid = head(ks)
                if al_truthy(xct_zc_ffi_ctx_init_p(name)):
                    return cid
                else:
                    n = xav_list_len(args)
                    if al_truthy(xav_list_any_p(
                        (lambda idx: (
                            (
                                lambda ors:
                                    (al_bool((not (ors is None))) and al_bool((cid in ors)))
                            )(xct_rs(xct_arg(args, idx)))
                            if (idx < n)
                            else None
                        )),
                        xcb_zc_ffi_out_idxs(name)
                    )):
                        return None
                    else:
                        return cid

# Record a raw-pointer secret write from `rt_ffi_zc_*`: kills `fld`, taints all regions in `store`, and ALWAYS
# invalidates unrecorded mutable globals (`"unkglb"`, `"unkdhdr"`); spares `"tcb"`/`"unkst"` only when `disj` holds,
# and preserves public header bit `ms == nil` (still tainting `cs = t`) ONLY for `keep-ctx` (arg #0 itself).
# local
def xct_zc_ffi_taint_mem(c: XaiCfgMap, disj: bool, keep_ctx: str | None) -> XaiCfgMap:
    c1 = xav_list_fold((lambda acc, id: xct_fld_kill(acc, id)), c, map_keys(c.get("fld")))
    c2 = xav_list_fold(
        (lambda acc, id: (
            lambda r:
                (
                    lambda raw_p:
                        (acc if (al_truthy(disj) and al_equal(id, "tcb")) else (xct_rg_put(xct_mark_dhdr(acc, id), id, None, True, None, "rawbuf") if (stringp(keep_ctx) and al_equal(id, keep_ctx) and al_truthy(raw_p) and (al_at(r, 0) is None)) else xct_rg_put(xct_mark_dhdr(acc, id), id, True, True, None, ("rawbuf" if al_truthy(raw_p) else "obj"))))
                )(al_equal(al_at(r, 3), "rawbuf"))
        )(xct_rg_get(acc, id))),
        c1,
        map_keys(c1.get("store"))
    )
    c2a = (
        c2
        if al_truthy(c2.get("unkdhdr"))
        else map_put(map_put(c2, "unkdhdr", True), "sver", al_wrap((al_map_get_or(c2, "sver", 0) + 1)))
    )
    c2b = (
        c2a
        if al_truthy(c2a.get("unkglb"))
        else map_put(map_put(c2a, "unkglb", True), "sver", al_wrap((al_map_get_or(c2a, "sver", 0) + 1)))
    )
    if al_truthy(disj):
        return c2b
    else:
        c3 = xct_rg_put(c2b, "tcb", True, True, None, "obj")
        if al_truthy(c3.get("unkst")):
            return c3
        else:
            return map_put(map_put(c3, "unkst", True), "sver", al_wrap((al_map_get_or(c3, "sver", 0) + 1)))

# True when `v` is a proven base pointer to an Alien string (`po == 2`, attributed non-stack, non-`l.alloca`,
# and every target region has proven `"str"` layout).
# local
def xct_cc_str_base_p(c: XaiCfgMap, v) -> bool:
    alsz = c.get("alsz")
    return (
        (
            xav_list_all_p(
                (lambda id: (
                    (al_bool((alsz is None)) or al_bool((not (id in alsz)))) and
                    al_equal(al_at(xct_rg_get(c, id), 3), "str")
                )),
                map_keys(xct_rs(v))
            )
            if al_equal(xct_po(v), 2)
            else None
        )
        if al_truthy(xct_zc_attr_ptr_p(v))
        else None
    )

# Validate one string arg of `rt_b_bytes_chacha20_*`: secret-reaching regions require proven `"str"` layout and
# `po == 2`; the public fallback requires surviving unmodified param/literal provenance (`"val0"`) or exact `po == 2`
# over string/literal regions (`"str"` / `"g:xstr_*"`), rejecting bit-mangled, offset, or unattributed pointers.
# local
def xct_cc_str_arg(c: XaiCfgMap, v, role: str, name: str, where: str):
    c1 = xct_need_pub(c, v, (role + " pointer passed to " + name), where)
    alsz = c1.get("alsz")
    attr_ok = (
        (
            True
            if (alsz is None)
            else xav_list_all_p((lambda id: al_bool((not (id in alsz)))), map_keys(xct_rs(v)))
        )
        if al_truthy(xct_zc_attr_ptr_p(v))
        else None
    )
    pub_prov_ok = (
        (
            True
            if al_equal(xct_zct(v), "val0")
            else (
                xav_list_all_p(
                    (lambda id: (
                        True
                        if al_equal(al_at(xct_rg_get(c1, id), 3), "str")
                        else xav_str_starts_with_p(id, "g:xstr_")
                    )),
                    map_keys(xct_rs(v))
                )
                if al_equal(xct_po(v), 2)
                else None
            )
        )
        if al_truthy(attr_ok)
        else None
    )
    if (not al_truthy(attr_ok)):
        return (xct_viol(
            c1,
            (where + ": unattributed or non-base " + role + " string pointer passed to " + name + " (fail closed)")
        ), True)
    elif al_truthy(xct_cc_str_base_p(c1, v)):
        ids = xct_base_ids(v)
        ms, _mfx = xct_rg_read_meta(c1, ids)
        cs, _cfx = xct_rg_read_loop(c1, ids, 16, None, True)
        return ((xct_viol(c1, (where + ": secret string length passed to " + name)) if al_truthy(ms) else c1), cs)
    elif (not al_truthy(pub_prov_ok)):
        return (xct_viol(
            c1,
            (where + ": unattributed or non-base " + role + " string pointer passed to " + name + " (fail closed)")
        ), True)
    else:
        any_s, _afx = xct_rg_read_loop(c1, xct_base_ids(v), None, None, True)
        if al_truthy(any_s):
            return (xct_viol(
                c1,
                (where + ": unattributed or non-base " + role + " string pointer passed to " + name + " (fail closed)")
            ), True)
        else:
            return (c1, None)

# CT summary for `bytes-chacha20-block(key, counter, nonce)` and `bytes-chacha20-xor(key, counter, nonce, data)`:
# requires public proven string bases (`po == 2`), public lengths and counter; joins content taints into fresh `str`.
def xct_rt_cc_stream(c: XaiCfgMap, xor_p: bool, name: str, args: list[Any], site: str, where: str):
    a0 = xct_arg(args, 0)
    a1 = xct_arg(args, 1)
    a2 = xct_arg(args, 2)
    a3 = (xct_arg(args, 3) if al_truthy(xor_p) else None)
    c1 = xct_need_pub(c, a1, ("counter passed to " + name), where)
    ln = (xct_ln(a3) if al_truthy(xor_p) else map_put({}, 64, True))
    c2, s0 = xct_cc_str_arg(c1, a0, "key", name, where)
    c3, s2 = xct_cc_str_arg(c2, a2, "nonce", name, where)
    c4, s3 = (xct_cc_str_arg(c3, a3, "data", name, where) if al_truthy(xor_p) else (c3, None))
    return (xct_rg_put(c4, site, None, (s0 if al_truthy(s0) else (s2 if al_truthy(s2) else s3)), None, "str"), xct_with_ln(xct_ptr_av(site, "str"), ln))

# Exact `--ct-rt` CT summary for `rt_aead_chacha20_{block,xor}_hw(ctx)` (40B/56B): verifies public attributed `ctx`,
# `outp`, `kp`, `np`, `inp`, `l.alloca` span bounds (`ilen` upper bound for XOR), secret `block_hw` `ctr`, and ret 1.
def xct_rt_zc_cc_hw(c: XaiCfgMap, xor_p: bool, name: str, args: list[Any], where: str):
    ctx = xct_arg(args, 0)
    c1 = xct_need_pub(c, ctx, ("ctx pointer passed to " + name), where)
    ctx_ok = (xct_zc_attr_ptr_p(ctx) if al_equal(xct_po(ctx), 0) else None)
    ctx_sz = (56 if al_truthy(xor_p) else 40)
    ctx_ae = (xct_zc_buf_alloca_err(c1, ctx, ctx_sz, "ctx", name) if al_truthy(ctx_ok) else None)
    c2 = (xct_viol(c1, (where + ": unattributed or misaligned ctx passed to " + name + " (fail closed)")) if (not al_truthy(ctx_ok)) else (xct_viol(c1, (where + ": " + ctx_ae)) if (not (ctx_ae is None)) else c1))
    pub_offs = ([0, 8, 16, 24, 32, 40, 48] if al_truthy(xor_p) else [0, 8, 24, 32])
    if ((not al_truthy(ctx_ok)) or (not (ctx_ae is None))):
        return (c2, xct_sec())
    else:
        c3, wm, ok = xct_zc_ctx_check(c2, xct_base_ids(ctx), pub_offs, name, where, {}, True)
        ctrv = (wm.get(16) if al_truthy(xor_p) else xct_fld_load(c3, xct_base_ids(ctx), 16, 8))
        ctr_miss = al_bool((ctrv is None))
        c3b = (
            xct_viol(c3, (where + ": unverified or missing ctx[16] word passed to " + name + " (fail closed)"))
            if al_truthy(ctr_miss)
            else c3
        )
        if ((not al_truthy(ok)) or al_truthy(ctr_miss)):
            return (c3b, xct_sec())
        else:
            kp = wm.get(0)
            np = wm.get(8)
            outp = wm.get((40 if al_truthy(xor_p) else 24))
            ilen = (wm.get(32) if al_truthy(xor_p) else xct_const(64))
            inp = (wm.get(24) if al_truthy(xor_p) else None)
            zero_in = (
                (al_bool(al_num_eq(xct_ko(ilen), 0)) if al_truthy(xct_known_p(ilen)) else None)
                if al_truthy(xor_p)
                else None
            )
            in_n = xct_zc_len_ub(ilen, 1073741824)
            dst_ok = xct_zc_span_bound_p(outp, in_n)
            src_ok = (
                (
                    (
                        True
                        if (not al_truthy(xor_p))
                        else (zero_in if al_truthy(zero_in) else xct_zc_span_bound_p(inp, in_n))
                    )
                    if al_truthy(xct_zc_span_bound_p(np, 12))
                    else None
                )
                if al_truthy(xct_zc_span_bound_p(kp, 32))
                else None
            )
            dst_ae = xct_zc_buf_alloca_err(c3b, outp, in_n, "out", name)
            src_ae = al_or(
                xct_zc_buf_alloca_err(c3b, kp, 32, "key", name),
                lambda: al_or(
                    xct_zc_buf_alloca_err(c3b, np, 12, "nonce", name),
                    lambda: (
                        xct_zc_buf_alloca_err(c3b, inp, in_n, "in", name)
                        if (al_truthy(xor_p) and (not al_truthy(zero_in)))
                        else None
                    )
                )
            )
            buf_ae = (dst_ae if al_truthy(dst_ae) else src_ae)
            c4a = (
                c3b
                if al_truthy(dst_ok)
                else xct_viol(c3b, (where + ": unattributed out pointer in ctx passed to " + name + " (fail closed)"))
            )
            c4b = (
                c4a
                if al_truthy(src_ok)
                else xct_viol(c4a, (where + ": unattributed source pointer in ctx passed to " + name + " (fail closed)"))
            )
            c4 = (c4b if (buf_ae is None) else xct_viol(c4b, (where + ": " + buf_ae)))
            in_ids0 = append(
                xct_base_ids(kp),
                (
                    append(xct_base_ids(np), xct_base_ids(inp))
                    if (al_truthy(xor_p) and (not al_truthy(zero_in)))
                    else xct_base_ids(np)
                )
            )
            in_ids = (
                in_ids0
                if (al_truthy(src_ok) and (src_ae is None))
                else cons("unk", xcb_alloca_all_ids(c4, in_ids0))
            )
            out_ids = (cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(outp))) if (not al_truthy(dst_ok)) else (xcb_alloca_all_ids(c4, xct_base_ids(outp)) if (not (dst_ae is None)) else xct_base_ids(outp)))
            cs, _cfx = xct_rg_read_loop(c4, in_ids, None, None, True)
            ts = (cs if al_truthy(cs) else xct_s(ctrv))
            return (xct_rg_write_loop(c4, out_ids, None, ts, None), xct_const(1))

# Exact argument count of any `rt_ffi_zc_*` boxed `!ffi` wrapper (1..12).
# local
def xct_zc_ffi_arity(name: str) -> int:
    if al_truthy(xav_str_ends_with_p(name, "_wipe")):
        return 1
    elif al_truthy(xav_str_ends_with_p(name, "_init")):
        return 3
    elif al_equal(name, "rt_ffi_zc_sha256"):
        return 4
    elif al_equal(name, "rt_ffi_zc_chacha20_hp_mask"):
        return 6
    elif al_equal(name, "rt_ffi_zc_chacha20_block"):
        return 7
    elif al_equal(name, "rt_ffi_zc_chacha20_xor"):
        return 9
    elif (al_truthy(xav_str_ends_with_p(name, "_ctx_encrypt_block")) or
        al_truthy(xav_str_ends_with_p(name, "_ctx_hp_mask"))):
        return 5
    elif (al_equal(name, "rt_ffi_zc_hmac_sha256") or
        al_equal(name, "rt_ffi_zc_hmac_sha256_trunc") or
        al_equal(name, "rt_ffi_zc_aes128_ecb_block") or
        al_equal(name, "rt_ffi_zc_aes256_ecb_block") or
        al_equal(name, "rt_ffi_zc_hkdf_sha256_extract") or
        al_equal(name, "rt_ffi_zc_hkdf_sha256_expand")):
        return 6
    elif al_equal(name, "rt_ffi_zc_hkdf_sha256_expand_label"):
        return 8
    elif (al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_seal") or
        al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_open") or
        al_equal(name, "rt_ffi_zc_aes128_gcm_ctx_open_noclobb") or
        al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_seal") or
        al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_open") or
        al_equal(name, "rt_ffi_zc_aes256_gcm_ctx_open_noclobb")):
        return 11
    else:
        return 12

# True when `kind` is one of the ZC/HW/HKDF/SecretSlot-ECB runtime helper kinds dispatched by `xct-rt-apply-zc`.
def xct_rt_zc_kind_p(kind: str) -> bool:
    return (
        al_equal(kind, "hw-probe") or
        (
            al_equal(kind, "zc-ecb-hw") or
            (
                al_equal(kind, "zc-gcm-hw") or
                (
                    al_equal(kind, "zc-cc-hw") or
                    (
                        al_equal(kind, "zc-cc-blk-hw") or
                        (
                            al_equal(kind, "zc-cc-xor-hw") or
                            (
                                al_equal(kind, "zc-shani") or
                                (
                                    al_equal(kind, "zc-ffi") or
                                    (
                                        al_equal(kind, "hkdf") or
                                        (
                                            al_equal(kind, "wl-crypto") or
                                            (
                                                al_equal(kind, "sslot-ecb") or
                                                (al_equal(kind, "sslot-ecb-word") or al_equal(kind, "sslot-ecb-into"))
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

# Dispatch ZC/HW/HKDF/SecretSlot-ECB/wireless-crypto runtime helper kinds from `xct-rt-apply`: `(values c result handled-p)`.
def xct_rt_apply_zc(c: XaiCfgMap, kind: str, name: str, args: list[Any], site: str, where: str):
    if al_equal(kind, "hw-probe"):
        if (not al_truthy(c.get("rt-mode"))):
            return (xct_viol(c, (where + ": privileged HW probe " + name + " forbidden outside --ct-rt (fail closed)")), xct_top(), None)
        else:
            return (xct_need_pub(c, xct_arg(args, 0), ("argument passed to " + name), where), xct_pub(), True)
    elif al_equal(kind, "zc-ecb-hw"):
        if (not al_truthy(c.get("rt-mode"))):
            return (xct_viol(
                c,
                (where + ": privileged HW crypto leaf " + name + " forbidden outside --ct-rt (fail closed)")
            ), xct_sec(), None)
        else:
            c2, r = xct_rt_zc_ecb_hw(c, name, args, where)
            return (c2, r, True)
    elif (al_equal(kind, "zc-gcm-hw") or al_equal(kind, "zc-cc-hw")):
        if (not al_truthy(c.get("rt-mode"))):
            return (xct_viol(
                c,
                (where + ": privileged HW crypto leaf " + name + " forbidden outside --ct-rt (fail closed)")
            ), xct_sec(), None)
        else:
            c2, r = xct_rt_zc_aead_hw(c, al_equal(kind, "zc-gcm-hw"), name, args, where)
            return (c2, r, True)
    elif (al_equal(kind, "zc-cc-blk-hw") or al_equal(kind, "zc-cc-xor-hw")):
        if (not al_truthy(c.get("rt-mode"))):
            return (xct_viol(
                c,
                (where + ": privileged HW crypto leaf " + name + " forbidden outside --ct-rt (fail closed)")
            ), xct_sec(), None)
        else:
            c2, r = xct_rt_zc_cc_hw(c, al_equal(kind, "zc-cc-xor-hw"), name, args, where)
            return (c2, r, True)
    elif al_equal(kind, "zc-shani"):
        if (not al_truthy(c.get("rt-mode"))):
            return (xct_viol(
                c,
                (where + ": privileged HW crypto leaf " + name + " forbidden outside --ct-rt (fail closed)")
            ), xct_sec(), None)
        else:
            c2, r = xct_rt_zc_shani(c, name, args, where)
            return (c2, r, True)
    elif al_equal(kind, "zc-ffi"):
        c2, r = xct_rt_zc_ffi(c, name, args, where)
        return (c2, r, True)
    elif al_equal(kind, "hkdf"):
        c2, r = xct_rt_hkdf(c, name, args, site, where)
        return (c2, r, True)
    elif al_equal(kind, "wl-crypto"):
        c2, r = xct_rt_wl_crypto(c, name, args, site, where)
        return (c2, r, True)
    elif al_equal(kind, "sslot-ecb"):
        c2, r = xct_rt_sslot_ecb(c, name, args, site, where)
        return (c2, r, True)
    elif al_equal(kind, "sslot-ecb-word"):
        c2, r = xct_rt_sslot_ecb_word(c, name, args, where)
        return (c2, r, True)
    else:
        c2, r = xct_rt_sslot_ecb_into(c, name, args, site, where)
        return (c2, r, True)

# Validate exact AIR-L operand count before Level A dispatches native HKDF, wireless crypto, SecretSlot-ECB, or `rt_ffi_zc_*`.
def xct_rt_air_arity_err(name: str, got: int) -> str | None:
    want = (1 if al_equal(name, "rt_b_bytes_hmac_sha384_init") else (2 if al_equal(name, "rt_b_bytes_hmac_sha384_mac") else (5 if (al_equal(name, "rt_b_bytes_aes128_ccm_star_seal") or
        al_equal(name, "rt_b_bytes_aes128_ccm_star_open")) else (3 if al_equal(name, "rt_b_bytes_hkdf_sha256_expand") else (4 if al_equal(name, "rt_b_bytes_hkdf_sha256_expand_label") else (2 if (al_equal(name, "rt_b_secret_slot_aes128_ecb") or al_equal(name, "rt_b_secret_slot_aes256_ecb")) else (4 if (al_equal(name, "rt_b_secret_slot_aes128_ecb_into") or
        al_equal(name, "rt_fbip_secret_slot_aes128_ecb_into") or
        al_equal(name, "rt_b_secret_slot_aes256_ecb_into") or
        al_equal(name, "rt_fbip_secret_slot_aes256_ecb_into")) else (3 if al_equal(name, "rt_b_secret_slot_aes128_hp_mask5") else (xct_zc_ffi_arity(name) if al_truthy(xav_rt_ffi_zc_public_p(name)) else -1)))))))))
    if ((want >= 0) and (not al_num_eq(got, want))):
        return ("arity mismatch for " + name + " (expected " + str(want) + ", got " + str(got) + ", fail closed)")
    else:
        return None

# CT summary for pure native `bytes-hmac-sha384-{init,mac}` (1/2 args) & `bytes-aes128-ccm-star-{seal,open}` (5 args).
# Requires all string pointers, string lengths, and tag-len public; joins content taints into the fresh output string.
def xct_rt_wl_crypto(c: XaiCfgMap, name: str, args: list[Any], site: str, where: str):
    if al_equal(name, "rt_b_bytes_hmac_sha384_init"):
        a0 = xct_arg(args, 0)
        c1 = xct_need_pub(c, a0, ("key pointer passed to " + name), where)
        ms, _mfx = xct_rg_read_meta(c1, xct_base_ids(a0))
        cs, _cfx = xct_rg_read_loop(c1, xct_base_ids(a0), 16, None, True)
        return (xct_rg_put(
            (xct_viol(c1, (where + ": secret key length passed to " + name)) if al_truthy(ms) else c1),
            site,
            None,
            cs,
            None,
            "str"
        ), xct_with_ln(xct_ptr_av(site, "str"), map_put({}, 128, True)))
    elif al_equal(name, "rt_b_bytes_hmac_sha384_mac"):
        a0 = xct_arg(args, 0)
        a1 = xct_arg(args, 1)
        c1 = xct_need_pub(
            xct_need_pub(c, a0, ("midstate pointer passed to " + name), where),
            a1,
            ("message pointer passed to " + name),
            where
        )
        ms0, _mf0 = xct_rg_read_meta(c1, xct_base_ids(a0))
        ms1, _mf1 = xct_rg_read_meta(c1, xct_base_ids(a1))
        cs0, _cf0 = xct_rg_read_loop(c1, xct_base_ids(a0), 16, None, True)
        cs1, _cf1 = xct_rg_read_loop(c1, xct_base_ids(a1), 16, None, True)
        c2 = (xct_viol(c1, (where + ": secret midstate length passed to " + name)) if al_truthy(ms0) else c1)
        c3 = (xct_viol(c2, (where + ": secret message length passed to " + name)) if al_truthy(ms1) else c2)
        return (xct_rg_put(c3, site, None, (cs0 if al_truthy(cs0) else cs1), None, "str"), xct_with_ln(xct_ptr_av(site, "str"), map_put({}, 48, True)))
    else:
        opn = al_equal(name, "rt_b_bytes_aes128_ccm_star_open")
        a0 = xct_arg(args, 0)
        a1 = xct_arg(args, 1)
        a2 = xct_arg(args, 2)
        a3 = xct_arg(args, 3)
        a4 = xct_arg(args, 4)
        c1 = xct_need_pub(
            xct_need_pub(
                xct_need_pub(
                    xct_need_pub(
                        xct_need_pub(c, a0, ("key pointer passed to " + name), where),
                        a1,
                        ("nonce pointer passed to " + name),
                        where
                    ),
                    a2,
                    ("aad pointer passed to " + name),
                    where
                ),
                a3,
                (("ciphertext" if al_truthy(opn) else "plaintext") + " pointer passed to " + name),
                where
            ),
            a4,
            ("tag-len passed to " + name),
            where
        )
        i0 = xct_base_ids(a0)
        i1 = xct_base_ids(a1)
        i2 = xct_base_ids(a2)
        i3 = xct_base_ids(a3)
        tknown = (
            (
                al_bool(al_num_eq((xct_ko(a4) & 7), 0)) and
                (al_bool(((xct_ko(a4) >> 3) >= 0)) and al_bool(((xct_ko(a4) >> 3) <= 16)))
            )
            if al_truthy(xct_known_p(a4))
            else None
        )
        tv = ((xct_ko(a4) >> 3) if al_truthy(tknown) else 0)
        ln = (
            al_map_fold((lambda m, n, _v: map_put(m, al_wrap((n + tv)), True)), {}, xct_ln(a3))
            if ((not al_truthy(opn)) and al_truthy(tknown) and (not (xct_ln(a3) is None)))
            else None
        )
        ms0, _mf0 = xct_rg_read_meta(c1, i0)
        ms1, _mf1 = xct_rg_read_meta(c1, i1)
        ms2, _mf2 = xct_rg_read_meta(c1, i2)
        ms3, _mf3 = xct_rg_read_meta(c1, i3)
        cs0, _cf0 = xct_rg_read_loop(c1, i0, 16, None, True)
        cs1, _cf1 = xct_rg_read_loop(c1, i1, 16, None, True)
        cs2, _cf2 = xct_rg_read_loop(c1, i2, 16, None, True)
        cs3, _cf3 = xct_rg_read_loop(c1, i3, 16, None, True)
        ms = (ms0 if al_truthy(ms0) else (ms1 if al_truthy(ms1) else (ms2 if al_truthy(ms2) else ms3)))
        cs = (cs0 if al_truthy(cs0) else (cs1 if al_truthy(cs1) else (cs2 if al_truthy(cs2) else cs3)))
        c2 = xct_rg_put(
            (xct_viol(c1, (where + ": secret string length passed to " + name)) if al_truthy(ms) else c1),
            site,
            None,
            cs,
            None,
            "str"
        )
        ret = (xct_with_ln(xct_ptr_av(site, "str"), ln) if (not al_truthy(opn)) else (xct_with_ln(xct_ptr_av(site, "str"), xct_ln(a3)) if (al_truthy(tknown) and al_num_eq(tv, 0)) else xct_join(xct_ptr_av(site, "str"), map_put(xct_const(7), 0, cs))))
        return (c2, ret)

# Exact CT summary for all 38 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`): requires all boxed arguments
# public, public context headers on context-consuming calls, and taints memory (`"tcb"` spared only when disjoint).
def xct_rt_zc_ffi(c: XaiCfgMap, name: str, args: list[Any], where: str):
    n = xct_zc_ffi_arity(name)
    enough_p = al_bool((xav_list_len(args) >= n))
    c1 = (
        xct_viol(c, (where + ": missing arguments to " + name + " (fail closed)"))
        if (not al_truthy(enough_p))
        else xct_rt_zc_ffi_chk(c, args, 0, n, name, where)
    )
    has_tc = xcb_zc_ffi_out_has_tc_p(name, args)
    disj = (
        (xcb_zc_ffi_disjoint_p(c1, name, args) if (not al_truthy(has_tc)) else None)
        if al_truthy(enough_p)
        else None
    )
    keep_ctx = (xct_zc_ffi_keep_ctx_id(c1, name, args, disj) if al_truthy(enough_p) else None)
    c2 = xct_zc_ffi_taint_mem(c1, disj, keep_ctx)
    open_p = al_or(xav_str_ends_with_p(name, "_open"), lambda: xav_str_ends_with_p(name, "_open_noclobb"))
    sec_ret = (al_bool((not al_truthy(xct_declass_p(c, c.get("fn"))))) if al_truthy(open_p) else None)
    return (c2, xct_fixnum_av(sec_ret))

# CT summary for pure native `bytes-hkdf-sha256-expand` (3 args) & `bytes-hkdf-sha256-expand-label` (4 args).
def xct_rt_hkdf(c: XaiCfgMap, name: str, args: list[Any], site: str, where: str):
    lbl_p = al_equal(name, "rt_b_bytes_hkdf_sha256_expand_label")
    want = (4 if al_truthy(lbl_p) else 3)
    if (xav_list_len(args) < want):
        return (xct_viol(c, (where + ": missing arguments to " + name + " (fail closed)")), xct_top())
    else:
        a0 = xct_arg(args, 0)
        a1 = xct_arg(args, 1)
        a2 = xct_arg(args, 2)
        a3 = (xct_arg(args, 3) if al_truthy(lbl_p) else None)
        c1 = xct_need_pub(
            xct_need_pub(
                xct_need_pub(c, a0, ("secret pointer passed to " + name), where),
                a1,
                ("info/label pointer passed to " + name),
                where
            ),
            a2,
            (("context pointer" if al_truthy(lbl_p) else "output length") + " passed to " + name),
            where
        )
        c2 = (xct_need_pub(c1, a3, ("output length passed to " + name), where) if al_truthy(lbl_p) else c1)
        ids0 = append(xct_base_ids(a0), xct_base_ids(a1))
        ids = (append(ids0, xct_base_ids(a2)) if al_truthy(lbl_p) else ids0)
        ol = (a3 if al_truthy(lbl_p) else a2)
        ln = (
            map_put({}, (xct_ko(ol) >> 3), True)
            if (al_truthy(xct_known_p(ol)) and
                al_num_eq((xct_ko(ol) & 7), 0) and
                ((xct_ko(ol) >> 3) >= 0) and
                ((xct_ko(ol) >> 3) <= 8160))
            else None
        )
        ms, _mfx = xct_rg_read_meta(c2, ids)
        cs, _cfx = xct_rg_read_loop(c2, ids, 16, None, True)
        return (xct_rg_put(
            (xct_viol(c2, (where + ": secret string length passed to " + name)) if al_truthy(ms) else c2),
            site,
            None,
            cs,
            None,
            "str"
        ), xct_with_ln(xct_ptr_av(site, "str"), ln))

# CT summary for `secret-slot-aes{128,256}-ecb` (2 args: handle, blk16 -> 16B secret str).
def xct_rt_sslot_ecb(c: XaiCfgMap, name: str, args: list[Any], site: str, where: str):
    if (xav_list_len(args) < 2):
        return (xct_viol(c, (where + ": missing arguments to " + name + " (fail closed)")), xct_top())
    else:
        a0 = xct_arg(args, 0)
        a1 = xct_arg(args, 1)
        c1 = xct_need_pub(
            xct_need_pub(c, a0, ("handle passed to " + name), where),
            a1,
            ("block pointer passed to " + name),
            where
        )
        ms, _mfx = xct_rg_read_meta(c1, xct_base_ids(a1))
        c2 = (xct_viol(c1, (where + ": secret block length passed to " + name)) if al_truthy(ms) else c1)
        return (xct_rg_put(c2, site, None, True, None, "str"), xct_with_ln(xct_ptr_av(site, "str"), map_put({}, 16, True)))

# CT summary for `secret-slot-aes{128,256}-ecb-into` (4 args: dst, handle, src, out-len -> u8-vec).
# Preserves the packed-vector `"i64vec"` layout (public length metadata, secret bytes) and destination aliases on FBIP.
def xct_rt_sslot_ecb_into(c: XaiCfgMap, name: str, args: list[Any], site: str, where: str):
    if (xav_list_len(args) < 4):
        return (xct_viol(c, (where + ": missing arguments to " + name + " (fail closed)")), xct_top())
    else:
        a0 = xct_arg(args, 0)
        a1 = xct_arg(args, 1)
        a2 = xct_arg(args, 2)
        a3 = xct_arg(args, 3)
        c1 = xct_need_pub(
            xct_need_pub(
                xct_need_pub(
                    xct_need_pub(c, a0, ("dst pointer passed to " + name), where),
                    a1,
                    ("handle passed to " + name),
                    where
                ),
                a2,
                ("src pointer passed to " + name),
                where
            ),
            a3,
            ("out-len passed to " + name),
            where
        )
        dids = xct_base_ids(a0)
        ids = append(dids, xct_base_ids(a2))
        fb = xav_str_starts_with_p(name, "rt_fbip_")
        c2 = (
            xct_viol(c1, (where + ": secret length passed to " + name))
            if al_truthy(xct_rg_meta_sec_p(c1, ids, None))
            else c1
        )
        c3 = (xct_rg_write_loop(c2, dids, 16, True, None) if al_truthy(fb) else c2)
        c4 = xct_rg_put(c3, site, None, True, None, "i64vec")
        rs = (
            xct_rs_union(map_put({}, site, True), xct_mem_rs(a0))
            if al_truthy(fb)
            else map_put({}, site, True)
        )
        return (c4, xct_with_ln(xct_with_rs(xct_ptr_av(site, "i64vec"), rs, None), xct_ln(a0)))

# CT summary for `secret-slot-aes128-hp-mask5` (3 args: handle, src, off -> guaranteed non-allocating 40-bit fixnum).
# Fails closed on any other name (e.g. `rt_b_secret_slot_aes128_ecb_u64` which boxes BigInts on secret top 4 bits).
def xct_rt_sslot_ecb_word(c: XaiCfgMap, name: str, args: list[Any], where: str):
    if (not al_equal(name, "rt_b_secret_slot_aes128_hp_mask5")):
        return (xct_viol(c, (where + ": " + name + " is not constant-time (secret-dependent boxing, fail closed)")), xct_top())
    elif (xav_list_len(args) < 3):
        return (xct_viol(c, (where + ": missing arguments to " + name + " (fail closed)")), xct_top())
    else:
        a0 = xct_arg(args, 0)
        a1 = xct_arg(args, 1)
        a2 = xct_arg(args, 2)
        c1 = xct_need_pub(
            xct_need_pub(
                xct_need_pub(c, a0, ("handle passed to " + name), where),
                a1,
                ("src pointer passed to " + name),
                where
            ),
            a2,
            ("offset passed to " + name),
            where
        )
        c2 = (
            xct_viol(c1, (where + ": secret length passed to " + name))
            if al_truthy(xct_rg_meta_sec_p(c1, xct_base_ids(a1), None))
            else c1
        )
        return (c2, xct_fixnum_av(True))

# True when `rt_ffi_zc_*` wrapper `name` reads and branches on context header words `[0..24]` of argument #0 (`ctx`).
# local
def xct_zc_ffi_ctx_read_p(name: str) -> bool:
    return al_or(
        xav_str_ends_with_p(name, "_ctx_encrypt_block"),
        lambda: al_or(
            xav_str_ends_with_p(name, "_ctx_hp_mask"),
            lambda: al_or(
                xav_str_ends_with_p(name, "_ctx_seal"),
                lambda: al_or(
                    xav_str_ends_with_p(name, "_ctx_open"),
                    lambda: xav_str_ends_with_p(name, "_ctx_open_noclobb")
                )
            )
        )
    )

# True when argument index `i` of an `n`-arg `rt_ffi_zc_*` wrapper is a borrowed raw-buffer pointer position.
# local
def xct_zc_ffi_ptr_pos_p(n: int, i: int) -> bool:
    if (al_num_eq(n, 7) or al_num_eq(n, 9)):
        return (al_bool(al_num_eq(i, 0)) or (al_bool((i >= 3)) and al_bool(al_num_eq((i & 1), 1))))
    elif al_num_eq((n & 1), 1):
        return (al_bool(al_num_eq(i, 0)) or al_bool(al_num_eq((i & 1), 1)))
    else:
        return al_bool(al_num_eq((i & 1), 0))

# Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no raw stack/TCB pointers,
# no secret context header at arg #0 on context-consuming calls, and no secret heap targets outside rawbuf args.
# local
def xct_rt_zc_ffi_chk(c: XaiCfgMap, args: list[Any], i: int, n: int, name: str, where: str) -> XaiCfgMap:
    if (i >= n):
        return c
    else:
        v = xct_arg(args, i)
        c1 = xct_need_pub(c, v, ("argument #" + str(i) + " passed to " + name), where)
        ctx_rd = (xct_zc_ffi_ctx_read_p(name) if al_num_eq(i, 0) else None)
        c2 = (xct_viol(
            c1,
            (where + ": raw stack pointer argument #" + str(i) + " passed to " + name + " (fail closed)")
        ) if (not (xct_so(v) is None)) else (xct_viol(
            c1,
            (where + ": TCB pointer argument #" + str(i) + " passed to " + name + " (fail closed)")
        ) if al_truthy(xca_tc_p(v)) else (xct_viol(c1, (where + ": secret context header argument #0 passed to " + name + " (fail closed)")) if (al_truthy(ctx_rd) and
            al_truthy(xct_reach_secret_p(c1, v)) and
            (not al_truthy(xct_zc_rawbuf_hdr_pub_p(c1, v)))) else (xct_viol(
            c1,
            (where + ": argument #" + str(i) + " reaching secret heap data passed to " + name + " (fail closed)")
        ) if (al_truthy(xct_reach_secret_p(c1, v)) and
            (not (al_truthy(xct_zc_ffi_ptr_pos_p(n, i)) and al_truthy(xct_zc_rawbuf_ptr_p(c1, v))))) else c1))))
        return xct_rt_zc_ffi_chk(c2, args, al_wrap((i + 1)), n, name, where)

# Number of extra arguments spilled to TCB `[512 + 8*k]` for a runtime helper on `arch` ("x64": >6, "a64": >8).
def xcb_rt_extra_arg_n(name: str, arch: str) -> int:
    kind = xct_rt_kind(name)
    nreg = xcb_nreg(arch)
    if al_equal(kind, "sslot-quic-seal"):
        if (nreg < 8):
            return al_wrap((8 - nreg))
        else:
            return 0
    elif (al_equal(kind, "argon2-fill") or
        al_equal(kind, "sslot-seal-into") or
        al_equal(kind, "sslot-open-into") or
        al_equal(kind, "sslot-quic-open")):
        if (nreg < 7):
            return al_wrap((7 - nreg))
        else:
            return 0
    elif al_equal(kind, "zc-ffi"):
        na = xct_zc_ffi_arity(name)
        if (na > nreg):
            return al_wrap((na - nreg))
        else:
            return 0
    else:
        return 0

# Accumulate `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`) in reverse, then append onto `base`.
# local
def xcb_rt_load_extra_rev(c: XaiCfgMap, st, i: int, k: int, where: str, rev: list[Any]):
    if (i >= k):
        return (c, reverse(rev))
    else:
        c1, v = xcb_tc_path_load(c, st, al_wrap((512 + al_wrap((8 * i)))), where)
        return xcb_rt_load_extra_rev(c1, st, al_wrap((i + 1)), k, where, cons(v, rev))

# Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc` in O(k): `(values c args)`.
def xcb_rt_load_extra(c: XaiCfgMap, st, i: int, k: int, where: str, acc: list[Any]):
    c1, ex = xcb_rt_load_extra_rev(c, st, i, k, where, None)
    return (c1, xav_append_fast(acc, ex))

# Scan AIR-L function form `f` for all `(l.alloca (i N))` sizes (16-byte aligned), in block/instruction order.
# local
def xcb_scan_alloca_blks(bs, acc) -> list[Any]:
    if (bs is None):
        return reverse(acc)
    else:
        b = head(bs)
        if (pairp(b) and al_equal(xav_air_id(head(b)), "block") and (xav_list_len(b) >= 4)):
            return xcb_scan_alloca_blks(tail(bs), xcb_scan_alloca_insts(tail(tail(tail(b))), acc))
        else:
            return xcb_scan_alloca_blks(tail(bs), acc)

# Scan one block's forms for `l.alloca (i N)` instructions, consing `(exact-size . aligned16-stride)` onto `acc`.
# local
def xcb_scan_alloca_insts(forms, acc) -> list[Any]:
    if (not pairp(forms)):
        return acc
    else:
        ok, p, _err = xav_air_parse_inst(head(forms))
        if (al_truthy(ok) and al_equal(nth(1, p), "l.alloca") and pairp(nth(2, p))):
            n = xct_imm(head(nth(2, p)))
            if ((not (n is None)) and (n > 0)):
                return xcb_scan_alloca_insts(tail(forms), cons(cons(n, (al_wrap((n + 15)) & -16)), acc))
            else:
                return xcb_scan_alloca_insts(tail(forms), acc)
        else:
            return xcb_scan_alloca_insts(tail(forms), acc)

# True when any instruction in AIR-L blocks `bs` is a `call`/`call.u`/`tailcall`/`tailcall.u` targeting a
# `raw-f64-v2` Tier-2 layout (checked via emitted `(attr abi ...)`, call-site `(attrs ...)`, and callee attrs).
# local
def xcb_has_tier2_call_blks(bs, afns: XctAmap) -> bool:
    if (bs is None):
        return None
    elif (pairp(head(bs)) and
        al_equal(xav_air_id(head(head(bs))), "block") and
        (xav_list_len(head(bs)) >= 4) and
        al_truthy((
            lambda b0:
                (
                    lambda body:
                        xcb_has_tier2_call_insts(body, afns)
                )((
                        tail(b0)
                        if (pairp(b0) and pairp(head(b0)) and al_equal(xav_air_id(head(head(b0))), "attrs"))
                        else b0
                    ))
        )(tail(tail(tail(head(bs))))))):
        return True
    else:
        return xcb_has_tier2_call_blks(tail(bs), afns)

# Scan one AIR-L block's instructions for any call/tailcall carrying a `raw-f64-v2` Tier-2 ABI call layout.
# local
def xcb_has_tier2_call_insts(forms, afns: XctAmap) -> bool:
    if (not pairp(forms)):
        return None
    else:
        ok, p, _err = xav_air_parse_inst(head(forms))
        op = (nth(1, p) if al_truthy(ok) else "")
        is_c = (
            (
                al_equal(op, "call") or
                (al_equal(op, "call.u") or (al_equal(op, "tailcall") or al_equal(op, "tailcall.u")))
            )
            if al_truthy(ok)
            else None
        )
        t2 = (
            al_or(
                xav_list_any_p(
                    (lambda cl: (
                        al_or(
                            (
                                (
                                    (
                                        xav_t2_conv_has_p(nth(2, cl), "raw-f64-v2")
                                        if al_equal(xav_air_id(nth(1, cl)), "abi")
                                        else None
                                    )
                                    if (xav_list_len(cl) >= 3)
                                    else None
                                )
                                if al_equal(xav_air_id(head(cl)), "attr")
                                else None
                            ),
                            lambda: (xav_t2_conv_has_p(tail(cl), "raw-f64-v2") if al_equal(xav_air_id(head(cl)), "attrs") else None)
                        )
                        if pairp(cl)
                        else None
                    )),
                    nth(3, p)
                ),
                lambda: (
                    lambda nm:
                        (
                            lambda cf:
                                (
                                    xav_list_any_p(
                                        (lambda it: (
                                            (xav_t2_conv_has_p(tail(it), "raw-f64-v2") if al_equal(xav_air_id(head(it)), "attrs") else None)
                                            if pairp(it)
                                            else None
                                        )),
                                        cf
                                    )
                                    if pairp(cf)
                                    else None
                                )
                        )((None if (nm is None) else afns.get(nm)))
                )((xct_sym_name(head(nth(2, p))) if pairp(nth(2, p)) else None))
            )
            if al_truthy(is_c)
            else None
        )
        if al_truthy(t2):
            return True
        else:
            return xcb_has_tier2_call_insts(tail(forms), afns)

# Index of the first prologue instruction after the admitted entry label (allowing an optional leading entry
# alignment directive at index 0 matching `xcb-admit-mir-loop`, plus optional alignment directives after the label).
# local
def xcb_prol_start(iv, a64_p: bool) -> int:
    n = al_len(iv)
    i0 = (al_at(iv, 0) if (n > 0) else None)
    has_al = (
        (
            (
                al_eq(head(i0), sym("align32"))
                if al_truthy(a64_p)
                else (numberp(head(i0)) and (al_bool(al_num_eq(head(i0), 191)) or al_bool(al_num_eq(head(i0), 267))))
            )
            if (n > 1)
            else None
        )
        if pairp(i0)
        else None
    )
    eidx = (1 if al_truthy(has_al) else 0)
    eins = (al_at(iv, eidx) if (eidx < n) else None)
    eok = (
        (
            (
                al_eq(head(eins), sym("lbl"))
                if al_truthy(a64_p)
                else (numberp(head(eins)) and al_bool(al_num_eq(head(eins), 0)))
            )
            if al_num_eq(xav_list_len(eins), 2)
            else None
        )
        if pairp(eins)
        else None
    )
    if (not al_truthy(eok)):
        return -1
    else:
        return xcb_prol_skip_align(iv, al_wrap((eidx + 1)), al_wrap((eidx + 6)), n, a64_p)

# Skip up to 5 optional alignment directives immediately following the admitted entry label (`lim = start + 5`).
# local
def xcb_prol_skip_align(iv, i: int, lim: int, n: int, a64_p: bool) -> int:
    if ((i >= n) or (i >= lim)):
        return i
    else:
        ins = al_at(iv, i)
        if (pairp(ins) and
            al_truthy((
                (
                    al_eq(head(ins), sym("align32")) or
                    (al_eq(head(ins), sym("align16")) or al_eq(head(ins), sym("align")))
                )
                if al_truthy(a64_p)
                else (
                    numberp(head(ins)) and
                    (
                        al_bool(al_num_eq(head(ins), 51)) or
                        (al_bool(al_num_eq(head(ins), 191)) or al_bool(al_num_eq(head(ins), 267)))
                    )
                )
            ))):
            return xcb_prol_skip_align(iv, al_wrap((i + 1)), lim, n, a64_p)
        else:
            return i

# Verify the MIR function prologue's exact frame-record push (`stp-pre 29 30 31 -2` / `push rbp`) and stack
# reservation below `fp` relative to the admitted entry label, returning exact byte size or -1 (fail closed).
# local
def xcb_prol_frame_sz(iv, a64_p: bool) -> int:
    n = al_len(iv)
    p = xcb_prol_start(iv, a64_p)
    if ((p < 0) or (al_wrap((n - p)) < 2)):
        return -1
    elif al_truthy(a64_p):
        s1 = al_at(iv, p)
        s2 = al_at(iv, al_wrap((p + 1)))
        if (pairp(s1) and
            al_num_eq(xav_list_len(s1), 5) and
            al_eq(head(s1), sym("stp-pre")) and
            al_equal(nth(1, s1), 29) and
            al_equal(nth(2, s1), 30) and
            al_equal(nth(3, s1), 31) and
            al_equal(nth(4, s1), -2) and
            pairp(s2) and
            al_num_eq(xav_list_len(s2), 3) and
            al_eq(head(s2), sym("mov-rr")) and
            al_equal(nth(1, s2), 29) and
            al_equal(nth(2, s2), 31)):
            return xcb_prol_a64_loop(iv, al_wrap((p + 2)), al_wrap((p + 8)), n, 0)
        else:
            return -1
    else:
        s1 = al_at(iv, p)
        s2 = al_at(iv, al_wrap((p + 1)))
        if (pairp(s1) and
            al_num_eq(xav_list_len(s1), 2) and
            al_equal(nth(0, s1), 18) and
            al_equal(nth(1, s1), 5) and
            pairp(s2) and
            al_num_eq(xav_list_len(s2), 3) and
            al_equal(nth(0, s2), 1) and
            al_equal(nth(1, s2), 5) and
            al_equal(nth(2, s2), 4)):
            return xcb_prol_x64_loop(iv, al_wrap((p + 2)), al_wrap((p + 8)), n, 0)
        else:
            return -1

# Accumulate x86-64 prologue `push imm` (`op 20`) / `sub rsp, k` (`op 12`) reservation after `mov rbp, rsp`.
# local
def xcb_prol_x64_loop(iv, i: int, lim: int, n: int, acc: int) -> int:
    if ((i >= n) or (i > lim)):
        return acc
    else:
        ins = al_at(iv, i)
        if (pairp(ins) and al_equal(nth(0, ins), 20) and al_num_eq(xav_list_len(ins), 2)):
            return xcb_prol_x64_loop(iv, al_wrap((i + 1)), lim, n, al_wrap((acc + 8)))
        elif (pairp(ins) and
            al_equal(nth(0, ins), 12) and
            al_num_eq(xav_list_len(ins), 3) and
            al_equal(nth(1, ins), 4) and
            numberp(nth(2, ins)) and
            (nth(2, ins) >= 0)):
            return xcb_prol_x64_loop(iv, al_wrap((i + 1)), lim, n, al_wrap((acc + nth(2, ins))))
        else:
            return acc

# Accumulate AArch64 prologue `sub-i`/`sub-i12 sp, sp, k` reservation after `mov x29, sp`.
# local
def xcb_prol_a64_loop(iv, i: int, lim: int, n: int, acc: int) -> int:
    if ((i >= n) or (i > lim)):
        return acc
    else:
        ins = al_at(iv, i)
        if (pairp(ins) and
            al_eq(head(ins), sym("sub-i")) and
            al_num_eq(xav_list_len(ins), 4) and
            al_equal(nth(1, ins), 31) and
            al_equal(nth(2, ins), 31) and
            numberp(nth(3, ins)) and
            (nth(3, ins) >= 0)):
            return xcb_prol_a64_loop(iv, al_wrap((i + 1)), lim, n, al_wrap((acc + nth(3, ins))))
        elif (pairp(ins) and
            al_eq(head(ins), sym("sub-i12")) and
            al_num_eq(xav_list_len(ins), 4) and
            al_equal(nth(1, ins), 31) and
            al_equal(nth(2, ins), 31) and
            numberp(nth(3, ins)) and
            (nth(3, ins) >= 0)):
            return xcb_prol_a64_loop(iv, al_wrap((i + 1)), lim, n, al_wrap((acc + al_wrap((nth(3, ins) * 4096)))))
        else:
            return acc

# Build per-function `l.alloca` map `entry_sp_off -> exact_req_size` and `altop` boundary for `--ct-rt` MIR function `lbl`:
# verifies the MIR prologue's actual stack reservation equals `tot`, advances slots by exact 16B stride while storing
# exact requested `n` in `almap`, and returns `(values almap altop alerr)` failing closed on prologue/Tier-2 mismatch.
def xcb_build_alloca_map(c: XaiCfgMap, lbl: str, tot: int, iv):
    if (not al_truthy(c.get("rt-mode"))):
        return (None, None, None)
    else:
        fname = c.get("mnames").get(lbl)
        afns = c.get("afns")
        afn = (afns.get(fname) if stringp(fname) else None)
        sizes = (
            xcb_scan_alloca_blks(tail(tail(tail(afn))), None)
            if (pairp(afn) and (xav_list_len(afn) >= 4))
            else None
        )
        if (sizes is None):
            return (None, None, None)
        else:
            a64_p = al_equal(c.get("arch"), "a64")
            prol = xcb_prol_frame_sz(iv, a64_p)
            if ((tot <= 0) or (not al_num_eq(prol, tot))):
                return (None, None, ("[B] " + fname + ": MIR prologue reservation (" + str(prol) + ") mismatches frame metadata (" + str(tot) + ") for l.alloca partition (fail closed)"))
            elif al_truthy(xcb_has_tier2_call_blks(tail(tail(tail(afn))), afns)):
                return (None, None, ("[B] " + fname + ": Tier-2 raw-f64-v2 call combined with l.alloca in --ct-rt is unsupported (fail closed)"))
            else:
                fp_off = (-16 if al_truthy(a64_p) else -8)
                base = al_wrap((fp_off - tot))
                am, atop = xcb_build_alloca_loop(sizes, base, fp_off, {})
                if (am is None):
                    return (None, None, ("[B] " + fname + ": l.alloca total size exceeds MIR frame below fp (fail closed)"))
                else:
                    return (am, atop, None)

# Accumulate `(lo -> exact_req_size)` entries advancing `cur` by 16-byte aligned stride; fails closed (`nil`) if > `fp-off`.
# local
def xcb_build_alloca_loop(sizes: list[Any], cur: int, fp_off: int, m: XctAmap):
    if (sizes is None):
        if (cur <= fp_off):
            return (m, cur)
        else:
            return (None, None)
    else:
        p = head(sizes)
        req = head(p)
        stride = tail(p)
        return xcb_build_alloca_loop(tail(sizes), al_wrap((cur + stride)), fp_off, map_put(m, cur, req))

# Check whether computing `so + disp` into a non-SP register in `--ct-rt` mode materializes an exact `l.alloca`
# buffer base from `c["almap"]`: returns `(values c av)` when matched, else `(values c nil)`.
# Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
def xcb_try_alloca_mat(c: XaiCfgMap, base, disp: int):
    almap = c.get("almap")
    so = xct_so(base)
    if ((almap is None) or (so is None)):
        return (c, None)
    else:
        eff = xcb_fx_add(so, disp)
        sz = (None if (eff is None) else almap.get(eff))
        if (sz is None):
            return (c, None)
        else:
            fn = c.get("fn")
            id = ("al:" + fn + "@" + str(eff))
            c0 = xct_rg_put(c, id, True, True, None, "obj")
            c1 = (xct_fld_kill(c0, id) if al_truthy(xct_fn_rec_p(c0, fn)) else xct_fld_init(c0, id, {}))
            c2 = map_put(map_put(c1, "alsz", map_put(al_map_get_or(c1, "alsz", {}), id, sz)), "alown", map_put(al_map_get_or(c1, "alown", {}), id, fn))
            return (c2, xct_with_po(xct_mk(None, 0, 0, None, None, map_put({}, id, True), None), 0))

# Sound bounds check on an access `[ab + disp (+ ix*sc)]` of width `w` when `ids` includes any `al:...` region.
# Evaluates raw `raw-orel` (before `xct-orel-w`) and indexed offsets: returns `(values oerr widen-p)` where `oerr`
# flags a provably out-of-bounds constant access and `widen-p` flags an unproved dynamic/indexed access that must
# conservatively widen across all `al:...` regions and active stack slots.
def xcb_alloca_access_check(c: XaiCfgMap, ids: XaiStrList, ab, ix: int, ixv, sc: int, disp: int, raw_orel, w: int):
    alsz = c.get("alsz")
    if ((alsz is None) or (not al_truthy(xav_list_any_p((lambda id: al_bool((id in alsz))), ids)))):
        return (None, None)
    elif ((not al_truthy(fixnump(w))) or (w <= 0) or (w > 65536)):
        return ("invalid access width on l.alloca region (fail closed)", True)
    else:
        po = xct_po(ab)
        exact_off = (raw_orel if ((ix < 0) and numberp(raw_orel)) else ((
            lambda k:
                (
                    lambda p1:
                        (
                            None
                            if ((p1 is None) or (k < -67108864) or (k > 67108864))
                            else xcb_fx_add(p1, al_wrap((k * sc)))
                        )
                )(xcb_fx_add(po, disp))
        )(xct_ko(ixv)) if ((ix >= 0) and
            numberp(po) and
            (sc >= 0) and
            (sc <= 1024) and
            (not (ixv is None)) and
            al_truthy(xct_known_p(ixv))) else None))
        bnd_hi = (None if (not (exact_off is None)) else (xcb_fx_add(tail(raw_orel), w) if ((ix < 0) and pairp(raw_orel) and numberp(tail(raw_orel)) and (head(raw_orel) >= 0)) else ((
            lambda lo1:
                (
                    lambda hi1:
                        (
                            lambda sw:
                                (
                                    xcb_fx_add(hi1, sw)
                                    if ((not (lo1 is None)) and (lo1 >= 0) and (not (hi1 is None)) and (not (sw is None)))
                                    else None
                                )
                        )(xcb_fx_add(al_wrap((xct_max_of(ixv) * sc)), w))
                )(xcb_fx_add(xct_po_ub(po), disp))
        )(xcb_fx_add(xct_po_lb(po), disp)) if ((ix >= 0) and
            numberp(xct_po_lb(po)) and
            numberp(xct_po_ub(po)) and
            (sc >= 0) and
            (sc <= 1024) and
            (not (ixv is None)) and
            al_truthy(xct_nn(ixv)) and
            numberp(xct_max_of(ixv)) and
            (xct_max_of(ixv) <= 67108864)) else None)))
        return xcb_alloca_chk_ids(alsz, ids, exact_off, bnd_hi, w, None, None)

# Fold helper for `xcb-alloca-access-check` over `ids`: `(values oerr widen-p)`.
# local
def xcb_alloca_chk_ids(alsz, ids: XaiStrList, exact_off, bnd_hi, w: int, oerr, widen: bool):
    if (ids is None):
        return (oerr, widen)
    else:
        id = head(ids)
        sz = alsz.get(id)
        if (not numberp(sz)):
            return xcb_alloca_chk_ids(alsz, tail(ids), exact_off, bnd_hi, w, oerr, widen)
        elif numberp(exact_off):
            eend = xcb_fx_add(exact_off, w)
            if ((exact_off < 0) or (eend is None) or (eend > sz)):
                return (("out-of-bounds access [" + str(exact_off) + ".." + str((exact_off if (eend is None) else eend)) + ") on l.alloca region " + id + " (size " + str(sz) + ") (fail closed)"), True)
            else:
                return xcb_alloca_chk_ids(alsz, tail(ids), exact_off, bnd_hi, w, oerr, widen)
        elif (numberp(bnd_hi) and (bnd_hi <= sz)):
            return xcb_alloca_chk_ids(alsz, tail(ids), exact_off, bnd_hi, w, oerr, widen)
        else:
            return xcb_alloca_chk_ids(alsz, tail(ids), exact_off, bnd_hi, w, oerr, True)

# Return all `al:...` region ids in `c["alsz"]` appended onto `ids` (for conservative dynamic-offset widening).
def xcb_alloca_all_ids(c: XaiCfgMap, ids: XaiStrList) -> XaiStrList:
    alsz = c.get("alsz")
    if (alsz is None):
        return ids
    else:
        return append(map_keys(alsz), ids)

# True when any tracked active stack slot in `st` holds a secret value (used when widening an unproved dynamic `al:` load).
def xcb_any_stack_sec_p(st) -> bool:
    return xav_list_any_p((lambda a: xct_s((al_at(st, 2)).get(a))), map_keys(al_at(st, 2)))

# Fail-closed disjointness check on a direct stack access `[off, off + w)` in a function with `l.alloca` buffers.
def xcb_alloca_spill_err(c: XaiCfgMap, off: int, w: int) -> str | None:
    altop = c.get("altop")
    if (numberp(altop) and (off < altop)):
        return ("direct stack spill [" + str(off) + ".." + str(al_wrap((off + w))) + ") overlaps l.alloca area below " + str(altop) + " (fail closed)")
    else:
        return None

# Level B x86-64 MIR transfer for opcodes 54 (`rep movsb`), 55 (`rep movsq`), and 73 (`lock xchg [b+disp], r`).
def xcb_step_zc_ops(c: XaiCfgMap, st, ins, idx: int):
    op = nth(0, ins)
    al = xav_list_len(ins)
    if (al_num_eq(op, 54) or al_num_eq(op, 55)):
        if (not al_num_eq(al, 1)):
            return (xct_viol(c, (xcb_where(c, idx) + ": malformed rep movs arity (fail closed)")), st, 3, None)
        else:
            dv = xcb_reg(st, 7)
            sv = xcb_reg(st, 6)
            cv = xcb_reg(st, 1)
            step = (8 if al_num_eq(op, 55) else 1)
            nbytes = (al_wrap((xct_ko(cv) * step)) if (al_truthy(xct_known_p(cv)) and (xct_ko(cv) >= 0) and (xct_ko(cv) <= 67108864)) else (al_wrap((xct_max_of(cv) * step)) if (al_truthy(xct_nn(cv)) and numberp(xct_max_of(cv)) and (xct_max_of(cv) <= 67108864)) else None))
            where = xcb_where(c, idx)
            c1 = xct_need_pub(
                xct_need_pub(
                    xct_need_pub(c, dv, "destination pointer in rep movs", where),
                    sv,
                    "source pointer in rep movs",
                    where
                ),
                cv,
                "count in rep movs",
                where
            )
            tc_hit = al_or(xca_tc_p(dv), lambda: xca_tc_p(sv))
            d_ae = xct_zc_buf_alloca_err(c1, dv, nbytes, "destination", "rep movs")
            s_ae = xct_zc_buf_alloca_err(c1, sv, nbytes, "source", "rep movs")
            c2 = (xct_viol(c1, (where + ": rep movs through TCB pointer (fail closed)")) if al_truthy(tc_hit) else (xct_viol(c1, (where + ": rep movs into unpartitioned stack frame (fail closed)")) if (not (xct_so(dv) is None)) else (xct_viol(c1, (where + ": rep movs from unpartitioned stack frame (fail closed)")) if (not (xct_so(sv) is None)) else (xct_viol(c1, (where + ": " + d_ae)) if (not (d_ae is None)) else (xct_viol(c1, (where + ": " + s_ae)) if (not (s_ae is None)) else c1)))))
            rs0, _rfx = xct_rg_read_loop(
    c2,
    (xct_base_ids(sv) if (s_ae is None) else xcb_alloca_all_ids(c2, xct_base_ids(sv))),
    None,
    None,
    True
)
            rs = (rs0 if al_truthy(rs0) else (xcb_any_stack_sec_p(st) if (not (s_ae is None)) else None))
            dids0 = xct_base_ids(dv)
            unk_d = (
                tc_hit
                if al_truthy(tc_hit)
                else (True if (not (d_ae is None)) else xav_list_any_p((lambda id: al_equal(id, "unk")), dids0))
            )
            dids = (cons("unk", xcb_alloca_all_ids(c2, dids0)) if (not (d_ae is None)) else (cons("unk", dids0) if al_truthy(tc_hit) else dids0))
            c3 = xct_rg_write_loop(c2, dids, None, rs, None)
            ndv = xct_mk(xct_s(dv), 0, 0, None, None, xct_mem_rs(dv), None)
            nsv = xct_mk(xct_s(sv), 0, 0, None, None, xct_mem_rs(sv), None)
            st1 = xcb_set(xcb_set(xcb_set(st, 1, xct_const(0)), 7, ndv), 6, nsv)
            if al_truthy(unk_d):
                c4, st4 = xcb_unk_store(c3, st1, xct_mk(rs, 0, 0, None, None, xct_unk_rs(), None))
                return (c4, st4, 0, None)
            else:
                return (c3, st1, 0, None)
    elif al_num_eq(op, 73):
        if (not (al_num_eq(al, 4) and
            al_truthy(xav_reg_ok_p(nth(1, ins))) and
            al_truthy(xav_i32_ok_p(nth(2, ins))) and
            al_truthy(xav_reg_ok_p(nth(3, ins))))):
            return (xct_viol(c, (xcb_where(c, idx) + ": invalid operand in lock xchg (fail closed)")), st, 3, None)
        else:
            b = nth(1, ins)
            disp = nth(2, ins)
            r = nth(3, ins)
            c1, old = xcb_load(c, st, b, -1, disp, 8, None, idx)
            c2, st2 = xcb_store(c1, st, b, -1, disp, 8, xcb_reg(st, r), idx)
            return (c2, xcb_set_vn(st2, r, old, xcb_fresh(idx)), 0, None)
    else:
        return (xct_viol(c, (xcb_where(c, idx) + ": unmodeled MIR opcode " + str(op) + " (fail closed)")), st, 3, None)

# Level B external C probe call (`getenv`, `getauxval`) in `--ct-rt` mode only (x86-64 / AArch64): `(values c st-or-nil)`.
def xcb_rt_ext_call(c: XaiCfgMap, st, name: str, idx: int, a64_p: bool):
    where = xcb_where(c, idx)
    args = (xca_arg_avs(st) if al_truthy(a64_p) else xcb_arg_avs(st))
    c2, r, handled = xct_rt_ext_probe_apply(c, name, args, where)
    if (not al_truthy(handled)):
        return (c2, None)
    elif al_truthy(a64_p):
        return (c2, xcb_drop_sv(
            xcb_kill_below_sp(
                xcb_drop_tc_words(xcb_set_flags(xcb_set(xcb_set(xca_clobber(st, 0), 0, r), 30, xct_pub()), True, None)),
                xca_sp(st)
            )
        ))
    else:
        st2 = xcb_clobber(xcb_clobber(xcb_drop_tc_words(st), 4039, 0, 0), 65535, 16, 0)
        return (c2, xcb_drop_sv(xcb_kill_below_sp(xcb_set_flags(xcb_set(st2, 0, r), True, None), xcb_sp(st2))))

