# [Alien pure view (python) | 84 fns, 0 structs | 0 effectful]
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
# `(2 r clo 12) (10 r K) (5|6 "ne" ...)` whose fallthrough reaches the dispatch, proving `K` (0..6) arguments. The
# guard may also test a register copied to or from `clo` before it (xav-amir-clo-chk-scan), or a reload of the frame
# slot `clo` was reloaded from (xav-amir-clo-slot-scan).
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
            return xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), xav_i2(ins), -1, 0)
        else:
            return 966

# The exact arity guard `(2 r x 12) (10 r K) (5|6 "ne" ...)` ending at `i`: `(x . K)`, `x` the closure register whose
# arity field is tested and `K` its proven argument count (0..6), or nil. Callers check the loaded `r` themselves.
# local
def xav_amir_clo_guard_at(imap: XaiInstVec, i: int):
    ins = al_at(imap, i)
    if ((i >= 2) and
        (al_num_eq(head(ins), 5) or al_num_eq(head(ins), 6)) and
        al_equal(xav_i1(ins), "ne")):
        cmp = al_at(imap, al_wrap((i - 1)))
        ld = al_at(imap, al_wrap((i - 2)))
        if (al_num_eq(head(cmp), 10) and
            al_num_eq(head(ld), 2) and
            al_equal(xav_i1(cmp), xav_i1(ld)) and
            al_equal(xav_i3(ld), 12) and
            al_truthy(fixnump(xav_i2(ld))) and
            al_truthy(fixnump(xav_i2(cmp))) and
            (xav_i2(cmp) >= 0) and
            (xav_i2(cmp) <= 6)):
            return cons(xav_i2(ld), xav_i2(cmp))
        else:
            return None
    else:
        return None

# Look backward for the arity guard of closure register `clo`, following plain `mov clo, src` copies to `src`; any
# other write to `clo`, a call or a label fails closed (966). A guard on another register `x` stays pending (`px`
# with arity `pk`; `px` -1 when none) and proves `pk` when the nearest earlier write to `clo` or `x` is the copy
# `mov clo, x` or `mov x, clo`, so `x` held the closure at the guard (any other write to `x` drops it). A reload
# `(2 clo 5 off)` from a frame slot continues with that slot's guards (xav-amir-clo-slot-scan).
# local
def xav_amir_clo_chk_scan(imap: XaiInstVec, i: int, rem: int, clo: int, px: int, pk: int) -> int:
    if ((i < 2) or (rem < 0)):
        return 966
    else:
        ins = al_at(imap, i)
        op = head(ins)
        w = xav_gpr_write_superset(ins)
        g = xav_amir_clo_guard_at(imap, i)
        if (al_num_eq(op, 0) or al_num_eq(op, 9) or al_num_eq(op, 59)):
            return 966
        elif ((px >= 0) and
            al_num_eq(op, 1) and
            ((al_equal(xav_i1(ins), clo) and al_equal(xav_i2(ins), px)) or
                (al_equal(xav_i1(ins), px) and al_equal(xav_i2(ins), clo)))):
            return xav_amir_arity_mask(pk)
        elif (pairp(g) and
            al_equal(head(g), clo) and
            (not al_equal(xav_i1(al_at(imap, al_wrap((i - 2)))), clo))):
            return xav_amir_arity_mask(tail(g))
        elif (pairp(g) and
            (not al_equal(head(g), clo)) and
            (not al_equal(xav_i1(al_at(imap, al_wrap((i - 2)))), clo))):
            return xav_amir_clo_chk_scan(imap, al_wrap((i - 3)), al_wrap((rem - 3)), clo, head(g), tail(g))
        elif al_num_eq((w & xav_bitm(clo)), 0):
            return xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), clo, (-1 if ((px >= 0) and (not al_num_eq((w & xav_bitm(px)), 0))) else px), pk)
        elif (al_num_eq(op, 1) and al_equal(xav_i1(ins), clo) and al_truthy(fixnump(xav_i2(ins)))):
            return xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), xav_i2(ins), (-1 if al_equal(xav_i2(ins), px) else px), pk)
        elif (al_num_eq(op, 2) and
            al_equal(xav_i1(ins), clo) and
            al_equal(xav_i2(ins), 5) and
            al_truthy(fixnump(xav_i3(ins)))):
            return xav_amir_clo_slot_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), xav_i3(ins))
        else:
            return 966

# True when `ins` may write the 8-byte frame slot `[rbp + off]`: a store to an overlapping rbp offset, any store
# through another base or a SIB address (a frame address can escape into a register), a `push r` or `push imm`
# (xav-amir-mem-info classes neither as a store, and after a `pop` or an rsp adjustment `[rsp - 8]` may be the slot),
# a string move or syscall, or any write to rbp, which moves the slot (MIR rejects such writes on its own). A call
# writes its return address below rsp: it writes every GPR in xav-gpr-write-superset, rbp included.
# local
def xav_amir_may_write_slot_p(ins: list[Any], off: int) -> bool:
    op = head(ins)
    return (
        True
        if al_num_eq(op, 18)
        else (
            True
            if al_num_eq(op, 20)
            else (
                True
                if al_num_eq(op, 53)
                else (
                    True
                    if al_num_eq(op, 54)
                    else (
                        True
                        if al_num_eq(op, 55)
                        else (
                            True
                            if al_num_eq(op, 72)
                            else (
                                True
                                if al_num_eq(op, 73)
                                else (
                                    True
                                    if al_num_eq(op, 74)
                                    else (
                                        True
                                        if (not al_num_eq((xav_gpr_write_superset(ins) & 32), 0))
                                        else (
                                            lambda mk, b, d, w:
                                                (
                                                    al_bool(al_num_eq(mk, 7)) or
                                                    (
                                                        (al_bool(al_num_eq(mk, 3)) or (al_bool(al_num_eq(mk, 4)) or al_bool(al_num_eq(mk, 5)))) and
                                                        (
                                                            al_bool((not al_equal(b, 5))) or
                                                            (
                                                                al_bool((not al_truthy(fixnump(d)))) or
                                                                (
                                                                    al_bool((not al_truthy(fixnump(w)))) or
                                                                    (al_bool((d < al_wrap((off + 8)))) and al_bool((off < al_wrap((d + w)))))
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                        )(*(xav_amir_mem_info(ins)))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Look backward for the arity guard of the closure held in frame slot `[rbp + off]`: a guard whose arity load
# `(2 r y 12)` follows the reload `(2 y 5 off)` of the same slot proves `K` while nothing between it and the dispatch's
# own reload may write the slot (xav-amir-may-write-slot-p); a call or label fails closed (966).
# local
def xav_amir_clo_slot_scan(imap: XaiInstVec, i: int, rem: int, off: int) -> int:
    if ((i < 3) or (rem < 0)):
        return 966
    else:
        ins = al_at(imap, i)
        op = head(ins)
        g = xav_amir_clo_guard_at(imap, i)
        sl = al_at(imap, al_wrap((i - 3)))
        if (al_num_eq(op, 0) or al_num_eq(op, 9) or al_num_eq(op, 59)):
            return 966
        elif (pairp(g) and
            al_num_eq(head(sl), 2) and
            al_equal(xav_i1(sl), head(g)) and
            al_equal(xav_i2(sl), 5) and
            al_equal(xav_i3(sl), off)):
            return xav_amir_arity_mask(tail(g))
        elif al_truthy(xav_amir_may_write_slot_p(ins, off)):
            return 966
        else:
            return xav_amir_clo_slot_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), off)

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
# rejects its function anyway. Returns (values t acc acyclic cl), `acyclic` when every successor follows its block
# (one backward pass then reaches the liveness fixed point) and `cl` every user callee target, `fn-name` included,
# which also stands for a jump back to the function's own entry block 0 (re-entering its entry environment).
# local
def xav_amir_fn_arg_blks(b: int, nb: int, bmap: XaiBlkVec, imap: XaiInstVec, llist: list[Any], l2b: XaiStrIntMap, fn_name: str, has_jtbl: bool, jtbl_map: XaiJtblMap, acc: dict[int, Any], acyc: bool, cl: list[Any]):
    if (b >= nb):
        return (True, acc, acyc, cl)
    else:
        succs, is_jtbl, err, _dt = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map)
        if (not (err is None)):
            return xav_amir_fn_arg_blks(al_wrap((b + 1)), nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map, map_put(acc, b, [53199, 0, None, None]), acyc, cl)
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
            return xav_amir_fn_arg_blks(al_wrap((b + 1)), nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map, map_put(acc, b, [u, d, succs, cs]), (xav_amir_succs_after_p(succs, b) if al_truthy(acyc) else None), (
                lambda cl1:
                    (cons(fn_name, cl1) if al_truthy(xav_amir_has_blk_p(succs, 0)) else cl1)
            )((cl if (cs is None) else xav_amir_cs_tgts(cs, cl))))

# True when block id `k` is in `succs`.
# local
def xav_amir_has_blk_p(succs: XaiIntList, k: int) -> bool:
    if (succs is None):
        return None
    elif al_num_eq(head(succs), k):
        return True
    else:
        return xav_amir_has_blk_p(tail(succs), k)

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

# Targets of one block's `(tgt . avail)` callee list consed onto `acc`, a self transfer included (a function that
# reads r10 and calls or jumps to itself is a closure-environment sink, xav-amir-env-callers).
# local
def xav_amir_cs_tgts(cs: list[Any], acc) -> list[Any]:
    if (cs is None):
        return acc
    else:
        return xav_amir_cs_tgts(tail(cs), cons(head(head(cs)), acc))

# Per-function pre-pass: index one well-formed MIR function entry (kept in `icache` for xav-amir-verify-fn) and fold
# its argument-liveness block summaries, local live-in mask and MV-count scan into `(masks cfgs mvmap edges)`, and
# its references to other user functions (direct transfers, lea-rip entry addresses) and static closure records into
# `xrefs` as `(fn callees erefs crefs)` (xav-amir-env-callers, xav-env-ungrounded, xav-sclo-roots).
# local
def xav_amir_interproc_fn(fe, masks: XaiStrIntMap, cfgs: list[Any], mvmap: XaiStrIntMap, edges: list[Any], icache: dict[Any, Any], xrefs: list[Any]):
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
    ok_s, bsum, acyc, cl = xav_amir_fn_arg_blks(0, nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jmap, {}, True, None)
    mk, tcs = xav_amir_fn_mv_scan(imap, 0, n, l2b, 5, None)
    m0 = (xav_amir_fn_live_in(nb, bsum, masks, acyc) if al_truthy(ok_s) else 53199)
    init_k = (1 if (mk <= 1) else ((1 if (tcs is None) else 4) if (mk > 4) else mk))
    er = nth(9, idx_res)
    cr = nth(10, idx_res)
    return (map_put(masks, fn_name, m0), (
        cons([fn_name, nb, bsum, acyc], cfgs)
        if (al_truthy(ok_s) and al_truthy(xav_amir_fn_has_callees_p(0, nb, bsum)))
        else cfgs
    ), (map_put(mvmap, fn_name, init_k) if (init_k > 1) else mvmap), (cons(cons(fn_name, tcs), edges) if ((init_k > 1) and (not (tcs is None))) else edges), map_put(icache, fn_name, idx_res), (
        xrefs
        if ((cl is None) and (er is None) and (cr is None))
        else cons([fn_name, cl, er, cr], xrefs)
    ))

# Run the Analysis 1 bounds check (xav-amir-fn-bounds-err with the local labels of `llmaps`, rt context `bx` =
# `(fn-entries code-lbls strict-p)`) and then xav-amir-interproc-fn over every function entry in order, so each
# function's code is walked while it is cache-hot and the summaries only ever read operands that passed the check:
# (values berr masks cfgs mvmap edges icache xrefs), berr the first bounds error (the walk stops there).
# local
def xav_amir_interproc_init(fents: list[Any], llmaps: list[Any], bx: list[Any], masks: XaiStrIntMap, cfgs: list[Any], mvmap: XaiStrIntMap, edges: list[Any], icache: dict[Any, Any], xrefs: list[Any]):
    if (fents is None):
        return (None, masks, cfgs, mvmap, edges, icache, xrefs)
    else:
        berr = xav_amir_fn_bounds_err(
            head(fents),
            (head(llmaps) if pairp(llmaps) else None),
            nth(0, bx),
            nth(1, bx),
            nth(2, bx)
        )
        if (not (berr is None)):
            return (berr, masks, cfgs, mvmap, edges, icache, xrefs)
        else:
            m1, c1, v1, e1, i1, x1 = xav_amir_interproc_fn(head(fents), masks, cfgs, mvmap, edges, icache, xrefs)
            return xav_amir_interproc_init(tail(fents), (tail(llmaps) if pairp(llmaps) else None), bx, m1, c1, v1, e1, i1, x1)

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
# It runs before the bounds check of xav-amir-interproc-init, so a malformed (non-list) entry is skipped here.
# local
def xav_amir_arg_masks_seed(fents: list[Any], masks: XaiStrIntMap) -> XaiStrIntMap:
    if (not pairp(fents)):
        return masks
    elif (not pairp(head(fents))):
        return xav_amir_arg_masks_seed(tail(fents), masks)
    else:
        return xav_amir_arg_masks_seed(tail(fents), map_put(masks, str(nth(0, head(fents))), 0))

# True when `masks` marks user function `lbl` of this dump as reading r10 on entry (live-on-entry bit 1024).
# local
def xav_amir_reads_r10_p(lbl, masks: XaiStrIntMap) -> bool:
    return (
        stringp(lbl) and
        (al_bool((lbl in masks)) and al_bool((not al_num_eq((masks.get(lbl) & 1024), 0))))
    )

# True when some target in `ts` reads r10 on entry (xav-amir-reads-r10-p).
# local
def xav_amir_any_r10_reader_p(ts: list[Any], masks: XaiStrIntMap) -> bool:
    if (ts is None):
        return None
    elif al_truthy(xav_amir_reads_r10_p(head(ts), masks)):
        return True
    else:
        return xav_amir_any_r10_reader_p(tail(ts), masks)

# Functions of the `(fn callees erefs)` references `xrefs` with a direct transfer (a self transfer included) into
# an r10-reading closure body under the final masks: CFI sinks, so their CFI words are tracked (xav-amir-verify-fn).
# local
def xav_amir_env_callers(xrefs: list[Any], masks: XaiStrIntMap, callers: XaiStrSet) -> XaiStrSet:
    if (xrefs is None):
        return callers
    else:
        x = head(xrefs)
        return xav_amir_env_callers(tail(xrefs), masks, (
            map_put(callers, nth(0, x), True)
            if al_truthy(xav_amir_any_r10_reader_p(nth(1, x), masks))
            else callers
        ))

# Reference graph `(fn . targets)` of every function entry of `fents`, the targets its direct transfers name and the
# entries whose exact address it takes (the `xrefs` of xav-amir-interproc-fn), for xav-env-ungrounded.
# local
def xav_amir_env_adjl(fents: list[Any], xm: dict[Any, Any], acc: list[Any]) -> list[Any]:
    if (not pairp(fents)):
        return acc
    else:
        fn = (str(nth(0, head(fents))) if pairp(head(fents)) else "")
        return xav_amir_env_adjl(tail(fents), xm, cons(cons(fn, al_map_get_or(xm, fn, None)), acc))

# Map from each function of `xrefs` to its callee and entry-address targets.
# local
def xav_amir_xrefs_map(xrefs: list[Any], m: dict[Any, Any]) -> dict[Any, Any]:
    if (xrefs is None):
        return m
    else:
        x = head(xrefs)
        return xav_amir_xrefs_map(tail(xrefs), map_put(m, nth(0, x), xav_append_fast(nth(1, x), nth(2, x))))

# Functions of `fents` that read r10 on entry (xav-amir-reads-r10-p), as a set.
# local
def xav_amir_r10_readers(fents: list[Any], masks: XaiStrIntMap, acc: XaiStrSet) -> XaiStrSet:
    if (not pairp(fents)):
        return acc
    else:
        fn = (str(nth(0, head(fents))) if pairp(head(fents)) else "")
        return xav_amir_r10_readers(tail(fents), masks, (map_put(acc, fn, True) if al_truthy(xav_amir_reads_r10_p(fn, masks)) else acc))

# True when `lbl` names the program's synthetic top-level entry, which the runtime start code calls by name
# (`xfn___air_top_init*`, or the XAO `xa_top_*` / `xfn_xa_top_*` init of an object module).
def xav_amir_top_entry_lbl_p(lbl) -> bool:
    return (
        (
            True
            if (string_find(lbl, "__air_top_init", 0) >= 0)
            else al_or(string_eq_at(lbl, 0, "xa_top_"), lambda: string_eq_at(lbl, 0, "xfn_xa_top_"))
        )
        if stringp(lbl)
        else None
    )

# True when `lbl` names an externally callable entry (`xfn:*` bare or object-prefixed, non-lambda `<objpfx>xfn_*`,
# or C-ABI `alien_*`) whose entry or 0-capture static closure record another unit or C caller may invoke without a
# verified closure environment (matching the cross-unit complement of xav-sclo-same-unit-p).
def xav_env_ext_entry_p(lbl) -> bool:
    return (
        al_or(
            xav_amir_user_ns_p(lbl, "xfn:"),
            lambda: al_or(
                xav_str_starts_with_p(lbl, "alien_"),
                lambda: (
                    (
                        al_bool((not al_truthy(xav_amir_user_ns_p(lbl, "xfn_lam_"))))
                        if al_truthy(xav_amir_user_ns_p(lbl, "xfn_"))
                        else None
                    )
                    if (xav_amir_objpfx_len(lbl) > 0)
                    else None
                )
            )
        )
        if stringp(lbl)
        else None
    )

# True when another Tier A unit may branch to, call, or take the entry address of undefined code label `lbl`:
# an externally callable Alien entry (xav-env-ext-entry-p), never a C-ABI `alien_*` wrapper, `rt_*`, or a
# runtime-reserved namespace. Exact caller-side dual of xav-env-ext-entry-p.
def xav_env_ext_call_p(lbl) -> bool:
    return (
        (
            (
                (xav_env_ext_entry_p(lbl) if (not al_truthy(xav_amir_rt_reserved_lbl_p(lbl))) else None)
                if (not al_truthy(xav_str_starts_with_p(lbl, "alien_")))
                else None
            )
            if (not al_truthy(xav_str_starts_with_p(lbl, "rt_")))
            else None
        )
        if stringp(lbl)
        else None
    )

# True when `lbl` may be defined as a function entry in an AArch64 MIR dump: user code namespaces (`xfn_*` / `xfn:*`,
# bare or behind an XAO object prefix), or (only for Tier B `a64-alien-s` Layer-0 leaf modules, `s-mode-p`) non-data,
# non-local identifiers; never `rt_*`, runtime-reserved namespaces, or C/M4b trampolines (`main`, `alien_*`).
def xav_a64_fn_lbl_ok_p(lbl, s_mode_p: bool) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xav_a64_data_lbl_p(lbl)))) and
                                al_bool((not al_truthy(xav_a64_local_lbl_p(lbl))))
                            )
                            if al_truthy(s_mode_p)
                            else al_or(xav_amir_user_ns_p(lbl, "xfn_"), lambda: xav_amir_user_ns_p(lbl, "xfn:"))
                        )
                        if (not al_truthy(xav_amir_rt_tramp_code_lbl_p(lbl)))
                        else None
                    )
                    if (not al_truthy(xav_amir_rt_reserved_lbl_p(lbl)))
                    else None
                )
                if (not al_truthy(xav_str_starts_with_p(lbl, "rt_")))
                else None
            )
            if (al_len(lbl) > 0)
            else None
        )
        if stringp(lbl)
        else None
    )

# Reverse edges of the reference graph `adjl` (`(fn . targets)` pairs) restricted to the functions of `nset`: a map
# from each such target to its referrers other than itself.
# local
def xav_env_rev(adjl: list[Any], nset: XaiStrSet, rev: dict[Any, Any]) -> dict[Any, Any]:
    if (adjl is None):
        return rev
    else:
        return xav_env_rev(tail(adjl), nset, xav_env_rev_tgts(tail(head(adjl)), head(head(adjl)), nset, rev))

# xav-env-rev over the targets `ts` of function `fn`.
# local
def xav_env_rev_tgts(ts: list[Any], fn, nset: XaiStrSet, rev: dict[Any, Any]) -> dict[Any, Any]:
    if (not pairp(ts)):
        return rev
    elif (al_equal(head(ts), fn) or (not (head(ts) in nset))):
        return xav_env_rev_tgts(tail(ts), fn, nset, rev)
    else:
        return xav_env_rev_tgts(tail(ts), fn, nset, map_put(rev, head(ts), cons(fn, al_map_get_or(rev, head(ts), None))))

# True when every label of `ls` is in `m`.
# local
def xav_env_all_in_p(ls: list[Any], m) -> bool:
    if (ls is None):
        return True
    elif (not (head(ls) in m)):
        return None
    else:
        return xav_env_all_in_p(tail(ls), m)

# One pass of the dead-lambda greatest fixed point over the lambda names `ls`: drop from `dead` every lambda with a
# referrer outside `dead`; (values dead changed).
# local
def xav_env_dead_pass(ls: list[Any], rev: dict[Any, Any], dead: XaiStrSet, chg: bool) -> tuple[XaiStrSet, bool]:
    if (ls is None):
        return (dead, chg)
    elif ((head(ls) in dead) and
        (not al_truthy(xav_env_all_in_p(al_map_get_or(rev, head(ls), None), dead)))):
        return xav_env_dead_pass(tail(ls), rev, map_del(dead, head(ls)), True)
    else:
        return xav_env_dead_pass(tail(ls), rev, dead, chg)

# Iterate xav-env-dead-pass until no lambda leaves `dead` (at most one pass per lambda plus one).
# local
def xav_env_dead_fix(ls: list[Any], rev: dict[Any, Any], dead: XaiStrSet, k: int) -> XaiStrSet:
    d2, chg = xav_env_dead_pass(ls, rev, dead, None)
    if (al_truthy(chg) and (k > 0)):
        return xav_env_dead_fix(ls, rev, d2, al_wrap((k - 1)))
    else:
        return d2

# Forward closure of the grounded set `g` from the worklist `wl` over the reference map `adj`.
# local
def xav_env_ground(wl: list[Any], adj: dict[Any, Any], g: XaiStrSet) -> XaiStrSet:
    if (wl is None):
        return g
    else:
        g2, wl2 = xav_env_ground_tgts(al_map_get_or(adj, head(wl), None), g, tail(wl))
        return xav_env_ground(wl2, adj, g2)

# Add the targets `ts` not yet in `g` to `g` and to the worklist `wl`: (values g wl).
# local
def xav_env_ground_tgts(ts: list[Any], g: XaiStrSet, wl: list[Any]) -> tuple[XaiStrSet, list[Any]]:
    if (not pairp(ts)):
        return (g, wl)
    elif (head(ts) in g):
        return xav_env_ground_tgts(tail(ts), g, wl)
    else:
        return xav_env_ground_tgts(tail(ts), map_put(g, head(ts), True), cons(head(ts), wl))

# Environment readers of the reference graph `adjl` (`(fn . targets)` for every function of the dump) with no verified
# producer: maps each refused reader name (`readers`) to `t` when it is the named program entry
# (xav-amir-top-entry-lbl-p), an externally callable entry (xav-env-ext-entry-p), or ungrounded (no non-reader outside
# the dead lambdas reaches it, unless dead itself), and to `'wp-top` when it is a locally grounded bare whole-program
# top-level function (`xfn_*` outside `xfn_lam_*`, which the host can enter via its static closure record or C/lib
# trampoline). O(V + E) apart from the dead-lambda fixpoint.
def xav_env_ungrounded(adjl: list[Any], readers: XaiStrSet) -> dict[Any, Any]:
    nset = xav_list_fold((lambda acc, c: map_put(acc, head(c), True)), {}, adjl)
    adj = xav_list_fold((lambda acc, c: map_put(acc, head(c), tail(c))), {}, adjl)
    rev = xav_env_rev(adjl, nset, {})
    lams = xav_list_fold(
        (lambda acc, c: (cons(head(c), acc) if al_truthy(xav_amir_user_ns_p(head(c), "xfn_lam_")) else acc)),
        None,
        adjl
    )
    dead = xav_env_dead_fix(lams, rev, xav_list_fold((lambda acc, l: map_put(acc, l, True)), {}, lams), al_wrap((xav_list_len(lams) + 1)))
    seeds = xav_list_fold(
        (lambda acc, c: (acc if ((head(c) in readers) or (head(c) in dead)) else cons(head(c), acc))),
        None,
        adjl
    )
    g = xav_env_ground(seeds, adj, xav_list_fold((lambda acc, l: map_put(acc, l, True)), {}, seeds))
    return xav_list_fold(
        (lambda acc, c: (
            lambda fn:
                (acc if (not (fn in readers)) else (map_put(acc, fn, True) if (al_truthy(xav_amir_top_entry_lbl_p(fn)) or
                    al_truthy(xav_env_ext_entry_p(fn)) or
                    ((not (fn in g)) and (not (fn in dead)))) else (map_put(acc, fn, sym("wp-top")) if (al_truthy(xav_amir_user_ns_p(fn, "xfn_")) and
                    (not al_truthy(xav_amir_user_ns_p(fn, "xfn_lam_")))) else acc)))
        )(head(c))),
        {},
        adjl
    )

# True when `lbl` names a static closure record of the user namespace (`xclo_*` / `xclo:*`, bare or behind an object
# prefix, xav-amir-user-ns-p).
def xav_sclo_lbl_p(lbl) -> bool:
    return (
        al_or(xav_amir_user_ns_p(lbl, "xclo_"), lambda: xav_amir_user_ns_p(lbl, "xclo:"))
        if stringp(lbl)
        else None
    )

# Index `k` of the `<digits>` that end `lbl` at `n` when its rest from `i` is `lam_t_<digits>` or
# `lam_f<digits>_<digits>` (a lifted-lambda record), else -1.
# local
def xav_sclo_lam_idx(lbl: str, i: int, n: int) -> int:
    if (not ((al_wrap((i + 5)) < n) and al_truthy(string_eq_at(lbl, i, "lam_")))):
        return -1
    elif al_truthy(string_eq_at(lbl, al_wrap((i + 4)), "t_")):
        k = al_wrap((i + 6))
        if ((k < n) and al_num_eq(xav_amir_digit_end(lbl, k, n), n)):
            return k
        else:
            return -1
    elif al_truthy(string_eq_at(lbl, al_wrap((i + 4)), "f")):
        e = xav_amir_digit_end(lbl, al_wrap((i + 5)), n)
        if ((e > al_wrap((i + 5))) and
            (al_wrap((e + 1)) < n) and
            al_num_eq(al_at(lbl, e), 95) and
            al_num_eq(xav_amir_digit_end(lbl, al_wrap((e + 1)), n), n)):
            return al_wrap((e + 1))
        else:
            return -1
    else:
        return -1

# Function labels static closure record `lbl` may hold under the compiler's naming (the lambda body and, for an
# `xclo_lam_*` record, also the plain `xfn_lam_*` reading, so either spelling is checked), or nil when `lbl` is no
# static closure record (xav-sclo-lbl-p).
def xav_sclo_code_lbls(lbl) -> list[Any]:
    if (not al_truthy(xav_sclo_lbl_p(lbl))):
        return None
    else:
        p = xav_amir_objpfx_len(lbl)
        n = al_len(lbl)
        pf = al_sub(lbl, 0, p)
        rest = al_sub(lbl, al_wrap((p + 5)), n)
        if al_truthy(string_eq_at(lbl, p, "xclo:")):
            return [(pf + "xfn:" + rest)]
        else:
            k = xav_sclo_lam_idx(lbl, al_wrap((p + 5)), n)
            direct = (pf + "xfn_" + rest)
            if (k < 0):
                return [direct]
            else:
                return [(pf + "xfn_lam_" + al_sub(lbl, k, n)), direct]

# First label of `ls` in `m`, or nil.
# local
def xav_sclo_first_in(ls, m):
    if (ls is None):
        return None
    elif (head(ls) in m):
        return head(ls)
    else:
        return xav_sclo_first_in(tail(ls), m)

# True when static closure record `lbl` must hold a function of the dump itself: any lambda record (`<pfx>xclo_lam_*`,
# since the entire lambda namespace is private to its unit and never externally callable) or an unprefixed `xclo_*`
# record. Exact complement of xav-env-ext-entry-p on user static closure records: only non-lambda `<pfx>xclo_*` or
# exported `xclo:` records may name code outside the dump in Tier A.
# local
def xav_sclo_same_unit_p(lbl: str) -> bool:
    p = xav_amir_objpfx_len(lbl)
    return (
        (True if al_num_eq(p, 0) else string_eq_at(lbl, p, "xclo_lam_"))
        if al_truthy(string_eq_at(lbl, p, "xclo_"))
        else None
    )

# Why the dump may not materialize static closure record `lbl`, or nil: its function (xav-sclo-code-lbls) reads the
# closure environment register `env` on entry (`readers`), or it is none of the dump's functions `fns` while the record
# is a same-unit one (xav-sclo-same-unit-p) or Tier B (`strict-p`) is on. In Tier A a top-level record of another unit
# names an externally callable entry (xav-env-ext-entry-p), which that unit forbids from reading the environment.
def xav_sclo_err(lbl, fns, readers: XaiStrSet, env: str, strict_p: bool) -> str | None:
    cs = xav_sclo_code_lbls(lbl)
    rd = xav_sclo_first_in(cs, readers)
    if (cs is None):
        return None
    elif (not (rd is None)):
        return ("static closure record " + lbl + " materialized for " + rd + ", which reads " + env + " as its closure environment (its captured slots lie past the 0-capture static record)")
    elif ((xav_sclo_first_in(cs, fns) is None) and
        (al_truthy(strict_p) or al_truthy(xav_sclo_same_unit_p(lbl)))):
        return ("static closure record " + lbl + " of a function this dump does not define")
    else:
        return None

# First refusal (xav-sclo-err) among the static closure labels `ls` (a function's lea-rip `(idx . lbl)` records when
# `pairs`, else its AArch64 transfer and `adr-lbl` targets, of which only static closure records count), or nil.
# local
def xav_sclo_first_err(ls: list[Any], pairs: bool, fns, readers: XaiStrSet, env: str, strict_p: bool) -> str | None:
    if (ls is None):
        return None
    else:
        l = (tail(head(ls)) if al_truthy(pairs) else head(ls))
        e = (
            xav_sclo_err(l, fns, readers, env, strict_p)
            if (stringp(l) and (string_find(l, "xclo", 0) >= 0))
            else None
        )
        if (e is None):
            return xav_sclo_first_err(tail(ls), pairs, fns, readers, env, strict_p)
        elif al_truthy(pairs):
            return ("@" + str(head(head(ls))) + ": " + e)
        else:
            return (": " + e)

# Environment roots `roots` (xav-env-ungrounded) plus every function of `refs` (`(fn . labels)` pairs, see
# xav-sclo-first-err) that materializes a refused static closure record, mapped to its diagnostic suffix; a function
# already rejected as a root keeps that diagnostic (xav-amir-verify-fn, xav-a64-verify-fns-loop report both after
# the function's own body verifies).
def xav_sclo_roots(refs: list[Any], pairs: bool, fns, readers: XaiStrSet, env: str, strict_p: bool, roots) -> dict[Any, Any]:
    if (refs is None):
        return roots
    else:
        fn = head(head(refs))
        e = (
            None
            if (fn in roots)
            else xav_sclo_first_err(tail(head(refs)), pairs, fns, readers, env, strict_p)
        )
        return xav_sclo_roots(tail(refs), pairs, fns, readers, env, strict_p, (roots if (e is None) else map_put(roots, fn, e)))

# Module-wide Analysis 1 bounds check fused with the inter-procedural summaries of a dump whose shape and labels
# passed (xav-amir-dump-pre; `llmaps` its local label maps, `bx` = `(fn-entries code-lbls strict-p)`): (values berr
# fn-amasks fn-mv-min icache env-callers env-roots), berr nil or the first bounds error (then no summary is used),
# `icache` each function's xav-index-fn result, reused by xav-amir-verify-fn instead of indexing the function twice,
# `env-callers` (xav-amir-env-callers) and `env-roots` the r10 readers with no verified producer (xav-env-ungrounded,
# value t) plus the functions materializing a refused static closure record (xav-sclo-roots, value its diagnostic).
def xav_amir_compute_interproc(fents: list[Any], llmaps: list[Any], bx: list[Any]) -> tuple[str | None, XaiStrIntMap, XaiStrIntMap, dict[Any, Any], XaiStrSet, dict[Any, Any]]:
    berr, masks0, cfgs, mvmap, edges, icache, xrefs = xav_amir_interproc_init(fents, llmaps, bx, xav_amir_arg_masks_seed(fents, {}), None, {}, None, {}, None)
    if (not (berr is None)):
        return (berr, {}, {}, {}, {}, {})
    else:
        nf = xav_list_len(fents)
        masks = (
            masks0
            if (cfgs is None)
            else xav_amir_arg_masks_fix(cfgs, masks0, al_wrap((2 + al_wrap((16 * nf)))))
        )
        readers = xav_amir_r10_readers(fents, masks, {})
        return (None, masks, (
            mvmap
            if (edges is None)
            else xav_amir_mv_min_fix(edges, mvmap, al_wrap((2 + al_wrap((3 * nf)))))
        ), icache, xav_amir_env_callers(xrefs, masks, {}), xav_sclo_roots(xav_amir_sclo_refs(xrefs, None), True, masks, readers, "r10", nth(2, bx), xav_env_ungrounded(xav_amir_env_adjl(fents, xav_amir_xrefs_map(xrefs, {}), None), readers)))

# `(fn . crefs)` pairs of the functions of `xrefs` (`(fn callees erefs crefs)`) that materialize static closure records.
# local
def xav_amir_sclo_refs(xrefs: list[Any], acc: list[Any]) -> list[Any]:
    if (xrefs is None):
        return acc
    else:
        x = head(xrefs)
        return xav_amir_sclo_refs(tail(xrefs), (acc if (nth(3, x) is None) else cons(cons(nth(0, x), reverse(nth(3, x))), acc)))

# True when transfer target `lbl` is a function of the dump that reads x9 on entry: fn-entries holds the key
# newline + `lbl` (xav-a64-env-cfgs; no function label starts with a newline, and a stray key could only add checks).
# Only a function entry of the dump can carry the mark, so other labels skip building the key.
# local
def xav_a64_env_fn_p(lbl, env: XaiStrSet) -> bool:
    return (stringp(lbl) and (al_bool((lbl in env)) and al_bool((("\n" + lbl) in env))))

# True when `ins` may read GPR x9: as a value operand (xav-a64-gpr-val-read-mask), a memory base or index register, or
# by a direct transfer to a function of `env` that reads x9 on entry.
# local
def xav_a64_x9_read_p(ins: list[Any], env: XaiStrSet) -> bool:
    op = head(ins)
    return (
        True
        if (not al_num_eq((xav_a64_gpr_val_read_mask(ins) & 512), 0))
        else (lambda __xar_k: (al_equal(xav_i2(ins), 9) if al_equal(__xar_k, sym("ldr-x")) or al_equal(__xar_k, sym("ldr-w")) or al_equal(__xar_k, sym("ldrsw-x")) or al_equal(__xar_k, sym("ldr-h")) or al_equal(__xar_k, sym("ldrsh-x")) or al_equal(__xar_k, sym("ldr-b")) or al_equal(__xar_k, sym("ldrsb-x")) or al_equal(__xar_k, sym("ldr-d")) or al_equal(__xar_k, sym("ldr-s")) or al_equal(__xar_k, sym("ldr-q")) or al_equal(__xar_k, sym("ldur-x")) or al_equal(__xar_k, sym("ldur-w")) or al_equal(__xar_k, sym("ldursw-x")) or al_equal(__xar_k, sym("ldur-h")) or al_equal(__xar_k, sym("ldursh-x")) or al_equal(__xar_k, sym("ldur-b")) or al_equal(__xar_k, sym("ldursb-x")) or al_equal(__xar_k, sym("ldur-d")) or al_equal(__xar_k, sym("ldur-s")) or al_equal(__xar_k, sym("ldur-q")) or al_equal(__xar_k, sym("ldar-x")) or al_equal(__xar_k, sym("ldar-w")) or al_equal(__xar_k, sym("ldar-h")) or al_equal(__xar_k, sym("ldar-b")) or al_equal(__xar_k, sym("ldaxr-x")) or al_equal(__xar_k, sym("ldaxr-w")) or al_equal(__xar_k, sym("ldaxr-h")) or al_equal(__xar_k, sym("ldaxr-b")) or al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("str-w")) or al_equal(__xar_k, sym("str-h")) or al_equal(__xar_k, sym("str-b")) or al_equal(__xar_k, sym("str-d")) or al_equal(__xar_k, sym("str-s")) or al_equal(__xar_k, sym("str-q")) or al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("stur-w")) or al_equal(__xar_k, sym("stur-h")) or al_equal(__xar_k, sym("stur-b")) or al_equal(__xar_k, sym("stur-d")) or al_equal(__xar_k, sym("stur-s")) or al_equal(__xar_k, sym("stur-q")) or al_equal(__xar_k, sym("stlr-x")) or al_equal(__xar_k, sym("stlr-w")) or al_equal(__xar_k, sym("stlr-h")) or al_equal(__xar_k, sym("stlr-b")) else ((al_equal(xav_i2(ins), 9) or al_equal(xav_i3(ins), 9)) if al_equal(__xar_k, sym("ldr-rx")) or al_equal(__xar_k, sym("ldr-rw")) or al_equal(__xar_k, sym("ldrsw-rx")) or al_equal(__xar_k, sym("ldr-rh")) or al_equal(__xar_k, sym("ldrsh-rx")) or al_equal(__xar_k, sym("ldr-rb")) or al_equal(__xar_k, sym("ldrsb-rx")) or al_equal(__xar_k, sym("ldr-rd")) or al_equal(__xar_k, sym("ldr-rs")) or al_equal(__xar_k, sym("ldr-rq")) or al_equal(__xar_k, sym("str-rx")) or al_equal(__xar_k, sym("str-rw")) or al_equal(__xar_k, sym("str-rh")) or al_equal(__xar_k, sym("str-rb")) or al_equal(__xar_k, sym("str-rd")) or al_equal(__xar_k, sym("str-rs")) or al_equal(__xar_k, sym("str-rq")) else (al_equal(xav_i3(ins), 9) if al_equal(__xar_k, sym("stp-pre")) or al_equal(__xar_k, sym("stp-off")) or al_equal(__xar_k, sym("stp-d-off")) or al_equal(__xar_k, sym("stp-q-off")) or al_equal(__xar_k, sym("ldp-post")) or al_equal(__xar_k, sym("ldp-off")) or al_equal(__xar_k, sym("ldp-d-off")) or al_equal(__xar_k, sym("ldp-q-off")) or al_equal(__xar_k, sym("stlxr-x")) or al_equal(__xar_k, sym("stlxr-w")) or al_equal(__xar_k, sym("stlxr-h")) or al_equal(__xar_k, sym("stlxr-b")) or al_equal(__xar_k, sym("casal-x")) or al_equal(__xar_k, sym("casal-w")) or al_equal(__xar_k, sym("casal-h")) or al_equal(__xar_k, sym("casal-b")) or al_equal(__xar_k, sym("ldaddal-x")) or al_equal(__xar_k, sym("ldaddal-w")) or al_equal(__xar_k, sym("ldaddal-h")) or al_equal(__xar_k, sym("ldaddal-b")) or al_equal(__xar_k, sym("swpal-x")) or al_equal(__xar_k, sym("swpal-w")) or al_equal(__xar_k, sym("swpal-h")) or al_equal(__xar_k, sym("swpal-b")) or al_equal(__xar_k, sym("ldsetal-x")) or al_equal(__xar_k, sym("ldsetal-w")) or al_equal(__xar_k, sym("ldclral-x")) or al_equal(__xar_k, sym("ldclral-w")) else (xav_a64_env_fn_p(xav_i1(ins), env) if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("bl")) else (xav_a64_env_fn_p(xav_i2(ins), env) if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbnz")) else (xav_a64_env_fn_p(xav_i3(ins), env) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) else None)))))))(op)
    )

# Frame slot (x29-relative byte offset, at least -4096) a store `ins` spills x9 into (`stur-x 9 29 off`, or x9 in an
# `stp-off` pair through x29), else -1000000: a spill the same block restores untouched (xav-a64-x9-restored-p) only
# saves x9 around a call (the compiler's slow-path allocation spills) and reads no environment.
# local
def xav_a64_x9_spill_slot(ins: list[Any]) -> int:
    op = head(ins)
    if ((al_eq(op, sym("stur-x")) or al_eq(op, sym("str-x"))) and
        al_equal(xav_i1(ins), 9) and
        al_equal(xav_i2(ins), 29) and
        al_truthy(fixnump(xav_i3(ins)))):
        return xav_i3(ins)
    elif (al_eq(op, sym("stp-off")) and
        al_equal(xav_i3(ins), 29) and
        al_truthy(fixnump(xav_i4(ins))) and
        (not al_equal(xav_i1(ins), xav_i2(ins)))):
        if al_equal(xav_i1(ins), 9):
            return al_wrap((8 * xav_i4(ins)))
        elif al_equal(xav_i2(ins), 9):
            return al_wrap((al_wrap((8 * xav_i4(ins))) + 8))
        else:
            return -1000000
    else:
        return -1000000

# Frame byte range `(lo . hi)` accessed through x29 by a 64-bit or pair load/store `ins` (`nil` for any other op):
# used by xav-a64-x9-restore-idx to verify that nothing between an x9 save and its reload aliases or reads `slot`.
# local
def xav_a64_x29_slot_range(ins: list[Any]):
    op = head(ins)
    if ((al_eq(op, sym("ldur-x")) or
            al_eq(op, sym("ldr-x")) or
            al_eq(op, sym("ldur-d")) or
            al_eq(op, sym("ldr-d")) or
            al_eq(op, sym("stur-x")) or
            al_eq(op, sym("str-x")) or
            al_eq(op, sym("stur-d")) or
            al_eq(op, sym("str-d"))) and
        al_equal(xav_i2(ins), 29) and
        al_truthy(fixnump(xav_i3(ins)))):
        return cons(xav_i3(ins), al_wrap((xav_i3(ins) + 8)))
    elif ((al_eq(op, sym("ldp-off")) or
            al_eq(op, sym("ldp-d-off")) or
            al_eq(op, sym("stp-off")) or
            al_eq(op, sym("stp-d-off"))) and
        al_equal(xav_i3(ins), 29) and
        al_truthy(fixnump(xav_i4(ins)))):
        lo = al_wrap((8 * xav_i4(ins)))
        return cons(lo, al_wrap((lo + 16)))
    else:
        return None

# True when `ins` is any AArch64 memory load or store instruction (other than the safe x29 64-bit/pair forms checked
# separately): rejecting all other memory ops inside an x9 save/reload window blocks partial-width loads/stores and
# pre-aliased-base reads of `slot`.
# local
def xav_a64_any_mem_p(ins: list[Any]) -> bool:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("ldp-post")) or al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("ldp-q-off")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")) or al_equal(__xar_case_k, sym("stp-pre")) or al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("stp-q-off")) or al_equal(__xar_case_k, sym("ldar-x")) or al_equal(__xar_case_k, sym("ldar-w")) or al_equal(__xar_case_k, sym("ldar-h")) or al_equal(__xar_case_k, sym("ldar-b")) or al_equal(__xar_case_k, sym("ldaxr-x")) or al_equal(__xar_case_k, sym("ldaxr-w")) or al_equal(__xar_case_k, sym("ldaxr-h")) or al_equal(__xar_case_k, sym("ldaxr-b")) or al_equal(__xar_case_k, sym("stlr-x")) or al_equal(__xar_case_k, sym("stlr-w")) or al_equal(__xar_case_k, sym("stlr-h")) or al_equal(__xar_case_k, sym("stlr-b")) or al_equal(__xar_case_k, sym("stlxr-x")) or al_equal(__xar_case_k, sym("stlxr-w")) or al_equal(__xar_case_k, sym("stlxr-h")) or al_equal(__xar_case_k, sym("stlxr-b")) or al_equal(__xar_case_k, sym("casal-x")) or al_equal(__xar_case_k, sym("casal-w")) or al_equal(__xar_case_k, sym("casal-h")) or al_equal(__xar_case_k, sym("casal-b")) or al_equal(__xar_case_k, sym("ldaddal-x")) or al_equal(__xar_case_k, sym("ldaddal-w")) or al_equal(__xar_case_k, sym("ldaddal-h")) or al_equal(__xar_case_k, sym("ldaddal-b")) or al_equal(__xar_case_k, sym("swpal-x")) or al_equal(__xar_case_k, sym("swpal-w")) or al_equal(__xar_case_k, sym("swpal-h")) or al_equal(__xar_case_k, sym("swpal-b")) or al_equal(__xar_case_k, sym("ldsetal-x")) or al_equal(__xar_case_k, sym("ldsetal-w")) or al_equal(__xar_case_k, sym("ldclral-x")) or al_equal(__xar_case_k, sym("ldclral-w")):
        return True
    else:
        return None

# Instruction index in `imap[i..e)` of the matching reload of x9 from frame slot `slot` (x29-relative), or -1 when
# not cleanly restored: rejects any overlapping x29 load/store, any other memory op (blocking partial-width and
# aliased-x29 accesses to `slot`), any x9 read, any x29 write/alias, rt_tail_guard, or control-flow op in between.
# local
def xav_a64_x9_restore_idx(imap: list[Any], i: int, e: int, slot: int, env: XaiStrSet) -> int:
    if (i >= e):
        return -1
    else:
        ins = al_at(imap, i)
        op = head(ins)
        rng = xav_a64_x29_slot_range(ins)
        lo = (head(rng) if pairp(rng) else -1000000)
        hi = (tail(rng) if pairp(rng) else -1000000)
        if ((al_eq(op, sym("ldur-x")) or al_eq(op, sym("ldr-x"))) and
            al_equal(xav_i1(ins), 9) and
            al_num_eq(lo, slot)):
            return i
        elif (al_eq(op, sym("ldp-off")) and
            al_equal(xav_i1(ins), 9) and
            (not al_equal(xav_i2(ins), 9)) and
            al_num_eq(lo, slot)):
            return i
        elif (al_eq(op, sym("ldp-off")) and
            al_equal(xav_i2(ins), 9) and
            (not al_equal(xav_i1(ins), 9)) and
            al_num_eq(al_wrap((lo + 8)), slot)):
            return i
        elif (pairp(rng) and (lo < al_wrap((slot + 8))) and (hi > slot)):
            return -1
        elif ((not pairp(rng)) and al_truthy(xav_a64_any_mem_p(ins))):
            return -1
        elif ((not pairp(rng)) and (not al_num_eq((xav_a64_gpr_val_read_mask(ins) & xav_bit(29)), 0))):
            return -1
        elif al_truthy(xav_a64_x9_read_p(ins, env)):
            return -1
        elif (al_eq(op, sym("adr-lbl")) and al_equal(xav_i1(ins), 10)):
            return -1
        elif ((al_eq(op, sym("b")) or al_eq(op, sym("bl"))) and al_equal(xav_i1(ins), "rt_tail_guard")):
            return -1
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(29)), 0)):
            return -1
        elif (al_eq(op, sym("lbl")) or
            al_eq(op, sym("b")) or
            al_eq(op, sym("br")) or
            al_eq(op, sym("ret")) or
            al_eq(op, sym("bcond")) or
            al_eq(op, sym("cbz")) or
            al_eq(op, sym("cbnz")) or
            al_eq(op, sym("tbz")) or
            al_eq(op, sym("tbnz"))):
            return -1
        else:
            return xav_a64_x9_restore_idx(imap, al_wrap((i + 1)), e, slot, env)

# True when instruction `ins` may matter to the x9 liveness of xav-a64-x9-blk-eff: it names register 9 or 10 in some
# operand (every explicit GPR read, write, spill and `adr-lbl x10` does), or it is a call (bl / blr clobber x9 and
# x10 implicitly) or a branch whose target may read x9. Any other instruction neither reads nor writes x9 or x10.
# local
def xav_a64_x9_cand_p(ins: list[Any]) -> bool:
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
        return True
    else:
        return xav_a64_names_9_10_p(tail(ins))

# True when some element of operand list `xs` is the register number 9 or 10.
# local
def xav_a64_names_9_10_p(xs) -> bool:
    if (not pairp(xs)):
        return None
    elif (al_eq(head(xs), 9) or al_eq(head(xs), 10)):
        return True
    else:
        return xav_a64_names_9_10_p(tail(xs))

# x9 effect of the instructions `imap[i..e)` of a block: 1 when one may read the x9 the block was entered with
# (xav-a64-x9-read-p, or a rt_tail_guard transfer while x10 holds a same-block `adr-lbl` of an x9 reader, `x10e`),
# 2 when x9 is overwritten first, 0 when neither; a frame spill of x9 cleanly restored in the same block is treated
# as a pass-through (jumping past the matching reload so any subsequent read of x9 is still detected).
# local
def xav_a64_x9_blk_eff(imap: list[Any], i: int, e: int, env: XaiStrSet, x10e: bool) -> int:
    if (i >= e):
        return 0
    elif (not al_truthy(xav_a64_x9_cand_p(al_at(imap, i)))):
        return xav_a64_x9_blk_eff(imap, al_wrap((i + 1)), e, env, x10e)
    else:
        ins = al_at(imap, i)
        op = head(ins)
        wm = xav_a64_gpr_write_mask(ins)
        sl = xav_a64_x9_spill_slot(ins)
        ri = (xav_a64_x9_restore_idx(imap, al_wrap((i + 1)), e, sl, env) if (sl >= -4096) else -1)
        if (ri >= 0):
            return xav_a64_x9_blk_eff(imap, al_wrap((ri + 1)), e, env, x10e)
        elif (al_truthy(xav_a64_x9_read_p(ins, env)) or
            (al_truthy(x10e) and
                (al_eq(op, sym("b")) or al_eq(op, sym("bl"))) and
                al_equal(xav_i1(ins), "rt_tail_guard"))):
            return 1
        elif (not al_num_eq((wm & 512), 0)):
            return 2
        else:
            return xav_a64_x9_blk_eff(imap, al_wrap((i + 1)), e, env, (xav_a64_env_fn_p(xav_i2(ins), env) if (al_eq(op, sym("adr-lbl")) and al_equal(xav_i1(ins), 10)) else (None if (not al_num_eq((wm & 1024), 0)) else x10e)))

# CFG successors of block `b` (of `nb`, `bmap` holding `(s . e)` ranges) for the x9 liveness pre-pass: its local branch
# targets and fallthrough, the jump-table arms `jt` after a `br` (a `br` outside a verified dispatch leaves the
# function), and the address-taken blocks `addr` (catch handlers, entered by the unwinder from any throw point).
# local
def xav_a64_x9_succs(imap: list[Any], bmap: list[Any], b: int, nb: int, l2b: XaiStrIntMap, addr: list[Any], jt: list[Any]) -> list[Any]:
    ins = al_at(imap, al_wrap((tail(al_at(bmap, b)) - 1)))
    op = head(ins)
    tl = (lambda __xar_k: (xav_i1(ins) if al_equal(__xar_k, sym("b")) else (xav_i2(ins) if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbnz")) else (xav_i3(ins) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) else None))))(op)
    tb = ([l2b.get(xav_lbl_key(tl))] if ((not (tl is None)) and (xav_lbl_key(tl) in l2b)) else None)
    fall = ([al_wrap((b + 1))] if (al_wrap((b + 1)) < nb) else None)
    return append(
        addr,
        (lambda __xar_k: (tb if al_equal(__xar_k, sym("b")) else (append(tb, fall) if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) else (jt if al_equal(__xar_k, sym("br")) else (None if al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("brk")) else fall)))))(op)
    )

# Blocks of the jump-table arm labels of the function's table metadata `jtbls` (`(xjtbl_* lbl ...)` lists).
# local
def xav_a64_jt_blks(jtbls, l2b: XaiStrIntMap, acc: list[Any]) -> list[Any]:
    if (not pairp(jtbls)):
        return acc
    else:
        return xav_a64_jt_blks(tail(jtbls), l2b, (
            xav_list_fold(
                (lambda a, l: (cons(l2b.get(xav_lbl_key(l)), a) if (xav_lbl_key(l) in l2b) else a)),
                acc,
                tail(head(jtbls))
            )
            if pairp(head(jtbls))
            else acc
        ))

# One backward pass of the x9 liveness of a function: the blocks from `b` down to 0 joining `live` (a set), returning
# `(values live changed)`.
# local
def xav_a64_x9_pass(cfg: list[Any], b: int, env: XaiStrSet, live: XaiIntSet, changed: bool) -> tuple[XaiIntSet, bool]:
    if (b < 0):
        return (live, changed)
    else:
        imap = nth(0, cfg)
        bmap = nth(1, cfg)
        nb = nth(2, cfg)
        l2b = nth(3, cfg)
        addr = nth(4, cfg)
        jt = nth(5, cfg)
        eff = (
            3
            if (b in live)
            else xav_a64_x9_blk_eff(imap, head(al_at(bmap, b)), tail(al_at(bmap, b)), env, None)
        )
        on = (
            True
            if al_num_eq(eff, 1)
            else (
                xav_list_fold(
                    (lambda acc, sb: (acc if al_truthy(acc) else al_bool((sb in live)))),
                    None,
                    xav_a64_x9_succs(imap, bmap, b, nb, l2b, addr, jt)
                )
                if al_num_eq(eff, 0)
                else None
            )
        )
        if ((not al_num_eq(eff, 3)) and al_truthy(on)):
            return xav_a64_x9_pass(cfg, al_wrap((b - 1)), env, map_put(live, b, True), True)
        else:
            return xav_a64_x9_pass(cfg, al_wrap((b - 1)), env, live, changed)

# True when the function of `cfg` (xav-a64-x9-cfg) may read the x9 it was entered with on some path (backward passes
# until no block changes; a pass budget `k` that runs out answers t, fail closed).
# local
def xav_a64_x9_live_in_p(cfg: list[Any], env: XaiStrSet, live: XaiIntSet, k: int) -> bool:
    nlive, ch = xav_a64_x9_pass(cfg, al_wrap((nth(2, cfg) - 1)), env, live, None)
    if (0 in nlive):
        return True
    elif (not al_truthy(ch)):
        return None
    elif (k > 0):
        return xav_a64_x9_live_in_p(cfg, env, nlive, al_wrap((k - 1)))
    else:
        return True

# Liveness CFG `(imap bmap nb l2b addr jt tgts llbls scl)` of the function entry `fe`, or nil when it is malformed or
# fails the operand pre-check (xav-a64-verify-fn rejects it then); `tgts` the labels its transfers and `adr-lbl`s name
# and `scl` the static closure records its `adr-lbl`s name (xav-a64-addr-tgts), and the whole CFG is reused by
# xav-a64-verify-fn instead of indexing the function twice.
# local
def xav_a64_x9_cfg(fe) -> list[Any]:
    if (not (pairp(fe) and (xav_list_len(fe) >= 5) and stringp(nth(0, fe)) and pairp(nth(4, fe)))):
        return None
    else:
        insts = nth(4, fe)
        imap = vec(*insts)
        n = al_len(imap)
        if (not al_equal(xav_a64_precheck_loop(imap, 0, n, None, nth(0, fe)), "")):
            return None
        else:
            ix = xav_a64_index_loop(insts, 0, 0, 0, None, None, {}, {})
            bmap = vec(*(nth(0, ix)))
            l2b = nth(1, ix)
            addr, tgts, scl = xav_a64_addr_tgts(imap, 0, n, l2b, nth(0, fe), None, None, None)
            return [
                imap,
                bmap,
                al_len(bmap),
                l2b,
                addr,
                xav_a64_jt_blks((nth(5, fe) if (xav_list_len(fe) >= 6) else None), l2b, None),
                tgts,
                nth(2, ix),
                reverse(scl)
            ]

# One walk over `imap[i..n)` (function `fn`): (values addr tgts scl), `addr` the blocks of the local labels that
# `adr-lbl` / `adr-lbl-add` take the address of (catch handlers, xav-a64-x9-succs), `tgts` the labels other than `fn`
# that the transfers (b, bl, b.cond, cbz/cbnz, tbz/tbnz) and `adr-lbl`s name: the functions whose x9 summary can change
# this function's (its callees and rt_tail_guard targets), and the references that give a function a verified caller
# (xav-a64-env-roots), and `scl` the static closure records (`xclo_*` / `xclo:*`) the `adr-lbl`s name (xav-sclo-roots).
# local
def xav_a64_addr_tgts(imap: list[Any], i: int, n: int, l2b: XaiStrIntMap, fn: str, addr: list[Any], tgts: list[Any], scl: list[Any]):
    if (i >= n):
        return (addr, tgts, scl)
    else:
        ins = al_at(imap, i)
        op = head(ins)
        l = (lambda __xar_k: (xav_i1(ins) if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("bl")) else (xav_i2(ins) if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("adr-lbl")) or al_equal(__xar_k, sym("adr-lbl-add")) else (xav_i3(ins) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) else None))))(op)
        adr = (al_eq(op, sym("adr-lbl")) or al_eq(op, sym("adr-lbl-add")))
        return xav_a64_addr_tgts(imap, al_wrap((i + 1)), n, l2b, fn, (cons(l2b.get(xav_lbl_key(l)), addr) if (al_truthy(adr) and (xav_lbl_key(l) in l2b)) else addr), (cons(l, tgts) if (stringp(l) and (not al_equal(l, fn))) else tgts), (cons(l, scl) if (al_truthy(adr) and stringp(l) and (string_find(l, "xclo", 0) >= 0)) else scl))

# True when some label of `ts` is in `fresh` (the functions the previous round marked).
# local
def xav_a64_any_fresh_p(ts: list[Any], fresh: XaiStrSet) -> bool:
    if (ts is None):
        return None
    elif (head(ts) in fresh):
        return True
    else:
        return xav_a64_any_fresh_p(tail(ts), fresh)

# One round of the inter-procedural x9 summary: mark in `env` (xav-a64-env-fn-p) every function of `cfgs` (`(name . cfg)` pairs)
# that reads x9 on entry, transfers to such a function included; `(values env added)`. Only the first round (`fresh`
# nil) evaluates every function: a later one re-evaluates only a function naming one that the previous round added
# (`fresh`), since nothing else its liveness reads has changed.
# local
def xav_a64_env_round(cfgs: list[Any], env: XaiStrSet, fresh: Any, added: XaiStrSet) -> tuple[XaiStrSet, XaiStrSet]:
    if (cfgs is None):
        return (env, added)
    else:
        nm = head(head(cfgs))
        cfg = tail(head(cfgs))
        if ((cfg is None) or
            al_truthy(xav_a64_env_fn_p(nm, env)) or
            ((not (fresh is None)) and (not al_truthy(xav_a64_any_fresh_p(nth(6, cfg), fresh)))) or
            (not al_truthy(xav_a64_x9_live_in_p(cfg, env, {}, al_wrap((nth(2, cfg) + 2)))))):
            return xav_a64_env_round(tail(cfgs), env, fresh, added)
        else:
            return xav_a64_env_round(tail(cfgs), map_put(env, ("\n" + nm), True), fresh, map_put(added, nm, True))

# First round of the inter-procedural x9 summary fused with building the liveness CFGs, so each function's code is
# walked while it is still cache-hot: (values cfgs env added), `cfgs` the `(name . cfg)` pairs (xav-a64-x9-cfg) of the
# dump functions `fents`, `env` the function entries with every function found to read x9 on entry marked
# (xav-a64-env-fn-p, as in xav-a64-env-round), and `added` the functions this round marked.
def xav_a64_env_cfgs(fents, env: XaiStrSet) -> tuple[list[Any], XaiStrSet, XaiStrSet]:
    return xav_a64_env_cfgs_loop((fents if pairp(fents) else None), None, env, {})

# Loop of xav-a64-env-cfgs over the remaining entries `fents`.
# local
def xav_a64_env_cfgs_loop(fents: list[Any], cfgs: list[Any], env: XaiStrSet, added: XaiStrSet) -> tuple[list[Any], XaiStrSet, XaiStrSet]:
    if (not pairp(fents)):
        return (cfgs, env, added)
    else:
        fe = head(fents)
        nm = (head(fe) if pairp(fe) else None)
        cfg = xav_a64_x9_cfg(fe)
        if (pairp(cfg) and
            stringp(nm) and
            (not al_truthy(xav_a64_env_fn_p(nm, env))) and
            al_truthy(xav_a64_x9_live_in_p(cfg, env, {}, al_wrap((nth(2, cfg) + 2))))):
            return xav_a64_env_cfgs_loop(tail(fents), cons(cons(nm, cfg), cfgs), map_put(env, ("\n" + nm), True), map_put(added, nm, True))
        else:
            return xav_a64_env_cfgs_loop(tail(fents), cons(cons(nm, cfg), cfgs), env, added)

# Environment readers of an AArch64 dump with no verified producer (xav-env-ungrounded over the liveness CFGs `cfgs`,
# whose targets are the labels each function transfers to or takes the address of; `env` the x9 readers of
# xav-a64-env-fix-rounds), value t, plus the functions whose `adr-lbl` / `adr-lbl-add` name a refused static closure
# record (xav-sclo-roots over each CFG's `scl`, value its diagnostic), as on x86-64.
def xav_a64_env_roots(cfgs: list[Any], env: XaiStrSet, strict_p: bool) -> dict[Any, Any]:
    adjl = xav_list_fold(
        (lambda acc, c: cons(cons(head(c), (nth(6, tail(c)) if pairp(tail(c)) else None)), acc)),
        None,
        cfgs
    )
    refs = xav_list_fold(
        (lambda acc, c: (
            cons(cons(head(c), nth(8, tail(c))), acc)
            if (pairp(tail(c)) and pairp(nth(8, tail(c))))
            else acc
        )),
        None,
        cfgs
    )
    readers = xav_list_fold(
        (lambda acc, c: (map_put(acc, head(c), True) if al_truthy(xav_a64_env_fn_p(head(c), env)) else acc)),
        {},
        cfgs
    )
    return xav_sclo_roots(refs, None, env, readers, "x9", strict_p, xav_env_ungrounded(adjl, readers))

# Function entries `env` marked (xav-a64-env-fn-p) for each function of `cfgs` that reads x9 (its closure
# environment) on entry, a least fixed point over direct and tail transfers: after the first round (xav-a64-env-cfgs),
# iterate xav-a64-env-round from the functions `fresh` the previous round added until a round adds none or `k` rounds
# ran. A function that loads through or computes from its entry x9 is found in the first round; a summary that has not
# converged can only miss functions that merely forward x9 to a reader, whose own forwarding transfer then fails
# xav-a64-sink-err, so it never accepts more.
def xav_a64_env_fix_rounds(cfgs: list[Any], env: XaiStrSet, fresh, k: int) -> XaiStrSet:
    env2, added = xav_a64_env_round(cfgs, env, fresh, {})
    if ((al_len(added) > 0) and (k > 0)):
        return xav_a64_env_fix_rounds(cfgs, env2, added, al_wrap((k - 1)))
    else:
        return env2

