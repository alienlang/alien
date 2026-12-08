# [Alien pure view (python) | 17 fns, 0 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True when GPR `r` (0..30) holds a frame, TC or catch-record pointer of unknown offset (`unk-m`, `ctop-m`, `ccand-m`,
# `crec-m`).
# local
def xav_a64_unk_ptr_reg_p(r: int, st: list[Any]) -> bool:
    return (
        al_bool((r >= 0)) and
        (
            al_bool((r < 31)) and
            al_bool((not al_num_eq(((al_at(st, 16) | (al_at(st, 17) | (al_at(st, 18) | al_at(st, 19)))) & xav_bit(r)), 0)))
        )
    )

# True when GPR `r` is the TC register x28 or an exact TC pointer (`tc-ptrs`).
# local
def xav_a64_tc_reg_p(r: int, st: list[Any]) -> bool:
    return (al_bool(al_num_eq(r, 28)) or al_bool((r in al_at(st, 14))))

# True when register-offset address register `r` points into a frame (sp, x29 or an exact stack pointer) or the thread
# context (x28 or an exact TC pointer), or is an unknown-offset frame, TC or catch-record pointer: the word such a load
# reads is unknown, so it may hold a saved frame link or a private TC word.
# local
def xav_a64_frame_addr_reg_p(r: int, st: list[Any]) -> bool:
    return (
        True
        if al_num_eq(r, 31)
        else (
            True
            if al_num_eq(r, 29)
            else al_or(
                xav_a64_tc_reg_p(r, st),
                lambda: (True if (r in al_at(st, 15)) else xav_a64_unk_ptr_reg_p(r, st))
            )
        )
    )

# True when TC bytes `[lo, hi)` lie inside one plain-data range of the thread context, which never holds an address:
# the GC counters [144, 176), extra-argc [200, 208), mv-count [216, 224), mv-roots [232, 264), the sandbox mode, fuel
# and memory budget [320, 344), the capability mask [496, 504), extra-args [512, 8704) and the arena depth
# [65496, 65504). Every other byte may hold a pointer: the TC base 0, the catch top 208, the multi-value marker 224
# (the caller's frame pointer), the xa-try / sandbox unwind record [344, 400) (the host x29, sp and catch address),
# the stack limit 504, the catch-record and arena stacks.
# local
def xav_a64_tc_plain_span_p(lo: int, hi: int) -> bool:
    return (
        al_bool((lo < hi)) and
        (
            (al_bool((lo >= 144)) and al_bool((hi <= 176))) or
            (
                (al_bool((lo >= 200)) and al_bool((hi <= 208))) or
                (
                    (al_bool((lo >= 216)) and al_bool((hi <= 224))) or
                    (
                        (al_bool((lo >= 232)) and al_bool((hi <= 264))) or
                        (
                            (al_bool((lo >= 320)) and al_bool((hi <= 344))) or
                            (
                                (al_bool((lo >= 496)) and al_bool((hi <= 504))) or
                                (
                                    (al_bool((lo >= 512)) and al_bool((hi <= 8704))) or
                                    (al_bool((lo >= 65496)) and al_bool((hi <= 65504)))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when immediate-offset load `ins` (GPR or FP/SIMD, single, pair or acquire) through a TC base at exact offset
# `toff` reads only plain-data TC bytes over its whole width (xav-a64-tc-plain-span-p).
# local
def xav_a64_tc_plain_load_p(ins: list[Any], toff: int) -> bool:
    lo = al_wrap((toff + xav_a64_load_off(ins)))
    return xav_a64_tc_plain_span_p(lo, al_wrap((lo + xav_a64_load_width(head(ins)))))

# Return incoming Tier-2 stack-argument byte count `8 * M-IN` for MIR entry `fent` when `lmod` is present (so
# `xav-tier2-verify-mod` validates `M-IN` against the bound AIR-L signature and every caller's out-slot stores),
# or 0 otherwise.
def xav_t2_fn_in_bytes(fent, lmod) -> int:
    if ((lmod is None) or (not (pairp(fent) and al_num_eq(xav_list_len(fent), 7)))):
        return 0
    else:
        t2 = xav_t2_find_section(nth(6, fent))
        if (pairp(t2) and
            al_num_eq(xav_list_len(t2), 7) and
            al_truthy(fixnump(nth(3, t2))) and
            (nth(3, t2) > 0) and
            (nth(3, t2) <= 4096)):
            return al_wrap((8 * nth(3, t2)))
        else:
            return 0

# Build `fn-name -> t2-in-bytes` map across MIR entries `fents` when `lmod` is present (empty map otherwise).
def xav_t2_in_bytes_map(fents, lmod, acc):
    if ((lmod is None) or (not pairp(fents))):
        return acc
    else:
        fe = head(fents)
        nb = xav_t2_fn_in_bytes(fe, lmod)
        return xav_t2_in_bytes_map(tail(fents), lmod, (map_put(acc, nth(0, fe), nb) if ((nb > 0) and stringp(nth(0, fe))) else acc))

# Why load `ins` (GPR or FP/SIMD, single, pair, register-offset or acquire) may read an address that no register map
# follows: 1 a saved frame link (the own saved x29 `[fp, fp+8)` while the frame record is pushed, any word of the
# caller's frame at or above the entry sp outside the verified `[0, t2-in-b)` Tier-2 incoming stack-argument window,
# a stale word below sp, where a returned callee's frame record holds this function's x29, any word through x29 of an
# unframed function, the caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a
# register-offset load with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data
# ranges of xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer,
# or a register-offset load with an x28 or TC pointer base or index); 0 neither.
# local
def xav_a64_link_load_kind(ins: list[Any], st: list[Any], t2_in_b: int) -> int:
    op = head(ins)
    w = xav_a64_load_width(op)
    di = xav_a64_dyn_index(ins)
    if al_num_eq(w, 0):
        return 0
    elif (di >= 0):
        b = xav_i2(ins)
        ix = (di if (di < 31) else -1)
        if (al_truthy(xav_a64_tc_reg_p(b, st)) or ((ix >= 0) and al_truthy(xav_a64_tc_reg_p(ix, st)))):
            return 2
        elif (al_truthy(xav_a64_frame_addr_reg_p(b, st)) or
            ((ix >= 0) and al_truthy(xav_a64_frame_addr_reg_p(ix, st)))):
            return 1
        else:
            return 0
    else:
        b = (
            xav_i3(ins)
            if (al_eq(op, sym("ldp-off")) or
                al_eq(op, sym("ldp-post")) or
                al_eq(op, sym("ldp-d-off")) or
                al_eq(op, sym("ldp-q-off")))
            else xav_i2(ins)
        )
        off = xav_a64_load_off(ins)
        is_stk, boff = xav_a64_stk_base_off(b, st)
        is_tc, toff = xav_a64_tc_base_off(b, al_at(st, 14))
        if al_truthy(is_stk):
            lo = al_wrap((boff + off))
            hi = al_wrap((lo + w))
            if (((hi > 0) and ((lo < 0) or (hi > t2_in_b))) or
                (lo < al_at(st, 0)) or
                (al_truthy(al_at(st, 2)) and (lo < al_wrap((al_at(st, 3) + 8))) and (hi > al_at(st, 3)))):
                return 1
            else:
                return 0
        elif al_truthy(is_tc):
            if al_truthy(xav_a64_tc_plain_load_p(ins, toff)):
                return 0
            else:
                return 2
        elif (al_num_eq(b, 29) or al_truthy(xav_a64_unk_ptr_reg_p(b, st))):
            return 1
        else:
            return 0

# True when load `ins` may read a saved frame link or a private thread-context word (xav-a64-link-load-kind), a stack,
# frame or TC address that no register map follows.
def xav_a64_link_load_p(ins: list[Any], st: list[Any], t2_in_b: int) -> bool:
    return al_bool((not al_num_eq(xav_a64_link_load_kind(ins, st, t2_in_b), 0)))

# GPR mask (x0..x28) that the frame-link taint marks as unknown-offset frame pointers after `ins`, or 0: every GPR a
# load that may read a saved frame link or a private TC word (xav-a64-link-load-p) writes, so the loaded word can be
# neither written through, stored, moved into an FP/SIMD register nor returned.
def xav_a64_link_taint_mask(ins: list[Any], st: list[Any], wmask: int, t2_in_b: int) -> int:
    if ((not al_num_eq((wmask & 536870911), 0)) and al_truthy(xav_a64_link_load_p(ins, st, t2_in_b))):
        return (wmask & 536870911)
    else:
        return 0

# True when `op` loads an FP/SIMD register (single, pair or register-offset).
# local
def xav_a64_fp_load_op_p(op) -> bool:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("ldp-q-off")):
        return True
    else:
        return None

# Return true when `op` is a D4a privileged AArch64 ISA instruction allowed in non-strict MIR and rejected under `--strict-unpriv`.
def xav_a64_d4a_priv_op_p(op) -> bool:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mrs-sysreg")) or al_equal(__xar_case_k, sym("msr-sysreg")) or al_equal(__xar_case_k, sym("hvc")) or al_equal(__xar_case_k, sym("smc")) or al_equal(__xar_case_k, sym("wfi")) or al_equal(__xar_case_k, sym("dc-cvac")) or al_equal(__xar_case_k, sym("dc-civac")) or al_equal(__xar_case_k, sym("dc-ivac")) or al_equal(__xar_case_k, sym("ic-ivau")):
        return True
    else:
        return None

# True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with read (`ro` or `rw`) access.
# local
def xav_a64_sysreg_readable_p(enc: int) -> bool:
    __xar_case_k = enc
    if al_equal(__xar_case_k, 16389) or al_equal(__xar_case_k, 16432) or al_equal(__xar_case_k, 16944) or al_equal(__xar_case_k, 17984) or al_equal(__xar_case_k, 17986) or al_equal(__xar_case_k, 17987) or al_equal(__xar_case_k, 18011) or al_equal(__xar_case_k, 18016) or al_equal(__xar_case_k, 18018) or al_equal(__xar_case_k, 18019) or al_equal(__xar_case_k, 18020) or al_equal(__xar_case_k, 18021) or al_equal(__xar_case_k, 18022) or al_equal(__xar_case_k, 18023) or al_equal(__xar_case_k, 22816) or al_equal(__xar_case_k, 22817) or al_equal(__xar_case_k, 24320) or al_equal(__xar_case_k, 24322) or al_equal(__xar_case_k, 24344) or al_equal(__xar_case_k, 24345) or al_equal(__xar_case_k, 24346):
        return True
    else:
        return None

# True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with write (`wo` or `rw`) access.
# local
def xav_a64_sysreg_writable_p(enc: int) -> bool:
    __xar_case_k = enc
    if al_equal(__xar_case_k, 16944) or al_equal(__xar_case_k, 17985) or al_equal(__xar_case_k, 17987) or al_equal(__xar_case_k, 18009) or al_equal(__xar_case_k, 18013) or al_equal(__xar_case_k, 18014) or al_equal(__xar_case_k, 18015) or al_equal(__xar_case_k, 18017) or al_equal(__xar_case_k, 18019) or al_equal(__xar_case_k, 18020) or al_equal(__xar_case_k, 18021) or al_equal(__xar_case_k, 18022) or al_equal(__xar_case_k, 18023) or al_equal(__xar_case_k, 24344) or al_equal(__xar_case_k, 24345) or al_equal(__xar_case_k, 24346):
        return True
    else:
        return None

# Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op.
def xav_a64_chk_d4a_op(ins: list[Any], fn_name: str, idx: int) -> str:
    op = head(ins)
    n = xav_list_len(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mrs-sysreg")):
        if (not (al_num_eq(n, 3) and
            al_truthy(xav_a64_gpr30_p(xav_i1(ins))) and
            al_truthy(xav_a64_fx_p(xav_i2(ins))) and
            (xav_i2(ins) >= 0) and
            (xav_i2(ins) <= 65535))):
            return (fn_name + "@" + str(idx) + ": invalid mrs-sysreg operands")
        elif (not al_truthy(xav_a64_sysreg_readable_p(xav_i2(ins)))):
            return (fn_name + "@" + str(idx) + ": disallowed mrs-sysreg encoding: " + str(xav_i2(ins)))
        else:
            return ""
    elif al_equal(__xar_case_k, sym("msr-sysreg")):
        if (not (al_num_eq(n, 3) and
            al_truthy(xav_a64_reg31_p(xav_i1(ins))) and
            al_truthy(xav_a64_fx_p(xav_i2(ins))) and
            (xav_i2(ins) >= 0) and
            (xav_i2(ins) <= 65535))):
            return (fn_name + "@" + str(idx) + ": invalid msr-sysreg operands")
        elif al_num_eq(xav_i1(ins), 28):
            return (fn_name + "@" + str(idx) + ": forbidden msr-sysreg from x28")
        elif (not al_truthy(xav_a64_sysreg_writable_p(xav_i2(ins)))):
            return (fn_name + "@" + str(idx) + ": disallowed msr-sysreg encoding: " + str(xav_i2(ins)))
        else:
            return ""
    elif al_equal(__xar_case_k, sym("hvc")) or al_equal(__xar_case_k, sym("smc")):
        if (al_num_eq(n, 2) and
            al_truthy(xav_a64_fx_p(xav_i1(ins))) and
            (xav_i1(ins) >= 0) and
            (xav_i1(ins) <= 65535)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid " + str(op) + " immediate")
    elif al_equal(__xar_case_k, sym("wfi")):
        if al_num_eq(n, 1):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": unexpected operand on wfi")
    elif al_equal(__xar_case_k, sym("dc-cvac")) or al_equal(__xar_case_k, sym("dc-civac")) or al_equal(__xar_case_k, sym("dc-ivac")) or al_equal(__xar_case_k, sym("ic-ivau")):
        if (al_num_eq(n, 2) and al_truthy(xav_a64_gpr30_p(xav_i1(ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid " + str(op) + " register operand")
    else:
        return (fn_name + "@" + str(idx) + ": unknown D4a privileged opcode: " + str(op))

# Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, refuse any FP/SIMD
# load that may read a saved frame link or a private TC word, then run `xav-a64-check-inst-policy`. "" or why.
def xav_a64_inst_policy_err(ins: list[Any], st: list[Any], fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: str, idx: int, t2_in_b: int) -> str:
    k = (xav_a64_link_load_kind(ins, st, t2_in_b) if al_truthy(xav_a64_fp_load_op_p(head(ins))) else 0)
    if (al_truthy(strict_p) and al_truthy(xav_a64_d4a_priv_op_p(head(ins)))):
        return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + str(head(ins)))
    elif al_num_eq(k, 1):
        return (fn_name + "@" + str(idx) + ": saved frame link escapes into an FP/SIMD register")
    elif al_num_eq(k, 2):
        return (fn_name + "@" + str(idx) + ": private thread-context word escapes into an FP/SIMD register")
    else:
        return xav_a64_check_inst_policy(ins, st, fn_entries, local_lbls, strict_p, fn_name, idx)

# Result check at a function exit `what`: at `ret` the result x0 may not hold a frame, stack, TC or catch-record pointer,
# which its caller would take as a plain value and could write through (its own frame record and saved x30 included).
# Tail branches pass x0..x7 as arguments, which no call checks (no arity is known here), and compiled code leaves dead
# catch-chain and stack addresses in x1..x17 at its exits. "" or why.
def xav_a64_exit_ptr_err(st: list[Any], what: str) -> str:
    if (al_equal(what, "ret") and (not al_num_eq((1 & xav_a64_all_ptr_mask(st)), 0))):
        return (what + " returns a frame/stack/TC pointer in x0")
    else:
        return ""

