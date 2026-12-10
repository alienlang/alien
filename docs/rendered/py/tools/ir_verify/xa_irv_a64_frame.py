# [Alien pure view (python) | 48 fns, 0 structs | 0 effectful]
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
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
    raw_lmod = xav_a64_csp_raw_lmod(lmod)
    if ((raw_lmod is None) or (not (pairp(fent) and al_num_eq(xav_list_len(fent), 7)))):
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
# a stale word below sp, where a returned callee's frame record holds this function's x29, an own stack word holding a
# spilled dead scratch register (eslots bit 4, xav-a64-dead-spill-p), any word through x29 of an unframed function, the
# caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a register-offset load
# with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data ranges of
# xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer, or a
# register-offset load with an x28 or TC pointer base or index); 0 neither.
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
                (al_truthy(al_at(st, 2)) and (lo < al_wrap((al_at(st, 3) + 8))) and (hi > al_at(st, 3))) or
                al_truthy(xav_a64_word_bit_overlap_p(al_at(st, 23), lo, hi, 4))):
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
    if al_equal(__xar_case_k, sym("mrs-sysreg")) or al_equal(__xar_case_k, sym("msr-sysreg")) or al_equal(__xar_case_k, sym("hvc")) or al_equal(__xar_case_k, sym("smc")) or al_equal(__xar_case_k, sym("wfi")) or al_equal(__xar_case_k, sym("dc-cvac")) or al_equal(__xar_case_k, sym("dc-civac")) or al_equal(__xar_case_k, sym("dc-ivac")) or al_equal(__xar_case_k, sym("ic-ivau")) or al_equal(__xar_case_k, sym("tlbi-aside1is")) or al_equal(__xar_case_k, sym("tlbi-vae1is")) or al_equal(__xar_case_k, sym("msr-daifset")) or al_equal(__xar_case_k, sym("msr-daifclr")):
        return True
    else:
        return None

# True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with read (`ro` or `rw`) access.
# local
def xav_a64_sysreg_readable_p(enc: int) -> bool:
    __xar_case_k = enc
    if al_equal(__xar_case_k, 16389) or al_equal(__xar_case_k, 16432) or al_equal(__xar_case_k, 16640) or al_equal(__xar_case_k, 16944) or al_equal(__xar_case_k, 17984) or al_equal(__xar_case_k, 17986) or al_equal(__xar_case_k, 17987) or al_equal(__xar_case_k, 18011) or al_equal(__xar_case_k, 18016) or al_equal(__xar_case_k, 18018) or al_equal(__xar_case_k, 18019) or al_equal(__xar_case_k, 18020) or al_equal(__xar_case_k, 18021) or al_equal(__xar_case_k, 18022) or al_equal(__xar_case_k, 18023) or al_equal(__xar_case_k, 22816) or al_equal(__xar_case_k, 22817) or al_equal(__xar_case_k, 24320) or al_equal(__xar_case_k, 24322) or al_equal(__xar_case_k, 24344) or al_equal(__xar_case_k, 24345) or al_equal(__xar_case_k, 24346):
        return True
    else:
        return None

# True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with write (`wo` or `rw`) access.
# local
def xav_a64_sysreg_writable_p(enc: int) -> bool:
    __xar_case_k = enc
    if al_equal(__xar_case_k, 16640) or al_equal(__xar_case_k, 16944) or al_equal(__xar_case_k, 17985) or al_equal(__xar_case_k, 17987) or al_equal(__xar_case_k, 18009) or al_equal(__xar_case_k, 18013) or al_equal(__xar_case_k, 18014) or al_equal(__xar_case_k, 18015) or al_equal(__xar_case_k, 18017) or al_equal(__xar_case_k, 18019) or al_equal(__xar_case_k, 18020) or al_equal(__xar_case_k, 18021) or al_equal(__xar_case_k, 18022) or al_equal(__xar_case_k, 18023) or al_equal(__xar_case_k, 24344) or al_equal(__xar_case_k, 24345) or al_equal(__xar_case_k, 24346):
        return True
    else:
        return None

# Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
# reject every D4a privileged/system opcode unconditionally under `--strict-unpriv` (reachable or dead blocks alike).
def xav_a64_chk_d4a_op(ins: list[Any], fn_name: str, idx: int, strict_p: bool) -> str:
    if al_truthy(strict_p):
        return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + str(head(ins)))
    else:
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
        elif al_equal(__xar_case_k, sym("tlbi-aside1is")) or al_equal(__xar_case_k, sym("tlbi-vae1is")):
            if (not (al_num_eq(n, 2) and al_truthy(xav_a64_gpr30_p(xav_i1(ins))))):
                return (fn_name + "@" + str(idx) + ": invalid " + str(op) + " register operand")
            elif al_num_eq(xav_i1(ins), 28):
                return (fn_name + "@" + str(idx) + ": forbidden " + str(op) + " from x28")
            else:
                return ""
        elif al_equal(__xar_case_k, sym("msr-daifset")) or al_equal(__xar_case_k, sym("msr-daifclr")):
            if (not (al_num_eq(n, 2) and
                al_truthy(xav_a64_fx_p(xav_i1(ins))) and
                (xav_i1(ins) >= 0) and
                (xav_i1(ins) <= 15))):
                return (fn_name + "@" + str(idx) + ": invalid " + str(op) + " immediate")
            elif (not al_num_eq(xav_i1(ins), 2)):
                return (fn_name + "@" + str(idx) + ": disallowed " + str(op) + " immediate (only #2 IRQ mask allowed): " + str(xav_i1(ins)))
            else:
                return ""
        else:
            return (fn_name + "@" + str(idx) + ": unknown D4a privileged opcode: " + str(op))

# Scan one AArch64 MIR instruction list `insts` for D4a privileged/system opcodes in an unprivileged AIR-bound dump.
# local
def xav_a64_unpriv_d4a_insts(insts, fn_name: str, idx: int) -> str | None:
    if (insts is None):
        return None
    else:
        ins = head(insts)
        if (pairp(ins) and al_truthy(xav_a64_d4a_priv_op_p(head(ins)))):
            return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction in unprivileged AIR-bound MIR: " + str(head(ins)))
        else:
            return xav_a64_unpriv_d4a_insts(tail(insts), fn_name, al_wrap((idx + 1)))

# Reject any D4a privileged/system opcode across all AArch64 MIR entries of an unprivileged AIR-bound dump.
def xav_a64_check_unpriv_d4a_fns(mir_fns) -> str | None:
    if (mir_fns is None):
        return None
    else:
        fe = head(mir_fns)
        e = (
            xav_a64_unpriv_d4a_insts(nth(4, fe), str(nth(0, fe)), 0)
            if (pairp(fe) and (xav_list_len(fe) >= 5) and pairp(nth(4, fe)))
            else None
        )
        if (not (e is None)):
            return e
        else:
            return xav_a64_check_unpriv_d4a_fns(tail(mir_fns))

# Resolve a base register to its exact `x28` TC offset if it is `x28` or in `tc-ptrs`, else `(values nil 0)`.
# local
def xav_a64_tc_base_off(base: int, tc_ptrs: XaiIntIntMap) -> tuple[bool, int]:
    if al_num_eq(base, 28):
        return (True, 0)
    elif (base in tc_ptrs):
        return (True, tc_ptrs.get(base))
    else:
        return (None, 0)

# Verify heap/TC register (`x26`, `x27`, `x28`) and platform register (`x18`) write legality, returning
# `(values err new-hp-rem)` where every bump of `x27` must prove `x27' <= x26` via `hp-cand` or `hp-rem`.
# local
def xav_a64_check_reserved_writes(ins: list[Any], st: list[Any], wmask: int, strict_p: bool, fn_name: str, idx: int) -> tuple[str, int]:
    op = head(ins)
    hp_rem = al_at(st, 10)
    consts = al_at(st, 13)
    tc_ptrs = al_at(st, 14)
    flags = al_at(st, 20)
    if (not al_num_eq((wmask & xav_bit(18)), 0)):
        return ((fn_name + "@" + str(idx) + ": forbidden write to platform register x18"), 0)
    elif (not al_num_eq((wmask & xav_bit(28)), 0)):
        return ((fn_name + "@" + str(idx) + ": forbidden modification of TC register x28"), 0)
    elif (not al_num_eq((wmask & xav_bit(26)), 0)):
        if ((not al_truthy(strict_p)) and
            (al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x"))) and
            al_num_eq(xav_i1(ins), 26)):
            is_tc, toff = xav_a64_tc_base_off(xav_i2(ins), tc_ptrs)
            if (al_truthy(is_tc) and al_num_eq(al_wrap((toff + xav_i3(ins))), 70024)):
                return ("", 0)
            else:
                return ((fn_name + "@" + str(idx) + ": forbidden modification of heap-limit register x26"), 0)
        else:
            return ((fn_name + "@" + str(idx) + ": forbidden modification of heap-limit register x26"), 0)
    elif (not al_num_eq((wmask & xav_bit(27)), 0)):
        if ((al_eq(op, sym("add-i")) or al_eq(op, sym("add-i12"))) and
            al_num_eq(xav_i1(ins), 27) and
            al_num_eq(xav_i2(ins), 27)):
            step = (al_wrap((xav_i3(ins) * 4096)) if al_eq(op, sym("add-i12")) else xav_i3(ins))
            if ((step <= 0) or (not al_num_eq((step & 7), 0))):
                return ((fn_name + "@" + str(idx) + ": unaligned or non-positive heap pointer bump on x27"), 0)
            elif (step > hp_rem):
                return ((fn_name + "@" + str(idx) + ": unchecked heap pointer bump on x27 without x26 limit proof"), 0)
            else:
                return ("", al_wrap((hp_rem - step)))
        elif ((al_eq(op, sym("add-r")) or al_eq(op, sym("add-ext"))) and
            al_num_eq(xav_i1(ins), 27) and
            al_num_eq(xav_i2(ins), 27) and
            (xav_i3(ins) in consts)):
            step = consts.get(xav_i3(ins))
            if ((step > 0) and al_num_eq((step & 7), 0) and (step <= hp_rem)):
                return ("", al_wrap((hp_rem - step)))
            else:
                return ((fn_name + "@" + str(idx) + ": unchecked heap pointer bump on x27 without x26 limit proof"), 0)
        elif (al_eq(op, sym("mov-rr")) and
            al_num_eq(xav_i1(ins), 27) and
            (xav_i2(ins) < 31) and
            (not al_num_eq((al_at(st, 9) & xav_bit(xav_i2(ins))), 0))):
            return ("", 0)
        elif ((al_eq(op, sym("add-i")) or al_eq(op, sym("add-i12"))) and
            al_num_eq(xav_i1(ins), 27) and
            al_num_eq(xav_i2(ins), 0) and
            (not al_num_eq((flags & 1), 0))):
            step = (al_wrap((xav_i3(ins) * 4096)) if al_eq(op, sym("add-i12")) else xav_i3(ins))
            if ((step > 0) and al_num_eq((step & 7), 0) and (step <= hp_rem)):
                return ("", al_wrap((hp_rem - step)))
            else:
                return ((fn_name + "@" + str(idx) + ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0)
        elif (al_eq(op, sym("add-r")) and
            al_num_eq(xav_i1(ins), 27) and
            al_num_eq(xav_i2(ins), 0) and
            (not al_num_eq((flags & 1), 0)) and
            (xav_i3(ins) in consts)):
            step = consts.get(xav_i3(ins))
            if ((step > 0) and al_num_eq((step & 7), 0) and (step <= hp_rem)):
                return ("", al_wrap((hp_rem - step)))
            else:
                return ((fn_name + "@" + str(idx) + ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0)
        elif ((not al_truthy(strict_p)) and
            (al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x"))) and
            al_num_eq(xav_i1(ins), 27)):
            is_tc, toff = xav_a64_tc_base_off(xav_i2(ins), tc_ptrs)
            if (al_truthy(is_tc) and al_num_eq(al_wrap((toff + xav_i3(ins))), 70016)):
                return ("", 0)
            else:
                return ((fn_name + "@" + str(idx) + ": corrupted heap pointer x27"), 0)
        else:
            return ((fn_name + "@" + str(idx) + ": corrupted heap pointer x27"), 0)
    else:
        if (al_eq(op, sym("bl")) and al_equal(xav_i1(ins), "rt_alloc")):
            k = (consts.get(0) if (0 in consts) else 0)
            return ("", (k if ((k > 0) and (k <= 32768) and al_num_eq((k & 7), 0)) else 0))
        elif (al_eq(op, sym("bl")) or al_eq(op, sym("blr"))):
            return ("", 0)
        else:
            return ("", hp_rem)

# Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, reject TC/frame-derived
# pointers passed to `msr-sysreg`/`tlbi-*`, refuse any FP/SIMD load that may read a saved frame link or a private TC word,
# then run `xav-a64-check-inst-policy`. "" or why.
def xav_a64_inst_policy_err(ins: list[Any], st: list[Any], fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: str, idx: int, t2_in_b: int) -> str:
    k = (xav_a64_link_load_kind(ins, st, t2_in_b) if al_truthy(xav_a64_fp_load_op_p(head(ins))) else 0)
    if (al_truthy(strict_p) and al_truthy(xav_a64_d4a_priv_op_p(head(ins)))):
        return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + str(head(ins)))
    elif ((al_eq(head(ins), sym("msr-sysreg")) or
            al_eq(head(ins), sym("tlbi-aside1is")) or
            al_eq(head(ins), sym("tlbi-vae1is"))) and
        (al_truthy(xav_a64_tc_reg_p(xav_i1(ins), st)) or
            al_truthy(xav_a64_unk_ptr_reg_p(xav_i1(ins), st)))):
        return (fn_name + "@" + str(idx) + ": forbidden " + str(head(ins)) + " from TC/unknown pointer x" + str(xav_i1(ins)))
    elif al_num_eq(k, 1):
        return (fn_name + "@" + str(idx) + ": saved frame link escapes into an FP/SIMD register")
    elif al_num_eq(k, 2):
        return (fn_name + "@" + str(idx) + ": private thread-context word escapes into an FP/SIMD register")
    elif (al_eq(head(ins), sym("bl")) and
        (not al_equal(xav_a64_unwind_deliver_err(xav_i1(ins), st), ""))):
        return (fn_name + "@" + str(idx) + ": " + xav_a64_unwind_deliver_err(xav_i1(ins), st))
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

# unk-m of a catch-handler entry from throw state `st` (xav-a64-unwind-edges): every x1..x25 is an unknown-offset
# pointer. The multi-value lanes x1..x7 are dead until a verified multi-value receive revives them (xav-a64-hdlv-post):
# the thrower, the unwinder (whose rt_arena_unwind_to call may leave the popped record in x1) or this function may have
# left anything there. x9 and x10 hold the popped record and its prev link (rt_unwind_return leaves the live outer
# record in x10), x19..x25 what the thrower left, and the other caller-saved x8 and x11..x18 whatever the thrower or the
# unwinder left: rt_arena_unwind_to leaves the TC pointer x28 + 61440 in x17, a thrower may leave x28 or its catcher's
# x29 in any of them, and x16 is the handler address. Every x26/x27, and on a trap edge (`trap-p`, whose x0 is this
# function's own) x0, that held a frame, stack, TC or catch pointer at the throw stays one.
def xav_a64_hdl_unk_m(st: list[Any], trap_p: bool) -> int:
    return (67108862 | (xav_a64_all_ptr_mask(st) & (268435201 if al_truthy(trap_p) else 268435200)))

# sa-m of a catch-handler entry: x16 (the handler address) and every x8..x27, and on a trap edge x0, that held a static
# label address at the throw (a callee or a trap may leave it as it was).
def xav_a64_hdl_sa_m(st: list[Any], trap_p: bool) -> int:
    return (65536 | (al_at(st, 25) & (268435201 if al_truthy(trap_p) else 268435200)))

# hdlv of a catch-handler entry (xav-a64-hdlv-post): the dead lanes x1..x7 with FRESH (510), and as dead scratch every
# x8 and x11..x17 that held no frame, stack, TC or catch pointer at the throw (xav-a64-dead-spill-p).
def xav_a64_hdl_hdlv(st: list[Any]) -> int:
    return (510 | xav_a64_dead_bits((260352 & (xav_a64_all_ptr_mask(st) ^ -1))))

# GPR mask of the dead scratch registers x8 and x11..x17 that the facts `h` record (hdlv bit 51 for x8, bits 52..58 for
# x11..x17).
# local
def xav_a64_dead_m(h: int) -> int:
    return ((0 if al_num_eq((h & xav_bit(51)), 0) else 256) | al_wrap((((h >> 52) & 127) << 11)))

# hdlv bits (51..58) recording the dead scratch registers of GPR mask `m` (its x8 and x11..x17, xav-a64-dead-m).
# local
def xav_a64_dead_bits(m: int) -> int:
    return ((0 if al_num_eq((m & 256), 0) else xav_bit(51)) | al_wrap((((m >> 11) & 127) << 52)))

# True when `ins` spills a dead scratch register whole into an own stack word: a `str-x` / `stur-x` of a register in
# the dead scratch set (xav-a64-dead-m) whose only pointer fact is its unknown-offset taint, through sp, x29 or an exact
# stack pointer, to an aligned word at or above sp. The compiler's call staging saves and restores x11 around a TC
# extra-argument store this way after a handler joins; the word is marked (eslots bit 4), its reloads stay dead
# unknown-offset pointers (xav-a64-link-load-kind, xav-a64-hdlv-dead) and no other store of a dead register passes.
def xav_a64_dead_spill_p(ins: list[Any], st: list[Any]) -> bool:
    return (
        (
            lambda r:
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
                                                            lambda is_stk, boff:
                                                                (
                                                                    lambda w:
                                                                        (
                                                                            (al_bool(al_num_eq((w & 7), 0)) and al_bool((w >= al_at(st, 0))))
                                                                            if al_truthy(is_stk)
                                                                            else None
                                                                        )
                                                                )(al_wrap((boff + xav_i3(ins))))
                                                        )(*(xav_a64_stk_base_off(xav_i2(ins), st)))
                                                        if al_truthy(fixnump(xav_i3(ins)))
                                                        else None
                                                    )
                                                    if al_truthy(fixnump(xav_i2(ins)))
                                                    else None
                                                )
                                                if (not (r in al_at(st, 15)))
                                                else None
                                            )
                                            if (not (r in al_at(st, 14)))
                                            else None
                                        )
                                        if al_num_eq(((al_at(st, 17) | (al_at(st, 18) | al_at(st, 19))) & xav_bit(r)), 0)
                                        else None
                                    )
                                    if (not al_num_eq((al_at(st, 16) & xav_bit(r)), 0))
                                    else None
                                )
                                if (not al_num_eq((xav_a64_dead_m(al_at(st, 31)) & xav_bit(r)), 0))
                                else None
                            )
                            if (r < 18)
                            else None
                        )
                        if (r >= 0)
                        else None
                    )
                    if al_truthy(fixnump(r))
                    else None
                )
        )(xav_i1(ins))
        if (al_eq(head(ins), sym("str-x")) or al_eq(head(ins), sym("stur-x")))
        else None
    )

# elig-m of a catch-handler entry: only x0, the delivered value, which on a trap edge is this function's own x0 and
# eligible only if it was at the throw; a dead lane x1..x7 becomes eligible only when a verified receive revives it.
def xav_a64_hdl_elig_m(st: list[Any], trap_p: bool) -> int:
    if al_truthy(trap_p):
        return (al_at(st, 22) & 1)
    else:
        return 1

# True when `c` is an exact `consts` value (xav-a64-step-consts): a 64-bit word whose bits 48..63 all equal its sign,
# which keeps it clear of the far-negative code-address markers.
def xav_a64_k48_p(c: int) -> bool:
    return (al_bool((c >= -281474976710656)) and al_bool((c < 281474976710656)))

# `consts` with GPR `rd` set to the 64-bit word of low 48 bits `lo` and high 16 bits `hi` when that word is exact
# (xav-a64-k48-p: `hi` 0 or 65535, such as `movn rd 3 0`, -4, or a `movk rd 0 3` on a 48-bit constant), else
# without `rd`.
def xav_a64_put_k48(consts: XaiIntIntMap, rd: int, lo: int, hi: int) -> XaiIntIntMap:
    if al_num_eq(hi, 0):
        return map_put(consts, rd, lo)
    elif al_num_eq(hi, 65535):
        return map_put(consts, rd, al_wrap((lo - 281474976710656)))
    else:
        return map_del(consts, rd)

# Low 48 bits of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
def xav_a64_movw_lo(op, imm: int, hw: int) -> int:
    w = (al_wrap((imm << (al_wrap((hw * 16)) & 63))) if (hw <= 2) else 0)
    if al_eq(op, sym("movn")):
        return (w ^ 281474976710655)
    else:
        return w

# High 16 bits (48..63) of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
def xav_a64_movw_hi(op, imm: int, hw: int) -> int:
    w = (0 if (hw <= 2) else imm)
    if al_eq(op, sym("movn")):
        return (w ^ 65535)
    else:
        return w

# True when GPR `r` of `st` holds an exact constant (consts, slot 13, xav-a64-k48-p) whose low 3 bits are the closure
# tag 4: a forged closure, which no allocation made and which a handler would dispatch as a delivered value.
# local
def xav_a64_forged_clo_const_p(r: int, st: list[Any]) -> bool:
    return (
        (
            lambda c:
                (al_bool(al_num_eq((c & 7), 4)) if al_truthy(xav_a64_k48_p(c)) else None)
        )((al_at(st, 13)).get(r))
        if (r in al_at(st, 13))
        else None
    )

# Mask of the lanes x0..x7 of `st` from lane `r` on that hold a forged closure constant (xav-a64-forged-clo-const-p).
# local
def xav_a64_forged_lanes(st: list[Any], r: int, acc: int) -> int:
    if (r > 7):
        return acc
    else:
        return xav_a64_forged_lanes(st, al_wrap((r + 1)), ((acc | xav_bit(r)) if al_truthy(xav_a64_forged_clo_const_p(r, st)) else acc))

# "" or why branch or call target `tgt` hands a frame, stack, TC or catch pointer or a forged closure constant
# (xav-a64-forged-clo-const-p) to a catch handler: rt_unwind_return delivers x0 as the caught value, which the handler
# takes as a plain value it may dispatch as a closure, as a caller takes `ret`'s x0. Any other value is trusted like a
# returned one (the call-boundary model; an ALU result may be a fixnum or a tagged fresh allocation).
def xav_a64_unwind_deliver_err(tgt, st: list[Any]) -> str:
    if (not al_equal(tgt, "rt_unwind_return")):
        return ""
    elif (not al_num_eq((1 & xav_a64_all_ptr_mask(st)), 0)):
        return "catch-return value x0 is a frame/stack/TC pointer"
    elif al_truthy(xav_a64_forged_clo_const_p(0, st)):
        return "catch-return value x0 is a forged closure (an exact tag-4 constant)"
    else:
        return ""

# Unwind edges of a trap branch to `tgt` in state `st` (xav-a64-term-throw-edges): the delivered x0 is checked
# (xav-a64-unwind-deliver-err), then the edge to the innermost own handler is a trap edge (x0 is this function's own).
def xav_a64_trap_unwind_edges(st: list[Any], tgt, fn_name: str, idx: int) -> tuple[bool, list[Any], str]:
    de = xav_a64_unwind_deliver_err(tgt, st)
    if al_equal(de, ""):
        return xav_a64_unwind_edges(st, al_at(st, 26), fn_name, idx, True)
    else:
        return (None, None, (fn_name + "@" + str(idx) + ": " + de))

# Return the length of the exact atomic `h.catch-ret` unwind tail ending block `[s, e)`, or 0: the 5-instruction
# `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`, or the 4-instruction form whose first two
# loads the AArch64 peephole fused into `ldp-off 29 16 9 1` (the same two words [x9 + 8] and [x9 + 16]), which the
# multi-value catch-return path emits after publishing its values.
# local
def xav_a64_catch_unwind_len(imap: list[Any], s: int, e: int) -> int:
    if (not ((al_wrap((e - s)) >= 4) and
        al_equal(al_at(imap, al_wrap((e - 3))), [sym("mov-rr"), 31, 16]) and
        al_equal(al_at(imap, al_wrap((e - 2))), [sym("ldr-x"), 16, 9, 24]) and
        al_equal(al_at(imap, al_wrap((e - 1))), [sym("br"), 16]))):
        return 0
    elif ((al_wrap((e - s)) >= 5) and
        al_equal(al_at(imap, al_wrap((e - 5))), [sym("ldr-x"), 29, 9, 8]) and
        al_equal(al_at(imap, al_wrap((e - 4))), [sym("ldr-x"), 16, 9, 16])):
        return 5
    elif al_equal(al_at(imap, al_wrap((e - 4))), [sym("ldp-off"), 29, 16, 9, 1]):
        return 4
    else:
        return 0

# "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of a block in state `st` may not transfer: x9 must
# be a verified non-null catch top, no own record may still be installed, and the delivered values x0..x7 may hold no
# frame, stack, TC or catch pointer and no forged closure constant (the handler revives them as plain values it may
# dispatch once its count check passes).
def xav_a64_catch_tail_err(st: list[Any]) -> str:
    pm = (255 & xav_a64_all_ptr_mask(st))
    fm = xav_a64_forged_lanes(st, 0, 0)
    if (not ((not al_num_eq((al_at(st, 20) & 2), 0)) and (not al_num_eq((al_at(st, 17) & xav_bit(9)), 0)))):
        return "catch unwind tail without verified non-null catch-top in x9"
    elif al_truthy(xav_a64_hstk_live_p(al_at(st, 26))):
        return "catch unwind tail with own catch record still installed"
    elif (not al_num_eq(pm, 0)):
        return ("catch unwind tail delivers a frame/stack/TC pointer in x" + str(xav_first_bit_loop(pm, 0)))
    elif (not al_num_eq(fm, 0)):
        return ("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x" + str(xav_first_bit_loop(fm, 0)))
    else:
        return ""

# Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
# (xav-a64-dead-spill-p) marks its stack word (eslots bit 4) and the handler delivery facts advance (xav-a64-hdlv-post).
# A call leaves x16 and x17, the reserved large-offset and veneer temporaries, as dead scratch: a runtime routine that
# stores beyond [x28 + 32760] returns with a TC pointer such as x28 + 61440 in x17, and compiled code only overwrites
# them or saves and restores them around a large-offset frame access.
def xav_a64_step_post(ins: list[Any], st: list[Any], nst: list[Any]) -> list[Any]:
    op = head(ins)
    n1 = (
        (
            lambda _s, boff:
                (
                    lambda w:
                        map_put(nst, 23, map_put(al_at(nst, 23), w, (al_map_get_or(al_at(nst, 23), w, 0) | 4)))
                )(al_wrap((boff + xav_i3(ins))))
        )(*(xav_a64_stk_base_off(xav_i2(ins), st)))
        if al_truthy(xav_a64_dead_spill_p(ins, st))
        else nst
    )
    n2 = xav_a64_hdlv_post(ins, st, n1)
    if (al_eq(op, sym("bl")) or al_eq(op, sym("blr"))):
        return map_put(map_put(n2, 16, (al_at(n2, 16) | 196608)), 31, (al_at(n2, 31) | xav_a64_dead_bits(196608)))
    else:
        return n2

# Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) and only weakened
# afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as the unwinder left them; 256 (FRESH) the multi-value count
# [x28 + 216] and marker [x28 + 224] unchanged since entry; 512 (MKOK) the entry marker proven equal to x29 on this path;
# 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy `gt` only when the entry marker equals
# x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding the entry marker; bits 33..50 x0..x17
# holding the entry count; bits 51..58 the dead scratch registers (xav-a64-dead-m, xav-a64-hdlv-dead). A merge ANDs the
# delivery facts, which keeps each sound (J only shrinks; xav-a64-hdlv-merge). Every path into a user handler writes
# the marker last: rt_unwind_return clears it and the inline multi-value catch unwind publishes the record's x29 with
# the count after delivering its values in x0..x7, so `entry marker == x29` (this frame's x29) and `entry count > k`
# prove lane k was delivered. A frame teardown or any x29 move (the post-state `nst` without its frame record pushed
# and x29 set, or at another frame-pointer offset) ends the delivery facts, since the marker then no longer names this
# frame.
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
            return map_put(map_put(n2, 16, (al_at(n2, 16) & (xav_bit(d) ^ 2147483647))), 22, (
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
    return xav_a64_dead_bits((d if (not ((rd >= 0) and (rd < 18) and al_truthy(fixnump(xav_i2(ins))))) else ((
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
    )(*(xav_a64_stk_base_off(xav_i2(ins), st)))))))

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
                                                                al_bool(al_num_eq(((xav_a64_all_ptr_mask(st) | al_at(st, 25)) & xav_bit(s)), 0))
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

# xav-a64-refine-branch plus the receive's marker check: a `bcond` on flags holding `entry marker == x29` (EQM) proves
# the marker on its "eq" edge (taken for `eq`, the fallthrough for `ne`), so MKOK lets the count compare revive lanes.
def xav_a64_refine_branch_mv(imap: list[Any], s: int, e: int, st: list[Any]) -> tuple[list[Any], list[Any]]:
    st_t, st_f = xav_a64_refine_branch(imap, s, e, st)
    ins0 = al_at(imap, al_wrap((e - 1)))
    if ((not al_eq(head(ins0), sym("bcond"))) or al_num_eq((al_at(st, 31) & 1024), 0)):
        return (st_t, st_f)
    elif al_equal(xav_i1(ins0), "ne"):
        return (st_t, xav_a64_st_set_bit(st_f, 31, 512))
    elif al_equal(xav_i1(ins0), "eq"):
        return (xav_a64_st_set_bit(st_t, 31, 512), st_f)
    else:
        return (st_t, st_f)

