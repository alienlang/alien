# [Alien pure view (python) | 31 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# SysV GPR argument mask for a fixed arity `n` (rdi, rsi, rdx, rcx, r8, r9 in order; 6 or more means all six).
# local
def xav_amir_arity_mask(n: int) -> int:
    __xar_case_k = n
    if al_equal(__xar_case_k, 0):
        return 0
    elif al_equal(__xar_case_k, 1):
        return 128
    elif al_equal(__xar_case_k, 2):
        return 192
    elif al_equal(__xar_case_k, 3):
        return 196
    elif al_equal(__xar_case_k, 4):
        return 198
    elif al_equal(__xar_case_k, 5):
        return 454
    else:
        return 966

# GPRs a direct `rt_*` call or jump reads as arguments (the registers xav-amir-call-prov-err checks), or 0 for a trap.
# local
def xav_amir_rt_use_mask(tgt: str) -> int:
    if al_equal(tgt, "rt_call_clo"):
        return 196
    elif al_truthy(xav_rt_variadic_name_p(tgt)):
        return 192
    elif al_equal(tgt, "rt_unwind_return"):
        return 128
    elif al_truthy(xav_trap_label_p(tgt)):
        return 0
    elif al_equal(tgt, "rt_tail_guard_chk"):
        return 2049
    elif al_equal(tgt, "rt_alloc_clo"):
        return 198
    else:
        return xav_amir_arity_mask(xav_amir_rt_arity(tgt))

# Locate the `lea-rip r11, lbl` target of a `rt_tail_guard` transfer within the preceding `rem` instructions of
# the same straight-line code, or nil.
# local
def xav_amir_tg_target(imap: XaiInstVec, i: int, rem: int):
    if ((i < 0) or (rem < 0)):
        return None
    else:
        ins = al_at(imap, i)
        op = head(ins)
        if (al_num_eq(op, 15) and al_equal(xav_i1(ins), 11) and stringp(xav_i2(ins))):
            return xav_i2(ins)
        elif (al_num_eq(op, 0) or al_num_eq(op, 9) or al_num_eq(op, 59)):
            return None
        elif (not al_num_eq((xav_gpr_write_superset(ins) & 2048), 0)):
            return None
        else:
            return xav_amir_tg_target(imap, al_wrap((i - 1)), al_wrap((rem - 1)))

# Proven SysV argument mask of the dynamic closure dispatch through `treg` at `i + 1`: scanning backward within
# straight-line code, `treg` must be last written by the code-pointer load `(2 treg clo 4)`, and `clo` (followed back
# through plain `mov` copies, never otherwise rewritten) must have passed the exact arity guard
# `(2 r clo 12) (10 r K) (5|6 "ne" ...)` whose fallthrough reaches the dispatch, proving `K` (0..6) arguments.
# Anything else (no guard, no branch, another register, a call or label on the way) fails closed to all six (966).
# local
def xav_amir_clo_arity_mask(imap: XaiInstVec, i: int, treg: int) -> int:
    return xav_amir_clo_tgt_scan(imap, i, 24, treg)

# Find the code-pointer load `(2 treg clo 4)` that last wrote `treg`, then look for `clo`'s arity guard.
# local
def xav_amir_clo_tgt_scan(imap: XaiInstVec, i: int, rem: int, treg: int) -> int:
    if ((i < 0) or (rem < 0)):
        return 966
    else:
        ins = al_at(imap, i)
        op = head(ins)
        if (al_num_eq(op, 0) or al_num_eq(op, 9) or al_num_eq(op, 59)):
            return 966
        elif al_num_eq((xav_gpr_write_superset(ins) & xav_bitm(treg)), 0):
            return xav_amir_clo_tgt_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), treg)
        elif (al_num_eq(op, 2) and
            al_equal(xav_i1(ins), treg) and
            al_equal(xav_i3(ins), 4) and
            al_truthy(fixnump(xav_i2(ins))) and
            (not al_num_eq(xav_i2(ins), treg))):
            return xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), xav_i2(ins))
        else:
            return 966

# Look backward for the arity guard `(2 r clo 12) (10 r K) (5|6 "ne" ...)` of closure register `clo`, following plain
# `mov clo, src` copies to `src`; any other write to `clo`, a call or a label fails closed (966).
# local
def xav_amir_clo_chk_scan(imap: XaiInstVec, i: int, rem: int, clo: int) -> int:
    if ((i < 2) or (rem < 0)):
        return 966
    else:
        ins = al_at(imap, i)
        op = head(ins)
        if (al_num_eq(op, 0) or al_num_eq(op, 9) or al_num_eq(op, 59)):
            return 966
        elif ((al_num_eq(op, 5) or al_num_eq(op, 6)) and al_equal(xav_i1(ins), "ne")):
            cmp = al_at(imap, al_wrap((i - 1)))
            ld = al_at(imap, al_wrap((i - 2)))
            if (al_num_eq(head(cmp), 10) and
                al_num_eq(head(ld), 2) and
                al_equal(xav_i1(cmp), xav_i1(ld)) and
                al_equal(xav_i2(ld), clo) and
                al_equal(xav_i3(ld), 12) and
                (not al_equal(xav_i1(ld), clo)) and
                al_truthy(fixnump(xav_i2(cmp))) and
                (xav_i2(cmp) >= 0) and
                (xav_i2(cmp) <= 6)):
                return xav_amir_arity_mask(xav_i2(cmp))
            else:
                return xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), clo)
        elif al_num_eq((xav_gpr_write_superset(ins) & xav_bitm(clo)), 0):
            return xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), clo)
        elif (al_num_eq(op, 1) and al_equal(xav_i1(ins), clo) and al_truthy(fixnump(xav_i2(ins)))):
            return xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), xav_i2(ins))
        else:
            return 966

# True when block `[idx, end)` is a trap-only leaf: it touches no memory and no stack (no load, store, lea, push,
# pop or string move) and ends in a non-returning trap transfer, so frame spills feeding only it are dead.
# local
def xav_amir_trap_leaf_blk_p(imap: XaiInstVec, idx: int, end: int, saw_trap: bool) -> bool:
    if (idx >= end):
        return saw_trap
    else:
        ins = al_at(imap, idx)
        op = head(ins)
        if ((al_num_eq(op, 9) or al_num_eq(op, 7) or al_num_eq(op, 8)) and
            al_truthy(xav_trap_label_p(xav_i1(ins)))):
            return xav_amir_trap_leaf_blk_p(imap, al_wrap((idx + 1)), end, True)
        elif (al_num_eq(op, 9) or
            al_num_eq(op, 59) or
            al_num_eq(op, 60) or
            al_num_eq(op, 21) or
            al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 14) or
            al_num_eq(op, 18) or
            al_num_eq(op, 19) or
            al_num_eq(op, 20) or
            al_num_eq(op, 53) or
            al_num_eq(op, 54) or
            al_num_eq(op, 55) or
            al_num_eq(op, 148)):
            return None
        elif (al_num_eq(op, 1) and (al_equal(xav_i2(ins), 4) or al_equal(xav_i2(ins), 5))):
            return None
        elif al_truthy((lambda mk, _b, _d, _w: al_bool((not al_num_eq(mk, 0))))(*(xav_amir_mem_info(ins)))):
            return None
        else:
            return xav_amir_trap_leaf_blk_p(imap, al_wrap((idx + 1)), end, saw_trap)

# Scan backward before a `ret` at `i + 1` within straight-line code for the explicit publication `(4 11 K)
# (71 216 11)` or `(150 216 K)` plus a `(71 224 r)` marker with no intervening call, label, branch, syscall or
# `(150 224 0)`: the proven count 2..4, or 1 when unproven. The count must come from the gs:[216] write closest to
# the `ret`, so any other gs:[216] or gs:[224] immediate write, a second gs:[216] write, or an r11 rewrite between
# `(4 11 K)` and `(71 216 11)` fails closed to 1.
# local
def xav_amir_ret_mv_k_loop(imap: XaiInstVec, i: int, rem: int, has224: bool, saw216: bool, k: int) -> int:
    if ((i < 0) or (rem < 0) or (al_truthy(has224) and (k >= 2))):
        if (al_truthy(has224) and (k >= 2)):
            if (k > 4):
                return 4
            else:
                return k
        else:
            return 1
    else:
        ins = al_at(imap, i)
        op = head(ins)
        gs_off = (xav_i1(ins) if (al_num_eq(op, 71) or al_num_eq(op, 150)) else -1)
        if (al_num_eq(op, 0) or
            al_num_eq(op, 9) or
            al_num_eq(op, 59) or
            al_num_eq(op, 53) or
            al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 21) or
            al_num_eq(op, 60)):
            return 1
        elif (al_num_eq(op, 71) and al_equal(gs_off, 224)):
            return xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), True, saw216, k)
        elif ((al_num_eq(op, 150) and al_equal(gs_off, 224)) or
            (al_equal(gs_off, 216) and (al_truthy(saw216) or (k >= 2)))):
            return 1
        elif (al_num_eq(op, 71) and al_equal(gs_off, 216)):
            if al_equal(xav_i2(ins), 11):
                return xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), has224, True, k)
            else:
                return 1
        elif (al_num_eq(op, 150) and al_equal(gs_off, 216)):
            iv = xav_i2(ins)
            if (al_truthy(fixnump(iv)) and (iv >= 2) and (iv <= 8)):
                return xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), has224, None, iv)
            else:
                return 1
        elif (al_truthy(saw216) and al_num_eq(op, 4) and al_equal(xav_i1(ins), 11)):
            iv = xav_i2(ins)
            if (al_truthy(fixnump(iv)) and (iv >= 2) and (iv <= 8)):
                return xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), has224, None, iv)
            else:
                return 1
        elif (al_truthy(saw216) and (not al_num_eq((xav_gpr_write_superset(ins) & 2048), 0))):
            return 1
        else:
            return xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), has224, saw216, k)

# Uses of a direct, conditional or indirect transfer `ins` at `idx` for xav-amir-blk-arg-sum:
# `(values use-mask def-mask callee)`, `callee` a user target string whose live-on-entry mask also flows in, or nil.
# local
def xav_amir_xfer_arg_use(imap: XaiInstVec, ins: list[Any], idx: int, is_jtbl: bool) -> tuple[int, int, Any]:
    op = head(ins)
    tgt = (xav_i2(ins) if (al_num_eq(op, 5) or al_num_eq(op, 6)) else xav_i1(ins))
    call_p = (al_bool(al_num_eq(op, 9)) or al_bool(al_num_eq(op, 59)))
    if (al_num_eq(op, 59) or al_num_eq(op, 60)):
        return ((xav_bitm(tgt) | (
            0
            if (al_num_eq(op, 60) and al_truthy(is_jtbl))
            else (1024 | xav_amir_clo_arity_mask(imap, al_wrap((idx - 1)), tgt))
        )), (263 if al_truthy(call_p) else 0), None)
    elif al_equal(tgt, "rt_tail_guard"):
        rtgt = xav_amir_tg_target(imap, al_wrap((idx - 1)), 12)
        if (al_equal(rtgt, "rt_b_apply") or al_equal(rtgt, "rt_b_funcall")):
            return (2241, 0, None)
        elif (stringp(rtgt) and (not al_truthy(string_eq_at(rtgt, 0, "rt_")))):
            return (2049, 0, rtgt)
        else:
            return ((3073 | xav_amir_clo_arity_mask(imap, al_wrap((idx - 1)), 11)), 0, None)
    elif (stringp(tgt) and al_truthy(string_eq_at(tgt, 0, "rt_"))):
        return (xav_amir_rt_use_mask(tgt), (0 if (not al_truthy(call_p)) else (263 if (al_equal(tgt, "rt_b_funcall") or al_equal(tgt, "rt_b_apply") or al_equal(tgt, "rt_call_clo")) else 1)), None)
    elif stringp(tgt):
        return (0, (263 if al_truthy(call_p) else 0), tgt)
    else:
        return (966, (263 if al_truthy(call_p) else 0), None)

# Summarize block `[idx, end)` for conservative live-on-entry GPR reads (mask 53199: every GPR but rsp/rbp/r12/r13):
# `(values use-mask def-mask user-callees)` where each user callee is `(tgt . avail)`, `avail` the registers the
# block has not yet defined at the transfer. Only full writes define a register (cmov, setcc, partial and implicit
# writes never do); a frame spill feeding a trap-only leaf successor (`trap-succ`) is no use. A multi-value count store
# `(71 216 r)` or `(150 216 K)` uses the rdx/rcx/r8 registers its count returns (all three when the count is not an
# adjacent constant), since a caller reads them as values after the call.
# local
def xav_amir_blk_arg_sum(imap: XaiInstVec, idx: int, end: int, l2b: XaiStrIntMap, is_jtbl: bool, trap_succ: bool, used: int, defd: int, callees: list[Any]):
    if (idx >= end):
        return (used, defd, callees)
    else:
        ins = al_at(imap, idx)
        op = head(ins)
        avail = (53199 & (defd ^ 65535))
        __xar_case_k = op
        if al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
            if (xav_lbl_key((xav_i2(ins) if (al_num_eq(op, 5) or al_num_eq(op, 6)) else xav_i1(ins))) in l2b):
                return xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, used, defd, callees)
            else:
                return xav_amir_blk_arg_xfer(imap, ins, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
        elif al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60):
            return xav_amir_blk_arg_xfer(imap, ins, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
        elif al_equal(__xar_case_k, 21):
            return xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (1 & avail)), defd, callees)
        elif al_equal(__xar_case_k, 18):
            if (al_num_eq(al_wrap((idx + 20)), end) and
                al_truthy(xav_amir_catch_arena_unwind_p(imap, idx, end))):
                return ((used | (512 & avail)), defd, callees)
            else:
                return xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
        elif al_equal(__xar_case_k, 4):
            if (al_num_eq(al_wrap((idx + 11)), end) and al_truthy(xav_amir_catch_ret_tail_p(imap, idx, end))):
                k = xav_i2(ins)
                rm = (902 if (k >= 4) else (646 if al_num_eq(k, 3) else 644))
                return ((used | (rm & avail)), defd, callees)
            else:
                return xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
        elif al_equal(__xar_case_k, 71):
            if al_equal(xav_i1(ins), 216):
                r = xav_i2(ins)
                prv = (al_at(imap, al_wrap((idx - 1))) if (idx > 0) else None)
                k = (
                    xav_i2(prv)
                    if (pairp(prv) and
                        al_num_eq(head(prv), 4) and
                        al_equal(xav_i1(prv), r) and
                        al_truthy(fixnump(xav_i2(prv))))
                    else 4
                )
                rm = (xav_bitm(r) | xav_amir_mv_need_mask(k))
                return xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (rm & avail)), defd, callees)
            else:
                return xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
        elif al_equal(__xar_case_k, 150):
            if al_equal(xav_i1(ins), 216):
                iv = xav_i2(ins)
                rm = xav_amir_mv_need_mask((iv if al_truthy(fixnump(iv)) else 4))
                return xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (rm & avail)), defd, callees)
            else:
                return xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
        elif al_equal(__xar_case_k, 140):
            if ((al_wrap((idx + 1)) < end) and
                al_truthy(xav_amir_setcc_zext_p(al_at(imap, al_wrap((idx + 1))), ins))):
                return xav_amir_blk_arg_sum(imap, al_wrap((idx + 2)), end, l2b, is_jtbl, trap_succ, used, (defd | (xav_bitm(xav_i2(ins)) & 53199)), callees)
            else:
                return xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
        elif al_equal(__xar_case_k, 3):
            if (al_truthy(trap_succ) and al_equal(xav_i1(ins), 5)):
                return xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, used, defd, callees)
            else:
                return xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
        else:
            return xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)

# xav-amir-blk-arg-sum step for a non-local transfer (xav-amir-xfer-arg-use): its argument uses, return-register
# definitions and user callee edge.
# local
def xav_amir_blk_arg_xfer(imap: XaiInstVec, ins: list[Any], idx: int, end: int, l2b: XaiStrIntMap, is_jtbl: bool, trap_succ: bool, used: int, defd: int, callees: list[Any], avail: int):
    rm, dm, callee = xav_amir_xfer_arg_use(imap, ins, idx, is_jtbl)
    return xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (rm & avail)), (defd | (dm & 53199)), (callees if (callee is None) else cons(cons(callee, avail), callees)))

# xav-amir-blk-arg-sum step for any other instruction: its GPR reads are uses, and only a full write (never cmov,
# setcc, bsf/bsr or syscall) defines its destination.
# local
def xav_amir_blk_arg_plain(imap: XaiInstVec, ins: list[Any], op: int, idx: int, end: int, l2b: XaiStrIntMap, is_jtbl: bool, trap_succ: bool, used: int, defd: int, callees: list[Any], avail: int):
    rm, wm, _xr, _xw = xav_amir_rw_masks(ins)
    full_w = al_bool((not (al_num_eq(op, 76) or
        al_num_eq(op, 140) or
        al_num_eq(op, 78) or
        al_num_eq(op, 139) or
        al_num_eq(op, 53))))
    return xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (rm & avail)), ((defd | (wm & 53199)) if al_truthy(full_w) else defd), callees)

# Summarize every block `b` in `[b, nb)` of one MIR function into `(vec use-mask def-mask succs callees)`; a block
# whose successors cannot be resolved reads every GPR (53199): unreachable it adds nothing, reachable the verifier
# rejects its function anyway. Returns (values t acc acyclic), `acyclic` when every successor follows its block
# (one backward pass then reaches the liveness fixed point).
# local
def xav_amir_fn_arg_blks(b: int, nb: int, bmap: XaiBlkVec, imap: XaiInstVec, llist: list[Any], l2b: XaiStrIntMap, fn_name: str, has_jtbl: bool, jtbl_map: XaiJtblMap, acc: dict[int, Any], acyc: bool):
    if (b >= nb):
        return (True, acc, acyc)
    else:
        succs, is_jtbl, err, _dt = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map)
        if (not (err is None)):
            return xav_amir_fn_arg_blks(al_wrap((b + 1)), nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map, map_put(acc, b, [53199, 0, None, None]), acyc)
        else:
            br = al_at(bmap, b)
            trap_succ = (
                (
                    (
                        lambda sbr:
                            xav_amir_trap_leaf_blk_p(imap, head(sbr), tail(sbr), None)
                    )(al_at(bmap, head(succs)))
                    if (tail(succs) is None)
                    else None
                )
                if pairp(succs)
                else None
            )
            u, d, cs = xav_amir_blk_arg_sum(imap, head(br), tail(br), l2b, is_jtbl, trap_succ, 0, 0, None)
            return xav_amir_fn_arg_blks(al_wrap((b + 1)), nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map, map_put(acc, b, [u, d, succs, cs]), (xav_amir_succs_after_p(succs, b) if al_truthy(acyc) else None))

# True when every successor block id in `succs` is greater than `b` (no back edge or self loop).
# local
def xav_amir_succs_after_p(succs: XaiIntList, b: int) -> bool:
    if (succs is None):
        return True
    elif (head(succs) <= b):
        return None
    else:
        return xav_amir_succs_after_p(tail(succs), b)

# Live-on-entry mask of block 0 under the current callee masks: one backward pass for an acyclic CFG, else the
# iterated fixed point (xav-amir-fn-liveness-fix).
# local
def xav_amir_fn_live_in(nb: int, bsum: dict[int, Any], masks: XaiStrIntMap, acyc: bool) -> int:
    if al_truthy(acyc):
        lin2, _chg = xav_amir_fn_liveness_pass(al_wrap((nb - 1)), bsum, masks, {}, None)
        return al_map_get_or(lin2, 0, 0)
    else:
        return xav_amir_fn_liveness_fix(nb, bsum, masks, {}, al_wrap((24 + nb)))

# Union the live-in masks `lin` of successor blocks `succs`.
# local
def xav_amir_succ_live_or(succs: XaiIntList, lin: XaiIntIntMap, acc: int) -> int:
    if (succs is None):
        return acc
    else:
        return xav_amir_succ_live_or(tail(succs), lin, (acc | al_map_get_or(lin, head(succs), 0)))

# Fold the current callee masks `masks` over one block's `(tgt . avail)` callee list.
# local
def xav_amir_arg_edges_or(cs: list[Any], masks: XaiStrIntMap, acc: int) -> int:
    if (cs is None):
        return acc
    else:
        c = head(cs)
        return xav_amir_arg_edges_or(tail(cs), masks, (acc | (al_map_get_or(masks, head(c), 53199) & tail(c))))

# One backward liveness pass over blocks `b` down to 0: (values lin changed).
# local
def xav_amir_fn_liveness_pass(b: int, bsum: dict[int, Any], masks: XaiStrIntMap, lin: XaiIntIntMap, chg: bool):
    if (b < 0):
        return (lin, chg)
    else:
        v = bsum.get(b)
        cs = al_at(v, 3)
        u = (al_at(v, 0) if (cs is None) else xav_amir_arg_edges_or(cs, masks, al_at(v, 0)))
        nv = (u | (xav_amir_succ_live_or(al_at(v, 2), lin, 0) & (53199 & (al_at(v, 1) ^ 65535))))
        ov = al_map_get_or(lin, b, 0)
        if al_num_eq(nv, ov):
            return xav_amir_fn_liveness_pass(al_wrap((b - 1)), bsum, masks, lin, chg)
        else:
            return xav_amir_fn_liveness_pass(al_wrap((b - 1)), bsum, masks, map_put(lin, b, nv), True)

# Iterate intra-procedural liveness to its fixed point and return block 0's live-in mask (53199 if not converged).
# local
def xav_amir_fn_liveness_fix(nb: int, bsum: dict[int, Any], masks: XaiStrIntMap, lin: XaiIntIntMap, steps: int) -> int:
    if (steps <= 0):
        return 53199
    else:
        lin2, chg = xav_amir_fn_liveness_pass(al_wrap((nb - 1)), bsum, masks, lin, None)
        if al_truthy(chg):
            return xav_amir_fn_liveness_fix(nb, bsum, masks, lin2, al_wrap((steps - 1)))
        else:
            return al_map_get_or(lin2, 0, 0)

# True when some block in `[b, nb)` has a user callee.
# local
def xav_amir_fn_has_callees_p(b: int, nb: int, bsum: dict[int, Any]) -> bool:
    if (b >= nb):
        return None
    elif (not (al_at(bsum.get(b), 3) is None)):
        return True
    else:
        return xav_amir_fn_has_callees_p(al_wrap((b + 1)), nb, bsum)

# Minimum straight-line MV count over every `ret` of a function and its non-local tail callees: (values k callees);
# an indirect tail jump that is no verified jump-table dispatch, or a tail transfer into the runtime, proves only 1.
# local
def xav_amir_fn_mv_scan(imap: XaiInstVec, i: int, n: int, l2b: XaiStrIntMap, mink: int, tcallees: list[Any]):
    if ((i >= n) or (mink <= 1)):
        return (mink, tcallees)
    else:
        ins = al_at(imap, i)
        op = head(ins)
        if al_num_eq(op, 21):
            k = xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), 16, None, None, 0)
            return xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, (k if (k < mink) else mink), tcallees)
        elif (al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 5) or al_num_eq(op, 6)):
            tgt = (xav_i2(ins) if (al_num_eq(op, 5) or al_num_eq(op, 6)) else xav_i1(ins))
            if ((xav_lbl_key(tgt) in l2b) or al_truthy(xav_trap_label_p(tgt))):
                return xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, mink, tcallees)
            elif (stringp(tgt) and (not al_truthy(string_eq_at(tgt, 0, "rt_")))):
                return xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, mink, cons(tgt, tcallees))
            else:
                return (1, None)
        elif al_num_eq(op, 60):
            _jl, tlbl = xav_amir_jtbl_load_site(imap, 0, al_wrap((i - 1)), xav_i1(ins), 3)
            if (tlbl is None):
                return (1, None)
            else:
                return xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, mink, tcallees)
        else:
            return xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, mink, tcallees)

# Per-function pre-pass: index one well-formed MIR function entry (kept in `icache` for xav-amir-verify-fn) and fold
# its argument-liveness block summaries, local live-in mask and MV-count scan into `(masks cfgs mvmap edges)`.
# local
def xav_amir_interproc_fn(fe, masks: XaiStrIntMap, cfgs: list[Any], mvmap: XaiStrIntMap, edges: list[Any], icache: dict[Any, Any]):
    fn_name = str(nth(0, fe))
    idx_res = xav_index_fn(nth(4, fe))
    n = nth(0, idx_res)
    imap = nth(1, idx_res)
    bmap = nth(2, idx_res)
    nb = nth(3, idx_res)
    l2b = nth(4, idx_res)
    llist = nth(5, idx_res)
    has_jtbl = al_bool(al_num_eq(xav_list_len(fe), 6))
    jmap = (
        (
            lambda jok, _je, jm, _cl:
                (jm if al_truthy(jok) else {})
        )(*(xav_amir_build_jtbl_map(nth(5, fe), l2b, fn_name, {}, {})))
        if al_truthy(has_jtbl)
        else {}
    )
    ok_s, bsum, acyc = xav_amir_fn_arg_blks(0, nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jmap, {}, True)
    mk, tcs = xav_amir_fn_mv_scan(imap, 0, n, l2b, 5, None)
    m0 = (xav_amir_fn_live_in(nb, bsum, masks, acyc) if al_truthy(ok_s) else 53199)
    init_k = (1 if (mk <= 1) else ((1 if (tcs is None) else 4) if (mk > 4) else mk))
    return (map_put(masks, fn_name, m0), (
        cons([fn_name, nb, bsum, acyc], cfgs)
        if (al_truthy(ok_s) and al_truthy(xav_amir_fn_has_callees_p(0, nb, bsum)))
        else cfgs
    ), (map_put(mvmap, fn_name, init_k) if (init_k > 1) else mvmap), (cons(cons(fn_name, tcs), edges) if ((init_k > 1) and (not (tcs is None))) else edges), map_put(icache, fn_name, idx_res))

# Run xav-amir-interproc-fn over every function entry: (values masks cfgs mvmap edges icache).
# local
def xav_amir_interproc_init(fents: list[Any], masks: XaiStrIntMap, cfgs: list[Any], mvmap: XaiStrIntMap, edges: list[Any], icache: dict[Any, Any]):
    if (fents is None):
        return (masks, cfgs, mvmap, edges, icache)
    else:
        m1, c1, v1, e1, i1 = xav_amir_interproc_fn(head(fents), masks, cfgs, mvmap, edges, icache)
        return xav_amir_interproc_init(tail(fents), m1, c1, v1, e1, i1)

# One inter-procedural least-fixed-point pass of the argument masks over the summaries `cfgs`: (values masks chg).
# local
def xav_amir_arg_masks_pass(cfgs: list[Any], masks: XaiStrIntMap, chg: bool):
    if (cfgs is None):
        return (masks, chg)
    else:
        e = head(cfgs)
        fn = nth(0, e)
        ov = al_map_get_or(masks, fn, 0)
        nv = (ov | xav_amir_fn_live_in(nth(1, e), nth(2, e), masks, nth(3, e)))
        if al_num_eq(nv, ov):
            return xav_amir_arg_masks_pass(tail(cfgs), masks, chg)
        else:
            return xav_amir_arg_masks_pass(tail(cfgs), map_put(masks, fn, nv), True)

# Set every function of `cfgs` to the all-GPR mask 53199 (fail closed when the fixed point is not reached).
# local
def xav_amir_arg_masks_top(cfgs: list[Any], masks: XaiStrIntMap) -> XaiStrIntMap:
    if (cfgs is None):
        return masks
    else:
        return xav_amir_arg_masks_top(tail(cfgs), map_put(masks, nth(0, head(cfgs)), 53199))

# Iterate the argument masks to their least fixed point; each pass grows some mask by a bit, so 16 bits per function
# plus one bound it, and an unconverged result fails closed to 53199 for every function with callees.
# local
def xav_amir_arg_masks_fix(cfgs: list[Any], masks: XaiStrIntMap, steps: int) -> XaiStrIntMap:
    if (steps <= 0):
        return xav_amir_arg_masks_top(cfgs, masks)
    else:
        m2, chg = xav_amir_arg_masks_pass(cfgs, masks, None)
        if al_truthy(chg):
            return xav_amir_arg_masks_fix(cfgs, m2, al_wrap((steps - 1)))
        else:
            return m2

# Minimum MV count over the tail callees `tcs` (an unknown callee counts as 1).
# local
def xav_amir_mv_min_tcs(tcs: list[Any], mvmap: XaiStrIntMap, acc: int) -> int:
    if ((tcs is None) or (acc <= 1)):
        return acc
    else:
        ck = al_map_get_or(mvmap, head(tcs), 1)
        return xav_amir_mv_min_tcs(tail(tcs), mvmap, (ck if (ck < acc) else acc))

# One greatest-fixed-point pruning pass of `fn-mv-min` over the tail-call edges: (values mvmap chg).
# local
def xav_amir_mv_min_pass(edges: list[Any], mvmap: XaiStrIntMap, chg: bool):
    if (edges is None):
        return (mvmap, chg)
    else:
        e = head(edges)
        fn = head(e)
        ov = al_map_get_or(mvmap, fn, 1)
        nv = xav_amir_mv_min_tcs(tail(e), mvmap, ov)
        if al_num_eq(nv, ov):
            return xav_amir_mv_min_pass(tail(edges), mvmap, chg)
        else:
            return xav_amir_mv_min_pass(tail(edges), (map_del(mvmap, fn) if (nv <= 1) else map_put(mvmap, fn, nv)), True)

# Iterate `fn-mv-min` pruning to convergence; an unconverged result fails closed to the empty map (every count 1).
# local
def xav_amir_mv_min_fix(edges: list[Any], mvmap: XaiStrIntMap, steps: int) -> XaiStrIntMap:
    if (steps <= 0):
        return {}
    else:
        m2, chg = xav_amir_mv_min_pass(edges, mvmap, None)
        if al_truthy(chg):
            return xav_amir_mv_min_fix(edges, m2, al_wrap((steps - 1)))
        else:
            return m2

# Seed every function of the dump with mask 0 (the least-fixed-point bottom); callees outside the dump default to 53199.
# local
def xav_amir_arg_masks_seed(fents: list[Any], masks: XaiStrIntMap) -> XaiStrIntMap:
    if (fents is None):
        return masks
    else:
        return xav_amir_arg_masks_seed(tail(fents), map_put(masks, str(nth(0, head(fents))), 0))

# Compute the inter-procedural summaries of a well-formed dump: (values fn-amasks fn-mv-min icache), `icache` each
# function's xav-index-fn result, reused by xav-amir-verify-fn instead of indexing the function twice.
def xav_amir_compute_interproc(fents: list[Any]) -> tuple[XaiStrIntMap, XaiStrIntMap, dict[Any, Any]]:
    masks, cfgs, mvmap, edges, icache = xav_amir_interproc_init(fents, xav_amir_arg_masks_seed(fents, {}), None, {}, None, {})
    nf = xav_list_len(fents)
    return ((
        masks
        if (cfgs is None)
        else xav_amir_arg_masks_fix(cfgs, masks, al_wrap((2 + al_wrap((16 * nf)))))
    ), (
        mvmap
        if (edges is None)
        else xav_amir_mv_min_fix(edges, mvmap, al_wrap((2 + al_wrap((3 * nf)))))
    ), icache)

