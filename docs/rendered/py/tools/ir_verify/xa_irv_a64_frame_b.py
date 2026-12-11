# [Alien pure view (python) | 54 fns, 0 structs | 0 effectful]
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
def al_map_fold(fn, init, m):  # unordered fold calling fn(acc, k, v) for each entry
    if not callable(fn): raise TypeError("map-fold: expected function")
    if not isinstance(m, dict): raise TypeError("map-fold: expected map")
    acc = init
    for k, v in m.items(): acc = fn(acc, k, v)
    return acc
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
# (xav-a64-dead-spill-p) marks its stack word (eslots bit 4), a call-clobbered-dead own-stack spill marks
# its stack word (eslots bit 8), and handler/call MV delivery facts advance (xav-a64-hdlv-post). A call leaves x16/x17
# as dead scratch and, when `mv-en` holds and `[x28 + 224]` was clean before the call (`flags` bit 4), seeds `hdlv`
# `DLV` + `FRESH` for any dead `x1..x7` lanes so a verified multi-value receive cascade can revive them.
def xav_a64_step_post(ins: list[Any], st: list[Any], nst: list[Any], mv_en: bool) -> list[Any]:
    op = head(ins)
    if (al_num_eq(al_at(st, 31), 0) and
        (not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("stp-off")) or al_equal(__xar_k, sym("stp-pre")) or al_equal(__xar_k, sym("ldr-x")) or al_equal(__xar_k, sym("ldur-x")) else None))(op)))):
        return nst
    else:
        n0 = (nst if al_num_eq(al_at(st, 33), 0) else (xav_a64_mark_cd_stp(ins, st, nst) if al_truthy(xav_a64_cd_stp_pre_p(ins)) else (xav_a64_mark_cd_own(ins, st, nst) if al_truthy(xav_a64_cd_own_spill_p(ins, st)) else nst)))
        n1 = (
            (
                lambda _s, boff:
                    (
                        lambda w:
                            map_put(n0, 23, map_put(al_at(n0, 23), w, (al_map_get_or(al_at(n0, 23), w, 0) | 4)))
                    )(al_wrap((boff + xav_i3(ins))))
            )(*(xav_a64_stk_base_off(xav_i2(ins), st)))
            if al_truthy(xav_a64_dead_spill_p(ins, st))
            else n0
        )
        n2 = xav_a64_hdlv_post(ins, st, n1)
        if (al_eq(op, sym("bl")) or al_eq(op, sym("blr"))):
            cd7 = (
                (al_at(n2, 33) & 254)
                if (al_truthy(mv_en) and (not al_num_eq((al_at(st, 20) & 16), 0)))
                else 0
            )
            h0 = (al_at(n2, 31) | xav_a64_dead_bits(196608))
            h1 = (h0 if al_num_eq(cd7, 0) else ((cd7 | 256) | (h0 & (2251799813685247 ^ -1))))
            return map_put(map_put(n2, 16, (al_at(n2, 16) | 196608)), 31, h1)
        else:
            return n2

# Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) or after a cleared
# multi-value call (xav-a64-step-post) and only weakened afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as
# left; 256 (FRESH) the multi-value count [x28 + 216] and marker [x28 + 224] unchanged; 512 (MKOK) the entry marker
# proven equal to x29 on this path; 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy
# `gt` only when the entry marker equals x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding
# the entry marker; bits 33..50 x0..x17 holding the entry count; bits 51..58 the dead scratch registers
# (xav-a64-dead-m, xav-a64-hdlv-dead).
def xav_a64_hdlv_post(ins: list[Any], st: list[Any], nst: list[Any]) -> list[Any]:
    h = al_at(st, 31)
    if (al_num_eq(h, 0) and
        (not al_eq(head(ins), sym("ldr-x"))) and
        (not al_eq(head(ins), sym("ldur-x")))):
        return nst
    else:
        hl = (
            (h & 2251799813685247)
            if (al_truthy(al_at(nst, 1)) and
                al_truthy(al_at(nst, 2)) and
                al_num_eq(al_at(st, 3), al_at(nst, 3)))
            else 0
        )
        n2 = map_put(nst, 31, ((0 if al_num_eq(hl, 0) else xav_a64_hdlv_next(ins, st, hl)) | xav_a64_hdlv_dead(ins, st, h)))
        if ((not al_num_eq(hl, 0)) and al_truthy(xav_a64_hdlv_revive_p(ins, st, hl))):
            d = xav_i1(ins)
            clr = (xav_bit(xav_i1(ins)) ^ 2147483647)
            return map_put(map_put(map_put(n2, 16, (al_at(n2, 16) & clr)), 33, (al_at(n2, 33) & clr)), 22, (
                (al_at(n2, 22) | xav_bit(d))
                if al_truthy(xav_a64_elig_reg_p(xav_i3(ins), al_at(st, 22)))
                else al_at(n2, 22)
            ))
        else:
            return n2

# Dead scratch bits (hdlv 51..58) after `ins` from facts `h`: a write retires its registers, while a copy of a dead
# register or a whole-word reload of a marked dead stack word (eslots bit 4) at or above sp into x8 or x11..x17 makes
# the destination dead (a stale word below sp keeps its mark but grants no spill permission).
# local
def xav_a64_hdlv_dead(ins: list[Any], st: list[Any], h: int) -> int:
    op = head(ins)
    dm = xav_a64_dead_m(h)
    d = (dm & (xav_a64_gpr_write_mask(ins) ^ -1))
    rd = (
        xav_i1(ins)
        if ((al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x")) or al_eq(op, sym("mov-rr"))) and
            al_truthy(fixnump(xav_i1(ins))))
        else -1
    )
    return xav_a64_dead_bits(
        (d if (not ((rd >= 0) and (rd < 18) and al_truthy(fixnump(xav_i2(ins))))) else ((
            (d | xav_bit(rd))
            if ((xav_i2(ins) < 18) and (not al_num_eq((dm & xav_bit(xav_i2(ins))), 0)))
            else d
        ) if al_eq(op, sym("mov-rr")) else (d if (not al_truthy(fixnump(xav_i3(ins)))) else (
            lambda is_stk, boff:
                (
                    lambda w:
                        (
                            (d | xav_bit(rd))
                            if (al_truthy(is_stk) and
                                (w >= al_at(st, 0)) and
                                al_num_eq((al_map_get_or(al_at(st, 23), w, 0) & 4), 4))
                            else d
                        )
                )(al_wrap((boff + xav_i3(ins))))
        )(*(xav_a64_stk_base_off(xav_i2(ins), st))))))
    )

# Handler delivery facts of a CFG join of states `a` and `b` (xav-a64-st-merge): the lane, count and flag facts hold
# only when they hold on both edges (AND), and a register stays dead scratch when it is an unknown-offset pointer on an
# edge and, on each edge, either dead scratch or no frame, stack, TC or catch pointer at all.
def xav_a64_hdlv_merge(a: list[Any], b: list[Any]) -> int:
    ha = al_at(a, 31)
    hb = al_at(b, 31)
    return (((ha & hb) & 2251799813685247) | xav_a64_dead_bits(((al_at(a, 16) | al_at(b, 16)) & ((xav_a64_dead_m(ha) | (xav_a64_all_ptr_mask(a) ^ -1)) & (xav_a64_dead_m(hb) | (xav_a64_all_ptr_mask(b) ^ -1))))))

# True when `ins` is the receive's `csel d k s "gt"` reviving dead lane k (1..7, still in DLV of `h`) into d: the flags
# satisfy `gt` only when the entry marker equals x29 and the entry count exceeds J >= k (GTV), so a selected x_k holds
# a delivered value, and s (the tagged nil selected otherwise) holds no pointer, static address or dead lane.
# local
def xav_a64_hdlv_revive_p(ins: list[Any], st: list[Any], h: int) -> bool:
    return (
        (
            (
                (
                    lambda d, k, s:
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            al_bool((s >= 0)) and
                                                            (
                                                                al_bool((s < 31)) and
                                                                al_bool(al_num_eq(((xav_a64_all_ptr_mask(st) | (al_at(st, 25) | al_at(st, 33))) & xav_bit(s)), 0))
                                                            )
                                                        )
                                                        if al_truthy(fixnump(s))
                                                        else None
                                                    )
                                                    if (not al_num_eq((h & xav_bit(k)), 0))
                                                    else None
                                                )
                                                if (k <= ((h >> 12) & 7))
                                                else None
                                            )
                                            if (k >= 1)
                                            else None
                                        )
                                        if al_truthy(fixnump(k))
                                        else None
                                    )
                                    if (d < 31)
                                    else None
                                )
                                if (d >= 0)
                                else None
                            )
                            if al_truthy(fixnump(d))
                            else None
                        )
                )(xav_i1(ins), xav_i2(ins), xav_i3(ins))
                if (not al_num_eq((h & 2048), 0))
                else None
            )
            if al_equal(xav_i4(ins), "gt")
            else None
        )
        if al_eq(head(ins), sym("csel"))
        else None
    )

# Handler delivery facts after `ins` from state `st` with facts `h` (xav-a64-hdlv-post): a call ends them; a write
# retires the lanes and the marker/count registers it overwrites; a store overlapping TC [216, 232) ends FRESH; a load of
# the marker or count while FRESH records its register (xav-a64-hdlv-loads); the flag facts follow xav-a64-hdlv-flags.
# local
def xav_a64_hdlv_next(ins: list[Any], st: list[Any], h: int) -> int:
    wm = xav_a64_gpr_write_mask(ins)
    dlv = (h & (254 & (wm ^ 2147483647)))
    keep = ((wm ^ 2147483647) & 262143)
    fresh = al_bool((not al_num_eq((h & 256), 0)))
    if (al_num_eq(dlv, 0) or al_eq(head(ins), sym("bl")) or al_eq(head(ins), sym("blr"))):
        return 0
    else:
        mr, cr = xav_a64_hdlv_loads(ins, st, fresh, ((h >> 15) & keep), ((h >> 33) & keep))
        return (dlv | ((256 if (al_truthy(fresh) and (not al_truthy(xav_a64_hdlv_mv_store_p(ins, st)))) else 0) | ((h & 512) | (xav_a64_hdlv_flags(ins, st, h) | (al_wrap((mr << 15)) | al_wrap((cr << 33)))))))

# True when store `ins` may write the multi-value count or marker (TC bytes [216, 232) through x28 or a TC pointer).
# local
def xav_a64_hdlv_mv_store_p(ins: list[Any], st: list[Any]) -> bool:
    is_st, base, lo, hi = xav_a64_store_span(ins)
    return (
        (
            lambda is_tc, toff:
                (
                    (al_bool((al_wrap((toff + lo)) < 232)) and al_bool((al_wrap((toff + hi)) > 216)))
                    if al_truthy(is_tc)
                    else None
                )
        )(*(xav_a64_tc_base_off(base, al_at(st, 14))))
        if al_truthy(is_st)
        else None
    )

# Entry marker / count registers `(mr cr)` (x0..x17 masks, written registers already retired) after `ins`: while FRESH
# a qword load of the marker [x28 + 224] or the count [x28 + 216] (ldr-x, ldur-x, or either half of an ldp-off with two
# distinct destinations, through x28 or an exact TC pointer) records its destination.
# local
def xav_a64_hdlv_loads(ins: list[Any], st: list[Any], fresh, mr: int, cr: int) -> tuple[int, int]:
    op = head(ins)
    if (not (al_truthy(fresh) and
        (al_eq(op, sym("ldr-x")) or
            al_eq(op, sym("ldur-x")) or
            (al_eq(op, sym("ldp-off")) and (not al_equal(xav_i1(ins), xav_i2(ins))))))):
        return (mr, cr)
    else:
        is_tc, toff = xav_a64_tc_base_off((xav_i3(ins) if al_eq(op, sym("ldp-off")) else xav_i2(ins)), al_at(st, 14))
        if (not al_truthy(is_tc)):
            return (mr, cr)
        else:
            t0 = al_wrap((toff + (al_wrap((8 * xav_i4(ins))) if al_eq(op, sym("ldp-off")) else xav_i3(ins))))
            b1 = (xav_bit(xav_i1(ins)) if (xav_i1(ins) < 18) else 0)
            b2 = (xav_bit(xav_i2(ins)) if (al_eq(op, sym("ldp-off")) and (xav_i2(ins) < 18)) else 0)
            return ((mr | ((b1 if al_num_eq(t0, 224) else 0) | (b2 if al_num_eq(t0, 216) else 0))), (cr | ((b1 if al_num_eq(t0, 216) else 0) | (b2 if al_num_eq(t0, 208) else 0))))

# Flag facts (EQM, GTV and J of xav-a64-hdlv-post, at their bit positions) after `ins`: `cmp-r m 29` (either order)
# with an entry-marker m in the active frame gives EQM; `ccmp-i c j 4 cc` with an entry-count c gives GTV with J =
# min(j, 7) when `cc` is "eq" under EQM or "gt" under GTV (a failed condition sets NZCV 4, so `gt` fails); `cmp-i c j`
# does under MKOK; movz, mov-rr and csel set no flags and keep them; every other instruction clears them.
# local
def xav_a64_hdlv_flags(ins: list[Any], st: list[Any], h: int) -> int:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("csel")):
        return (h & 31744)
    elif al_equal(__xar_case_k, sym("cmp-r")):
        a = xav_i1(ins)
        b = xav_i2(ins)
        mr = (h >> 15)
        if (al_truthy(al_at(st, 1)) and
            al_truthy(al_at(st, 2)) and
            ((al_num_eq(b, 29) and (a < 18) and (not al_num_eq((mr & xav_bit(a)), 0))) or
                (al_num_eq(a, 29) and (b < 18) and (not al_num_eq((mr & xav_bit(b)), 0))))):
            return 1024
        else:
            return 0
    elif al_equal(__xar_case_k, sym("ccmp-i")) or al_equal(__xar_case_k, sym("cmp-i")):
        c = xav_i1(ins)
        j = xav_i2(ins)
        if (al_truthy(fixnump(c)) and
            (c < 18) and
            (not al_num_eq(((h >> 33) & xav_bit(c)), 0)) and
            al_truthy(fixnump(j)) and
            (j >= 0) and
            al_truthy((
                al_bool((not al_num_eq((h & 512), 0)))
                if al_eq(op, sym("cmp-i"))
                else (
                    al_equal(xav_i3(ins), 4) and
                    (
                        (al_equal(xav_i4(ins), "eq") and al_bool((not al_num_eq((h & 1024), 0)))) or
                        (al_equal(xav_i4(ins), "gt") and al_bool((not al_num_eq((h & 2048), 0))))
                    )
                )
            ))):
            return (2048 | al_wrap(((j if (j < 7) else 7) << 12)))
        else:
            return 0
    else:
        return 0

# Return the unique `eslots` key `w < 0` with `sa` bit 2 set in `ea` and clear in `eb`, or `0` if none / multiple.
# local
def xav_a64_disc_uniq_slot(ea: XaiIntIntMap, eb: XaiIntIntMap) -> int:
    return al_map_fold((lambda acc, k, v: (acc if (al_num_eq(acc, 1) or
        (k >= 0) or
        al_num_eq((v & 2), 0) or
        (not al_num_eq((al_map_get_or(eb, k, 0) & 2), 0))) else (k if al_num_eq(acc, 0) else 1))), 0, ea)

# xav-a64-refine-branch plus the receive's marker check (EQM/MKOK), sound multi-value `x0`-discriminant clearing, and
# tag-5 high-half (`clo-gen`) clearing when every address-taken closure's static `x0` return is proven `(x0 & 7) != 5`.
def xav_a64_refine_branch_mv(imap: list[Any], s: int, e: int, st: list[Any], sa_info: list[Any]) -> tuple[list[Any], list[Any]]:
    st_t0, st_f0 = xav_a64_refine_branch(imap, s, e, st)
    i0 = al_wrap((e - 1))
    ins0 = al_at(imap, i0)
    is_bc = al_eq(head(ins0), sym("bcond"))
    cc = (xav_i1(ins0) if al_truthy(is_bc) else "")
    dm, sw = (
    xav_a64_sa_disc_clear(imap, s, i0, st, al_at(sa_info, 0))
    if (al_truthy(is_bc) and (al_equal(cc, "eq") or al_equal(cc, "ne")))
    else (0, 0)
)
    st_t1 = (
        xav_a64_st_drop_sa_mask(st_t0, dm, sw)
        if (((not al_num_eq(dm, 0)) or (sw < 0)) and al_equal(cc, "eq"))
        else st_t0
    )
    st_f1 = (
        xav_a64_st_drop_sa_mask(st_f0, dm, sw)
        if (((not al_num_eq(dm, 0)) or (sw < 0)) and al_equal(cc, "ne"))
        else st_f0
    )
    tr, tk = (
    xav_a64_tag_test_info(imap, s, i0)
    if (al_truthy(is_bc) and
        (al_equal(cc, "eq") or al_equal(cc, "ne")) and
        ((not al_num_eq((al_at(st, 25) >> 30), 0)) or (al_len(al_at(st, 23)) > 0)))
    else (-1, -1)
)
    pr = (
        xav_a64_t5_pred_arg_reg(
            imap,
            al_wrap((i0 - 3)),
            (al_wrap((i0 - 10)) if (al_wrap((i0 - 10)) > s) else s),
            0
        )
        if (al_truthy(is_bc) and
            (al_equal(cc, "eq") or al_equal(cc, "ne")) and
            (tk < 0) and
            (i0 >= al_wrap((s + 2))) and
            (not al_num_eq((al_at(st, 25) >> 30), 0)) and
            al_truthy((
                lambda p1, p2:
                    (
                        al_eq(head(p1), sym("cmp-i")) and
                        (
                            al_equal(xav_i1(p1), 0) and
                            (
                                al_equal(xav_i2(p1), 7) and
                                (
                                    al_eq(head(p2), sym("bl")) and
                                    (stringp(xav_i1(p2)) and al_bool((xav_i1(p2) in al_at(sa_info, 6))))
                                )
                            )
                        )
                    )
            )(al_at(imap, al_wrap((i0 - 1))), al_at(imap, al_wrap((i0 - 2))))))
        else -1
    )
    st_t = (xav_a64_st_drop_slot_from_ld(xav_a64_st_drop_hi(st_t1, tr), imap, al_wrap((i0 - 3)), tr, None) if ((al_num_eq(tk, 5) or al_num_eq(tk, 1)) and al_equal(cc, "eq")) else (xav_a64_st_drop_hi(st_t1, pr) if ((pr >= 0) and al_equal(cc, "ne")) else st_t1))
    st_f = (xav_a64_st_drop_slot_from_ld(xav_a64_st_drop_hi(st_f1, tr), imap, al_wrap((i0 - 3)), tr, None) if ((al_num_eq(tk, 5) or al_num_eq(tk, 1)) and al_equal(cc, "ne")) else (xav_a64_st_drop_hi(st_f1, pr) if ((pr >= 0) and al_equal(cc, "eq")) else st_f1))
    if ((not al_truthy(is_bc)) or al_num_eq((al_at(st, 31) & 1024), 0)):
        return (st_t, st_f)
    elif al_equal(cc, "ne"):
        return ((st_t if al_num_eq((al_at(st, 31) & 256), 0) else xav_a64_st_set_bit(st_t, 20, 16)), xav_a64_st_set_bit(st_f, 31, 512))
    elif al_equal(cc, "eq"):
        return (xav_a64_st_set_bit(st_t, 31, 512), (st_f if al_num_eq((al_at(st, 31) & 256), 0) else xav_a64_st_set_bit(st_f, 20, 16)))
    else:
        return (st_t, st_f)

# Return the GPR return-lane mask (`x0..x7`) of function `nm` (`255` for MV publishers, `rmv-m[nm]` for raw-mv, else 1).
# local
def xav_a64_sa_fn_ret_m(nm: str, mv_sets: list[Any], rmv_m: XaiStrIntMap) -> int:
    if (nm in al_at(mv_sets, 0)):
        return 255
    else:
        return al_map_get_or(rmv_m, nm, 1)

# Return the input GPR bitmask (`x0..x7`) whose static-label taint passes to `x0` for runtime field/element readers.
# local
def xav_a64_rt_sa_pass_mask(lbl) -> int:
    if (not (stringp(lbl) and
        (al_len(lbl) >= 6) and
        al_num_eq(al_at(lbl, 0), 114) and
        al_num_eq(al_at(lbl, 1), 116) and
        al_num_eq(al_at(lbl, 2), 95))):
        return 0
    else:
        __xar_case_k = al_at(lbl, 3)
        if al_equal(__xar_case_k, 98):
            if (al_equal(lbl, "rt_b_car") or
                al_equal(lbl, "rt_b_cdr") or
                al_equal(lbl, "rt_b_caar") or
                al_equal(lbl, "rt_b_cadr") or
                al_equal(lbl, "rt_b_cdar") or
                al_equal(lbl, "rt_b_cddr") or
                al_equal(lbl, "rt_b_vec_ref") or
                al_equal(lbl, "rt_b_at") or
                al_equal(lbl, "rt_b_elt") or
                al_equal(lbl, "rt_b_reverse") or
                al_equal(lbl, "rt_b_vecx_tail") or
                al_equal(lbl, "rt_b_vecx_take") or
                al_equal(lbl, "rt_b_vecx_drop") or
                al_equal(lbl, "rt_b_vecx_sub") or
                al_equal(lbl, "rt_b_map_get") or
                al_equal(lbl, "rt_b_map_get_raw") or
                al_equal(lbl, "rt_b_map_get_sym_raw") or
                al_equal(lbl, "rt_b_map_get_id_sub") or
                al_equal(lbl, "rt_b_map_get_str_sub") or
                al_equal(lbl, "rt_b_get") or
                al_equal(lbl, "rt_b_str") or
                al_equal(lbl, "rt_b_force")):
                return 1
            elif (al_equal(lbl, "rt_b_nth") or al_equal(lbl, "rt_b_assoc") or al_equal(lbl, "rt_b_member")):
                return 2
            elif (al_equal(lbl, "rt_b_append") or
                al_equal(lbl, "rt_b_vecx_append") or
                al_equal(lbl, "rt_b_vecx_push")):
                return 3
            else:
                return 0
        elif al_equal(__xar_case_k, 102):
            if al_equal(lbl, "rt_fbip_reverse"):
                return 1
            else:
                return 0
        elif al_equal(__xar_case_k, 109):
            if al_equal(lbl, "rt_map_get_str_range"):
                return 1
            else:
                return 0
        else:
            return 0

# Record address-taken closure targets (`xfn_*` with exact `rt_alloc_clo` arity or `-1`, or `xclo_*` with `-1`) from
# `lbl` into `(ataken, ext-clo)`.
# local
def xav_a64_sa_add_ataken(lbl, ar: int, cfgm: dict[Any, Any], ataken: dict[Any, Any], ext_clo: bool) -> tuple[dict[Any, Any], bool]:
    if (not stringp(lbl)):
        return (ataken, ext_clo)
    elif (lbl in cfgm):
        return (xav_a64_sa_ataken_put(ataken, lbl, ar), ext_clo)
    elif al_truthy(xav_sclo_lbl_p(lbl)):
        ls = xav_sclo_code_lbls(lbl)
        res = xav_list_fold(
            (lambda acc, fn: (cons(xav_a64_sa_ataken_put(head(acc), fn, -1), True) if (fn in cfgm) else acc)),
            cons(ataken, None),
            ls
        )
        return (head(res), (
            ext_clo
            if al_truthy(ext_clo)
            else (al_bool((not al_truthy(tail(res)))) and al_bool((not al_truthy(xav_sclo_same_unit_p(lbl)))))
        ))
    else:
        return (ataken, ext_clo)

# Single linear scan of `imap[i..n)` returning `(values flags ataken ext-clo)`: bit 0 (`1`) = has `adr-lbl`/`adr-lbl-add`,
# bit 1 (`2`) = has indirect call, bit 2 (`4`) = touches FP/SIMD, bit 3 (`8`) = RO-literal load op, bit 4 (`16`) =
# direct self-recursion to `nm`, bit 5 (`32`) = calls `rt_w1d_vec_writable`.
# local
def xav_a64_sa_scan_fn(imap: list[Any], i: int, n: int, m: int, nm: str, cfgm: dict[Any, Any], ataken: dict[Any, Any], ext_clo: bool) -> tuple[int, dict[Any, Any], bool]:
    if (i >= n):
        return (m, ataken, ext_clo)
    else:
        ins = al_at(imap, i)
        op = head(ins)
        if (al_eq(op, sym("adr-lbl")) or al_eq(op, sym("adr-lbl-add"))):
            lbl = xav_i2(ins)
            ar = (
                xav_a64_sa_alloc_clo_arity(
                    imap,
                    al_wrap((i + 1)),
                    (al_wrap((i + 7)) if (al_wrap((i + 7)) < n) else n),
                    -1
                )
                if (al_eq(op, sym("adr-lbl")) and al_equal(xav_i1(ins), 0))
                else -1
            )
            ro_adr = (
                64
                if (stringp(lbl) and
                    ((al_eq(op, sym("adr-lbl")) and al_truthy(xav_amir_user_ns_p(lbl, "xba_dfk_"))) or
                        (al_eq(op, sym("adr-lbl-add")) and
                            al_equal(xav_i3(ins), 2) and
                            al_truthy(xav_amir_user_ns_p(lbl, "xstr_")))))
                else 0
            )
            at1, ex1 = xav_a64_sa_add_ataken(lbl, ar, cfgm, ataken, ext_clo)
            return xav_a64_sa_scan_fn(imap, al_wrap((i + 1)), n, (m | (1 | ro_adr)), nm, cfgm, at1, ex1)
        else:
            m1 = (lambda __xar_k: (m if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("mov-rr")) or al_equal(__xar_k, sym("movz")) or al_equal(__xar_k, sym("movn")) or al_equal(__xar_k, sym("movk")) or al_equal(__xar_k, sym("add-i")) or al_equal(__xar_k, sym("sub-i")) or al_equal(__xar_k, sym("add-i12")) or al_equal(__xar_k, sym("sub-i12")) or al_equal(__xar_k, sym("adds-i")) or al_equal(__xar_k, sym("subs-i")) or al_equal(__xar_k, sym("cmp-i")) or al_equal(__xar_k, sym("cmp-r")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("ldur-x")) or al_equal(__xar_k, sym("ldr-x")) or al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("stp-off")) or al_equal(__xar_k, sym("ldp-off")) or al_equal(__xar_k, sym("stp-pre")) or al_equal(__xar_k, sym("ldp-post")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("and-bm")) or al_equal(__xar_k, sym("orr-bm")) or al_equal(__xar_k, sym("eor-bm")) or al_equal(__xar_k, sym("ubfm")) or al_equal(__xar_k, sym("sbfm")) or al_equal(__xar_k, sym("add-r")) or al_equal(__xar_k, sym("sub-r")) or al_equal(__xar_k, sym("orr-r")) or al_equal(__xar_k, sym("eor-r")) or al_equal(__xar_k, sym("and-r")) or al_equal(__xar_k, sym("bic-r")) or al_equal(__xar_k, sym("mul")) or al_equal(__xar_k, sym("sdiv")) or al_equal(__xar_k, sym("udiv")) or al_equal(__xar_k, sym("cset")) or al_equal(__xar_k, sym("csel")) or al_equal(__xar_k, sym("tst-bm")) or al_equal(__xar_k, sym("brk")) or al_equal(__xar_k, sym("nop")) else ((m | 2) if al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("br")) else ((m | 8) if al_equal(__xar_k, sym("ldr-rb")) or al_equal(__xar_k, sym("ldr-rx")) or al_equal(__xar_k, sym("ldr-rw")) or al_equal(__xar_k, sym("ldr-rh")) else ((m | 12) if al_equal(__xar_k, sym("ldr-rd")) or al_equal(__xar_k, sym("ldur-d")) or al_equal(__xar_k, sym("ldr-d")) else ((
                lambda tgt:
                    (
                        lambda m0:
                            (
                                lambda m2:
                                    ((m2 | 32) if (al_eq(op, sym("bl")) and al_equal(tgt, "rt_w1d_vec_writable")) else m2)
                            )(((m0 | 16) if al_equal(tgt, nm) else m0))
                    )((
                            (m | 2)
                            if (al_equal(tgt, "rt_call_clo") or
                                al_equal(tgt, "rt_b_funcall") or
                                al_equal(tgt, "rt_b_apply") or
                                al_equal(tgt, "rt_tail_guard"))
                            else m
                        ))
            )(xav_i1(ins)) if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("b")) else (
                (m | 4)
                if (al_num_eq((m & 4), 0) and
                    (al_truthy(xav_a64_fp_to_gpr_op_p(op)) or
                        al_truthy(xav_a64_fp_store_op_p(op)) or
                        (not al_num_eq(xav_a64_fp_dest_mask(ins), 0))))
                else m
            )))))))(op)
            return xav_a64_sa_scan_fn(imap, al_wrap((i + 1)), n, m1, nm, cfgm, ataken, ext_clo)

# Reject a direct call or tail transfer to user callee `tgt` when a static-label-tainted argument (GPR `x0..x7` in
# either `sa-m` half, FP, or TC word read by `tgt`) enters a parameter lane that `tgt` (or a transitive callee) stores through.
# local
def xav_a64_sa_param_store_err(tgt: str, st: list[Any], ctx: list[Any], fn_name: str, idx: int) -> str:
    sa_raw = al_at(st, 25)
    sa8 = (((sa_raw & 1073741823) | (sa_raw >> 30)) & 255)
    fsa = (al_at(st, 28) & 4294902015)
    tcf = al_at(st, 24)
    if (al_num_eq(sa8, 0) and al_num_eq(fsa, 0) and al_num_eq(al_len(tcf), 0)):
        return ""
    else:
        sv = al_map_get_or(al_at(al_at(ctx, 9), 0), tgt, None)
        stin = (0 if (sv is None) else (al_at(sv, 5) & 1023))
        if al_num_eq(stin, 0):
            return ""
        else:
            tr = (al_at(sv, 7) if (al_len(sv) >= 8) else 8589934591)
            tsink = xav_a64_sa_tsink_mask(tr)
            tcin = (
                512
                if ((not al_num_eq((stin & 512), 0)) and al_truthy(xav_a64_tcf_hits_rd_p(tcf, tsink)))
                else 0
            )
            hit = ((sa8 | ((0 if al_num_eq(fsa, 0) else 256) | tcin)) & stin)
            if al_num_eq(hit, 0):
                return ""
            else:
                return xav_a64_sa_sink_msg(hit, tgt, fn_name, idx)

# Reject an indirect closure call (`blr`, closure tail `br`, or closure `rt_tail_guard`) when any active static-tainted
# argument (`arg-mask` of `x0..x7`, FP, or TC) hits the closure store-through-parameter mask (exact target mask when `x9`
# carries a local static closure `consts` marker `<= -281474976711000`, else arity-scoped `clo-astin` / `clo-stin`).
def xav_a64_sa_ind_store_err(st: list[Any], ctx: list[Any], arg_mask: int, fn_name: str, idx: int, who: str) -> str:
    sa_info = al_at(ctx, 9)
    cstin0 = al_at(sa_info, 4)
    if al_num_eq(cstin0, 0):
        return ""
    else:
        imap = al_at(ctx, 3)
        c9 = al_map_get_or(al_at(st, 13), 9, 0)
        sc_ok = xav_a64_sclo_mark_p(c9)
        ar = (
            xav_a64_sa_ind_call_arity(
                imap,
                al_wrap((idx - 1)),
                (al_wrap((idx - 16)) if (al_wrap((idx - 16)) > 0) else 0)
            )
            if ((not al_truthy(sc_ok)) and vecp(imap))
            else -1
        )
        cstin = (
            al_wrap((-281474976711000 - c9))
            if al_truthy(sc_ok)
            else xav_a64_sa_cstin_for(cstin0, al_at(sa_info, 5), ar)
        )
        if al_num_eq(cstin, 0):
            return ""
        else:
            sa_raw = al_at(st, 25)
            sa8 = ((((sa_raw & 1073741823) | (sa_raw >> 30)) & 255) & arg_mask)
            fsa = (0 if al_num_eq((al_at(st, 28) & 4294902015), 0) else 256)
            tcin = (512 if al_truthy(xav_a64_tcf_has_sa_p(al_at(st, 24))) else 0)
            hit = ((sa8 | (fsa | tcin)) & cstin)
            if al_num_eq(hit, 0):
                return ""
            else:
                return xav_a64_sa_sink_msg(hit, who, fn_name, idx)

# Check whether any staged argument `j` in `0..narg-1` at `[boff + (skip + j)*8]` carries static-label taint (`eslots`
# bit 2) into `cstin` (arg `j < 8` checked against bit `j`, extra arg `j >= 8` against TC bit 9).
# local
def xav_a64_sa_staged_hit_p(es: XaiIntIntMap, boff: int, skip: int, j: int, narg: int, cstin: int) -> bool:
    if (j >= narg):
        return None
    elif (al_truthy((
            al_bool((not al_num_eq((cstin & xav_bit(j)), 0)))
            if (j < 8)
            else al_bool((not al_num_eq((cstin & 512), 0)))
        )) and
        al_truthy(xav_a64_word_bit_overlap_p(
            es,
            al_wrap((boff + al_wrap((al_wrap((skip + j)) * 8)))),
            al_wrap((boff + al_wrap((al_wrap((al_wrap((skip + j)) + 1)) * 8)))),
            18
        ))):
        return True
    else:
        return xav_a64_sa_staged_hit_p(es, boff, skip, al_wrap((j + 1)), narg, cstin)

# Reject a closure dispatcher call (`rt_call_clo`, `rt_b_funcall`, `rt_b_apply`) when arity-scoped `clo-stin != 0` and
# any staged argument word matching `clo-stin` (or FP/TC) carries static-label taint.
# local
def xav_a64_sa_ind_disp_err(tgt: str, st: list[Any], ctx: list[Any], creg: int, areg: int, skip: int, fn_name: str, idx: int) -> str:
    sa_info = al_at(ctx, 9)
    cstin0 = al_at(sa_info, 4)
    if al_num_eq(cstin0, 0):
        return ""
    else:
        has_k = (al_bool((creg in al_at(st, 13))) and al_bool(((al_at(st, 13)).get(creg) >= 0)))
        k = ((al_at(st, 13)).get(creg) if al_truthy(has_k) else 8)
        narg = al_wrap((k - skip))
        c0 = (al_map_get_or(al_at(st, 13), 0, 0) if al_equal(tgt, "rt_call_clo") else ((
            lambda xo:
                (al_map_get_or(al_at(st, 13), al_wrap((4000 + xo)), 0) if ((xo < 0) and (xo >= -1000)) else 0)
        )(al_wrap(((al_at(st, 15)).get(areg) - al_at(st, 3)))) if ((areg in al_at(st, 15)) and al_truthy(al_at(st, 1))) else 0))
        sc_ok = xav_a64_sclo_mark_p(c0)
        ar = (
            narg
            if ((not al_truthy(sc_ok)) and
                (not al_equal(tgt, "rt_b_apply")) and
                al_truthy(has_k) and
                (narg >= 0))
            else -1
        )
        cstin = (
            al_wrap((-281474976711000 - c0))
            if al_truthy(sc_ok)
            else xav_a64_sa_cstin_for(cstin0, al_at(sa_info, 5), ar)
        )
        if al_num_eq(cstin, 0):
            return ""
        else:
            fsa = (0 if al_num_eq((al_at(st, 28) & 4294902015), 0) else 256)
            tcin = (512 if al_truthy(xav_a64_tcf_has_sa_p(al_at(st, 24))) else 0)
            hit0 = ((fsa | tcin) & cstin)
            if (not al_num_eq(hit0, 0)):
                return xav_a64_sa_sink_msg(hit0, tgt, fn_name, idx)
            elif (al_num_eq((cstin & 767), 0) or (not (areg in al_at(st, 15)))):
                return ""
            else:
                boff = (al_at(st, 15)).get(areg)
                hit = (
                    xav_a64_sa_staged_hit_p(al_at(st, 23), boff, skip, 0, narg, cstin)
                    if ((not al_equal(tgt, "rt_b_apply")) and al_truthy(has_k) and (narg >= 0) and (narg <= 32))
                    else (
                        (
                            xav_a64_word_bit_overlap_p(
                                al_at(st, 23),
                                al_wrap((boff + al_wrap((skip * 8)))),
                                al_wrap((boff + al_wrap(((k if (k < 8) else 8) * 8)))),
                                18
                            )
                            if (not al_num_eq((cstin & 255), 0))
                            else None
                        )
                        if (narg > 0)
                        else None
                    )
                )
                if (not al_truthy(hit)):
                    return ""
                else:
                    return (fn_name + "@" + str(idx) + ": forbidden static code/data label address in staged arguments to " + tgt + " (stores through parameter)")

# Scan `imap[s..i)` backward up to 8 instructions for a constant `(movz r imm 0)` setting register `r`, or -1.
def xav_a64_sa_find_movz(imap: list[Any], j: int, lim: int, r: int) -> int:
    if (j < lim):
        return -1
    else:
        ins = al_at(imap, j)
        if (al_eq(head(ins), sym("movz")) and al_equal(xav_i1(ins), r) and al_equal(xav_i3(ins), 0)):
            return xav_i2(ins)
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(r)), 0)):
            return -1
        else:
            return xav_a64_sa_find_movz(imap, al_wrap((j - 1)), lim, r)

# Union provenances of staged arguments `[boff + (skip + j)*8]` for `j < narg` matching sink mask `m10`.
# local
def xav_a64_sa_staged_loop(sp_sa, sp_unk: int, boff: int, skip: int, j: int, narg: int, m10: int, acc: int) -> int:
    if (j >= narg):
        return acc
    else:
        hit = (
            al_bool((not al_num_eq((m10 & xav_bit(j)), 0)))
            if (j < 8)
            else al_bool((not al_num_eq((m10 & 512), 0)))
        )
        return xav_a64_sa_staged_loop(sp_sa, sp_unk, boff, skip, al_wrap((j + 1)), narg, m10, (
            (acc | xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((boff + al_wrap((al_wrap((skip + j)) * 8)))), 8))
            if al_truthy(hit)
            else acc
        ))

# Compute exact staged-argument provenance hitting `m10` at a `rt_call_clo` / `rt_b_funcall` / `rt_b_apply` call,
# falling back to `sp-all` when the staged count or base offset is unknown (or for `rt_b_apply`).
# local
def xav_a64_sa_staged_prov(tgt: Any, imap: list[Any], s: int, i: int, m10: int, sp_sa, sp_unk: int, sp_off) -> int:
    if al_num_eq((m10 & 767), 0):
        return 0
    else:
        is_cc = al_equal(tgt, "rt_call_clo")
        is_fc = al_equal(tgt, "rt_b_funcall")
        creg = (1 if al_truthy(is_cc) else 0)
        areg = (2 if al_truthy(is_cc) else 1)
        skip = (0 if al_truthy(is_cc) else 1)
        lim = (al_wrap((i - 8)) if (al_wrap((i - 8)) > s) else s)
        k = (
            xav_a64_sa_find_movz(imap, al_wrap((i - 1)), lim, creg)
            if (al_truthy(is_cc) or al_truthy(is_fc))
            else -1
        )
        if ((al_truthy(is_cc) or al_truthy(is_fc)) and
            (k >= skip) and
            (k <= 32) and
            (not (sp_off is None)) and
            (areg in sp_off)):
            return xav_a64_sa_staged_loop(sp_sa, sp_unk, sp_off.get(areg), skip, 0, al_wrap((k - skip)), m10, 0)
        elif al_num_eq((m10 & 255), 0):
            return 0
        else:
            return xav_a64_sa_stk_all(sp_sa, sp_unk)

# Update `(sp-sa sp-unk tc stin)` across one store instruction `ins` with per-word pair precision (LOW-3) and downward
# parameter-store sink tracking (`stin`). `sp-rel` is unboxed `sp - x29` (`<= 0` when known, `1` when unknown).
# local
def xav_a64_sa_step_store(ins: list[Any], p0: int, p1: int, p2: int, p3: int, p4: int, p5: int, fp0: int, fp1: int, fph: int, spm: int, tcm: int, tc, sp_sa, sp_unk: int, sp_rel: int, sp_off) -> tuple[Any, int, Any, int]:
    op = head(ins)
    dbase = xav_a64_dyn_store_base(ins)
    if (dbase >= 0):
        didx = xav_a64_dyn_index(ins)
        st_b = (
            0
            if (al_num_eq(dbase, 31) or
                al_num_eq(dbase, 29) or
                al_num_eq(dbase, 28) or
                (not al_num_eq(((spm | tcm) & xav_a64_reg_bit(dbase, None)), 0)))
            else xav_a64_p_get(dbase, p0, p1, p2, p3, p4, p5)
        )
        st_i = (xav_a64_p_get(didx, p0, p1, p2, p3, p4, p5) if ((didx >= 0) and (didx < 30)) else 0)
        st_m = (st_b | st_i)
        dp = (
            xav_a64_fp_get(xav_i1(ins), fp0, fp1, fph)
            if al_truthy(xav_a64_fp_store_op_p(op))
            else xav_a64_p_get(xav_i1(ins), p0, p1, p2, p3, p4, p5)
        )
        is_sp = (
            al_bool(al_num_eq(dbase, 31)) or
            (
                al_bool(al_num_eq(dbase, 29)) or
                al_bool((not al_num_eq((spm & xav_a64_reg_bit(dbase, None)), 0)))
            )
        )
        is_tc = (
            al_bool(al_num_eq(dbase, 28)) or
            al_bool((not al_num_eq((tcm & xav_a64_reg_bit(dbase, None)), 0)))
        )
        return (sp_sa, ((sp_unk | dp) if al_truthy(is_sp) else sp_unk), (xav_a64_sa_tc_or_unk(tc, dp) if al_truthy(is_tc) else tc), (st_m & 3071))
    else:
        is_st, base, lo, _hi = xav_a64_store_span(ins)
        if (not al_truthy(is_st)):
            return (sp_sa, sp_unk, tc, 0)
        else:
            is_fp = xav_a64_fp_store_op_p(op)
            v1 = (
                xav_a64_fp_get(xav_i1(ins), fp0, fp1, fph)
                if al_truthy(is_fp)
                else xav_a64_p_get(xav_i1(ins), p0, p1, p2, p3, p4, p5)
            )
            is_pr = (
                al_eq(op, sym("stp-off")) or
                (al_eq(op, sym("stp-pre")) or (al_eq(op, sym("stp-d-off")) or al_eq(op, sym("stp-q-off"))))
            )
            v2 = (
                (
                    xav_a64_fp_get(xav_i2(ins), fp0, fp1, fph)
                    if al_truthy(is_fp)
                    else xav_a64_p_get(xav_i2(ins), p0, p1, p2, p3, p4, p5)
                )
                if al_truthy(is_pr)
                else 0
            )
            vall = (v1 | v2)
            is_sp_exact = (al_bool(al_num_eq(base, 31)) and al_bool((sp_rel <= 0)))
            is_x29 = (
                True
                if al_num_eq(base, 29)
                else (
                    is_sp_exact
                    if al_truthy(is_sp_exact)
                    else (al_bool((not (sp_off is None))) and al_bool((base in sp_off)))
                )
            )
            xlo = (lo if al_num_eq(base, 29) else (al_wrap((sp_rel + lo)) if al_truthy(is_sp_exact) else (al_wrap((sp_off.get(base) + lo)) if al_truthy(is_x29) else lo)))
            if (al_truthy(is_x29) and
                (al_eq(op, sym("str-x")) or
                    al_eq(op, sym("stur-x")) or
                    al_eq(op, sym("str-d")) or
                    al_eq(op, sym("stur-d")))):
                return (xav_a64_sa_stk_put(sp_sa, xlo, v1), sp_unk, tc, 0)
            elif (al_truthy(is_x29) and
                (al_eq(op, sym("stp-off")) or al_eq(op, sym("stp-pre")) or al_eq(op, sym("stp-d-off")))):
                return (xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v2), sp_unk, tc, 0)
            elif (al_truthy(is_x29) and (al_eq(op, sym("str-q")) or al_eq(op, sym("stur-q")))):
                return (xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v1), sp_unk, tc, 0)
            elif (al_truthy(is_x29) and al_eq(op, sym("stp-q-off"))):
                s1 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v1)
                s2 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(s1, al_wrap((xlo + 16)), v2), al_wrap((xlo + 24)), v2)
                return (s2, sp_unk, tc, 0)
            elif (al_num_eq(base, 31) or
                al_truthy(is_x29) or
                ((base >= 0) and (base < 31) and (not al_num_eq((spm & xav_bit(base)), 0)))):
                return (sp_sa, (sp_unk | vall), tc, 0)
            elif (al_num_eq(base, 28) and
                (lo >= 512) and
                (lo < 8704) and
                (al_eq(op, sym("str-x")) or
                    al_eq(op, sym("stur-x")) or
                    al_eq(op, sym("str-d")) or
                    al_eq(op, sym("stur-d")))):
                return (sp_sa, sp_unk, xav_a64_sa_tc_put(tc, lo, v1), 0)
            elif (al_num_eq(base, 28) and
                (lo >= 512) and
                (lo < 8696) and
                (al_eq(op, sym("stp-off")) or al_eq(op, sym("stp-d-off")))):
                return (sp_sa, sp_unk, xav_a64_sa_tc_put(xav_a64_sa_tc_put(tc, lo, v1), al_wrap((lo + 8)), v2), 0)
            elif (al_num_eq(base, 28) or
                ((base >= 0) and (base < 31) and (not al_num_eq((tcm & xav_bit(base)), 0)))):
                return (sp_sa, sp_unk, xav_a64_sa_tc_or_unk(tc, vall), 0)
            else:
                return (sp_sa, sp_unk, tc, (xav_a64_p_get(base, p0, p1, p2, p3, p4, p5) & 3071))

# Advance state `(p0..p5, fp0, fp1, fph, spm, tcm, tc, sp-sa, sp-unk, sp-rel, sp-off)` across one generic non-control
# instruction `ins`, returning `(values next-st-vec stin tcrd)`.
# local
def xav_a64_sa_step_generic(ins: list[Any], p0: int, p1: int, p2: int, p3: int, p4: int, p5: int, fp0: int, fp1: int, fph: int, spm: int, tcm: int, tc, sp_sa, sp_unk: int, sp_rel: int, sp_off, tc_probe: int, xstr_b: bool) -> tuple[list[Any], int, int]:
    op = head(ins)
    w30 = (xav_a64_gpr_write_mask(ins) & 1073741823)
    dm = xav_a64_fp_dest_mask(ins)
    vrm = xav_a64_gpr_val_read_mask(ins)
    spm1 = (
        spm
        if al_num_eq(w30, 0)
        else (
            lambda s0:
                (
                    lambda s1:
                        (
                            lambda z0:
                                (
                                    lambda wr0:
                                        (
                                            lambda wr:
                                                (
                                                    lambda z11:
                                                        (
                                                            lambda okw0:
                                                                (
                                                                    lambda okw:
                                                                        (xav_a64_spm_pack(s1, z0, wr, z11, okw) | (((spm & 8796093022208) if al_num_eq((w30 & 1), 0) else 0) | ((spm & 17592186044416) if al_num_eq((w30 & 2), 0) else 0)))
                                                                )((31 if ((okw0 >= 31) or (not al_num_eq((w30 & xav_bit(okw0)), 0))) else okw0))
                                                        )(((spm >> 38) & 31))
                                                )((1 if (al_num_eq((w30 & 2048), 0) and (not al_num_eq((spm & 137438953472), 0))) else 0))
                                        )((31 if ((wr0 >= 31) or (not al_num_eq((w30 & (1 | xav_bit(wr0))), 0))) else wr0))
                                )(((spm >> 32) & 31))
                        )((1 if (al_num_eq((w30 & 1), 0) and (not al_num_eq((spm & 2147483648), 0))) else 0))
                )(((s0 | w30) if (not al_num_eq((vrm & (spm & 2147483647)), 0)) else s0))
        )(((spm & (w30 ^ 2147483647)) | 536870912))
    )
    tcm1 = (
        tcm
        if al_num_eq(w30, 0)
        else (
            lambda tlo0:
                (
                    lambda tlo:
                        (lambda nhi: (tlo | al_wrap((nhi << 30))))(((tcm >> 30) & ((w30 & 536870911) ^ 536870911)))
                )(((tlo0 | w30) if (not al_num_eq(((vrm & 1073741823) & (tcm & 1073741823)), 0)) else tlo0))
        )((((tcm & 1073741823) & (w30 ^ 1073741823)) | 268435456))
    )
    sr1 = (
        (al_wrap((sp_rel + al_wrap((8 * xav_i4(ins))))) if (sp_rel <= 0) else 1)
        if (al_eq(op, sym("stp-pre")) and al_equal(xav_i3(ins), 31))
        else sp_rel
    )
    so1 = (None if (sp_off is None) else xav_a64_spoff_del_mask(sp_off, w30))
    w = xav_a64_load_width(op)
    gv, tr1 = ((0, 0) if al_num_eq(w30, 0) else ((xav_a64_fp_read_mask(xav_a64_fp_src_mask(ins), fp0, fp1, fph, 0), 0) if al_truthy(xav_a64_fp_to_gpr_op_p(op)) else ((
    lambda di, b:
        ((
            lambda tc_p:
                (((
                    xav_a64_sa_stk_all(sp_sa, sp_unk)
                    if (al_num_eq(b, 31) or
                        (not al_num_eq((spm & xav_a64_reg_bit(b, None)), 0)) or
                        (not al_num_eq((spm & xav_a64_reg_bit(di, None)), 0)))
                    else 0
                ) | (((512 | xav_a64_sa_tc_out(tc)) if al_truthy(tc_p) else 0) | ((0 if al_truthy(xstr_b) else xav_a64_p_get(b, p0, p1, p2, p3, p4, p5)) | xav_a64_p_get(di, p0, p1, p2, p3, p4, p5)))), (4294967296 if al_truthy(tc_p) else 0))
        )((
                al_bool(al_num_eq(b, 28)) or
                (
                    al_bool((not al_num_eq((tcm & xav_a64_reg_bit(b, None)), 0))) or
                    al_bool((not al_num_eq((tcm & xav_a64_reg_bit(di, None)), 0)))
                )
            )) if (di >= 0) else xav_a64_sa_loadw(b, xav_a64_load_off(ins), w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, tc_probe))
)(xav_a64_dyn_index(ins), (xav_i3(ins) if (al_eq(op, sym("ldp-off")) or al_eq(op, sym("ldp-post"))) else xav_i2(ins))) if (w > 0) else (xav_a64_p_read_mask((vrm & 1073741823), p0, p1, p2, p3, p4, p5, 0), 0))))
    sp1, su1, tc1, st1 = (lambda __xar_k: ((sp_sa, sp_unk, tc, 0) if al_equal(__xar_k, sym("add-r")) or al_equal(__xar_k, sym("sub-r")) or al_equal(__xar_k, sym("orr-r")) or al_equal(__xar_k, sym("eor-r")) or al_equal(__xar_k, sym("and-r")) or al_equal(__xar_k, sym("csel")) or al_equal(__xar_k, sym("movk")) or al_equal(__xar_k, sym("mul")) or al_equal(__xar_k, sym("sdiv")) or al_equal(__xar_k, sym("udiv")) or al_equal(__xar_k, sym("madd")) or al_equal(__xar_k, sym("msub")) or al_equal(__xar_k, sym("add-r-lsl")) or al_equal(__xar_k, sym("add-r-lsr")) or al_equal(__xar_k, sym("add-r-asr")) or al_equal(__xar_k, sym("orr-r-lsl")) or al_equal(__xar_k, sym("add-ext")) or al_equal(__xar_k, sym("sub-ext")) or al_equal(__xar_k, sym("ldr-w")) or al_equal(__xar_k, sym("ldur-w")) or al_equal(__xar_k, sym("ldr-b")) or al_equal(__xar_k, sym("ldur-b")) or al_equal(__xar_k, sym("ldr-h")) or al_equal(__xar_k, sym("ldur-h")) or al_equal(__xar_k, sym("ldr-rx")) or al_equal(__xar_k, sym("ldr-rb")) or al_equal(__xar_k, sym("ldr-rd")) or al_equal(__xar_k, sym("ldur-d")) or al_equal(__xar_k, sym("ldr-d")) or al_equal(__xar_k, sym("fcmp-d")) or al_equal(__xar_k, sym("fadd-d")) or al_equal(__xar_k, sym("fsub-d")) or al_equal(__xar_k, sym("fmul-d")) or al_equal(__xar_k, sym("fdiv-d")) or al_equal(__xar_k, sym("fmov-dd")) or al_equal(__xar_k, sym("fmov-di")) or al_equal(__xar_k, sym("v-movi0")) or al_equal(__xar_k, sym("fmov-dx")) or al_equal(__xar_k, sym("fmov-xd")) or al_equal(__xar_k, sym("scvtf-dx")) or al_equal(__xar_k, sym("fcvtzs-xd")) or al_equal(__xar_k, sym("v-dup-gpr")) else xav_a64_sa_step_store(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off)))(op)
    q0, q1, q2, q3, q4, q5 = xav_a64_p_set_mask(w30, gv, p0, p1, p2, p3, p4, p5)
    if al_num_eq(dm, 0):
        return ([q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, tr1)
    elif (al_eq(op, sym("ldp-d-off")) and
        (al_equal(xav_i3(ins), 29) or
            (al_equal(xav_i3(ins), 31) and (sp_rel <= 0)) or
            ((not (sp_off is None)) and (xav_i3(ins) in sp_off)))):
        b = xav_i3(ins)
        bo = (0 if al_equal(b, 29) else (sp_rel if al_equal(b, 31) else sp_off.get(b)))
        lo = al_wrap((bo + al_wrap((8 * xav_i4(ins)))))
        v1 = xav_a64_sa_stk_read(sp_sa, sp_unk, lo, 8)
        v2 = xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((lo + 8)), 8)
        a0, a1, ah = xav_a64_fp_set(xav_i1(ins), v1, fp0, fp1, fph)
        n0, n1, nh = xav_a64_fp_set(xav_i2(ins), v2, a0, a1, ah)
        return ([q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, tr1)
    else:
        fv, tr2 = (lambda __xar_k: ((xav_a64_p_get(xav_i2(ins), p0, p1, p2, p3, p4, p5), 0) if al_equal(__xar_k, sym("fmov-dx")) or al_equal(__xar_k, sym("fmov-sx")) or al_equal(__xar_k, sym("scvtf-dx")) else ((xav_a64_p_get(xav_i3(ins), p0, p1, p2, p3, p4, p5), 0) if al_equal(__xar_k, sym("v-dup-gpr")) else ((
    lambda b:
        (
            lambda di:
                (
                    lambda ro_f64:
                        ((0, 0) if (al_truthy(ro_f64) and (di < 0)) else ((
                            lambda tc_p:
                                (((
                                    xav_a64_sa_stk_all(sp_sa, sp_unk)
                                    if (al_num_eq(b, 31) or
                                        (not al_num_eq((spm & xav_a64_reg_bit(b, None)), 0)) or
                                        (not al_num_eq((spm & xav_a64_reg_bit(di, None)), 0)))
                                    else 0
                                ) | (((512 | xav_a64_sa_tc_out(tc)) if al_truthy(tc_p) else 0) | ((0 if al_truthy(ro_f64) else xav_a64_p_get(b, p0, p1, p2, p3, p4, p5)) | xav_a64_p_get(di, p0, p1, p2, p3, p4, p5)))), (4294967296 if al_truthy(tc_p) else 0))
                        )((
                                al_bool(al_num_eq(b, 28)) or
                                (
                                    al_bool((not al_num_eq((tcm & xav_a64_reg_bit(b, None)), 0))) or
                                    al_bool((not al_num_eq((tcm & xav_a64_reg_bit(di, None)), 0)))
                                )
                            )) if (di >= 0) else xav_a64_sa_loadw(b, xav_a64_load_off(ins), w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, tc_probe)))
                )(xav_a64_ro_sa_load_ok_p(ins, sp_off))
        )(xav_a64_dyn_index(ins))
)(nth((3 if (al_eq(op, sym("ldp-d-off")) or al_eq(op, sym("ldp-q-off"))) else 2), ins)) if al_equal(__xar_k, sym("ldr-d")) or al_equal(__xar_k, sym("ldur-d")) or al_equal(__xar_k, sym("ldr-s")) or al_equal(__xar_k, sym("ldur-s")) or al_equal(__xar_k, sym("ldr-q")) or al_equal(__xar_k, sym("ldur-q")) or al_equal(__xar_k, sym("ldr-rd")) or al_equal(__xar_k, sym("ldr-rs")) or al_equal(__xar_k, sym("ldr-rq")) or al_equal(__xar_k, sym("ldp-d-off")) or al_equal(__xar_k, sym("ldp-q-off")) else (xav_a64_fp_read_mask(xav_a64_fp_src_mask(ins), fp0, fp1, fph, 0), 0)))))(op)
        n0, n1, nh = xav_a64_fp_set_mask(dm, fv, fp0, fp1, fph)
        return ([q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, (tr1 | tr2))

# Read `(values prov tcrd)` of a `w`-byte load from `[b + off]`: preserves full 12-bit provenance and records any
# unwritten TC slot read bit into `tcrd`.
# local
def xav_a64_sa_loadw(b: int, off: int, w: int, p0: int, p1: int, p2: int, p3: int, p4: int, p5: int, spm: int, tcm: int, tc, sp_sa, sp_unk: int, sp_rel: int, sp_off, tc_probe: int) -> tuple[int, int]:
    if al_num_eq(b, 29):
        return (xav_a64_sa_stk_read(sp_sa, sp_unk, off, w), 0)
    elif (al_num_eq(b, 31) and (sp_rel <= 0)):
        return (xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((sp_rel + off)), w), 0)
    elif ((not (sp_off is None)) and (b in sp_off)):
        return (xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((sp_off.get(b) + off)), w), 0)
    elif (al_num_eq(b, 31) or ((b >= 0) and (b < 31) and (not al_num_eq((spm & xav_bit(b)), 0)))):
        return (xav_a64_sa_stk_all(sp_sa, sp_unk), 0)
    elif al_num_eq(b, 28):
        return xav_a64_sa_tc_read_info(tc, off, w, tc_probe)
    elif ((b >= 0) and (b < 31) and (not al_num_eq((tcm & xav_bit(b)), 0))):
        return ((512 | xav_a64_sa_tc_out(tc)), 4294967296)
    else:
        return (xav_a64_p_get(b, p0, p1, p2, p3, p4, p5), 0)

# Update unboxed `sp-rel` (`sp - x29`, `<= 0` known or `1` unknown) and `sp-off` across a 1-source GPR/SP arithmetic op.
# local
def xav_a64_sa_step_sp_alu(op: str, ins: list[Any], d: int, sr: int, sp_rel: int, sp_off, fn_fl: int) -> tuple[int, Any]:
    if (al_num_eq(d, 29) and al_eq(op, sym("mov-rr")) and al_equal(sr, 31)):
        return (0, sp_off)
    elif (al_num_eq(d, 31) and al_eq(op, sym("mov-rr")) and al_equal(sr, 29)):
        return (0, sp_off)
    elif (al_num_eq(d, 31) and
        (al_eq(op, sym("add-i")) or
            al_eq(op, sym("sub-i")) or
            al_eq(op, sym("add-i12")) or
            al_eq(op, sym("sub-i12"))) and
        al_equal(sr, 31) and
        (sp_rel <= 0)):
        return (al_wrap((sp_rel + (xav_i3(ins) if al_eq(op, sym("add-i")) else (al_wrap((0 - xav_i3(ins))) if al_eq(op, sym("sub-i")) else (al_wrap((4096 * xav_i3(ins))) if al_eq(op, sym("add-i12")) else al_wrap((-4096 * xav_i3(ins)))))))), sp_off)
    elif al_num_eq(d, 31):
        return (1, sp_off)
    elif ((al_eq(op, sym("mov-rr")) or
            al_eq(op, sym("add-i")) or
            al_eq(op, sym("sub-i")) or
            al_eq(op, sym("add-i12")) or
            al_eq(op, sym("sub-i12"))) and
        (al_equal(sr, 29) or
            (al_equal(sr, 31) and (sp_rel <= 0)) or
            ((not (sp_off is None)) and (sr in sp_off)))):
        bo = (0 if al_equal(sr, 29) else (sp_rel if al_equal(sr, 31) else sp_off.get(sr)))
        dl = (0 if al_eq(op, sym("mov-rr")) else (xav_i3(ins) if al_eq(op, sym("add-i")) else (al_wrap((0 - xav_i3(ins))) if al_eq(op, sym("sub-i")) else (al_wrap((4096 * xav_i3(ins))) if al_eq(op, sym("add-i12")) else al_wrap((-4096 * xav_i3(ins)))))))
        s0 = (None if (sp_off is None) else xav_a64_spoff_del(sp_off, d))
        return (sp_rel, map_put(({} if (s0 is None) else s0), d, al_wrap((bo + dl))))
    elif (al_eq(op, sym("sub-i")) and
        al_num_eq(d, 0) and
        al_equal(xav_i3(ins), 5) and
        al_truthy(fixnump(sr)) and
        (sr >= 0) and
        (sr < 19) and
        (not (sp_off is None)) and
        (al_wrap((100 + sr)) in sp_off)):
        v = sp_off.get(al_wrap((100 + sr)))
        s0 = xav_a64_spoff_del(sp_off, 0)
        return (sp_rel, map_put(({} if (s0 is None) else s0), 201, v))
    elif ((al_eq(op, sym("add-i")) or al_eq(op, sym("add-i12"))) and
        al_truthy(fixnump(d)) and
        (d >= 0) and
        (d < 30) and
        al_truthy(fixnump(sr)) and
        (not (sp_off is None)) and
        (not al_num_eq(xav_a64_xstr_step_add(op, ins, al_map_get_or(sp_off, al_wrap((300 + sr)), 0)), 0))):
        nm = xav_a64_xstr_step_add(op, ins, al_map_get_or(sp_off, al_wrap((300 + sr)), 0))
        s0 = xav_a64_spoff_del(sp_off, d)
        return (sp_rel, map_put(({} if (s0 is None) else s0), al_wrap((300 + d)), nm))
    elif (al_eq(op, sym("mov-rr")) and
        al_truthy(fixnump(d)) and
        (d >= 0) and
        (d < 30) and
        al_truthy(fixnump(sr)) and
        (not (sp_off is None)) and
        (al_wrap((300 + sr)) in sp_off)):
        s0 = xav_a64_spoff_del(sp_off, d)
        return (sp_rel, map_put(({} if (s0 is None) else s0), al_wrap((300 + d)), sp_off.get(al_wrap((300 + sr)))))
    elif ((not al_num_eq((fn_fl & 2), 0)) and
        al_eq(op, sym("mov-rr")) and
        (d >= 19) and
        (d <= 25) and
        al_truthy(fixnump(sr)) and
        (sr >= 0) and
        (sr < 19)):
        s0 = xav_a64_spoff_del(sp_off, d)
        return (sp_rel, map_put(({} if (s0 is None) else s0), al_wrap((100 + sr)), d))
    elif (sp_off is None):
        return (sp_rel, None)
    else:
        return (sp_rel, xav_a64_spoff_del(sp_off, d))

# Pack `(z0, wr-reg, z11, ok-wr)` into high bits of `spm` (bit 31 = `x0 == 0`; bits 32..36 = callee-saved reg `19..25`
# proven writable when `x0 != 0`; bit 37 = `x11 == 0`; bits 38..42 = callee-saved reg already proven writable on all
# paths reaching here), keeping low 31 bits `spm[0..30]` unchanged.
# local
def xav_a64_spm_pack(spm31: int, z0: int, wr: int, z11: int, okw: int) -> int:
    return ((spm31 & 2147483647) | ((0 if al_num_eq(z0, 0) else 2147483648) | (al_wrap(((wr & 31) << 32)) | ((0 if al_num_eq(z11, 0) else 137438953472) | al_wrap(((okw & 31) << 38))))))

# Update `spm`'s high `(z0, wr, z11, okw)` metadata across a GPR write to register `d`: `(movz 0 0 0)` or `(mov-rr 0 11)`
# with `z11=1` sets `z0=1`; `(movz 0 1 0)` sets `wr=okw`; `(movz 11 0 0)` sets `z11=1`; `(cset 0 "ne")` after
# `(cmp-i 0 0)` and `(and-r 0 0 _)` preserve `wr`.
# local
def xav_a64_spm_meta_step(op: str, ins: list[Any], imap: list[Any], s: int, i: int, spm: int, d: int) -> int:
    z0 = (0 if al_num_eq((spm & 2147483648), 0) else 1)
    wr = ((spm >> 32) & 31)
    z11 = (0 if al_num_eq((spm & 137438953472), 0) else 1)
    okw = ((spm >> 38) & 31)
    okw1 = (31 if al_num_eq(d, okw) else okw)
    nt5 = (spm & 8796093022208)
    nt5_1 = (spm & 17592186044416)
    if al_num_eq(d, 0):
        nt5b = (
            8796093022208
            if (al_eq(op, sym("movz")) and
                al_equal(xav_i3(ins), 0) and
                al_truthy(fixnump(xav_i2(ins))) and
                (not al_num_eq((xav_i2(ins) & 7), 5)) and
                (not al_num_eq((xav_i2(ins) & 7), 1)))
            else 0
        )
        return ((nt5b | nt5_1) | (xav_a64_spm_pack(spm, 1, 31, z11, okw1) if (al_eq(op, sym("movz")) and al_equal(xav_i2(ins), 0) and al_equal(xav_i3(ins), 0)) else (xav_a64_spm_pack(spm, 0, okw1, z11, okw1) if (al_eq(op, sym("movz")) and al_equal(xav_i2(ins), 1) and al_equal(xav_i3(ins), 0)) else (xav_a64_spm_pack(spm, 1, 31, z11, okw1) if (al_eq(op, sym("mov-rr")) and al_equal(xav_i2(ins), 11) and al_num_eq(z11, 1)) else (xav_a64_spm_pack(spm, 1, 31, z11, okw1) if (al_eq(op, sym("mov-rr")) and
            al_truthy(fixnump(xav_i2(ins))) and
            (xav_i2(ins) >= 0) and
            (xav_i2(ins) < 30) and
            al_num_eq(xav_a64_sa_find_k48(
                imap,
                al_wrap((i - 1)),
                (al_wrap((i - 20)) if (al_wrap((i - 20)) > 0) else 0),
                xav_i2(ins)
            ), 0)) else (xav_a64_spm_pack(spm, 0, wr, z11, okw1) if (al_eq(op, sym("cset")) and
            al_equal(xav_i2(ins), "ne") and
            (wr < 31) and
            (i > s) and
            al_truthy((
                lambda pv:
                    (al_eq(head(pv), sym("cmp-i")) and (al_equal(xav_i1(pv), 0) and al_equal(xav_i2(pv), 0)))
            )(al_at(imap, al_wrap((i - 1)))))) else (xav_a64_spm_pack(spm, 0, wr, z11, okw1) if (al_eq(op, sym("and-r")) and
            (wr < 31) and
            (al_equal(xav_i2(ins), 0) or al_equal(xav_i3(ins), 0))) else xav_a64_spm_pack(spm, 0, 31, z11, okw1))))))))
    elif al_num_eq(d, 1):
        return (spm & 17592186044415)
    elif al_num_eq(d, 11):
        return ((nt5 | nt5_1) | xav_a64_spm_pack(spm, z0, (31 if al_num_eq(d, wr) else wr), (1 if (al_eq(op, sym("movz")) and al_equal(xav_i2(ins), 0) and al_equal(xav_i3(ins), 0)) else 0), okw1))
    elif (al_num_eq(d, wr) or al_num_eq(d, okw)):
        return ((nt5 | nt5_1) | xav_a64_spm_pack(spm, z0, (31 if al_num_eq(d, wr) else wr), z11, okw1))
    else:
        return spm

# Resolve `(values wr-reg wr-slot)` for `(bl "rt_w1d_vec_writable")` at `imap[i]` following `(sub-i 0 r 5)`:
# returns `wr-reg` in `19..25` directly or via `sp-off[100+r]` alias, and `wr-slot < 0` when `sp-off[100+r]` names a
# spilled `x29` frame slot.
# local
def xav_a64_sa_bl_wr_info(tgt: Any, imap: list[Any], s: int, i: int, sp_off) -> tuple[int, int]:
    if (al_equal(tgt, "rt_w1d_vec_writable") and (i > s)):
        pv = al_at(imap, al_wrap((i - 1)))
        if (al_eq(head(pv), sym("sub-i")) and
            al_equal(xav_i1(pv), 0) and
            al_equal(xav_i3(pv), 5) and
            al_truthy(fixnump(xav_i2(pv)))):
            r = xav_i2(pv)
            if ((r >= 19) and (r <= 25)):
                return (r, 0)
            elif ((not (sp_off is None)) and (201 in sp_off)):
                v = sp_off.get(201)
                if (v < 0):
                    return (31, v)
                else:
                    return (v, 0)
            elif ((r >= 0) and (r < 19) and (not (sp_off is None)) and (al_wrap((100 + r)) in sp_off)):
                v = sp_off.get(al_wrap((100 + r)))
                if (v < 0):
                    return (31, v)
                else:
                    return (v, 0)
            else:
                return (31, 0)
        else:
            return (31, 0)
    else:
        return (31, 0)

# Return callee-saved register `v` (19..25) when `bl "rt_w1d_vec_writable"` at `imap[i]` directly follows `(sub-i 0 v 5)`;
# else `31` (none).
def xav_a64_sa_bl_wr_reg(tgt: Any, imap: list[Any], s: int, i: int) -> int:
    wr, _sl = xav_a64_sa_bl_wr_info(tgt, imap, s, i, None)
    return wr

# Step a non-tail `bl` or `blr` call in `xav-a64-sa-blk-step`, returning `(values call-vec acc1)`.
# local
def xav_a64_sa_step_call(fctx: list[Any], op: str, ins: list[Any], s: int, i: int, p0: int, p1: int, fp0: int, fp1: int, fph: int, spm: int, tcm: int, tc, sp_sa, sp_unk: int, sp_off, acc: list[Any]) -> tuple[list[Any], list[Any]]:
    imap = al_at(fctx, 0)
    is_bl = al_eq(op, sym("bl"))
    tgt = (xav_i1(ins) if al_truthy(is_bl) else None)
    _u, sv, rt_pm = (
    xav_a64_sa_resolve_tgt(tgt, al_at(fctx, 2), al_at(fctx, 3), al_at(fctx, 5), al_at(fctx, 7), imap, i)
    if al_truthy(is_bl)
    else (
        lambda ar:
            (
                lambda cs:
                    (None, [al_at(fctx, 3), 0, 0, 0, 0, cs, -281474976710657, (0 if al_num_eq((cs & 512), 0) else 8589934591)], 0)
            )(xav_a64_sa_cstin_for(al_at(fctx, 5), al_at(fctx, 7), ar))
    )(xav_a64_sa_ind_call_arity(
            imap,
            al_wrap((i - 1)),
            (al_wrap((i - 16)) if (al_wrap((i - 16)) > s) else s)
        ))
)
    st_p = (
        (al_equal(tgt, "rt_call_clo") or (al_equal(tgt, "rt_b_funcall") or al_equal(tgt, "rt_b_apply")))
        if al_truthy(is_bl)
        else None
    )
    np0a, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr = xav_a64_sa_call_effect(
    sv,
    rt_pm,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    st_p,
    (
        xav_a64_sa_staged_prov(tgt, imap, s, i, (0 if (sv is None) else (al_at(sv, 5) & 1023)), sp_sa, sp_unk, sp_off)
        if al_truthy(st_p)
        else 0
    ),
    al_at(fctx, 6)
)
    np0 = (
        0
        if (al_truthy(is_bl) and
            (al_equal(tgt, "rt_b_at") or al_equal(tgt, "rt_b_vec_ref")) and
            al_num_eq((p0 & 1023), 0) and
            ((not al_num_eq((spm & 8796093022208), 0)) or al_truthy(xav_a64_tcm_nt5_p(tcm, 0))))
        else np0a
    )
    wr, wsl = (xav_a64_sa_bl_wr_info(tgt, imap, s, i, sp_off) if al_truthy(is_bl) else (31, 0))
    acc0 = (acc if al_num_eq(nstin, 0) else map_put(acc, 5, (al_at(acc, 5) | nstin)))
    acc1 = (acc0 if al_num_eq(ptcr, 0) else map_put(acc0, 7, (al_at(acc0, 7) | ptcr)))
    nt5 = (
        8796093022208
        if (vecp(sv) and
            al_num_eq((al_at(sv, 0) & 2199023255552), 0) and
            al_truthy(xav_a64_sa_in_nt5_p((al_at(sv, 1) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)))
        else 0
    )
    nt5_1 = (
        17592186044416
        if (vecp(sv) and
            al_num_eq((al_at(sv, 0) & 4398046511104), 0) and
            al_truthy(xav_a64_sa_in_nt5_p(((al_at(sv, 1) >> 10) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)))
        else 0
    )
    spm1 = (xav_a64_spm_pack(((spm & 1073217536) | 536870912), 0, wr, 0, ((spm >> 38) & 31)) | (nt5 | nt5_1))
    nhi = (((tcm >> 30) & 536346624) | ((1 if ((not al_num_eq(nt5, 0)) or al_num_eq((np0 & 2047), 0)) else 0) | (2 if ((not al_num_eq(nt5_1, 0)) or al_num_eq(((np0 >> 12) & 2047), 0)) else 0)))
    tcm1 = ((((tcm & 1073741823) & 1073217536) | 268435456) | al_wrap((nhi << 30)))
    so0 = (None if (sp_off is None) else xav_a64_spoff_del_mask(sp_off, 524287))
    so1 = (map_put(({} if (so0 is None) else so0), 200, wsl) if (wsl < 0) else so0)
    return ([np0, np1, nfp0, nfp1, nfph, spm1, tcm1, ntc, so1], acc1)

# Step a terminator branch (`b`, `bcond`, `cbz`, `cbnz`, `tbz`, `tbnz`, `br`) in `xav-a64-sa-blk-step`, folding
# direct or indirect tail transfers into `acc` and returning `(values st-out acc1 dead-p)`.
# local
def xav_a64_sa_step_branch(fctx: list[Any], op: str, ins: list[Any], s: int, i: int, p0: int, p1: int, p2: int, p3: int, p4: int, p5: int, fp0: int, fp1: int, fph: int, spm: int, tcm: int, tc, sp_sa, sp_unk: int, sp_rel: int, sp_off, x0k: int, acc: list[Any]) -> tuple[list[Any], list[Any], bool]:
    imap = al_at(fctx, 0)
    st_out = [p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k]
    if al_eq(op, sym("br")):
        if (al_truthy(xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins))) or
            (xav_a64_catch_unwind_len(imap, s, al_wrap((i + 1))) > 0)):
            return (st_out, acc, True)
        else:
            ar = xav_a64_sa_ind_call_arity(
                imap,
                al_wrap((i - 1)),
                (al_wrap((i - 16)) if (al_wrap((i - 16)) > s) else s)
            )
            cs = xav_a64_sa_cstin_for(al_at(fctx, 5), al_at(fctx, 7), ar)
            np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr = xav_a64_sa_call_effect(
    [al_at(fctx, 3), 0, 0, 0, 0, cs, -281474976710657, (0 if al_num_eq((cs & 512), 0) else 8589934591)],
    0,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    None,
    0,
    al_at(fctx, 6)
)
            acc0 = (acc if al_num_eq(nstin, 0) else map_put(acc, 5, (al_at(acc, 5) | nstin)))
            acc0b = (acc0 if al_num_eq(ptcr, 0) else map_put(acc0, 7, (al_at(acc0, 7) | ptcr)))
            nt5 = (
                al_bool(al_num_eq((al_at(fctx, 3) & 2199023255552), 0)) and
                al_bool(al_num_eq((np0 & 1023), 0))
            )
            nt5_1 = (
                al_bool(al_num_eq((al_at(fctx, 3) & 4398046511104), 0)) and
                al_bool(al_num_eq(((np0 >> 12) & 1023), 0))
            )
            acc1 = xav_a64_sa_acc_ret(
                np0,
                np1,
                nfp0,
                nfp1,
                nfph,
                ntc,
                -281474976710657,
                nt5,
                nt5_1,
                al_at(fctx, 4),
                acc0b
            )
            return (st_out, acc1, True)
    else:
        tgt = (lambda __xar_k: (xav_i1(ins) if al_equal(__xar_k, sym("b")) else (xav_i3(ins) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) else xav_i2(ins))))(op)
        if (stringp(tgt) and
            (not (xav_lbl_key(tgt) in al_at(fctx, 1))) and
            (not al_truthy(xav_a64_trap_lbl_p(tgt)))):
            _u, sv, rt_pm = xav_a64_sa_resolve_tgt(tgt, al_at(fctx, 2), al_at(fctx, 3), al_at(fctx, 5), al_at(fctx, 7), imap, i)
            st_p = (al_equal(tgt, "rt_call_clo") or (al_equal(tgt, "rt_b_funcall") or al_equal(tgt, "rt_b_apply")))
            np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr = xav_a64_sa_call_effect(
    sv,
    rt_pm,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    st_p,
    (
        xav_a64_sa_staged_prov(tgt, imap, s, i, (0 if (sv is None) else (al_at(sv, 5) & 1023)), sp_sa, sp_unk, sp_off)
        if al_truthy(st_p)
        else 0
    ),
    al_at(fctx, 6)
)
            acc0 = (acc if al_num_eq(nstin, 0) else map_put(acc, 5, (al_at(acc, 5) | nstin)))
            acc0b = (acc0 if al_num_eq(ptcr, 0) else map_put(acc0, 7, (al_at(acc0, 7) | ptcr)))
            tk = (al_at(sv, 6) if (vecp(sv) and (al_len(sv) >= 7)) else -281474976710657)
            nt5 = (
                (
                    xav_a64_sa_in_nt5_p((al_at(sv, 1) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)
                    if al_num_eq((al_at(sv, 0) & 2199023255552), 0)
                    else None
                )
                if vecp(sv)
                else None
            )
            nt5_1 = (
                (
                    xav_a64_sa_in_nt5_p(((al_at(sv, 1) >> 10) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)
                    if al_num_eq((al_at(sv, 0) & 4398046511104), 0)
                    else None
                )
                if vecp(sv)
                else None
            )
            acc1 = xav_a64_sa_acc_ret(np0, np1, nfp0, nfp1, nfph, ntc, tk, nt5, nt5_1, al_at(fctx, 4), acc0b)
            return (st_out, acc1, al_eq(op, sym("b")))
        else:
            return (st_out, acc, ((xav_a64_trap_lbl_p(tgt) if stringp(tgt) else None) if al_eq(op, sym("b")) else None))

# Step `(spm, sp-off, tcm)` across `(adr-lbl d lbl)` or `(adr-lbl-add d lbl add)` in `xav-a64-sa-blk-step`.
# local
def xav_a64_sa_step_adr(op: str, ins: list[Any], imap: list[Any], s: int, i: int, spm: int, sp_off, tcm: int, xlens: XaiStrIntMap, fn_fl: int) -> tuple[int, Any, int]:
    d = xav_i1(ins)
    spm0 = (
        xav_a64_spm_meta_step(op, ins, imap, s, i, spm, d)
        if ((not al_num_eq((fn_fl & 2), 0)) or al_equal(d, 0) or al_equal(d, 1) or al_equal(d, 11))
        else spm
    )
    nt_ok = (
        al_eq(op, sym("adr-lbl")) or
        (
            al_bool((not al_num_eq((xav_i3(ins) & 7), 5))) and
            al_bool((not al_num_eq((xav_i3(ins) & 7), 1)))
        )
    )
    spm1 = (((spm0 | 8796093022208) if al_truthy(nt_ok) else (spm0 & 26388279066623)) if al_equal(d, 0) else (((spm0 | 17592186044416) if al_truthy(nt_ok) else (spm0 & 17592186044415)) if al_equal(d, 1) else spm0))
    so0 = (None if (sp_off is None) else xav_a64_spoff_del(sp_off, d))
    so1 = ((
        lambda bl:
            (
                map_put(({} if (so0 is None) else so0), al_wrap((300 + d)), al_wrap((-281474976720000 - bl)))
                if ((bl > 0) and (bl <= 16777215))
                else so0
            )
    )(al_map_get_or(xlens, xav_i2(ins), -1)) if (al_eq(op, sym("adr-lbl-add")) and
        al_truthy(fixnump(d)) and
        (d >= 0) and
        (d < 30) and
        al_equal(xav_i3(ins), 2) and
        stringp(xav_i2(ins)) and
        al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xstr_"))) else (map_put(({} if (so0 is None) else so0), al_wrap((300 + d)), -281474976710667) if (al_eq(op, sym("adr-lbl")) and
        al_truthy(fixnump(d)) and
        (d >= 0) and
        (d < 30) and
        stringp(xav_i2(ins)) and
        al_truthy(xav_amir_user_ns_p(xav_i2(ins), "xba_dfk_"))) else so0))
    tcm1 = (xav_a64_tcm_set_nt5(tcm, d, nt_ok) if al_truthy(fixnump(d)) else tcm)
    return (spm1, so1, tcm1)

# Step one 2-source GPR ALU / `csel` instruction in `xav-a64-sa-blk-step`, returning `(values v spm1 tcm1 so1 xk1)`.
# local
def xav_a64_sa_step_alu2(op, ins: list[Any], imap: list[Any], s: int, i: int, d: int, p0: int, p1: int, p2: int, p3: int, p4: int, p5: int, spm: int, tcm: int, sp_off, x0k: int, has_wr: bool) -> tuple[int, int, int, Any, int]:
    s1 = xav_i2(ins)
    s2 = xav_i3(ins)
    db = xav_bit(d)
    k = (db ^ 2147483647)
    bm = ((xav_bit(s1) if (al_truthy(fixnump(s1)) and (s1 >= 0) and (s1 < 31)) else 0) | (xav_bit(s2) if (al_truthy(fixnump(s2)) and (s2 >= 0) and (s2 < 31)) else 0))
    v = (xav_a64_p_get(s1, p0, p1, p2, p3, p4, p5) | xav_a64_p_get(s2, p0, p1, p2, p3, p4, p5))
    ns0 = ((spm & (k | 35182224605184)) | 536870912)
    ns1 = (
        (ns0 | db)
        if ((not al_num_eq((spm & bm), 0)) or al_equal(s1, 31) or al_equal(s2, 31))
        else ns0
    )
    ns = (
        xav_a64_spm_meta_step(op, ins, imap, s, i, ns1, d)
        if (al_truthy(has_wr) or al_num_eq(d, 0) or al_num_eq(d, 1) or al_num_eq(d, 11))
        else ns1
    )
    nt0 = (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)))
    tcm1 = xav_a64_sa_csel_tcm(
        op,
        d,
        s1,
        s2,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        ((nt0 | db) if (not al_num_eq(((tcm & 1073741823) & bm), 0)) else nt0)
    )
    return (v, ns, tcm1, (None if (sp_off is None) else xav_a64_spoff_del(sp_off, d)), (-281474976710657 if al_num_eq(d, 0) else x0k))

# Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
# local
def xav_a64_sa_alu1_x0k(op: str, d: int, sr, imap: list[Any], i: int, sp_off, x0k: int) -> int:
    if (not al_num_eq(d, 0)):
        return x0k
    elif (al_eq(op, sym("mov-rr")) and al_equal(sr, 1) and (not (sp_off is None)) and (390 in sp_off)):
        return sp_off.get(390)
    elif (al_eq(op, sym("mov-rr")) and al_truthy(fixnump(sr)) and (sr >= 0) and (sr < 30)):
        return xav_a64_sa_find_k48(
            imap,
            al_wrap((i - 1)),
            (al_wrap((i - 12)) if (al_wrap((i - 12)) > 0) else 0),
            sr
        )
    else:
        return -281474976710657

# Resolve `x1` error-discriminant `x0` constant at `ret`: direct `x0k`, else `sp-off[391]` when `(391, 392, 393=0)` covers `x1`.
# local
def xav_a64_sa_ret_errk(x0k: int, sp_off) -> int:
    if al_truthy(xav_a64_k48_p(x0k)):
        return x0k
    elif ((not (sp_off is None)) and
        (391 in sp_off) and
        (392 in sp_off) and
        al_num_eq(al_map_get_or(sp_off, 393, 1), 0) and
        (not al_num_eq((sp_off.get(392) & 2), 0))):
        return sp_off.get(391)
    else:
        return x0k

# Step provenance state across block `imap[i..e)` (where `fctx` is `(vec imap l2b sums clo-gen ret-m clo-stin tc-probe clo-astin)`),
# accumulating return, downward-store, TC-read, and `x0`-discriminant summary into 8-vec `acc`.
# local
def xav_a64_sa_blk_step(fctx: list[Any], s: int, i: int, e: int, p0: int, p1: int, p2: int, p3: int, p4: int, p5: int, fp0: int, fp1: int, fph: int, spm: int, tcm: int, tc, sp_sa, sp_unk: int, sp_rel: int, sp_off, x0k: int, acc: list[Any]) -> tuple[list[Any], list[Any], bool]:
    if (i >= e):
        return ([p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, None)
    else:
        imap = al_at(fctx, 0)
        ins = al_at(imap, i)
        op = head(ins)
        fn_fl = al_at(fctx, 9)
        is_ro = al_bool((not al_num_eq((fn_fl & 1), 0)))
        has_wr = al_bool((not al_num_eq((fn_fl & 2), 0)))
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("lbl")) or al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("cmp-sp")) or al_equal(__xar_case_k, sym("ccmp-i")) or al_equal(__xar_case_k, sym("nop")) or al_equal(__xar_case_k, sym("align32")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmn-r")) or al_equal(__xar_case_k, sym("tst-r")) or al_equal(__xar_case_k, sym("cmp-r-lsl")):
            return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")):
            d = xav_i1(ins)
            sr = xav_i2(ins)
            sr1, so1a = xav_a64_sa_step_sp_alu(op, ins, d, sr, sp_rel, sp_off, fn_fl)
            so1b = (
                xav_a64_sa_alu1_spoff(op, imap, i, d, sr, so1a)
                if (al_eq(op, sym("mov-rr")) and al_equal(d, 1))
                else so1a
            )
            so1 = (xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1b) if al_truthy(is_ro) else so1b)
            if (al_truthy(fixnump(d)) and (d >= 0) and (d < 30)):
                db = xav_bit(d)
                k = (db ^ 2147483647)
                sb = (xav_bit(sr) if (al_truthy(fixnump(sr)) and (sr >= 0) and (sr < 31)) else 0)
                v = (
                    0
                    if (al_eq(op, sym("and-bm")) and
                        (xav_i4(ins) <= 7) and
                        (al_wrap((xav_i4(ins) + (al_wrap((64 - xav_i3(ins))) & 63))) < 12))
                    else xav_a64_p_get(sr, p0, p1, p2, p3, p4, p5)
                )
                is_bm = (al_eq(op, sym("and-bm")) or (al_eq(op, sym("ubfm")) or al_eq(op, sym("sbfm"))))
                ns0 = ((spm & (k | 35182224605184)) | 536870912)
                ns1 = (
                    (ns0 | db)
                    if ((not al_num_eq((spm & sb), 0)) or (al_equal(sr, 31) and (not al_truthy(is_bm))))
                    else ns0
                )
                ns = (
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns1, d)
                    if (al_truthy(has_wr) or al_num_eq(d, 0) or al_num_eq(d, 1) or al_num_eq(d, 11))
                    else ns1
                )
                nt = (
                    tcm
                    if (al_num_eq(v, 0) and
                        al_num_eq(((tcm & 1073741823) & (db | sb)), 0) and
                        ((d >= 29) or (not al_num_eq(((tcm >> 30) & db), 0))))
                    else xav_a64_sa_alu1_tcm(op, ins, d, sr, v, is_bm, tcm)
                )
                xk1 = xav_a64_sa_alu1_x0k(op, d, sr, imap, i, sp_off, x0k)
                if al_num_eq(v, xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)):
                    return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, ns, nt, tc, sp_sa, sp_unk, sr1, so1, xk1, acc)
                else:
                    q0, q1, q2, q3, q4, q5 = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5)
                    return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, ns, nt, tc, sp_sa, sp_unk, sr1, so1, xk1, acc)
            else:
                return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sr1, so1, x0k, acc)
        elif al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")):
            d = xav_i1(ins)
            if (al_truthy(fixnump(d)) and (d >= 0) and (d < 30)):
                k = (xav_bit(d) ^ 2147483647)
                w = (8 if (al_eq(op, sym("ldur-x")) or al_eq(op, sym("ldr-x"))) else xav_a64_load_width(op))
                off = (
                    xav_i3(ins)
                    if (al_eq(op, sym("ldur-x")) or al_eq(op, sym("ldr-x")))
                    else xav_a64_load_off(ins)
                )
                ns0 = ((spm & (k | 35182224605184)) | 536870912)
                spm1a = (
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, d)
                    if (al_truthy(has_wr) or al_num_eq(d, 0) or al_num_eq(d, 1) or al_num_eq(d, 11))
                    else ns0
                )
                tcm1a = (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)))
                xk1 = (-281474976710657 if al_num_eq(d, 0) else x0k)
                so1a, spm1, tcm1 = xav_a64_sa_ld_spoff(op, ins, d, off, sp_off, spm1a, tcm1a, has_wr)
                so1 = (xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1a) if al_truthy(is_ro) else so1a)
                v, tr = xav_a64_sa_loadw(xav_i2(ins), off, w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6))
                acc1 = (acc if al_num_eq(tr, 0) else map_put(acc, 7, (al_at(acc, 7) | tr)))
                if al_num_eq(v, xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)):
                    return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc1)
                else:
                    q0, q1, q2, q3, q4, q5 = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5)
                    return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc1)
            else:
                return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        elif al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("stp-q-off")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rh")):
            sp1, su1, tc1, st1 = xav_a64_sa_step_store(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off)
            st_m = ((st1 & 1023) | (0 if al_num_eq((st1 & 2048), 0) else 512))
            acc0 = (acc if al_num_eq(st_m, 0) else map_put(acc, 5, (al_at(acc, 5) | st_m)))
            acc1 = (acc0 if al_num_eq((st1 & 2048), 0) else map_put(acc0, 7, (al_at(acc0, 7) | 4294967296)))
            so1 = xav_a64_sa_spoff_store(op, ins, sp_rel, sp_off, spm, tcm, p0, p1, p2, p3, p4, p5)
            return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc1, sp1, su1, sp_rel, so1, x0k, acc1)
        elif al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("br")):
            return xav_a64_sa_step_branch(fctx, op, ins, s, i, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("cset")):
            d = xav_i1(ins)
            if (al_truthy(fixnump(d)) and (d >= 0) and (d < 30)):
                k = (xav_bit(d) ^ 2147483647)
                so0 = (None if (sp_off is None) else xav_a64_spoff_del(sp_off, d))
                so1a = (
                    map_put(({} if (so0 is None) else so0), 390, al_wrap((xav_i2(ins) << (al_wrap((xav_i3(ins) * 16)) & 63))))
                    if (al_num_eq(d, 1) and al_eq(op, sym("movz")) and (xav_i3(ins) <= 2) and (xav_i2(ins) >= 256))
                    else so0
                )
                so1 = (xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1a) if al_truthy(is_ro) else so1a)
                ns0 = ((spm & (k | 35182224605184)) | 536870912)
                spm1 = (
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, d)
                    if (al_truthy(has_wr) or al_num_eq(d, 0) or al_num_eq(d, 1) or al_num_eq(d, 11))
                    else ns0
                )
                tcm1 = (
                    tcm
                    if (al_num_eq(((tcm & 1073741823) & xav_bit(d)), 0) and
                        ((d >= 29) or (not al_num_eq(((tcm >> 30) & xav_bit(d)), 0))))
                    else xav_a64_tcm_set_nt5((((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664))), d, True)
                )
                xk1 = (xav_a64_sa_step_x0k(op, ins, x0k) if al_num_eq(d, 0) else x0k)
                if al_num_eq(xav_a64_p_get(d, p0, p1, p2, p3, p4, p5), 0):
                    return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                else:
                    q0, q1, q2, q3, q4, q5 = xav_a64_p_set(d, 0, p0, p1, p2, p3, p4, p5)
                    return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
            else:
                return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        elif al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")):
            if (al_eq(op, sym("bl")) and stringp(xav_i1(ins)) and al_truthy(xav_a64_trap_lbl_p(xav_i1(ins)))):
                return ([p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, True)
            else:
                cv, acc1 = xav_a64_sa_step_call(fctx, op, ins, s, i, p0, p1, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_off, acc)
                return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, al_at(cv, 0), al_at(cv, 1), 0, (p3 & 1152640029630136320), p4, p5, al_at(cv, 2), al_at(cv, 3), al_at(cv, 4), al_at(cv, 5), al_at(cv, 6), al_at(cv, 7), sp_sa, sp_unk, sp_rel, al_at(cv, 8), -281474976710657, acc1)
        elif al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("ldp-post")):
            r1 = xav_i1(ins)
            r2 = xav_i2(ins)
            b = xav_i3(ins)
            off = (al_wrap((8 * xav_i4(ins))) if al_eq(op, sym("ldp-off")) else 0)
            k = ((xav_a64_reg_bit(r1, None) | xav_a64_reg_bit(r2, None)) ^ 2147483647)
            sr1 = (
                al_wrap((sp_rel + al_wrap((8 * xav_i4(ins)))))
                if (al_eq(op, sym("ldp-post")) and al_equal(b, 31) and (sp_rel <= 0))
                else sp_rel
            )
            so1 = xav_a64_sa_ldp_spoff(
                op,
                ins,
                (None if (sp_off is None) else xav_a64_spoff_del(xav_a64_spoff_del(sp_off, r1), r2)),
                sp_off
            )
            tcm1 = xav_a64_sa_ldp_tcm(
                op,
                r1,
                r2,
                b,
                off,
                sp_off,
                (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)))
            )
            ns0 = ((spm & (k | 35182224605184)) | 536870912)
            spm1 = (
                xav_a64_spm_meta_step(op, ins, imap, s, i, xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, r1), r2)
                if (al_truthy(has_wr) or
                    al_equal(r1, 0) or
                    al_equal(r2, 0) or
                    al_equal(r1, 1) or
                    al_equal(r2, 1) or
                    al_equal(r1, 11) or
                    al_equal(r2, 11))
                else ns0
            )
            xk1 = (-281474976710657 if (al_equal(r1, 0) or al_equal(r2, 0)) else x0k)
            v1, tr1 = xav_a64_sa_loadw(b, off, 8, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6))
            v2, tr2 = xav_a64_sa_loadw(b, al_wrap((off + 8)), 8, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6))
            acc1 = (acc if al_num_eq((tr1 | tr2), 0) else map_put(acc, 7, (al_at(acc, 7) | (tr1 | tr2))))
            a0, a1, a2, a3, a4, a5 = xav_a64_p_set(r1, v1, p0, p1, p2, p3, p4, p5)
            q0, q1, q2, q3, q4, q5 = xav_a64_p_set(r2, v2, a0, a1, a2, a3, a4, a5)
            return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sr1, so1, xk1, acc1)
        elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("lsl-r")) or al_equal(__xar_case_k, sym("lsr-r")) or al_equal(__xar_case_k, sym("asr-r")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("add-ext")) or al_equal(__xar_case_k, sym("sub-ext")) or al_equal(__xar_case_k, sym("csel")):
            d = xav_i1(ins)
            if (al_truthy(fixnump(d)) and (d >= 0) and (d < 30)):
                v, ns, tcm1, so1, xk1 = xav_a64_sa_step_alu2(op, ins, imap, s, i, d, p0, p1, p2, p3, p4, p5, spm, tcm, sp_off, x0k, has_wr)
                if al_num_eq(v, xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)):
                    return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, ns, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                else:
                    q0, q1, q2, q3, q4, q5 = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5)
                    return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, ns, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
            else:
                return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        elif al_equal(__xar_case_k, sym("ret")):
            return ([p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], xav_a64_sa_acc_ret(
                p0,
                p1,
                fp0,
                fp1,
                fph,
                tc,
                xav_a64_sa_ret_errk(x0k, sp_off),
                (True if (not al_num_eq((spm & 8796093022208), 0)) else xav_a64_tcm_nt5_p(tcm, 0)),
                (True if (not al_num_eq((spm & 17592186044416), 0)) else xav_a64_tcm_nt5_p(tcm, 1)),
                al_at(fctx, 4),
                acc
            ), True)
        elif al_equal(__xar_case_k, sym("brk")):
            return ([p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, True)
        elif al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")):
            d = xav_i1(ins)
            spm1, so1, tcm1 = xav_a64_sa_step_adr(op, ins, imap, s, i, spm, sp_off, tcm, al_at(fctx, 8), fn_fl)
            q0, q1, q2, q3, q4, q5 = xav_a64_p_set(d, 1024, p0, p1, p2, p3, p4, p5)
            return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, (-281474976710657 if al_equal(d, 0) else x0k), acc)
        elif al_equal(__xar_case_k, sym("movk")):
            d = xav_i1(ins)
            return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, (
                xav_a64_spm_meta_step(op, ins, imap, s, i, spm, d)
                if (al_truthy(fixnump(d)) and
                    (al_truthy(has_wr) or al_num_eq(d, 0) or al_num_eq(d, 1) or al_num_eq(d, 11)))
                else spm
            ), (
                xav_a64_tcm_set_nt5(tcm, d, None)
                if (al_truthy(fixnump(d)) and al_equal(xav_i3(ins), 0))
                else tcm
            ), tc, sp_sa, sp_unk, sp_rel, xav_a64_sa_movk_spoff(ins, d, sp_off), xav_a64_sa_step_x0k(op, ins, x0k), acc)
        else:
            nv, st1, tr1 = xav_a64_sa_step_generic(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6), (
    xav_a64_ro_sa_load_ok_p(ins, sp_off)
    if (al_eq(op, sym("ldr-rb")) or
        al_eq(op, sym("ldr-rx")) or
        al_eq(op, sym("ldr-rw")) or
        al_eq(op, sym("ldr-rh")))
    else None
))
            st_m = ((st1 & 1023) | (0 if al_num_eq((st1 & 2048), 0) else 512))
            tr_m = (tr1 if al_num_eq((st1 & 2048), 0) else (tr1 | 4294967296))
            acc0 = (acc if al_num_eq(st_m, 0) else map_put(acc, 5, (al_at(acc, 5) | st_m)))
            acc1 = (acc0 if al_num_eq(tr_m, 0) else map_put(acc0, 7, (al_at(acc0, 7) | tr_m)))
            so1 = (
                xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, al_at(nv, 15))
                if al_truthy(is_ro)
                else al_at(nv, 15)
            )
            xk1 = (x0k if al_num_eq((xav_a64_gpr_write_mask(ins) & 1), 0) else -281474976710657)
            return xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, al_at(nv, 0), al_at(nv, 1), al_at(nv, 2), al_at(nv, 3), al_at(nv, 4), al_at(nv, 5), al_at(nv, 6), al_at(nv, 7), al_at(nv, 8), al_at(nv, 9), al_at(nv, 10), al_at(nv, 11), al_at(nv, 12), al_at(nv, 13), al_at(nv, 14), so1, xk1, acc1)

# Join successor states `sv` into `in-m`, inserting changed blocks into ascending ready list `inq`.
# local
def xav_a64_sa_push_q(succs: list[Any], sv: list[Any], in_m: dict[Any, Any], inq: list[Any]) -> tuple[dict[Any, Any], list[Any]]:
    if (succs is None):
        return (in_m, inq)
    else:
        sb = head(succs)
        if (not (sb in in_m)):
            return xav_a64_sa_push_q(tail(succs), sv, map_put(in_m, sb, sv), xav_a64_sa_ins_blk(sb, inq))
        else:
            ov = in_m.get(sb)
            if al_eq(ov, sv):
                return xav_a64_sa_push_q(tail(succs), sv, in_m, inq)
            else:
                n0 = (al_at(ov, 0) | al_at(sv, 0))
                n1 = (al_at(ov, 1) | al_at(sv, 1))
                n2 = (al_at(ov, 2) | al_at(sv, 2))
                n3 = (al_at(ov, 3) | al_at(sv, 3))
                n4 = (al_at(ov, 4) | al_at(sv, 4))
                n5 = (al_at(ov, 5) | al_at(sv, 5))
                nf0 = (al_at(ov, 6) | al_at(sv, 6))
                nf1 = (al_at(ov, 7) | al_at(sv, 7))
                nfh = (al_at(ov, 8) | al_at(sv, 8))
                nsp0 = ((al_at(ov, 9) & 2147483647) | (al_at(sv, 9) & 2147483647))
                z0_a = al_bool((not al_num_eq((al_at(ov, 9) & 2147483648), 0)))
                z0_b = al_bool((not al_num_eq((al_at(sv, 9) & 2147483648), 0)))
                nz0 = (1 if (al_truthy(z0_a) and al_truthy(z0_b)) else 0)
                wr1 = ((al_at(ov, 9) >> 32) & 31)
                wr2 = ((al_at(sv, 9) >> 32) & 31)
                nwr = (wr1 if al_num_eq(wr1, wr2) else (wr2 if al_truthy(z0_a) else (wr1 if al_truthy(z0_b) else 31)))
                nz11 = (
                    1
                    if ((not al_num_eq((al_at(ov, 9) & 137438953472), 0)) and
                        (not al_num_eq((al_at(sv, 9) & 137438953472), 0)))
                    else 0
                )
                okw1 = ((al_at(ov, 9) >> 38) & 31)
                okw2 = ((al_at(sv, 9) >> 38) & 31)
                nsp = (xav_a64_spm_pack(nsp0, nz0, nwr, nz11, (okw1 if al_num_eq(okw1, okw2) else 31)) | ((al_at(ov, 9) & al_at(sv, 9)) & 26388279066624))
                ntc0 = xav_a64_tcm_join(ov, sv)
                ntc = xav_a64_sa_tc_join(al_at(ov, 11), al_at(sv, 11))
                nsps = xav_a64_sa_stk_join(al_at(ov, 12), al_at(sv, 12))
                nsu = (al_at(ov, 13) | al_at(sv, 13))
                nsr = (al_at(ov, 14) if al_num_eq(al_at(ov, 14), al_at(sv, 14)) else 1)
                nso = (
                    None
                    if ((al_at(ov, 15) is None) and
                        (al_at(sv, 15) is None) and
                        al_num_eq(al_at(ov, 16), -281474976710657) and
                        al_num_eq(al_at(sv, 16), -281474976710657))
                    else xav_a64_sa_merge_x1d(
                        xav_a64_spoff_join(al_at(ov, 15), al_at(sv, 15)),
                        al_at(ov, 15),
                        al_at(sv, 15),
                        ov,
                        sv
                    )
                )
                nxk = (al_at(ov, 16) if al_num_eq(al_at(ov, 16), al_at(sv, 16)) else -281474976710657)
                if (al_num_eq(n0, al_at(ov, 0)) and
                    al_num_eq(n1, al_at(ov, 1)) and
                    al_num_eq(n2, al_at(ov, 2)) and
                    al_num_eq(n3, al_at(ov, 3)) and
                    al_num_eq(n4, al_at(ov, 4)) and
                    al_num_eq(n5, al_at(ov, 5)) and
                    al_num_eq(nf0, al_at(ov, 6)) and
                    al_num_eq(nf1, al_at(ov, 7)) and
                    al_num_eq(nfh, al_at(ov, 8)) and
                    al_num_eq(nsp, al_at(ov, 9)) and
                    al_num_eq(ntc0, al_at(ov, 10)) and
                    al_num_eq(nsu, al_at(ov, 13)) and
                    al_num_eq(nsr, al_at(ov, 14)) and
                    al_num_eq(nxk, al_at(ov, 16)) and
                    al_truthy(xav_a64_sa_tc_eq_p(ntc, al_at(ov, 11))) and
                    al_truthy(xav_a64_sa_stk_eq_p(nsps, al_at(ov, 12))) and
                    al_truthy(xav_a64_sa_stk_eq_p(nso, al_at(ov, 15)))):
                    return xav_a64_sa_push_q(tail(succs), sv, in_m, inq)
                else:
                    return xav_a64_sa_push_q(tail(succs), sv, map_put(in_m, sb, [n0, n1, n2, n3, n4, n5, nf0, nf1, nfh, nsp, ntc0, ntc, nsps, nsu, nsr, nso, nxk]), xav_a64_sa_ins_blk(sb, inq))

# Clear provenance of register `r` (and optional frame slot `off` when `< 0`; record `okw = r` in `sv[9]` when `rec-ok`).
# local
def xav_a64_sa_st_clear_reg(sv: list[Any], r: int, off: int, rec_ok: bool) -> list[Any]:
    q0, q1, q2, q3, q4, q5 = xav_a64_p_set(
    r,
    0,
    al_at(sv, 0),
    al_at(sv, 1),
    al_at(sv, 2),
    al_at(sv, 3),
    al_at(sv, 4),
    al_at(sv, 5)
)
    s9 = al_at(sv, 9)
    s9b = (
        (xav_a64_spm_pack(s9, (0 if al_num_eq((s9 & 2147483648), 0) else 1), ((s9 >> 32) & 31), (0 if al_num_eq((s9 & 137438953472), 0) else 1), r) | (s9 & 8796093022208))
        if al_truthy(rec_ok)
        else s9
    )
    return [
        q0,
        q1,
        q2,
        q3,
        q4,
        q5,
        al_at(sv, 6),
        al_at(sv, 7),
        al_at(sv, 8),
        s9b,
        al_at(sv, 10),
        al_at(sv, 11),
        (xav_a64_sa_stk_put(al_at(sv, 12), off, 0) if (off < 0) else al_at(sv, 12)),
        al_at(sv, 13),
        al_at(sv, 14),
        al_at(sv, 15),
        al_at(sv, 16)
    ]

# On the fallthrough edge of a block `[s, e)` ending in `cbz 0 _` when `wr-reg` in `sv[9]` or `sp-off[200]` proves
# a register or spilled `x29` slot passed `rt_w1d_vec_writable`, clear its provenance.
# local
def xav_a64_sa_ft_refine(imap: list[Any], s: int, e: int, st_out: list[Any]) -> list[Any]:
    ins = al_at(imap, al_wrap((e - 1)))
    wr = ((al_at(st_out, 9) >> 32) & 31)
    so = al_at(st_out, 15)
    wsl = (so.get(200) if ((not (so is None)) and (200 in so)) else 0)
    if (al_eq(head(ins), sym("cbz")) and al_equal(xav_i1(ins), 0) and (wr < 29)):
        return xav_a64_sa_st_clear_reg(st_out, wr, 0, True)
    elif (al_eq(head(ins), sym("cbz")) and al_equal(xav_i1(ins), 0) and (wsl < 0)):
        return xav_a64_sa_st_clear_reg(st_out, 31, wsl, None)
    else:
        return st_out

# Clear generated static-label bit 10 (`1024`) on every register in `rm` (preserving parameter/FP/TC dependency bits
# 0..9) on summary state vector `sv`.
# local
def xav_a64_p_clr_gen_mask(rm: int, p0: int, p1: int, p2: int, p3: int, p4: int, p5: int) -> tuple[int, int, int, int, int, int]:
    if al_num_eq(rm, 0):
        return (p0, p1, p2, p3, p4, p5)
    else:
        r = xav_a64_first_bit(rm, 0)
        v = (xav_a64_p_get(r, p0, p1, p2, p3, p4, p5) & 1023)
        q0, q1, q2, q3, q4, q5 = xav_a64_p_set(r, v, p0, p1, p2, p3, p4, p5)
        return xav_a64_p_clr_gen_mask((rm & al_wrap((rm - 1))), q0, q1, q2, q3, q4, q5)

# Clear bit 10 (`gen`) for every register in 30-bit mask `rm` and optional spilled `x29` slot `soff < 0` on `sv`.
# local
def xav_a64_sa_st_clear_mask(sv: list[Any], rm: int, soff: int) -> list[Any]:
    m = (rm & 1073741823)
    sp0 = al_at(sv, 12)
    sp1 = (
        map_put(sp0, soff, (sp0.get(soff) & 1023))
        if ((soff < 0) and (not (sp0 is None)) and (soff in sp0))
        else sp0
    )
    if (al_num_eq(m, 0) and al_eq(sp1, sp0)):
        return sv
    else:
        q0, q1, q2, q3, q4, q5 = xav_a64_p_clr_gen_mask(m, al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), al_at(sv, 3), al_at(sv, 4), al_at(sv, 5))
        return [
            q0,
            q1,
            q2,
            q3,
            q4,
            q5,
            al_at(sv, 6),
            al_at(sv, 7),
            al_at(sv, 8),
            al_at(sv, 9),
            al_at(sv, 10),
            al_at(sv, 11),
            sp1,
            al_at(sv, 13),
            al_at(sv, 14),
            al_at(sv, 15),
            al_at(sv, 16)
        ]

# Summary-pass analog of `xav-a64-sa-disc-clear`: returns the register mask to clear on the `x0 == k-test` edge of
# `(cmp-r 0 rc) (bcond "eq"/"ne" _)` when the preceding `(bl tgt)` returns tainted `x1` only at `x0 == k-err != k-test`.
# local
def xav_a64_sa_disc_clear_sum(imap: list[Any], s: int, i0: int, sums: dict[Any, Any]) -> int:
    if (i0 < al_wrap((s + 2))):
        return 0
    else:
        ins1 = al_at(imap, al_wrap((i0 - 1)))
        if (not al_eq(head(ins1), sym("cmp-r"))):
            return 0
        else:
            a = xav_i1(ins1)
            b = xav_i2(ins1)
            rc = (b if al_equal(a, 0) else (a if al_equal(b, 0) else -1))
            k_test = (xav_a64_sa_imm_before(imap, s, al_wrap((i0 - 1)), rc) if (rc >= 0) else -281474976710657)
            if (not al_truthy(xav_a64_k48_p(k_test))):
                return 0
            else:
                lim = (al_wrap((i0 - 18)) if (al_wrap((i0 - 18)) > s) else s)
                bi = xav_a64_sa_disc_find_bl(imap, al_wrap((i0 - 2)), lim)
                if (bi < 0):
                    return 0
                else:
                    tgt = xav_i1(al_at(imap, bi))
                    sv = (al_map_get_or(sums, tgt, None) if stringp(tgt) else None)
                    if (vecp(sv) and
                        (al_len(sv) >= 7) and
                        al_truthy(xav_a64_k48_p(al_at(sv, 6))) and
                        (not al_num_eq(al_at(sv, 6), k_test))):
                        rm, _so = xav_a64_sa_disc_fwd(imap, al_wrap((bi + 1)), al_wrap((i0 - 1)), 2, 0, 0)
                        return rm
                    else:
                        return 0

# Record `(tr & 7) != 1 && != 5` in `tcm[30..58]` on `sv` when `(and-bm t tr 0 2) (cmp-i t tk) (bcond "eq"/"ne" _)` proves
# `(tr & 7) == tk != 1 && != 5` on this edge.
# local
def xav_a64_sa_mark_nt5(sv: list[Any], imap: list[Any], s: int, i0: int, eq_edge: bool) -> list[Any]:
    if (not al_truthy(eq_edge)):
        return sv
    else:
        tr, tk = xav_a64_tag_test_info(imap, s, i0)
        if ((tr >= 0) and
            (tr < 29) and
            (tk >= 0) and
            (not al_num_eq((tk & 7), 5)) and
            (not al_num_eq((tk & 7), 1))):
            nt = xav_a64_tcm_set_nt5(al_at(sv, 10), tr, True)
            if al_num_eq(nt, al_at(sv, 10)):
                return sv
            else:
                return map_put(sv, 10, nt)
        else:
            return sv

# Return 1 if the edge `eq-edge` of `(bcond "eq"/"ne" _)` at `imap[i0]` proves `(x0 & 7) != 1` and `!= 5` via `(cmp-i 0 k)`
# or `(and-bm t 0 0 2) (cmp-i t k)`, else 0.
# local
def xav_a64_sa_edge_nt5_p(imap: list[Any], s: int, i0: int, eq_edge: bool) -> bool:
    return (
        (
            (
                lambda p1:
                    al_or(
                        (
                            (
                                (
                                    (
                                        al_bool((not al_num_eq((xav_i2(p1) & 7), 5))) and
                                        al_bool((not al_num_eq((xav_i2(p1) & 7), 1)))
                                    )
                                    if al_truthy(fixnump(xav_i2(p1)))
                                    else None
                                )
                                if al_equal(xav_i1(p1), 0)
                                else None
                            )
                            if al_eq(head(p1), sym("cmp-i"))
                            else None
                        ),
                        lambda: (
                            lambda tr, tk:
                                (
                                    al_bool(al_num_eq(tr, 0)) and
                                    (
                                        al_bool((tk >= 0)) and
                                        (al_bool((not al_num_eq((tk & 7), 5))) and al_bool((not al_num_eq((tk & 7), 1))))
                                    )
                                )
                        )(*(xav_a64_tag_test_info(imap, s, i0)))
                    )
            )(al_at(imap, al_wrap((i0 - 1))))
            if (i0 >= al_wrap((s + 1)))
            else None
        )
        if al_truthy(eq_edge)
        else None
    )

# Full fail-closed 8-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks & TC reads).
# local
def xav_a64_sa_top_sum(rm: int) -> list[Any]:
    return [
        (rm | (al_wrap((4294902015 << 8)) | (1099511627776 | 6597069766656))),
        1099511627775,
        1099511627775,
        1099511627775,
        1099511627775,
        (1048575 | (al_wrap((1023 << 20)) | al_wrap((65535 << 30)))),
        -281474976710657,
        8589934591
    ]

# Min-block-id worklist solver for `xav-a64-sa-eval-fn`: visits sequential diamond CFGs in 1 pass (never O(D^2) waves)
# and cold-path loops without sweep exhaustion, failing closed to full return + store-sink summary on fuel exhaustion.
# local
def xav_a64_sa_solve(inq: list[Any], in_m: dict[Any, Any], cfg: list[Any], fctx: list[Any], acc: list[Any], fuel: int) -> list[Any]:
    if (inq is None):
        return acc
    elif (fuel <= 0):
        return xav_a64_sa_top_sum(al_at(fctx, 4))
    else:
        b = head(inq)
        inq1 = tail(inq)
        imap = nth(0, cfg)
        bmap = nth(1, cfg)
        br = al_at(bmap, b)
        sv = in_m.get(b)
        st_out, acc1, dead = xav_a64_sa_blk_step(fctx, head(br), head(br), tail(br), al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), al_at(sv, 3), al_at(sv, 4), al_at(sv, 5), al_at(sv, 6), al_at(sv, 7), al_at(sv, 8), al_at(sv, 9), al_at(sv, 10), al_at(sv, 11), al_at(sv, 12), al_at(sv, 13), al_at(sv, 14), al_at(sv, 15), al_at(sv, 16), acc)
        if al_truthy(dead):
            return xav_a64_sa_solve(inq1, in_m, cfg, fctx, acc1, al_wrap((fuel - 1)))
        else:
            last_ins = al_at(imap, al_wrap((tail(br) - 1)))
            lop = head(last_ins)
            is_bc = al_eq(lop, sym("bcond"))
            ft = al_wrap((b + 1))
            if (not (al_truthy(is_bc) or al_eq(lop, sym("cbz")) or al_eq(lop, sym("cbnz")))):
                m1, inq2 = xav_a64_sa_push_q(xav_a64_x9_succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg)), st_out, in_m, inq1)
                return xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))
            else:
                z0_dead = (
                    al_eq(lop, sym("cbnz")) and
                    (al_equal(xav_i1(last_ins), 0) and al_bool((not al_num_eq((al_at(st_out, 9) & 2147483648), 0))))
                )
                succs = (
                    [ft]
                    if (al_truthy(z0_dead) and (ft < nth(2, cfg)))
                    else xav_a64_x9_succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg))
                )
                bcc = (xav_i1(last_ins) if al_truthy(is_bc) else "")
                is_eq_ne = ((al_equal(bcc, "eq") or al_equal(bcc, "ne")) if al_truthy(is_bc) else None)
                has_gen = al_bool((not al_num_eq(((al_at(st_out, 0) | (al_at(st_out, 1) | (al_at(st_out, 2) | (al_at(st_out, 3) | (al_at(st_out, 4) | al_at(st_out, 5)))))) & 1126174883218432), 0)))
                dm0a = (
                    xav_a64_sa_disc_clear_sum(imap, head(br), al_wrap((tail(br) - 1)), al_at(fctx, 2))
                    if (al_truthy(is_eq_ne) and (not al_num_eq((al_at(st_out, 0) & 4194304), 0)))
                    else 0
                )
                so_out = al_at(st_out, 15)
                dm0 = (
                    (
                        lambda p1, dr:
                            (
                                (
                                    lambda rc:
                                        (
                                            lambda kt:
                                                (
                                                    (dm0a | so_out.get(392))
                                                    if (al_truthy(xav_a64_k48_p(kt)) and (not al_num_eq(kt, so_out.get(391))))
                                                    else dm0a
                                                )
                                        )((
                                                xav_a64_sa_imm_before(imap, head(br), al_wrap((tail(br) - 2)), rc)
                                                if al_truthy(fixnump(rc))
                                                else -281474976710657
                                            ))
                                )((xav_i2(p1) if al_equal(xav_i1(p1), dr) else xav_i1(p1)))
                                if (al_eq(head(p1), sym("cmp-r")) and (al_equal(xav_i1(p1), dr) or al_equal(xav_i2(p1), dr)))
                                else dm0a
                            )
                    )(al_at(imap, al_wrap((tail(br) - 2))), al_map_get_or(so_out, 393, 1))
                    if (al_truthy(is_eq_ne) and
                        al_truthy(has_gen) and
                        (not (so_out is None)) and
                        (391 in so_out) and
                        (392 in so_out) and
                        (al_wrap((tail(br) - 1)) >= al_wrap((head(br) + 2))))
                    else dm0a
                )
                d_off = (xav_a64_sa_find_x1_spill(imap, head(br), al_wrap((tail(br) - 2))) if (al_truthy(is_eq_ne) and (not al_num_eq((dm0a & 2), 0))) else ((
                    lambda tr, tk:
                        (
                            so_out.get(380)
                            if ((al_num_eq(tk, 5) or al_num_eq(tk, 1)) and
                                (al_wrap((tail(br) - 4)) >= head(br)) and
                                al_truthy((
                                    lambda p3:
                                        (
                                            (al_eq(head(p3), sym("stur-x")) or al_eq(head(p3), sym("str-x"))) and
                                            (
                                                al_equal(xav_i1(p3), tr) and
                                                (al_equal(xav_i2(p3), 29) and al_equal(xav_i3(p3), so_out.get(380)))
                                            )
                                        )
                                )(al_at(imap, al_wrap((tail(br) - 4))))))
                            else 0
                        )
                )(*(xav_a64_tag_test_info(imap, head(br), al_wrap((tail(br) - 1))))) if (al_truthy(is_eq_ne) and al_truthy(has_gen) and (not (so_out is None)) and (380 in so_out)) else 0))
                tcm_out = al_at(st_out, 10)
                dm = (
                    (
                        lambda tr, tk:
                            (
                                (
                                    lambda m1:
                                        (
                                            lambda m2:
                                                m2
                                        )((
                                                (
                                                    lambda p3:
                                                        (
                                                            (m1 | xav_bit(xav_i1(p3)))
                                                            if (al_eq(head(p3), sym("mov-rr")) and
                                                                al_equal(xav_i2(p3), tr) and
                                                                al_truthy(fixnump(xav_i1(p3))) and
                                                                al_truthy(xav_a64_tcm_nt5_p(tcm_out, xav_i1(p3))))
                                                            else m1
                                                        )
                                                )(al_at(imap, al_wrap((tail(br) - 4))))
                                                if (al_wrap((tail(br) - 4)) >= head(br))
                                                else m1
                                            ))
                                )(((dm0 | xav_bit(tr)) if al_truthy(xav_a64_tcm_nt5_p(tcm_out, tr)) else dm0))
                                if ((al_num_eq(tk, 5) or al_num_eq(tk, 1)) and (tr >= 0) and (tr < 29))
                                else dm0
                            )
                    )(*(xav_a64_tag_test_info(imap, head(br), al_wrap((tail(br) - 1)))))
                    if (al_truthy(is_eq_ne) and al_truthy(has_gen) and (not al_num_eq((tcm_out >> 30), 0)))
                    else dm0
                )
                is_ro = al_bool((not al_num_eq((al_at(fctx, 9) & 1), 0)))
                st_ft0 = (
                    lambda f0:
                        (
                            lambda f1:
                                (
                                    lambda f2a:
                                        (
                                            lambda f2b:
                                                (
                                                    lambda f2:
                                                        (
                                                            map_put(f2, 9, (al_at(f2, 9) | 2147483648))
                                                            if (al_eq(lop, sym("cbnz")) and
                                                                al_equal(xav_i1(last_ins), 0) and
                                                                al_num_eq((al_at(f2, 9) & 2147483648), 0))
                                                            else f2
                                                        )
                                                )((
                                                        xav_a64_sa_mark_nt5(f2b, imap, head(br), al_wrap((tail(br) - 1)), True)
                                                        if (al_truthy(is_bc) and al_truthy(has_gen) and al_equal(bcc, "ne"))
                                                        else f2b
                                                    ))
                                        )((
                                                xav_a64_sa_eq_small_clear(f2a, imap, head(br), al_wrap((tail(br) - 1)), True)
                                                if (al_truthy(is_bc) and al_truthy(has_gen) and al_equal(bcc, "ne"))
                                                else f2a
                                            ))
                                )((
                                        map_put(f1, 9, (al_at(f1, 9) | 8796093022208))
                                        if (al_truthy(is_bc) and
                                            al_equal(bcc, "ne") and
                                            (not al_num_eq((al_at(f1, 0) & 1024), 0)) and
                                            al_truthy(xav_a64_sa_edge_nt5_p(imap, head(br), al_wrap((tail(br) - 1)), True)))
                                        else f1
                                    ))
                        )((
                                xav_a64_sa_st_clear_mask(f0, dm, d_off)
                                if (((not al_num_eq(dm, 0)) or (d_off < 0)) and al_equal(bcc, "ne"))
                                else f0
                            ))
                )((xav_a64_sa_ft_refine(imap, head(br), tail(br), st_out) if al_eq(lop, sym("cbz")) else st_out))
                st_ft = (
                    xav_a64_sa_refine_ro_ubnd(st_ft0, imap, head(br), al_wrap((tail(br) - 1)), None)
                    if al_truthy(is_ro)
                    else st_ft0
                )
                st_tk0 = (xav_a64_sa_st_clear_mask(st_out, dm, d_off) if (((not al_num_eq(dm, 0)) or (d_off < 0)) and al_equal(bcc, "eq")) else (map_put(st_out, 9, (al_at(st_out, 9) | 2147483648)) if (al_eq(lop, sym("cbz")) and
                    al_equal(xav_i1(last_ins), 0) and
                    al_num_eq((al_at(st_out, 9) & 2147483648), 0)) else (xav_a64_sa_st_clear_reg(st_out, ((al_at(st_out, 9) >> 32) & 31), 0, True) if (al_eq(lop, sym("cbnz")) and
                    al_equal(xav_i1(last_ins), 0) and
                    (((al_at(st_out, 9) >> 32) & 31) < 29)) else (xav_a64_sa_st_clear_reg(st_out, 31, so_out.get(200), None) if (al_eq(lop, sym("cbnz")) and
                    al_equal(xav_i1(last_ins), 0) and
                    (not (so_out is None)) and
                    (200 in so_out) and
                    (so_out.get(200) < 0)) else st_out))))
                st_tk1 = (
                    map_put(st_tk0, 9, (al_at(st_tk0, 9) | 8796093022208))
                    if (al_truthy(is_bc) and
                        al_equal(bcc, "eq") and
                        (not al_num_eq((al_at(st_tk0, 0) & 1024), 0)) and
                        al_truthy(xav_a64_sa_edge_nt5_p(imap, head(br), al_wrap((tail(br) - 1)), True)))
                    else st_tk0
                )
                st_tk2 = (
                    xav_a64_sa_eq_small_clear(st_tk1, imap, head(br), al_wrap((tail(br) - 1)), True)
                    if (al_truthy(is_bc) and al_truthy(has_gen) and al_equal(bcc, "eq"))
                    else st_tk1
                )
                st_tk3 = (
                    xav_a64_sa_mark_nt5(st_tk2, imap, head(br), al_wrap((tail(br) - 1)), True)
                    if (al_truthy(is_bc) and al_truthy(has_gen) and al_equal(bcc, "eq"))
                    else st_tk2
                )
                st_tk = (
                    xav_a64_sa_refine_ro_ubnd(st_tk3, imap, head(br), al_wrap((tail(br) - 1)), True)
                    if al_truthy(is_ro)
                    else st_tk3
                )
                if (((not al_eq(st_ft, st_out)) or (not al_eq(st_tk, st_out))) and (ft < nth(2, cfg))):
                    m0, inq0 = xav_a64_sa_push_q([ft], st_ft, in_m, inq1)
                    other = (tail(succs) if (pairp(succs) and al_num_eq(head(succs), ft)) else ([head(succs)] if (pairp(succs) and pairp(tail(succs)) and al_num_eq(head(tail(succs)), ft)) else succs))
                    m1, inq2 = xav_a64_sa_push_q(other, st_tk, m0, inq0)
                    return xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))
                else:
                    m1, inq2 = xav_a64_sa_push_q(succs, st_tk, in_m, inq1)
                    return xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))

# Evaluate 8-element summary `(vec gen gout0 gout1 fout0 fout1 meta err-k tc-rd)` of `cfg` in linear time; when multiple
# exact TC slots `512..568` are read without wildcard bit 32, prune slots proven never to reach any return/store/TC-out.
# local
def xav_a64_sa_eval_fn(cfg: list[Any], sums: dict[Any, Any], clo_gen: int, clo_stin: int, clo_astin: XaiIntIntMap, ret_m: int, has_fp: bool, xlens: XaiStrIntMap, fn_fl: int) -> list[Any]:
    if ((not pairp(cfg)) or (nth(2, cfg) <= 0)):
        return [0, 0, 0, 0, 0, 0, -281474976710658, 0]
    else:
        p0 = 4504149450301441
        p1 = 2147745824
        fp0 = (72075190519988480 if al_truthy(has_fp) else 0)
        fp1 = (17596482060544 if al_truthy(has_fp) else 0)
        fph = (4294901760 if al_truthy(has_fp) else 0)
        spm0 = xav_a64_spm_pack(536870912, 0, 31, 0, 31)
        fctx = [nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 0, clo_astin, xlens, fn_fl]
        acc0 = [0, 0, 0, 0, 0, 0, -281474976710658, 0]
        tcm0 = 576460751498117120
        res = (
            (
                lambda br:
                    (
                        lambda _st, acc1, _d:
                            acc1
                    )(*(xav_a64_sa_blk_step(fctx, head(br), head(br), tail(br), p0, p1, 0, 0, 0, 0, fp0, fp1, fph, spm0, tcm0, None, None, 0, 1, None, -281474976710657, acc0)))
            )(al_at(nth(1, cfg), 0))
            if al_num_eq(nth(2, cfg), 1)
            else (
                lambda st0:
                    xav_a64_sa_solve([0], map_put({}, 0, st0), cfg, fctx, acc0, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
            )([p0, p1, 0, 0, 0, 0, fp0, fp1, fph, spm0, tcm0, None, None, 0, 1, None, -281474976710657])
        )
        tr0 = al_at(res, 7)
        tr8 = (tr0 & 255)
        tr1 = (
            (
                ((tr0 & 8589934336) | 2199023255552)
                if (al_num_eq((al_at(res, 5) & 537395712), 0) and
                    al_num_eq(((al_at(res, 1) | (al_at(res, 2) | (al_at(res, 3) | al_at(res, 4)))) & 550293209600), 0))
                else (
                    lambda fctx2:
                        (
                            lambda acc2:
                                (
                                    lambda pr:
                                        (
                                            lambda u8:
                                                (
                                                    lambda s8:
                                                        (((tr0 & 8589934336) | (tr8 & u8)) | (2199023255552 | al_wrap(((tr8 & s8) << 33))))
                                                )((al_at(pr, 5) & 255))
                                        )(xav_a64_sa_sum_used8(pr))
                                )((
                                        (
                                            lambda br:
                                                (
                                                    lambda _st, a1, _d:
                                                        a1
                                                )(*(xav_a64_sa_blk_step(fctx2, head(br), head(br), tail(br), 0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657, acc2)))
                                        )(al_at(nth(1, cfg), 0))
                                        if al_num_eq(nth(2, cfg), 1)
                                        else (
                                            lambda st2:
                                                xav_a64_sa_solve([0], map_put({}, 0, st2), cfg, fctx2, acc2, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
                                        )([0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657])
                                    ))
                        )([0, 0, 0, 0, 0, 0, -281474976710658, 0])
                )([nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 1, clo_astin, xlens, fn_fl])
            )
            if (al_num_eq((tr0 & 4294967296), 0) and
                (not al_num_eq(tr8, 0)) and
                (not al_num_eq((tr8 & al_wrap((tr8 - 1))), 0)))
            else tr0
        )
        trh = ((tr0 >> 8) & 255)
        tr2 = (
            (
                (tr1 | 1125899906842624)
                if al_num_eq((al_at(res, 5) & 512), 0)
                else (
                    lambda fctx3:
                        (
                            lambda acc3:
                                (
                                    lambda prh:
                                        (lambda sh: (tr1 | (1125899906842624 | al_wrap(((trh & sh) << 42)))))((al_at(prh, 5) & 255))
                                )((
                                        (
                                            lambda br:
                                                (
                                                    lambda _st, a1, _d:
                                                        a1
                                                )(*(xav_a64_sa_blk_step(fctx3, head(br), head(br), tail(br), 0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657, acc3)))
                                        )(al_at(nth(1, cfg), 0))
                                        if al_num_eq(nth(2, cfg), 1)
                                        else (
                                            lambda st3:
                                                xav_a64_sa_solve([0], map_put({}, 0, st3), cfg, fctx3, acc3, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
                                        )([0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657])
                                    ))
                        )([0, 0, 0, 0, 0, 0, -281474976710658, 0])
                )([nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 2, clo_astin, xlens, fn_fl])
            )
            if (al_num_eq((tr0 & 4294967296), 0) and (not al_num_eq(trh, 0)))
            else tr1
        )
        if al_num_eq(tr2, tr0):
            return res
        else:
            return map_put(res, 7, tr2)

# Pointwise union of two 8-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
# local
def xav_a64_sa_sum_or(a: list[Any], b: list[Any]) -> list[Any]:
    ta = al_at(a, 7)
    tb = al_at(b, 7)
    tlo = ((ta & 8589934591) | (tb & 8589934591))
    pa = al_bool((not al_num_eq((ta & 2199023255552), 0)))
    pb = al_bool((not al_num_eq((tb & 2199023255552), 0)))
    qa = al_bool((not al_num_eq((ta & 1125899906842624), 0)))
    qb = al_bool((not al_num_eq((tb & 1125899906842624), 0)))
    t7a = (
        (tlo | (2199023255552 | al_wrap(((((ta >> 33) & 255) | ((tb >> 33) & 255)) << 33))))
        if (al_truthy(pa) and al_truthy(pb) and al_num_eq((tlo & 4294967296), 0))
        else tlo
    )
    t7 = (
        (t7a | (1125899906842624 | al_wrap(((((ta >> 42) & 255) | ((tb >> 42) & 255)) << 42))))
        if (al_truthy(qa) and al_truthy(qb) and al_num_eq((tlo & 4294967296), 0))
        else t7a
    )
    return [
        (al_at(a, 0) | al_at(b, 0)),
        (al_at(a, 1) | al_at(b, 1)),
        (al_at(a, 2) | al_at(b, 2)),
        (al_at(a, 3) | al_at(b, 3)),
        (al_at(a, 4) | al_at(b, 4)),
        (al_at(a, 5) | al_at(b, 5)),
        xav_a64_sa_errk_join(al_at(a, 6), al_at(b, 6)),
        t7
    ]

# Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
# local
def xav_a64_sa_fail_closed(order: list[Any], sums: dict[Any, Any]) -> tuple[dict[Any, Any], int, int, XaiIntIntMap]:
    top = xav_a64_sa_top_sum(255)
    return (xav_list_fold((lambda acc, nm: map_put(acc, nm, top)), sums, order), al_at(top, 0), 1023, map_put({}, -1, 1023))

# Amortized-O(1) callee-first FIFO worklist for module static-label summaries: runs in linear time on arbitrary DAG call
# chains (e.g. 2,000+ deep), converges cyclic and self-recursive call graphs, and fails closed on fuel exhaustion.
# local
def xav_a64_sa_wl(qf: list[Any], qb: list[Any], inq: XaiStrSet, cfgm: dict[Any, Any], callers: dict[Any, Any], sums: dict[Any, Any], clo_gen: int, clo_stin: int, clo_astin: XaiIntIntMap, mv_sets: list[Any], rmv_m: XaiStrIntMap, icall_ls: list[Any], fpfns: XaiStrSet, ataken: dict[Any, Any], order: list[Any], wmeta: list[Any], fuel: int) -> tuple[dict[Any, Any], int, int, XaiIntIntMap]:
    if ((qf is None) and (qb is None)):
        return (sums, clo_gen, clo_stin, clo_astin)
    elif (fuel <= 0):
        return xav_a64_sa_fail_closed(order, sums)
    elif (qf is None):
        return xav_a64_sa_wl(reverse(qb), None, inq, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, fuel)
    else:
        nm = head(qf)
        qf1 = tail(qf)
        inq1 = map_del(inq, nm)
        cfg = al_map_get_or(cfgm, nm, None)
        if ((not pairp(cfg)) or (nth(2, cfg) <= 0)):
            return xav_a64_sa_wl(qf1, qb, inq1, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))
        else:
            old = al_map_get_or(sums, nm, None)
            fn_fl = ((1 if (nm in al_at(wmeta, 1)) else 0) | (2 if (nm in al_at(wmeta, 2)) else 0))
            raw = xav_a64_sa_eval_fn(cfg, sums, clo_gen, clo_stin, clo_astin, xav_a64_sa_fn_ret_m(nm, mv_sets, rmv_m), al_bool((nm in fpfns)), al_at(wmeta, 0), fn_fl)
            nv = (raw if (old is None) else xav_a64_sa_sum_or(old, raw))
            if (((old is None) and al_truthy(xav_a64_sa_sum_zero_p(nv))) or
                ((not (old is None)) and al_truthy(xav_a64_sa_sum_eq_p(nv, old)))):
                return xav_a64_sa_wl(qf1, qb, inq1, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))
            else:
                has_at = al_bool((al_len(ataken) > 0))
                cg1 = ((clo_gen | al_at(nv, 0)) if ((not al_truthy(has_at)) or (nm in ataken)) else clo_gen)
                st_m = (al_at(nv, 5) & 1023)
                cs1 = ((clo_stin | st_m) if (nm in ataken) else clo_stin)
                ca1 = (
                    (
                        lambda ar:
                            (
                                lambda ov:
                                    (lambda nv2: (clo_astin if al_num_eq(nv2, ov) else map_put(clo_astin, ar, nv2)))((ov | st_m))
                            )(al_map_get_or(clo_astin, ar, 0))
                    )(ataken.get(nm))
                    if ((nm in ataken) and (not al_num_eq(st_m, 0)))
                    else clo_astin
                )
                cs_wl = (
                    cons(nm, al_map_get_or(callers, nm, None))
                    if (nm in al_at(wmeta, 3))
                    else al_map_get_or(callers, nm, None)
                )
                qb1, inq2 = xav_a64_sa_wl_enq(cs_wl, al_at(wmeta, 4), qb, inq1)
                qb2, inq3 = (
    xav_a64_sa_wl_enq(icall_ls, al_at(wmeta, 4), qb1, inq2)
    if (((not al_num_eq(cg1, clo_gen)) or (not al_num_eq(cs1, clo_stin)) or (not al_eq(ca1, clo_astin))) and
        pairp(icall_ls))
    else (qb1, inq2)
)
                return xav_a64_sa_wl(qf1, qb2, inq3, cfgm, callers, map_put(sums, nm, nv), cg1, cs1, ca1, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))

# Collect `(values adr-fns icall-set fp-set ataken ext-clo t5-preds (vec ro-set selfrec wr-set))` across `cfgs`.
# local
def xav_a64_sa_collect(cfgs: list[Any], cfgm: dict[Any, Any], adr_fns: list[Any], icalls: XaiStrSet, fpfns: XaiStrSet, ataken: dict[Any, Any], ext_clo: bool, t5p: XaiStrIntMap, ro_set: XaiStrSet, selfrec: XaiStrSet, wr_set: XaiStrSet) -> tuple[list[Any], XaiStrSet, XaiStrSet, dict[Any, Any], bool, XaiStrIntMap, list[Any]]:
    if (cfgs is None):
        return (adr_fns, icalls, fpfns, ataken, ext_clo, t5p, [ro_set, selfrec, wr_set])
    else:
        c = head(cfgs)
        cfg = tail(c)
        if (not pairp(cfg)):
            return xav_a64_sa_collect(tail(cfgs), cfgm, adr_fns, icalls, fpfns, ataken, ext_clo, t5p, ro_set, selfrec, wr_set)
        else:
            nm = head(c)
            tk = xav_a64_sa_t5_pred_kind(cfg)
            fl, at1, ex1 = xav_a64_sa_scan_fn(nth(0, cfg), 0, al_len(nth(0, cfg)), 0, nm, cfgm, ataken, ext_clo)
            return xav_a64_sa_collect(tail(cfgs), cfgm, (adr_fns if al_num_eq((fl & 1), 0) else cons(nm, adr_fns)), (icalls if al_num_eq((fl & 2), 0) else map_put(icalls, nm, True)), (fpfns if al_num_eq((fl & 4), 0) else map_put(fpfns, nm, True)), at1, ex1, (t5p if al_num_eq(tk, 0) else map_put(t5p, nm, tk)), (map_put(ro_set, nm, True) if al_num_eq((fl & 72), 72) else ro_set), (selfrec if al_num_eq((fl & 16), 0) else map_put(selfrec, nm, True)), (wr_set if al_num_eq((fl & 32), 0) else map_put(wr_set, nm, True)))

# Precompute once per module `(vec sums clo-gen icalls fpfns clo-stin clo-astin t5-preds ro-set has-tcout xstr-lens)`:
# per-function static-label generation, pass-through transfer, arity-scoped closure sinks, bounded literal lengths, and flags.
def xav_a64_build_sa_ret(cfgs: list[Any], cfgm: dict[Any, Any], mv_sets: list[Any], rmv_m: XaiStrIntMap, mir_fns: list[Any], lmod) -> list[Any]:
    adr_fns, icalls, fpfns0, ataken, ext_clo, t5p, sets3 = xav_a64_sa_collect(cfgs, cfgm, None, {}, {}, {}, None, {}, {}, {}, {})
    ro_set = al_at(sets3, 0)
    selfrec = al_at(sets3, 1)
    wr_set = al_at(sets3, 2)
    if ((adr_fns is None) and (not al_truthy(ext_clo))):
        return [{}, 0, icalls, fpfns0, 0, {}, t5p, ro_set, None, {}]
    else:
        order0, callers = xav_a64_cg_order_callers(cfgs, cfgm)
        xlens = xav_a64_build_xstr_lens(mir_fns, lmod, ro_set)
        icall_ls = map_keys(icalls)
        order, need = xav_a64_sa_prune_order(order0, adr_fns, callers, cfgm, icalls, icall_ls, ataken, ext_clo)
        wmeta = [xlens, ro_set, wr_set, selfrec, need]
        fp_seeds = (None if al_num_eq(al_len(fpfns0), 0) else append(map_keys(fpfns0), icall_ls))
        fpfns1 = xav_list_fold((lambda acc, nm: map_put(acc, nm, True)), fpfns0, fp_seeds)
        fpfns = (fpfns1 if (fp_seeds is None) else xav_a64_sa_fp_bfs(fp_seeds, None, callers, fpfns1))
        inq0 = xav_list_fold((lambda acc, nm: map_put(acc, nm, True)), {}, order)
        cg0 = (al_at(xav_a64_sa_top_sum(255), 0) if al_truthy(ext_clo) else 0)
        cs0 = (1023 if al_truthy(ext_clo) else 0)
        ca0 = (map_put({}, -1, 1023) if al_truthy(ext_clo) else {})
        sums, clo_gen, clo_stin, clo_astin = xav_a64_sa_wl(order, None, inq0, cfgm, callers, {}, cg0, cs0, ca0, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((256 + al_wrap((32 * xav_list_len(order))))))
        has_tco = (
            True
            if (not al_num_eq((clo_gen & 1099511627776), 0))
            else al_map_fold((lambda b, _k, v: (b if al_truthy(b) else al_bool((not al_num_eq((al_at(v, 0) & 1099511627776), 0))))), None, sums)
        )
        return [sums, clo_gen, icalls, fpfns, clo_stin, clo_astin, t5p, ro_set, has_tco, xlens]

# Packed 41-bit static-label taint returned by call `ins` (`bl` or `blr`) from state `st` and `ctx` in O(1): applies
# the precomputed module summary (`sums`/`clo-gen`) and runtime field-reader pass-through (`xav-a64-rt-sa-pass-mask`)
# to caller's tainted GPR, FP, and TC extra-argument inputs with zero per-call callee re-walks.
def xav_a64_call_sa_pack(ins: list[Any], st: list[Any], ctx: list[Any]) -> int:
    op = head(ins)
    sa_info = al_at(ctx, 9)
    sums = al_at(sa_info, 0)
    clo_gen = al_at(sa_info, 1)
    if al_eq(op, sym("blr")):
        return clo_gen
    else:
        tgt = xav_i1(ins)
        if (not stringp(tgt)):
            return clo_gen
        elif (al_equal(tgt, "rt_call_clo") or al_equal(tgt, "rt_b_funcall") or al_equal(tgt, "rt_b_apply")):
            return clo_gen
        elif al_truthy(xav_str_starts_with_p(tgt, "rt_")):
            pm = xav_a64_rt_sa_pass_mask(tgt)
            sa_all = ((al_at(st, 25) & 1073741823) | (al_at(st, 25) >> 30))
            if ((not al_num_eq(pm, 0)) and (not al_num_eq((sa_all & pm), 0))):
                return 1
            else:
                return 0
        else:
            sv = al_map_get_or(sums, tgt, None)
            fsa_cs = (al_at(st, 28) & 4294902015)
            fp_keep = (
                al_wrap((fsa_cs << 8))
                if ((not al_num_eq(fsa_cs, 0)) and (not (tgt in al_at(sa_info, 3))))
                else 0
            )
            if (sv is None):
                return fp_keep
            else:
                sa_raw = al_at(st, 25)
                t5_trap = al_bool(al_num_eq(al_map_get_or(al_at(sa_info, 6), tgt, 0), 2))
                sa_hi = (((sa_raw >> 30) & 1073741822) if al_truthy(t5_trap) else (sa_raw >> 30))
                sa8 = (((sa_raw & 1073741823) | sa_hi) & 255)
                fin = (0 if al_num_eq(fsa_cs, 0) else 256)
                tcin = (
                    512
                    if al_truthy(xav_a64_tcf_hits_rd_p(
                        al_at(st, 24),
                        ((al_at(sv, 7) & 8589934591) if (al_len(sv) >= 8) else 8589934591)
                    ))
                    else 0
                )
                in10 = (sa8 | (fin | tcin))
                x1_gen_only = (
                    2199023255552
                    if ((not al_num_eq((al_at(sv, 0) & 2), 0)) and
                        al_num_eq((((al_at(sv, 1) >> 10) & 1023) & in10), 0))
                    else 0
                )
                x0_hi = (
                    8796093022208
                    if ((not al_num_eq((al_at(sv, 0) & 1), 0)) and
                        al_num_eq(((al_at(sv, 1) & 1023) & in10), 0) and
                        al_num_eq((al_at(sv, 0) & 2199023255552), 0))
                    else 0
                )
                x1_hi = (
                    4398046511104
                    if ((not al_num_eq(x1_gen_only, 0)) and al_num_eq((al_at(sv, 0) & 4398046511104), 0))
                    else 0
                )
                return (x0_hi | (x1_hi | (x1_gen_only | (fp_keep | (xav_a64_sa_eval_sum(sv, in10) & 1152914907537080319)))))

