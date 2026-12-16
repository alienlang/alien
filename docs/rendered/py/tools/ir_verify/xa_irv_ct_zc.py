# [Alien pure view (python) | 143 fns, 0 structs | 0 effectful]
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

# True when an override map entry is an explicit borrowed-span declaration `('span kind cap)`.
def xct_span_entry_p(v) -> bool:
    return (pairp(v) and al_eq(head(v), sym("span")))

# Parse `<p|P>=<cap-idx>` at offset `i` of spec string `s` for pointer index `acc`: `(cons ('span kind cap) next)` or `'bad`.
def xct_parse_span_cap(s: str, i: int, acc: int):
    k = xct_suffix_kind(al_at(s, i))
    e = xct_digits_end(s, al_wrap((i + 2)))
    if (stringp(k) and
        (e > al_wrap((i + 2))) and
        (al_wrap((e - al_wrap((i + 2)))) <= 6) and
        (al_num_eq(e, al_len(s)) or al_num_eq(al_at(s, e), 44))):
        cap = xct_digits_val(s, al_wrap((i + 2)), e, 0)
        if al_num_eq(cap, acc):
            return sym("bad")
        else:
            return cons([sym("span"), k, cap], e)
    else:
        return sym("bad")

# Validate explicit borrowed-span preconditions in `ovr`: each `('span kind cap)` target must be unique and not in `idxs`/`ovr`.
def xct_span_ovr_ok_p(idxs: list[Any], ovr: XctAmap) -> bool:
    return head(xav_list_fold(
        (lambda st, k: (
            st
            if (not al_truthy(head(st)))
            else (
                lambda v:
                    (
                        (
                            lambda cap:
                                (
                                    cons(None, tail(st))
                                    if (al_num_eq(cap, k) or
                                        (cap in tail(st)) or
                                        (cap in ovr) or
                                        al_truthy(xav_list_any_p((lambda j: al_bool(al_num_eq(j, cap))), idxs)))
                                    else cons(True, map_put(tail(st), cap, True))
                                )
                        )(nth(2, v))
                        if al_truthy(xct_span_entry_p(v))
                        else st
                    )
            )(ovr.get(k))
        )),
        cons(True, {}),
        map_keys(ovr)
    ))

# Validate every explicit `('span kind cap)` declaration against parameter `kinds`, `idxs`, and `ovr`.
# Returns an explicit spec error string on any out-of-range, duplicate, secret, or non-fixnum span binding, or nil.
def xct_span_bind_err(name: str, kinds: XaiStrList, idxs: list[Any], ovr: XctAmap) -> str | None:
    n = xav_list_len(kinds)
    return head(xav_list_fold(
        (lambda st, i: (
            st
            if (not (head(st) is None))
            else (
                lambda oi:
                    (
                        st
                        if (not al_truthy(xct_span_entry_p(oi)))
                        else (
                            lambda cap:
                                (
                                    lambda ki:
                                        (
                                            lambda kc:
                                                (
                                                    lambda err:
                                                        (cons(None, map_put(tail(st), cap, True)) if (err is None) else cons(err, tail(st)))
                                                )(((name + ": invalid borrowed-span pointer index " + str(i) + " out of range (arity " + str(n) + ")") if ((i < 0) or (i >= n)) else ((name + ": invalid borrowed-span capacity index " + str(cap) + " out of range (arity " + str(n) + ")") if ((cap < 0) or (cap >= n)) else ((name + ": invalid borrowed-span self-capacity on parameter " + str(i)) if al_num_eq(cap, i) else ((name + ": duplicate borrowed-span capacity parameter " + str(cap)) if (cap in tail(st)) else ((name + ": invalid borrowed-span capacity parameter " + str(cap) + " is secret or overridden") if ((cap in ovr) or al_truthy(xav_list_any_p((lambda j: al_bool(al_num_eq(j, cap))), idxs))) else ((name + ": invalid borrowed-span pointer parameter " + str(i) + " (expected boxed fix/val, got " + ki + ")") if (not (al_equal(ki, "fix") or al_equal(ki, "val"))) else ((name + ": invalid borrowed-span capacity parameter " + str(cap) + " (expected boxed fixnum, got " + kc + ")") if (not al_equal(kc, "fix")) else None))))))))
                                        )((nth(cap, kinds) if ((cap >= 0) and (cap < n)) else ""))
                                )((nth(i, kinds) if ((i >= 0) and (i < n)) else ""))
                        )(nth(2, oi))
                    )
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

# Build `(cons ptr-ok cap->pid)` maps from explicit `('span kind cap)` preconditions validated against AIR parameter `kinds`.
# local
def xct_span_bind_maps(kinds: XaiStrList, idxs: list[Any], ovr: XctAmap):
    n = xav_list_len(kinds)
    return xav_list_fold(
        (lambda st, i: (
            lambda oi:
                (
                    (
                        lambda cap:
                            (
                                lambda ki:
                                    (
                                        lambda kc:
                                            (
                                                lambda ok:
                                                    (
                                                        cons(map_put(head(st), i, True), map_put(tail(st), cap, ("arg" + str(i))))
                                                        if al_truthy(ok)
                                                        else st
                                                    )
                                            )((
                                                    (al_equal(ki, "fix") or al_equal(ki, "val")) and
                                                    (
                                                        al_equal(kc, "fix") and
                                                        (
                                                            al_bool((not (cap in ovr))) and
                                                            al_bool((not al_truthy(xav_list_any_p((lambda j: al_bool(al_num_eq(j, cap))), idxs))))
                                                        )
                                                    )
                                                ))
                                    )((nth(cap, kinds) if ((cap >= 0) and (cap < n)) else ""))
                            )((nth(i, kinds) if ((i >= 0) and (i < n)) else ""))
                    )(nth(2, oi))
                    if (pairp(oi) and al_eq(head(oi), sym("span")))
                    else st
                )
        )(ovr.get(i))),
        cons({}, {}),
        map_keys(ovr)
    )

# Build entry argument values, stamping `"p:arg<i>"` and `"c:arg<i>"` ONLY for explicit `p=<cap>`/`P=<cap>`
# borrowed-span preconditions (never inferring borrowed capacity from bare parameter adjacency).
def xct_entry_args_zc(c: XaiCfgMap, kinds: XaiStrList, i: int, idxs: list[Any], ovr: XctAmap, prev_id, acc: list[Any]):
    bm = (xct_span_bind_maps(kinds, idxs, ovr) if (prev_id is None) else prev_id)
    return xct_entry_args_zc_loop(c, kinds, i, idxs, ovr, head(bm), tail(bm), acc)

# Tail loop of `xct-entry-args-zc` applying validated explicit `(pok, c2p)` borrowed-span bindings.
# local
def xct_entry_args_zc_loop(c: XaiCfgMap, kinds: XaiStrList, i: int, idxs: list[Any], ovr: XctAmap, pok: XctAmap, c2p: XctAmap, acc: list[Any]):
    if (kinds is None):
        return (c, reverse(acc))
    else:
        ki = head(kinds)
        oi = ovr.get(i)
        span_p = (pairp(oi) and al_eq(head(oi), sym("span")))
        k = (nth(1, oi) if al_truthy(span_p) else (ki if (oi is None) else oi))
        sec = xav_list_any_p((lambda j: al_bool(al_num_eq(j, i))), idxs)
        c2, av0 = xct_entry_arg(c, k, i, sec)
        av = (map_put(av0, 13, ("p:arg" + str(i))) if (al_truthy(span_p) and (i in pok)) else (map_put(av0, 13, ("c:" + c2p.get(i))) if (i in c2p) else av0))
        return xct_entry_args_zc_loop(c2, tail(kinds), al_wrap((i + 1)), idxs, ovr, pok, c2p, cons(av, acc))

# Return the set of functions in call graph `adj` (`fn -> (list callee)`) lying on any directed cycle (`u ->+ u`).
# local
def xct_cg_rec_fns(adj: XctAmap) -> XctAmap:
    return xav_list_fold(
        (lambda acc, u: (map_put(acc, u, True) if al_truthy(xct_cg_reaches_p(adj, u, adj.get(u), {})) else acc)),
        {},
        map_keys(adj)
    )

# True when `want` is reachable from worklist `wl` in call graph `adj` (BFS/DFS with visited map `vis`).
# local
def xct_cg_reaches_p(adj: XctAmap, want: str, wl: list[Any], vis: XctAmap) -> bool:
    if (wl is None):
        return None
    else:
        v = head(wl)
        if al_equal(v, want):
            return True
        elif (v in vis):
            return xct_cg_reaches_p(adj, want, tail(wl), vis)
        else:
            return xct_cg_reaches_p(adj, want, xav_append_fast(al_map_get_or(adj, v, None), tail(wl)), map_put(vis, v, True))

# Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` before memoized rounds.
def xct_precompute_rec_fns(fns: XaiCfgMap, rt_mode: bool) -> XctAmap:
    adj = xav_list_fold(
        (lambda acc, fn: (
            lambda f:
                (
                    lambda bs:
                        map_put(acc, fn, map_keys(xct_air_cg_blks(bs, fns, rt_mode, {})))
                )((tail(tail(tail(f))) if (pairp(f) and (xav_list_len(f) >= 4)) else None))
        )(fns.get(fn))),
        {},
        map_keys(fns)
    )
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

# Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns`.
def xcb_precompute_rec_fns(mfns: XaiCfgMap, a64_p: bool) -> XctAmap:
    adj = xav_list_fold(
        (lambda acc, lbl: (
            lambda ent:
                (
                    lambda insts:
                        map_put(acc, lbl, map_keys(xcb_mir_cg_insts(insts, mfns, a64_p, {})))
                )((nth(4, ent) if (pairp(ent) and (xav_list_len(ent) >= 5)) else None))
        )(mfns.get(lbl))),
        {},
        map_keys(mfns)
    )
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

# Resolve the unique highest-priority MIR label matching AIR name `by-air`: `(values lbl err)`, rejecting ties.
def xcb_resolve_mir_lbl(mfns: XaiCfgMap, mnames: XaiCfgMap, labels: list[Any], by_air: str, all_in_fns: bool):
    return xcb_resolve_mir_lbl_loop(mfns, mnames, labels, by_air, all_in_fns, 0, None, None)

# Pick the unique MIR label for `want`/`by-air`: an AIR request (`by-air` non-nil) requires a priority >= 1 match
# from `xcb-resolve-mir-lbl` (never falling back to a priority-0 raw MIR label under an AIR signature; if `want`
# carries an explicit conflicting/unresolved `(air-fn ...)` tag, surface its exact tag error with `lbl = nil`).
def xcb_pick_mir_lbl(fns: XaiCfgMap, mfns: XaiCfgMap, mnames: XaiCfgMap, labels: list[Any], by_air, want: str, exact_p: bool, all_in_fns: bool):
    if (not (by_air is None)):
        rl, re = xcb_resolve_mir_lbl(mfns, mnames, labels, by_air, all_in_fns)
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

# Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots).
def xct_di_inter(a, b):
    if (a is None):
        return b
    elif (b is None):
        return a
    else:
        return xav_list_fold((lambda acc, k: (map_put(acc, k, True) if (k in b) else acc)), {}, map_keys(a))

# Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`).
def xct_di_union(dst, src) -> XctAmap:
    d = (dst if mapp(dst) else {})
    if (not mapp(src)):
        return d
    else:
        return xav_list_fold((lambda acc, k: map_put(acc, k, True)), d, map_keys(src))

# Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map).
def xct_di_only(fm) -> XctAmap:
    if (not mapp(fm)):
        return {}
    else:
        return xav_list_fold(
            (lambda acc, k: (map_put(acc, k, True) if al_truthy(xav_str_starts_with_p(k, "di:")) else acc)),
            {},
            map_keys(fm)
        )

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

# Join two object positions: equal values stay unchanged, negative lowers widen to nil, distinct exact integers widen
# to `(lo)`, and non-negative finite intervals `<= 4096` merge to `(lo . hi)` so streaming loops converge in 1 step.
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
        elif (numberp(a) and numberp(b)):
            return [lo]
        elif (numberp(ua) and numberp(ub)):
            hi = (ua if (ua > ub) else ub)
            if (hi <= 4096):
                return cons(lo, hi)
            else:
                return [lo]
        else:
            return [lo]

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

# Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom).
def xct_di_ser(m) -> str:
    if (m is None):
        return "_"
    elif al_eq(m, sym("bot")):
        return "!"
    else:
        return xav_list_fold((lambda acc, k: (acc + ";" + k)), "", map_keys(m))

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
                al_num_eq(op, 163) or
                al_num_eq(op, 266) or
                al_num_eq(op, 279) or
                al_num_eq(op, 280) or
                al_num_eq(op, 281)) and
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
                        xav_list_all_p(
                            (lambda id: (
                                al_bool((not al_equal(id, "unk"))) and
                                (
                                    al_bool((not al_equal(id, "tcb"))) and
                                    (
                                        (al_bool((alsz is None)) or al_bool((not (id in alsz)))) and
                                        al_equal(al_at(xct_rg_get(c, id), 3), "rawbuf")
                                    )
                                )
                            )),
                            map_keys(rs)
                        )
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
                                                        (al_bool(al_num_eq(xav_list_len(map_keys(rs)), 1)) and al_bool((id in rs)))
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

# True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
# entry borrowed-buffer parameter pair (proven disjoint from saved-LR slot `entry_sp - 8` and every Alien frame).
def xcb_zc_ffi_disjoint_p(c: XaiCfgMap, name: str, args: list[Any]) -> bool:
    if al_equal(name, "rt_ffi_zc_sha256"):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 2), xct_arg(args, 3))
    elif (al_equal(name, "rt_ffi_zc_hmac_sha256") or al_equal(name, "rt_ffi_zc_chacha20_hp_mask")):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 4), xct_arg(args, 5))
    elif al_equal(name, "rt_ffi_zc_chacha20_block"):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 5), xct_arg(args, 6))
    elif al_equal(name, "rt_ffi_zc_chacha20_xor"):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 7), xct_arg(args, 8))
    elif al_truthy(xav_str_ends_with_p(name, "_seal")):
        return (
            xcb_zc_ffi_span_ok_p(c, xct_arg(args, 10), xct_arg(args, 11))
            if al_truthy(xcb_zc_ffi_span_ok_p(c, xct_arg(args, 8), xct_arg(args, 9)))
            else None
        )
    elif al_truthy(xav_str_ends_with_p(name, "_open")):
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

# True when `fn` is one of the 5 audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
# single `--ct-leaf`-audited MAC verdict branch.
# local
def xct_zc_hw_open_owner_p(fn: str) -> bool:
    return (
        al_equal(fn, "rt_zc_aes_gcm_open_k") or
        (
            al_equal(fn, "rt_zc_aes128_gcm_open_ctx") or
            (
                al_equal(fn, "rt_zc_aes256_gcm_open_ctx") or
                (al_equal(fn, "rt_zc_cc_aead_hw") or al_equal(fn, "rt_zc_chacha20_poly1305_open_ctx"))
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

# Exact CT summary for the `--ct-leaf`-audited GCM and ChaCha20-Poly1305 HW leaves in `--ct-rt` mode only.
# Validates `ctx`, `outp`, `tagp`, and all input spans (`kp`, `np`, `ap`, `inp`) against `l.alloca` sizes.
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
            dec_known = (
                (al_bool(al_num_eq(xct_ko(isdec), 0)) or al_bool(al_num_eq(xct_ko(isdec), 1)))
                if al_truthy(xct_known_p(isdec))
                else None
            )
            fast_ok = (
                (
                    (
                        (
                            (
                                (al_bool(al_num_eq(xct_ko(wm.get(104)), 0)) if al_truthy(xct_known_p(wm.get(104))) else None)
                                if al_num_eq(xct_ko(wm.get(96)), 0)
                                else None
                            )
                            if al_truthy(xct_known_p(wm.get(96)))
                            else None
                        )
                        if al_num_eq(xct_ko(wm.get(88)), 0)
                        else None
                    )
                    if al_truthy(xct_known_p(wm.get(88)))
                    else None
                )
                if al_truthy(gcm_p)
                else (al_bool(al_num_eq(xct_ko(wm.get(72)), 0)) if al_truthy(xct_known_p(wm.get(72))) else None)
            )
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
                if al_truthy(fast_ok)
                else xct_viol(
                    c4a,
                    (where + ": non-zero auxiliary ctx slot outside exact ZC fast path in " + name + " (fail closed)")
                )
            )
            klen = (16 if al_equal(name, "rt_aead_aes128_gcm_hw") else 32)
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
                if al_truthy(xct_zc_span_bound_p(kp, klen))
                else None
            )
            dst_ae = al_or(
                xct_zc_buf_alloca_err(c4, outp, in_n, "out", name),
                lambda: xct_zc_buf_alloca_err(c4, tagp, 16, "tag", name)
            )
            src_ae = al_or(
                xct_zc_buf_alloca_err(c4, kp, klen, "key", name),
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
            in_ids0 = append(
                xct_base_ids(kp),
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
            open_only = (al_bool(al_num_eq(xct_ko(isdec), 1)) if al_truthy(dec_known) else None)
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

# Record a raw-pointer secret write from `rt_ffi_zc_*`: kills `fld` and taints all regions in `store` (skipping
# `"tcb"` only when `disj` proves TCB-disjoint output spans); otherwise marks `"tcb"`, `"unkdhdr"`, and `"unkst"`.
# local
def xct_zc_ffi_taint_mem(c: XaiCfgMap, disj: bool) -> XaiCfgMap:
    c1 = xav_list_fold((lambda acc, id: xct_fld_kill(acc, id)), c, map_keys(c.get("fld")))
    c2 = xav_list_fold(
        (lambda acc, id: (
            acc
            if (al_truthy(disj) and al_equal(id, "tcb"))
            else (
                lambda k:
                    xct_rg_put(xct_mark_dhdr(acc, id), id, True, True, None, k)
            )(("rawbuf" if al_equal(al_at(xct_rg_get(acc, id), 3), "rawbuf") else "obj"))
        )),
        c1,
        map_keys(c1.get("store"))
    )
    if al_truthy(disj):
        return c2
    else:
        c3 = xct_rg_put(c2, "tcb", True, True, None, "obj")
        c4 = (
            c3
            if al_truthy(c3.get("unkdhdr"))
            else map_put(map_put(c3, "unkdhdr", True), "sver", al_wrap((al_map_get_or(c3, "sver", 0) + 1)))
        )
        if al_truthy(c4.get("unkst")):
            return c4
        else:
            return map_put(map_put(c4, "unkst", True), "sver", al_wrap((al_map_get_or(c4, "sver", 0) + 1)))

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

# Exact CT summary for the 11 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`): requires all boxed arguments
# public, taints memory (including `"tcb"`/`"unkst"` unless output spans are proven TCB-disjoint), and taints `*_open`.
def xct_rt_zc_ffi(c: XaiCfgMap, name: str, args: list[Any], where: str):
    n = (4 if al_equal(name, "rt_ffi_zc_sha256") else (6 if (al_equal(name, "rt_ffi_zc_hmac_sha256") or al_equal(name, "rt_ffi_zc_chacha20_hp_mask")) else (7 if al_equal(name, "rt_ffi_zc_chacha20_block") else (9 if al_equal(name, "rt_ffi_zc_chacha20_xor") else 12))))
    enough_p = al_bool((xav_list_len(args) >= n))
    c1 = (
        xct_viol(c, (where + ": missing arguments to " + name + " (fail closed)"))
        if (not al_truthy(enough_p))
        else xct_rt_zc_ffi_chk(c, args, 0, n, name, where)
    )
    has_tc = xav_list_any_p((lambda a: xca_tc_p(a)), args)
    disj = (
        (xcb_zc_ffi_disjoint_p(c1, name, args) if (not al_truthy(has_tc)) else None)
        if al_truthy(enough_p)
        else None
    )
    c2 = xct_zc_ffi_taint_mem(c1, disj)
    open_p = xav_str_ends_with_p(name, "_open")
    sec_ret = (al_bool((not al_truthy(xct_declass_p(c, c.get("fn"))))) if al_truthy(open_p) else None)
    return (c2, xct_fixnum_av(sec_ret))

# True when argument index `i` of an `n`-arg `rt_ffi_zc_*` wrapper is a borrowed raw-buffer pointer position.
# local
def xct_zc_ffi_ptr_pos_p(n: int, i: int) -> bool:
    if (al_num_eq(n, 7) or al_num_eq(n, 9)):
        return (al_bool(al_num_eq(i, 0)) or (al_bool((i >= 3)) and al_bool(al_num_eq((i & 1), 1))))
    else:
        return al_bool(al_num_eq((i & 1), 0))

# Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no secret pointer targets or raw stack pointers.
# local
def xct_rt_zc_ffi_chk(c: XaiCfgMap, args: list[Any], i: int, n: int, name: str, where: str) -> XaiCfgMap:
    if (i >= n):
        return c
    else:
        v = xct_arg(args, i)
        c1 = xct_need_pub(c, v, ("argument #" + str(i) + " passed to " + name), where)
        c2 = (xct_viol(
            c1,
            (where + ": raw stack pointer argument #" + str(i) + " passed to " + name + " (fail closed)")
        ) if (not (xct_so(v) is None)) else (xct_viol(
            c1,
            (where + ": argument #" + str(i) + " reaching secret heap data passed to " + name + " (fail closed)")
        ) if (al_truthy(xct_reach_secret_p(c1, v)) and
            (not (al_truthy(xct_zc_ffi_ptr_pos_p(n, i)) and al_truthy(xct_zc_rawbuf_ptr_p(c1, v))))) else c1))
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
        al_equal(kind, "sslot-quic-open") or
        al_equal(kind, "zc-ffi-cc7")):
        if (nreg < 7):
            return al_wrap((7 - nreg))
        else:
            return 0
    elif al_equal(kind, "zc-ffi-cc9"):
        return al_wrap((9 - nreg))
    elif al_equal(kind, "zc-ffi-aead"):
        return al_wrap((12 - nreg))
    else:
        return 0

# Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc`: `(values c args)`.
def xcb_rt_load_extra(c: XaiCfgMap, st, i: int, k: int, where: str, acc: list[Any]):
    if (i >= k):
        return (c, xav_append_fast(acc, None))
    else:
        c1, v = xcb_tc_path_load(c, st, al_wrap((512 + al_wrap((8 * i)))), where)
        return xcb_rt_load_extra(c1, st, al_wrap((i + 1)), k, where, xav_append_fast(acc, [v]))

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

# Extract 10-bit Level B flag status word from slot 4 of `fl` (bits 0..5 = SDM definedness `fu`,
# bits 6..9 = 4-bit per-flag secret taint `ft` for CF/ZF/OF/SF+PF); defaults to `(if (at fl 0) 960 0)`.
def xcb_flags_fu(fl) -> int:
    if (vecp(fl) and (al_len(fl) > 4) and al_truthy(fixnump(al_at(fl, 4)))):
        return al_at(fl, 4)
    elif al_truthy(al_at(fl, 0)):
        return 960
    else:
        return 0

# 4-bit EFLAGS read mask for canonical x86-64 condition code `cc` (bit 0=CF, 1=ZF, 2=OF, 3=SF/PF).
# local
def xcb_cc_mask(cc: str) -> int:
    if (al_equal(cc, "b") or al_equal(cc, "ae")):
        return 1
    elif (al_equal(cc, "e") or al_equal(cc, "ne")):
        return 2
    elif (al_equal(cc, "be") or al_equal(cc, "a")):
        return 3
    elif (al_equal(cc, "o") or al_equal(cc, "no")):
        return 4
    elif (al_equal(cc, "l") or al_equal(cc, "ge")):
        return 12
    elif (al_equal(cc, "le") or al_equal(cc, "g")):
        return 14
    else:
        return 8

# Join two 10-bit Level B flag status words (bits 0..4 MAY-undef union, bit 5 MUST ZF_DEF intersects,
# bits 6..9 MAY-secret per-flag taint union).
def xcb_fu_join(a: int, b: int) -> int:
    return (((a | b) & 991) | ((a & b) & 32))

# Low 6 bits (`cl & 63`) of `v` when all 6 low bits are statically known, else `-1` (survives `xct-join` of 1 and 65).
def xcb_cl_known(v) -> int:
    if al_num_eq(((xct_kz(v) | xct_ko(v)) & 63), 63):
        return (xct_ko(v) & 63)
    else:
        return -1

# Per-condition-code secret taint of Level B flags vector `fl` from bits 6..9 (`ft`) of slot 4.
def xcb_flag_taint(fl, cc: str) -> bool:
    return al_bool((not al_num_eq(((xcb_flags_fu(fl) >> 6) & xcb_cc_mask(cc)), 0)))

# Extended flag-source decisions for `"no-ovf"` (CF=OF=0 on non-overflowing `imul-rri`) and `"bt"` (known CF bit).
def xcb_decide_ext(k: str, cc: str, src) -> int:
    if al_equal(k, "no-ovf"):
        if (al_equal(cc, "o") or al_equal(cc, "b")):
            return 0
        elif (al_equal(cc, "no") or al_equal(cc, "ae")):
            return 1
        else:
            return -1
    elif (al_equal(k, "bt") and (nth(1, src) >= 0)):
        if al_equal(cc, "b"):
            return nth(1, src)
        elif al_equal(cc, "ae"):
            return al_wrap((1 - nth(1, src)))
        else:
            return -1
    else:
        return -1

# Effective flag taint for `adc`/`sbb` (29/30) and `cmovcc`/`setcc` (76/140) from per-flag bits 6..9 (`ft`).
def xcb_flag_use_taint(fl, op: int, ins) -> bool:
    if (al_num_eq(op, 29) or al_num_eq(op, 30)):
        return al_bool((not al_num_eq(((xcb_flags_fu(fl) >> 6) & 1), 0)))
    elif ((al_num_eq(op, 76) or al_num_eq(op, 140)) and
        (xav_list_len(ins) >= 2) and
        stringp(nth(1, ins))):
        return xcb_flag_taint(fl, xcb_cc(nth(1, ins)))
    else:
        return al_at(fl, 0)

# Level B CT transfer for `bt r64, r64` (263): records optional known CF bit `(r2 & 63)` of `r1`; conservative
# per-flag CF/ZF taint and OF/SF/PF definedness are stepped by `xcb-step-ft` and `xcb-step-fu`.
def xcb_step_bt(c: XaiCfgMap, st, ins, idx: int):
    if (not (al_num_eq(xav_list_len(ins), 3) and
        al_truthy(xav_reg_ok_p(nth(1, ins))) and
        al_truthy(xav_reg_ok_p(nth(2, ins))))):
        return (xct_viol(c, (xcb_where(c, idx) + ": invalid register in bt (fail closed)")), st, 3, None)
    else:
        a = xcb_reg(st, nth(1, ins))
        b = xcb_reg(st, nth(2, ins))
        cf_s = al_or(xct_s(a), lambda: xct_s(b))
        bi = (-1 if al_truthy(cf_s) else xcb_cl_known(b))
        cf_v = (-1 if (al_truthy(cf_s) or (bi < 0)) else ((1 if (not al_num_eq(((xct_ko(a) >> (bi & 63)) & 1), 0)) else (0 if (not al_num_eq(((xct_kz(a) >> (bi & 63)) & 1), 0)) else -1)) if (bi < 16) else (0 if al_truthy(xct_hz(a)) else -1)))
        return (c, xcb_set_flags(
            st,
            (cf_s if al_truthy(cf_s) else al_at(xcb_flags(st), 0)),
            (["bt", cf_v] if (cf_v >= 0) else None)
        ), 0, None)

# Level B CT transfer for variable shifts by `cl` (57/58/67) using statically known low-6-bit count `cl & 63`
# (0 = no-op, 1..63 = constant shift; conservative per-flag taint and OF definedness step in `xcb-step-ft`/`fu`).
def xcb_step_shift_cl_impl(c: XaiCfgMap, st, ins, idx: int):
    if (not (al_num_eq(xav_list_len(ins), 2) and al_truthy(xav_reg_ok_p(nth(1, ins))))):
        return (xct_viol(c, (xcb_where(c, idx) + ": invalid register in variable shift (fail closed)")), st, 3, None)
    else:
        op = nth(0, ins)
        d = nth(1, ins)
        a = xcb_reg(st, d)
        cnt = xcb_reg(st, 1)
        c1 = (
            xct_viol(c, (xcb_where(c, idx) + ": secret variable shift count in cl"))
            if al_truthy(xct_s(cnt))
            else c
        )
        sc = (-1 if al_truthy(xct_s(cnt)) else xcb_cl_known(cnt))
        if al_num_eq(sc, 0):
            return (c1, st, 0, None)
        elif (sc > 0):
            r = (xct_shl_k(a, sc) if al_num_eq(op, 57) else (xct_shr_k(a, sc, None) if al_num_eq(op, 58) else xct_shr_k(a, sc, True)))
            st1 = xcb_set(st, d, r)
            return (c1, xcb_set_flags(st1, xct_s(a), (xcb_arith_src(r) if al_num_eq(sc, 1) else None)), 0, None)
        else:
            r0 = xct_data([a, cnt])
            r = (map_put(r0, 4, True) if (al_num_eq(op, 67) and al_truthy(xct_fx(a))) else r0)
            return (c1, xcb_set_flags(xcb_set(st, d, r), al_or(al_at(xcb_flags(st), 0), lambda: xct_s(r)), None), 0, None)

# Step conservative 6-bit SDM EFLAGS definedness word `fu` (MAY-undef bits 0..4, MUST ZF_DEF bit 5) across modeled
# x86-64 MIR instructions (`tzcnt` 189 joins BMI1 `tzcnt` and pre-BMI1 `bsf`, leaving CF MAY-undef on baseline x86-64;
# hardware-entropy opcodes 235/236 remain intentionally fail-closed in Level B CT).
# local
def xcb_step_fu(ins, st, fu: int) -> int:
    op = (head(ins) if (pairp(ins) and al_truthy(fixnump(head(ins)))) else -1)
    if (al_num_eq(op, 9) or al_num_eq(op, 59)):
        return 0
    elif al_num_eq(op, 263):
        if (not al_num_eq((fu & 32), 0)):
            return 60
        else:
            return 30
    elif (al_num_eq(op, 78) or al_num_eq(op, 139) or al_num_eq(op, 189)):
        return 45
    elif (al_num_eq(op, 37) or
        al_num_eq(op, 63) or
        al_num_eq(op, 64) or
        al_num_eq(op, 77) or
        al_num_eq(op, 281) or
        (al_num_eq(op, 279) and (xav_list_len(ins) >= 4) and al_equal(nth(3, ins), 5))):
        return 10
    elif (al_num_eq(op, 65) or al_num_eq(op, 66) or al_num_eq(op, 238)):
        return 15
    elif (al_num_eq(op, 280) and (xav_list_len(ins) >= 3)):
        if al_equal(nth(2, ins), 1):
            return 32
        else:
            return 36
    elif ((op >= 34) and (op <= 36) and (xav_list_len(ins) >= 3) and al_truthy(fixnump(nth(2, ins)))):
        sc = (nth(2, ins) & 63)
        if al_num_eq(sc, 0):
            return fu
        elif al_num_eq(sc, 1):
            return 32
        else:
            return 36
    elif (al_num_eq(op, 57) or al_num_eq(op, 58) or al_num_eq(op, 67)):
        cnt = xcb_reg(st, 1)
        sc = (-1 if al_truthy(xct_s(cnt)) else xcb_cl_known(cnt))
        if al_num_eq(sc, 0):
            return fu
        elif al_num_eq(sc, 1):
            return 32
        elif (sc > 1):
            return 36
        else:
            return ((fu & 47) | 4)
    elif (al_num_eq(op, 137) and (xav_list_len(ins) >= 3) and al_truthy(fixnump(nth(2, ins)))):
        sc = (nth(2, ins) & 31)
        if al_num_eq(sc, 0):
            return fu
        elif al_num_eq(sc, 1):
            return (fu & 42)
        else:
            return ((fu & 42) | 4)
    elif (((op >= 10) and (op <= 13)) or
        ((op >= 22) and (op <= 33)) or
        al_num_eq(op, 61) or
        al_num_eq(op, 69) or
        al_num_eq(op, 91) or
        al_num_eq(op, 163) or
        al_num_eq(op, 190) or
        al_num_eq(op, 266) or
        al_num_eq(op, 279)):
        return 32
    else:
        return fu

# Step conservative 4-bit MAY-secret per-flag taint `ft` (bit 0=CF, 1=ZF, 2=OF, 3=SF/PF) across modeled x86-64
# instruction `ins` (`tzcnt` 189 joins BMI1 `tzcnt` and pre-BMI1 `bsf` so CF preserves incoming taint and taints on secret src).
# local
def xcb_step_ft(ins, st, st1, ft0: int) -> int:
    op = (head(ins) if (pairp(ins) and al_truthy(fixnump(head(ins)))) else -1)
    if (al_num_eq(op, 9) or al_num_eq(op, 59)):
        if al_truthy(al_at(xcb_flags(st1), 0)):
            return 15
        else:
            return 0
    elif al_num_eq(op, 263):
        return ((
            1
            if (al_truthy(xct_s(xcb_reg(st, nth(1, ins)))) or al_truthy(xct_s(xcb_reg(st, nth(2, ins)))))
            else 0
        ) | (ft0 & 14))
    elif (al_num_eq(op, 78) or al_num_eq(op, 139)):
        return ((2 if al_truthy(xct_s(xcb_reg(st, nth(2, ins)))) else 0) | (ft0 & 13))
    elif al_num_eq(op, 189):
        return ((3 if al_truthy(xct_s(xcb_reg(st, nth(2, ins)))) else 0) | (ft0 & 13))
    elif (al_num_eq(op, 37) or
        (al_num_eq(op, 279) and (xav_list_len(ins) >= 4) and al_equal(nth(3, ins), 5))):
        return ((
            5
            if (al_truthy(xct_s(xcb_reg(st, nth(1, ins)))) or al_truthy(xct_s(xcb_reg(st, nth(2, ins)))))
            else 0
        ) | (ft0 & 10))
    elif (al_num_eq(op, 63) or al_num_eq(op, 64)):
        return ((5 if (al_truthy(xct_s(xcb_reg(st, 0))) or al_truthy(xct_s(xcb_reg(st, nth(1, ins))))) else 0) | (ft0 & 10))
    elif al_num_eq(op, 77):
        a = xcb_reg(st, nth(2, ins))
        imm = nth(3, ins)
        no_ovf = ((al_bool((imm >= 0)) and al_bool((imm <= 8))) if al_truthy(xct_fx(a)) else None)
        return ((5 if ((not al_truthy(no_ovf)) and al_truthy(xct_s(a))) else 0) | (ft0 & 10))
    elif al_num_eq(op, 281):
        return ((5 if al_truthy(xct_s(xcb_reg(st, nth(2, ins)))) else 0) | (ft0 & 10))
    elif (al_num_eq(op, 65) or al_num_eq(op, 66) or al_num_eq(op, 238)):
        return (ft0 | (
            15
            if (al_truthy(xct_s(xcb_reg(st, 0))) or
                al_truthy(xct_s(xcb_reg(st, 2))) or
                al_truthy(xct_s(xcb_reg(st, nth(1, ins)))))
            else 0
        ))
    elif (al_num_eq(op, 280) and (xav_list_len(ins) >= 3)):
        s = xct_s(xcb_reg(st, nth(1, ins)))
        if al_equal(nth(2, ins), 1):
            if al_truthy(s):
                return 15
            else:
                return 0
        else:
            return ((11 if al_truthy(s) else 0) | (ft0 & 4))
    elif ((op >= 34) and (op <= 36) and (xav_list_len(ins) >= 3) and al_truthy(fixnump(nth(2, ins)))):
        sc = (nth(2, ins) & 63)
        s = xct_s(xcb_reg(st, nth(1, ins)))
        if al_num_eq(sc, 0):
            return ft0
        elif al_num_eq(sc, 1):
            if al_truthy(s):
                return 15
            else:
                return 0
        else:
            return ((11 if al_truthy(s) else 0) | (ft0 & 4))
    elif (al_num_eq(op, 57) or al_num_eq(op, 58) or al_num_eq(op, 67)):
        cnt = xcb_reg(st, 1)
        s = xct_s(xcb_reg(st, nth(1, ins)))
        sc = (-1 if al_truthy(xct_s(cnt)) else xcb_cl_known(cnt))
        if al_num_eq(sc, 0):
            return ft0
        elif al_num_eq(sc, 1):
            if al_truthy(s):
                return 15
            else:
                return 0
        elif (sc > 1):
            return ((11 if al_truthy(s) else 0) | (ft0 & 4))
        else:
            return (ft0 | (15 if (al_truthy(s) or al_truthy(xct_s(cnt))) else 0))
    elif (al_num_eq(op, 137) and (xav_list_len(ins) >= 3) and al_truthy(fixnump(nth(2, ins)))):
        sc = (nth(2, ins) & 31)
        s = xct_s(xcb_reg(st, nth(1, ins)))
        if al_num_eq(sc, 0):
            return ft0
        elif al_num_eq(sc, 1):
            return ((5 if al_truthy(s) else 0) | (ft0 & 10))
        else:
            return ((1 if al_truthy(s) else 0) | (ft0 & 14))
    elif (((op >= 10) and (op <= 13)) or
        ((op >= 22) and (op <= 33)) or
        al_num_eq(op, 61) or
        al_num_eq(op, 69) or
        al_num_eq(op, 91) or
        al_num_eq(op, 163) or
        al_num_eq(op, 190) or
        al_num_eq(op, 266) or
        al_num_eq(op, 279)):
        if al_truthy(al_at(xcb_flags(st1), 0)):
            return 15
        else:
            return 0
    else:
        return ft0

# Return `c` with a Level B violation if `ins` reads any flag marked undefined in pre-state `fu`.
# local
def xcb_check_fu_read(c: XaiCfgMap, fu: int, ins, idx: int) -> XaiCfgMap:
    op = (head(ins) if (pairp(ins) and al_truthy(fixnump(head(ins)))) else -1)
    u = (fu & 15)
    if al_num_eq(u, 0):
        return c
    elif ((al_num_eq(op, 29) or al_num_eq(op, 30)) and (not al_num_eq((u & 1), 0))):
        return xct_viol(
            c,
            (xcb_where(c, idx) + ": opcode " + ("adc" if al_num_eq(op, 29) else "sbb") + " reads undefined CF after partial flag writer")
        )
    elif ((al_num_eq(op, 5) or al_num_eq(op, 6) or al_num_eq(op, 76) or al_num_eq(op, 140)) and
        (xav_list_len(ins) >= 2) and
        stringp(nth(1, ins))):
        if (not al_num_eq((u & xcb_cc_mask(xcb_cc(nth(1, ins)))), 0)):
            return xct_viol(
                c,
                (xcb_where(c, idx) + ": condition code '" + str(nth(1, ins)) + "' reads undefined flag after partial flag writer")
            )
        else:
            return c
    else:
        return c

# Store updated 10-bit flag status word `w` (`fu` | `ft<<6`) into slot 4 of `st`'s flags vector and sync slot 0 `s`.
# local
def xcb_with_fu(st, w: int):
    fl = al_at(st, 1)
    s = al_bool((not al_num_eq((w >> 6), 0)))
    if ((al_len(fl) > 4) and al_equal(al_at(fl, 0), s) and al_equal(al_at(fl, 4), w)):
        return st
    else:
        return [al_at(st, 0), [s, al_at(fl, 1), al_at(fl, 2), xcb_flags_k(fl), w], al_at(st, 2), al_at(st, 3)]

# Level B x86-64 step wrapper enforcing conservative EFLAGS MAY-undefined and MAY-secret per-flag tracking (with a MUST ZF_DEF witness).
def xcb_step(c: XaiCfgMap, st, ins, idx: int):
    w0 = xcb_flags_fu(xcb_flags(st))
    fu0 = (w0 & 63)
    ft0 = (w0 >> 6)
    c1, st1, ctl, tgt = xcb_step_x64(c, st, ins, idx)
    return (xcb_check_fu_read(c1, fu0, ins, idx), (
        st1
        if al_num_eq(ctl, 3)
        else xcb_with_fu(st1, (xcb_step_fu(ins, st, fu0) | al_wrap((xcb_step_ft(ins, st, st1, ft0) << 6))))
    ), ctl, tgt)

# Level B CT transfer for 32-bit zero-extending ALU/shift opcodes 279 (`alu32-rr`) and 280 (`sh32-ri`, with true
# 32-bit bit-31 sign-extension semantics for `sarl` `k=2` so `uub` never under-approximates sign-extended results).
def xcb_step_alu32(c: XaiCfgMap, st, ins, idx: int):
    op = head(ins)
    al = xav_list_len(ins)
    if al_num_eq(op, 279):
        if (not (al_num_eq(al, 4) and
            al_truthy(xav_reg_ok_p(nth(1, ins))) and
            al_truthy(xav_reg_ok_p(nth(2, ins))) and
            al_truthy(fixnump(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 5))):
            return (xct_viol(c, (xcb_where(c, idx) + ": invalid alu32-rr operand (fail closed)")), st, 3, None)
        else:
            d = nth(1, ins)
            s = nth(2, ins)
            k = nth(3, ins)
            m32 = xct_const(4294967295)
            a = xct_and(xcb_reg(st, d), m32)
            b = xct_and(xcb_reg(st, s), m32)
            op64 = (lambda __xar_k: (23 if al_equal(__xar_k, 0) else (24 if al_equal(__xar_k, 1) else (25 if al_equal(__xar_k, 2) else (26 if al_equal(__xar_k, 3) else (27 if al_equal(__xar_k, 4) else 37))))))(k)
            if (al_num_eq(d, s) and (al_num_eq(k, 1) or al_num_eq(k, 4))):
                return (c, xcb_set_flags(xcb_set_vn(st, d, xct_const(0), xcb_fresh(idx)), None, ["eq"]), 0, None)
            else:
                r0, _src = xcb_alu(op64, a, b, None)
                pub_op = (al_bool((not al_truthy(xct_s(a)))) and al_bool((not al_truthy(xct_s(b)))))
                fs = (
                    al_or(al_at(xcb_flags(st), 0), lambda: al_bool((not al_truthy(pub_op))))
                    if al_num_eq(k, 5)
                    else al_bool((not al_truthy(pub_op)))
                )
                return (c, xcb_set_flags(xcb_set_vn(st, d, xct_and(r0, m32), xcb_fresh(idx)), fs, None), 0, None)
    elif (not (al_num_eq(al, 4) and
        al_truthy(xav_reg_ok_p(nth(1, ins))) and
        al_truthy(fixnump(nth(2, ins))) and
        (nth(2, ins) >= 1) and
        (nth(2, ins) <= 31) and
        al_truthy(fixnump(nth(3, ins))) and
        (nth(3, ins) >= 0) and
        (nth(3, ins) <= 2))):
        return (xct_viol(c, (xcb_where(c, idx) + ": invalid sh32-ri operand (fail closed)")), st, 3, None)
    else:
        d = nth(1, ins)
        imm = nth(2, ins)
        k = nth(3, ins)
        m32 = xct_const(4294967295)
        a = xcb_reg(st, d)
        a32 = xct_and(a, m32)
        r = (xct_and(xct_shl_k(a32, imm), m32) if al_num_eq(k, 0) else (xct_and(xct_shr_k(a32, imm, None), m32) if al_num_eq(k, 1) else (
            lambda ua:
                (
                    xct_and(xct_shr_k(a32, imm, None), m32)
                    if (al_truthy(xct_hz(a)) or (numberp(ua) and (ua <= 2147483648)))
                    else xct_with_nn(
                        xct_mk(
                            xct_s(a),
                            ((xct_kz(a) >> (imm & 63)) if (imm < 16) else 0),
                            ((xct_ko(a) >> (imm & 63)) if (imm < 16) else 0),
                            None,
                            True,
                            xct_mem_rs(a),
                            None
                        )
                    )
                )
        )((xct_uub_of(a32) if (al_truthy(xct_nn(a32)) and al_truthy(xct_scalar_p(a32))) else None))))
        return (c, xcb_set_flags(xcb_set_vn(st, d, r, xcb_fresh(idx)), xct_s(a), None), 0, None)

# Direct CT unit checks for opcode 280 `sarl`, Level B undefined-OF rejection vs defined-ZF acceptance after `sh32-ri 2`,
# opcode 279/281 public CF/OF after secret flags, and opcode 279 distinct-source `vn` + `r0 == 0` conditional `diz` preservation.
def xcb_alu32_selftest_ok_p() -> bool:
    c0 = map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(xcb_arch_ctx(xct_new_ctx(None), "x64"), "check", True), "fn", "xfn_a32"), "fnname", "xfn_a32"), "iv", []), "lmap", map_put({}, ".L1", 10)), "mfns", {}), "states", {}), "leq", {})
    st0 = xcb_entry_state(None, None)
    st_sec = xcb_set(xcb_set(st0, 0, xct_const(100)), 1, xct_mk(True, 0, 0, None, None, None, None))
    st_src = xcb_set_vn(xcb_set(st0, 0, xct_const(5)), 1, xct_const(-5), 77)
    st_diz0 = xcb_set_vn(st0, 0, xct_mk(None, 0, 0, None, None, None, None), 88)
    st_diz = [
        map_put(al_at(st_diz0, 0), "diz", map_put({}, "slot0", True)),
        al_at(st_diz0, 1),
        al_at(st_diz0, 2),
        al_at(st_diz0, 3)
    ]
    st_sf = xcb_set_flags(xcb_set(xcb_set(st0, 0, xct_const(42)), 1, xct_const(7)), True, None)
    c1, s1, _f1, _t1 = xcb_step(c0, st0, [4, 0, 2147483648], 0)
    c2, s2, _f2, _t2 = xcb_step(c1, s1, [280, 0, 15, 2], 1)
    c3, s3, _f3, _t3 = xcb_step(c0, st0, [4, 0, 1000], 2)
    c4, s4, _f4, _t4 = xcb_step(c3, s3, [280, 0, 2, 2], 3)
    c5, s5, _f5, _t5 = xcb_step(c0, st_sec, [280, 1, 3, 1], 4)
    c6, s6, _f6, _t6 = xcb_step(c0, st_sec, [279, 0, 1, 0], 5)
    c7, s7, _f7, _t7 = xcb_step(c0, st_src, [279, 0, 1, 0], 6)
    c8, s8, _f8, _t8 = xcb_step(c0, st_diz, [279, 1, 0, 0], 7)
    c9, s9, _f9, _t9 = xcb_step(c0, st_sf, [280, 0, 2, 0], 8)
    c9o, _s9o, _f9o, _t9o = xcb_step(c9, s9, [5, "o", ".L1"], 9)
    c9e, _s9e, _f9e, _t9e = xcb_step(c9, s9, [5, "e", ".L1"], 9)
    c10, s10, _f10, _t10 = xcb_step(c0, st_sf, [279, 0, 1, 5], 10)
    c10b, _s10b, _f10b, _t10b = xcb_step(c10, s10, [5, "b", ".L1"], 11)
    c11, s11, _f11, _t11 = xcb_step(c0, st_sf, [281, 0, 1, 3], 12)
    c11b, _s11b, _f11b, _t11b = xcb_step(c11, s11, [5, "b", ".L1"], 13)
    vneg = xcb_reg(s2, 0)
    vpos = xcb_reg(s4, 0)
    vs1 = xcb_reg(s5, 1)
    vd279 = xcb_reg(s6, 0)
    vs279 = xcb_reg(s7, 1)
    vd279p = xcb_reg(s7, 0)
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
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (xcb_bt_cl_selftest_ok_p(c0, st0, st_sf) if al_truthy(xct_fx(vd279p)) else None)
                                                                                                                    if al_truthy(xct_nn(vd279p))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xcb_flag_taint(xcb_flags(s9), "o"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if (not al_truthy(xcb_flag_taint(xcb_flags(s9), "e")))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_equal(xcb_diz(s8), xcb_diz(st_diz))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_equal(xcb_vn(s8, 0), 88)
                                                                                                    else None
                                                                                                )
                                                                                                if al_equal(xcb_vn(s7, 1), 77)
                                                                                                else None
                                                                                            )
                                                                                            if al_equal(vs279, xcb_reg(st_src, 1))
                                                                                            else None
                                                                                        )
                                                                                        if (not al_truthy(xct_nn(vs279)))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(al_at(xcb_flags(s6), 0))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xct_s(vd279))
                                                                                else None
                                                                            )
                                                                            if al_truthy(al_at(xcb_flags(s5), 0))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xct_s(vs1))
                                                                        else None
                                                                    )
                                                                    if (xct_uub_of(vpos) <= 251)
                                                                    else None
                                                                )
                                                                if numberp(xct_uub_of(vpos))
                                                                else None
                                                            )
                                                            if al_truthy(xct_nn(vpos))
                                                            else None
                                                        )
                                                        if ((xct_uub_of(vneg) is None) or (xct_uub_of(vneg) > 4294901760))
                                                        else None
                                                    )
                                                    if al_truthy(xct_fx(vneg))
                                                    else None
                                                )
                                                if al_truthy(xct_nn(vneg))
                                                else None
                                            )
                                            if (c11b.get("viol") is None)
                                            else None
                                        )
                                        if (c10b.get("viol") is None)
                                        else None
                                    )
                                    if (c9e.get("viol") is None)
                                    else None
                                )
                                if pairp(c9o.get("viol"))
                                else None
                            )
                            if (c8.get("viol") is None)
                            else None
                        )
                        if (c7.get("viol") is None)
                        else None
                    )
                    if (c6.get("viol") is None)
                    else None
                )
                if (c5.get("viol") is None)
                else None
            )
            if (c4.get("viol") is None)
            else None
        )
        if (c2.get("viol") is None)
        else None
    )

# Direct CT unit checks for `bt` (263), CL shifts (0/1/1|65/unknown), `sh32; ror32 1`, mixed shift/imul join,
# `imul-rri` `no-ovf` / `imul-rr` (37) public CF, and 64-bit `shl ri` (34) defined ZF vs undefined OF parity.
# local
def xcb_bt_cl_selftest_ok_p(c0: XaiCfgMap, st0, st_sf) -> bool:
    sec = xct_mk(True, 0, 0, None, None, None, None)
    st_sec_f = xcb_with_fu(xcb_set(xcb_set(st_sf, 0, xct_const(2)), 1, xct_const(1)), 992)
    st_pub_f = xcb_with_fu(xcb_set_flags(xcb_set(xcb_set(st0, 0, sec), 1, xct_const(1)), None, None), 32)
    st_cl0 = xcb_with_fu(xcb_set_flags(xcb_set(xcb_set(st0, 0, sec), 1, xct_const(0)), None, None), 32)
    st_cl1 = xcb_set(xcb_set(st_sf, 0, xct_const(8)), 1, xct_const(1))
    st_cl65 = xcb_set(xcb_set(st_sf, 0, xct_const(8)), 1, xct_const(65))
    st_cljoin = xcb_join(st_cl1, st_cl65, 4)
    cb1, sb1, _fb1, _tb1 = xcb_step(c0, st_sec_f, [263, 0, 1], 0)
    cb1e, _s1e, _f1e, _t1e = xcb_step(cb1, sb1, [5, "e", ".L1"], 1)
    cb1b, _s1b, _f1b, _t1b = xcb_step(cb1, sb1, [5, "b", ".L1"], 1)
    cb2, sb2, _fb2, _tb2 = xcb_step(c0, st_pub_f, [263, 0, 1], 2)
    cb2e, _s2e, _f2e, _t2e = xcb_step(cb2, sb2, [5, "e", ".L1"], 3)
    cb2b, _s2b, _f2b, _t2b = xcb_step(cb2, sb2, [5, "b", ".L1"], 3)
    cc0, sc0, _fc0, _tc0 = xcb_step(c0, st_cl0, [57, 0], 4)
    cc0e, _sc0e, _fc0e, _tc0e = xcb_step(cc0, sc0, [5, "o", ".L1"], 5)
    cc1, sc1, _fc1, _tc1 = xcb_step(c0, st_cljoin, [57, 0], 6)
    cc1o, _sc1o, _fc1o, _tc1o = xcb_step(cc1, sc1, [5, "o", ".L1"], 7)
    cm77, sm77, _fm77, _tm77 = xcb_step(c0, xcb_set(st_sf, 1, xct_const(31)), [77, 0, 1, 3], 8)
    cm77b, _sm77b, _fm77b, _tm77b = xcb_step(cm77, sm77, [5, "b", ".L1"], 9)
    cm37, sm37, _fm37, _tm37 = xcb_step(c0, st_sf, [37, 0, 1], 10)
    cm37b, _sm37b, _fm37b, _tm37b = xcb_step(cm37, sm37, [5, "b", ".L1"], 11)
    cs64, ss64, _fs64, _ts64 = xcb_step(c0, st_sf, [34, 0, 2], 12)
    cs64e, _ss64e, _fs64e, _ts64e = xcb_step(cs64, ss64, [5, "e", ".L1"], 13)
    cs64o, _ss64o, _fs64o, _ts64o = xcb_step(cs64, ss64, [5, "o", ".L1"], 13)
    cr0, sr0, _fr0, _tr0 = xcb_step(cs64, ss64, [137, 0, 1], 14)
    cr0o, _sr0o, _fr0o, _tr0o = xcb_step(cr0, sr0, [5, "o", ".L1"], 15)
    cr0e, _sr0e, _fr0e, _tr0e = xcb_step(cr0, sr0, [5, "e", ".L1"], 15)
    smix = xcb_join(ss64, sm37, 4)
    cmxb, _smxb, _fmxb, _tmxb = xcb_step(c0, smix, [5, "b", ".L1"], 16)
    cmxe, _smxe, _fmxe, _tmxe = xcb_step(c0, smix, [5, "e", ".L1"], 16)
    ctz, stz, _ftz, _ttz = xcb_step(c0, st_sec_f, [189, 0, 1], 17)
    ctzb, _stzb, _ftzb, _ttzb = xcb_step(ctz, stz, [5, "b", ".L1"], 18)
    ctze, _stze, _ftze, _ttze = xcb_step(ctz, stz, [5, "e", ".L1"], 18)
    return (
        pairp(cb1e.get("viol")) and
        (
            al_bool((cb1b.get("viol") is None)) and
            (
                al_bool(al_num_eq(xcb_decide("b", al_at(xcb_flags(sb1), 1)), 1)) and
                (
                    al_bool((cb2e.get("viol") is None)) and
                    (
                        pairp(cb2b.get("viol")) and
                        (
                            al_bool((cc0e.get("viol") is None)) and
                            (
                                al_bool(al_num_eq(xcb_cl_known(xcb_reg(st_cljoin, 1)), 1)) and
                                (
                                    al_bool((cc1o.get("viol") is None)) and
                                    (
                                        al_bool((cm77b.get("viol") is None)) and
                                        (
                                            al_bool((cm37b.get("viol") is None)) and
                                            (
                                                al_bool((cs64e.get("viol") is None)) and
                                                (
                                                    pairp(cs64o.get("viol")) and
                                                    (
                                                        al_bool((cr0o.get("viol") is None)) and
                                                        (
                                                            al_bool((cr0e.get("viol") is None)) and
                                                            (
                                                                al_bool((cmxb.get("viol") is None)) and
                                                                (pairp(cmxe.get("viol")) and (pairp(ctzb.get("viol")) and al_bool((ctze.get("viol") is None))))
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

