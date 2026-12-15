# [Alien pure view (python) | 93 fns, 0 structs | 0 effectful]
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

# Build entry argument values, tagging exact boxed `(rawbuf, fix)` entry span pairs `(i, i+1)` with
# `"p:arg<i>"` and `"c:arg<i>"` in slot 13 for proven-disjoint `rt_ffi_zc_*` output span verification.
def xct_entry_args_zc(c: XaiCfgMap, kinds: XaiStrList, i: int, idxs: list[Any], ovr: XctAmap, prev_id, acc: list[Any]):
    if (kinds is None):
        return (c, reverse(acc))
    else:
        ki = head(kinds)
        oi = ovr.get(i)
        k = (ki if (oi is None) else oi)
        sec = xav_list_any_p((lambda j: al_bool(al_num_eq(j, i))), idxs)
        id = ("arg" + str(i))
        pair_p = (
            (
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xav_list_any_p((lambda j: al_bool(al_num_eq(j, al_wrap((i + 1))))), idxs))))
                                if al_truthy((lambda on: (al_bool((on is None)) or al_equal(on, "fix")))(ovr.get(al_wrap((i + 1)))))
                                else None
                            )
                            if al_equal(head(tail(kinds)), "fix")
                            else None
                        )
                        if pairp(tail(kinds))
                        else None
                    )
                    if (al_equal(ki, "fix") or al_equal(ki, "val"))
                    else None
                )
                if (al_equal(oi, "rawbuf-s") or al_equal(oi, "rawbuf-p"))
                else None
            )
            if (prev_id is None)
            else None
        )
        c2, av0 = xct_entry_arg(c, k, i, sec)
        av = (map_put(av0, 13, ("p:" + id)) if al_truthy(pair_p) else (map_put(av0, 13, ("c:" + prev_id)) if stringp(prev_id) else av0))
        return xct_entry_args_zc(c2, tail(kinds), al_wrap((i + 1)), idxs, ovr, (id if al_truthy(pair_p) else None), cons(av, acc))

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
# `(air-fn NAME)` tags when AIR-L is present instead of silently falling back to raw GPR argument kinds.
def xcb_mir_air_fn(fns: XaiCfgMap, by_air, fe, lbl: str, all_in_fns: bool):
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
    elif (al_truthy(xcb_exact_lbl_ok_p(lbl, all_in_fns)) and (lbl in fns)):
        return (fns.get(lbl), None)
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

# Pick the unique MIR label for `want`/`by-air`, checking AIR-name priority/ties before eligible raw MIR label fallback.
def xcb_pick_mir_lbl(mfns: XaiCfgMap, mnames: XaiCfgMap, labels: list[Any], by_air, want: str, exact_p: bool, all_in_fns: bool):
    if (not (by_air is None)):
        rl, re = xcb_resolve_mir_lbl(mfns, mnames, labels, by_air, all_in_fns)
        if (not (re is None)):
            return (None, re)
        elif (not (rl is None)):
            return (rl, None)
        elif ((not al_truthy(exact_p)) and
            (want in mfns) and
            (stringp(xcb_mir_air_tag(mfns.get(want))) or
                (al_truthy(xcb_exact_lbl_ok_p(want, all_in_fns)) and al_equal(mnames.get(want), by_air)))):
            return (want, None)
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

# True when `mir` and `lnames` have equal length and no explicit `(air-fn NAME)` tag contradicts its positional `lnames` entry.
def xcb_mir_pos_order_ok_p(mir: list[Any], lnames: list[Any]) -> bool:
    if ((mir is None) and (lnames is None)):
        return True
    elif ((mir is None) or (lnames is None)):
        return None
    else:
        tag = xcb_mir_air_tag(head(mir))
        if (stringp(tag) and (not al_equal(tag, head(lnames)))):
            return None
        else:
            return xcb_mir_pos_order_ok_p(tail(mir), tail(lnames))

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

# Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
# (`all-in-fns` or non-`xfn_<digits>` label when positional order is absent or all untagged labels match), else positional `lnames`.
def xcb_mir_put_name(nm: XaiCfgMap, lbl: str, fe, fns: XaiCfgMap, lnames: list[Any], all_in_fns: bool) -> XaiCfgMap:
    tag = xcb_mir_air_tag(fe)
    if stringp(tag):
        return map_put(nm, lbl, tag)
    elif ((lbl in fns) and
        (al_truthy(all_in_fns) or ((lnames is None) and (not al_truthy(xcb_gen_mir_lbl_p(lbl)))))):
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
            (al_equal(kind, "zc-gcm-hw") or (al_equal(kind, "zc-cc-hw") or al_equal(kind, "zc-shani")))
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
                nv = (
                    map_put(map_put(xct_with_nn(nv0), 3, True), 4, True)
                    if (numberp(xct_uub(nv0)) and (xct_uub(nv0) <= 65536))
                    else nv0
                )
                return xct_refine_u_facts(tail(ks), n, vn, nv)
            else:
                return xct_refine_u_facts(tail(ks), n, vn, v)
        else:
            return xct_refine_u_facts(tail(ks), n, vn, v)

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

# Join of two object positions: exact match stays unchanged; two distinct exact integers widen immediately (stopping
# `p += k` streaming pointer loops in 1 step); merging with a finite interval `(lo . hi)` up to 4096 preserves bounded
# `l.alloca` loop offsets in Level A SSA joins without climbing on streaming pointers.
def xct_po_join(a, b):
    if ((a is None) or (b is None)):
        return None
    elif al_equal(a, b):
        return a
    else:
        lo = (xct_po_lb(a) if (xct_po_lb(a) < xct_po_lb(b)) else xct_po_lb(b))
        ua = xct_po_ub(a)
        ub = xct_po_ub(b)
        if (numberp(a) and numberp(b)):
            return [lo]
        elif (numberp(ua) and numberp(ub) and (lo >= 0)):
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

# Drop all `di` and `diz` entries matching prefix `pfx` from register map `regs`.
def xcb_regs_drop_di_pfx(regs: XctAmap, pfx: str) -> XctAmap:
    r1 = (map_put(regs, "di", xcb_di_drop_pfx(regs.get("di"), pfx)) if ("di" in regs) else regs)
    r2 = (map_put(r1, "diz", xcb_di_drop_pfx(r1.get("diz"), pfx)) if ("diz" in r1) else r1)
    return r2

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

# True when `(pv, cv)` is an exact, unmodified boxed entry borrowed-buffer `(ptr, cap)` span pair (`"p:arg<i>"`
# paired with fixnum `"c:arg<i>"` on single `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_u64(pv)`
# and `rt_ffi_val_to_i64(cv)` decode the exact caller-borrowed span validated by `rt_zc_span_bad` before any write.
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
    elif al_equal(name, "rt_ffi_zc_hmac_sha256"):
        return xcb_zc_ffi_span_ok_p(c, xct_arg(args, 4), xct_arg(args, 5))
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

# Level B helper: apply conditional zero-return definite-init map `diz:<vn>` onto `st` when `vn == 0` holds.
def xcb_apply_diz(st, vn):
    if (vn is None):
        return st
    else:
        diz = (al_at(st, 3)).get(("diz:" + str(vn)))
        if (mapp(diz) and (al_len(diz) > 0)):
            return xcb_set_di(st, xct_di_union(xcb_di(st), diz))
        else:
            return st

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

# True when every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
# local
def xct_zc_attr_ptr_p(v) -> bool:
    rs = xct_rs(v)
    return (
        xav_list_all_p(
            (lambda id: (al_bool((not al_equal(id, "unk"))) and al_bool((not al_equal(id, "tcb"))))),
            map_keys(rs)
        )
        if (not (rs is None))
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
            dst_ok = (xct_zc_attr_ptr_p(tagp) if al_truthy(xct_zc_attr_ptr_p(outp)) else None)
            klen = (16 if al_equal(name, "rt_aead_aes128_gcm_hw") else 32)
            nlen = (
                (xct_ko(wm.get(80)) if al_truthy(xct_known_p(wm.get(80))) else None)
                if al_truthy(gcm_p)
                else 12
            )
            an = (xct_ko(alen) if al_truthy(xct_known_p(alen)) else None)
            in_n = (xct_ko(ilen) if al_truthy(xct_known_p(ilen)) else None)
            buf_ae = al_or(
                xct_zc_buf_alloca_err(c4, outp, in_n, "out", name),
                lambda: al_or(
                    xct_zc_buf_alloca_err(c4, tagp, 16, "tag", name),
                    lambda: al_or(
                        xct_zc_buf_alloca_err(c4, kp, klen, "key", name),
                        lambda: al_or(
                            xct_zc_buf_alloca_err(c4, np, nlen, "nonce", name),
                            lambda: al_or(
                                xct_zc_buf_alloca_err(c4, ap, an, "aad", name),
                                lambda: xct_zc_buf_alloca_err(c4, inp, in_n, "in", name)
                            )
                        )
                    )
                )
            )
            c5 = (xct_viol(c4, (where + ": unattributed out/tag pointer in ctx passed to " + name + " (fail closed)")) if (not al_truthy(dst_ok)) else (xct_viol(c4, (where + ": " + buf_ae)) if (not (buf_ae is None)) else c4))
            in_ids = append(
                xct_base_ids(kp),
                append(xct_base_ids(np), append(xct_base_ids(ap), append(xct_base_ids(inp), xct_base_ids(tagp))))
            )
            cs, _cfx = xct_rg_read_loop(c5, in_ids, None, None, True)
            c6 = xct_rg_write_loop(c5, xct_base_ids(outp), None, cs, None)
            open_only = (al_bool(al_num_eq(xct_ko(isdec), 1)) if al_truthy(dec_known) else None)
            c7 = (c6 if al_truthy(open_only) else xct_rg_write_loop(c6, xct_base_ids(tagp), None, cs, None))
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
    st_ok = xct_zc_attr_ptr_p(st)
    st_ae = (xct_zc_buf_alloca_err(c1, st, 32, "state", name) if al_truthy(st_ok) else None)
    blk_ae = xct_zc_buf_alloca_err(c1, blk, (
        al_wrap((xct_ko(nblks) * 64))
        if (al_truthy(xct_known_p(nblks)) and (xct_ko(nblks) >= 0) and (xct_ko(nblks) <= 67108864))
        else None
    ), "block", name)
    c2 = (xct_viol(c1, (where + ": unattributed state pointer passed to " + name + " (fail closed)")) if (not al_truthy(st_ok)) else (xct_viol(c1, (where + ": " + st_ae)) if (not (st_ae is None)) else (xct_viol(c1, (where + ": " + blk_ae)) if (not (blk_ae is None)) else c1)))
    cs, _cfx = xct_rg_read_loop(c2, append(xct_base_ids(st), xct_base_ids(blk)), None, None, True)
    return (xct_rg_write_loop(c2, xct_base_ids(st), None, cs, None), xct_sec())

# Conservatively record an arbitrary raw-pointer secret write from `rt_ffi_zc_*`: kills every field-tracked
# slot and taints every non-TCB heap/global/borrowed-buffer region in `c["store"]` (preserving `"rawbuf"` kind
# on external borrowed buffers) without poisoning `TCB[504]` stack guards or `TCB[512..]` extra-argument spill words.
# local
def xct_zc_ffi_taint_mem(c: XaiCfgMap) -> XaiCfgMap:
    c1 = xav_list_fold((lambda acc, id: xct_fld_kill(acc, id)), c, map_keys(c.get("fld")))
    return xav_list_fold(
        (lambda acc, id: (
            acc
            if al_equal(id, "tcb")
            else (
                lambda k:
                    xct_rg_put(xct_mark_dhdr(acc, id), id, True, True, None, k)
            )(("rawbuf" if al_equal(al_at(xct_rg_get(acc, id), 3), "rawbuf") else "obj"))
        )),
        c1,
        map_keys(c1.get("store"))
    )

# Exact CT summary for the 8 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`):
# requires all 4 / 6 / 12 boxed `(ptr, len)` arguments public (never secret pointers or secret lengths), conservatively
# applies an unattributed secret memory write over all non-TCB heap/global/buffer regions (killing all `fld` slots),
# and returns a secret fixnum on `*_open` unless explicitly `--ct-declassify`'d.
def xct_rt_zc_ffi(c: XaiCfgMap, name: str, args: list[Any], where: str):
    n = (4 if al_equal(name, "rt_ffi_zc_sha256") else (6 if al_equal(name, "rt_ffi_zc_hmac_sha256") else 12))
    c1 = (
        xct_viol(c, (where + ": missing arguments to " + name + " (fail closed)"))
        if (xav_list_len(args) < n)
        else xct_rt_zc_ffi_chk(c, args, 0, n, name, where)
    )
    c2 = xct_zc_ffi_taint_mem(c1)
    open_p = xav_str_ends_with_p(name, "_open")
    sec_ret = (al_bool((not al_truthy(xct_declass_p(c, c.get("fn"))))) if al_truthy(open_p) else None)
    return (c2, xct_fixnum_av(sec_ret))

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
            (not (al_num_eq((i & 1), 0) and al_truthy(xct_zc_rawbuf_ptr_p(c1, v))))) else c1))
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
        fname = al_map_get_or(c.get("mnames"), lbl, lbl)
        afns = c.get("afns")
        afn = afns.get(fname)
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

