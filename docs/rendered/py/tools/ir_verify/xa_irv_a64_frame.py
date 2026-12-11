# [Alien pure view (python) | 134 fns, 0 structs | 0 effectful]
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
            else (
                True
                if al_num_eq(r, 30)
                else al_or(
                    xav_a64_tc_reg_p(r, st),
                    lambda: (True if (r in al_at(st, 15)) else xav_a64_unk_ptr_reg_p(r, st))
                )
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

# Count GPR (non-FP, non-SIMD) types in an AIR-L `(params ...)` or `(rets ...)` list, capped at 8 (`x0..x7`).
# local
def xav_t2_a64_count_gprs(tys, n: int) -> int:
    if ((not pairp(tys)) or (n >= 8)):
        return n
    elif (al_truthy(xav_t2_rep_fp_p(head(tys))) or al_truthy(xav_t2_rep_simd_p(head(tys)))):
        return xav_t2_a64_count_gprs(tail(tys), n)
    else:
        return xav_t2_a64_count_gprs(tail(tys), al_wrap((n + 1)))

# Collect bound AIR-L `(values rmv-m t2-pm-map)` over MIR entries `fents`: `t2-pm-map` maps each bound MIR function to
# its AIR-L declared GPR parameter mask `(1 << ng) - 1`, and `rmv-m` maps each bound AIR-L `raw-mv` function with
# `K >= 2` GPR returns to `(1 << K) - 1` (never trusts dumped MIR `tier2-v1` headers; verified at every `ret`/tail).
# local
def xav_t2_a64_air_maps_loop(fents, pos_afns, fmap, rmv_m: XaiStrIntMap, pm_m: XaiStrIntMap) -> tuple[XaiStrIntMap, XaiStrIntMap]:
    if (not pairp(fents)):
        return (rmv_m, pm_m)
    else:
        fe = head(fents)
        pafn = (head(pos_afns) if pairp(pos_afns) else None)
        next_p = (tail(pos_afns) if pairp(pos_afns) else None)
        fn_name = (nth(0, fe) if (pairp(fe) and stringp(nth(0, fe))) else None)
        if (not stringp(fn_name)):
            return xav_t2_a64_air_maps_loop(tail(fents), next_p, fmap, rmv_m, pm_m)
        else:
            ok, _msg, afn = xav_t2_bind_one_air_fn(fe, fn_name, fmap, pafn, True)
            if ((not al_truthy(ok)) or (afn is None)):
                return xav_t2_a64_air_maps_loop(tail(fents), next_p, fmap, rmv_m, pm_m)
            else:
                parts = xav_t2_air_fn_parts(afn)
                ng = (8 if (parts is None) else xav_t2_a64_count_gprs(nth(0, parts), 0))
                pm = al_wrap((xav_bit(ng) - 1))
                conv = ("legacy" if (parts is None) else xav_t2_air_conv(nth(2, parts)))
                kr = (
                    xav_t2_a64_count_gprs(nth(1, parts), 0)
                    if ((not (parts is None)) and al_truthy(xav_t2_conv_has_p(conv, "raw-mv")))
                    else 0
                )
                return xav_t2_a64_air_maps_loop(tail(fents), next_p, fmap, (map_put(rmv_m, fn_name, al_wrap((xav_bit(kr) - 1))) if (kr >= 2) else rmv_m), map_put(pm_m, fn_name, pm))

# Build `(values rmv-m t2-pm-map)` from bound AIR-L module `lmod` (empty maps when `lmod` is absent).
def xav_t2_a64_air_maps(fents, lmod) -> tuple[XaiStrIntMap, XaiStrIntMap]:
    afns = (None if (lmod is None) else xav_t2_lmod_funcs(lmod))
    if ((afns is None) or (not pairp(fents))):
        return ({}, {})
    else:
        return xav_t2_a64_air_maps_loop(fents, (afns if al_num_eq(xav_list_len(fents), xav_list_len(afns)) else None), xav_t2_air_fn_map(afns, {}), {}, {})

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
                (al_truthy(al_at(st, 2)) and (lo < al_wrap((al_at(st, 3) + 16))) and (hi > al_at(st, 3))) or
                ((al_at(st, 21) < 0) and (lo < al_wrap((al_at(st, 21) + 16))) and (hi > al_at(st, 21))) or
                al_truthy(xav_a64_word_bit_overlap_p(al_at(st, 23), lo, hi, 4))):
                return 1
            else:
                return 0
        elif al_truthy(is_tc):
            if al_truthy(xav_a64_tc_plain_load_p(ins, toff)):
                return 0
            else:
                return 2
        elif (al_num_eq(b, 29) or al_num_eq(b, 30) or al_truthy(xav_a64_unk_ptr_reg_p(b, st))):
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

# Reject any own-frame stack load (GPR or FP/SIMD, single or pair, other than the verified epilogue/catch-spill
# `ldp-post`) that reads stack bytes allocated in this frame and never written since (state slot 32). "" or why.
# local
def xav_a64_unwritten_read_err(ins: list[Any], st: list[Any], fn_name: str, idx: int) -> str:
    u = al_at(st, 32)
    if (u is None):
        return ""
    else:
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("ldp-post")) or al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("ldp-q-off")) or al_equal(__xar_case_k, sym("ldar-x")) or al_equal(__xar_case_k, sym("ldar-w")) or al_equal(__xar_case_k, sym("ldar-h")) or al_equal(__xar_case_k, sym("ldar-b")) or al_equal(__xar_case_k, sym("ldaxr-x")) or al_equal(__xar_case_k, sym("ldaxr-w")) or al_equal(__xar_case_k, sym("ldaxr-h")) or al_equal(__xar_case_k, sym("ldaxr-b")):
            if (al_equal(ins, [sym("ldp-post"), 29, 30, 31, 2]) or
                al_equal(ins, [sym("ldp-post"), 9, 30, 31, 2])):
                return ""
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
                w = xav_a64_load_width(op)
                is_stk, boff = xav_a64_stk_base_off(b, st)
                if (not al_truthy(is_stk)):
                    return ""
                else:
                    lo = al_wrap((boff + off))
                    hi = al_wrap((lo + w))
                    if al_truthy(xav_us_hit_p(u, lo, hi)):
                        return (fn_name + "@" + str(idx) + ": read of unwritten stack bytes [" + str(lo) + ".." + str(hi) + ")")
                    else:
                        return ""
        else:
            return ""

# Proven upper bound `N >= 0` of staged-array count GPR `r` (from `ubnds`/`um` and non-negative `consts <= 65536`),
# or `-1` when `r` has no proven bound.
# local
def xav_a64_staged_max_cnt(st: list[Any], r: int) -> int:
    has_u = al_bool((not al_num_eq((al_at(st, 7) & xav_bit(r)), 0)))
    u1 = (al_wrap(((al_at(st, 6)).get(r) - 1)) if al_truthy(has_u) else -1)
    has_c = (
        al_bool((r in al_at(st, 13))) and
        (al_bool(((al_at(st, 13)).get(r) >= 0)) and al_bool(((al_at(st, 13)).get(r) <= 65536)))
    )
    u2 = ((al_at(st, 13)).get(r) if al_truthy(has_c) else -1)
    if (al_truthy(has_u) and al_truthy(has_c)):
        if (u1 < u2):
            return u1
        else:
            return u2
    elif al_truthy(has_u):
        return u1
    elif al_truthy(has_c):
        return u2
    else:
        return -1

# Check the AArch64 staged-argument array `(cnt-reg = argc, base-reg = argv)` for variadic `rt_b_*` (`x0, x1`) and
# `rt_call_clo` (`x1, x2`): `cnt-reg` must be non-pointer and live (not call-clobbered-dead) with a proven upper bound
# `N`; when `N > 0`, `base-reg` must be an aligned own-frame stack pointer whose entire `[boff, boff + 8*N)` footprint
# lies within `[sp, lim)`, avoids saved `x9`/`x30`, holds only written bytes (`us`) and contains no dead spill
# (`eslots` bits 4 or 8). "" or why.
def xav_a64_staged_window_err(st: list[Any], cnt_reg: int, base_reg: int, tgt: str, fn_name: str, idx: int) -> str:
    pm = (xav_a64_all_ptr_mask(st) | al_at(st, 33))
    max_cnt = xav_a64_staged_max_cnt(st, cnt_reg)
    if (not al_num_eq((pm & xav_bit(cnt_reg)), 0)):
        return (fn_name + "@" + str(idx) + ": frame/stack/TC pointer passed as staged-array count in x" + str(cnt_reg) + " to " + tgt)
    elif (max_cnt < 0):
        return (fn_name + "@" + str(idx) + ": staged-array count in x" + str(cnt_reg) + " has no proven upper bound for " + tgt)
    elif (max_cnt <= 0):
        return ""
    else:
        is_stk, boff = xav_a64_stk_base_off(base_reg, st)
        if (not al_truthy(is_stk)):
            return (fn_name + "@" + str(idx) + ": staged-array base in x" + str(base_reg) + " is not a tracked own-stack pointer for " + tgt)
        else:
            end = al_wrap((boff + al_wrap((8 * max_cnt))))
            lim = (al_at(st, 3) if (al_truthy(al_at(st, 1)) or al_truthy(al_at(st, 2))) else 0)
            x9s = al_at(st, 21)
            if (not al_num_eq((boff & 7), 0)):
                return (fn_name + "@" + str(idx) + ": staged-array base [" + str(boff) + "] is not 8-byte aligned for " + tgt)
            elif (boff < al_at(st, 0)):
                return (fn_name + "@" + str(idx) + ": staged-array base [" + str(boff) + "] below allocated stack sp for " + tgt)
            elif (end > lim):
                return (fn_name + "@" + str(idx) + ": staged-array footprint [" + str(boff) + ".." + str(end) + ") overlaps saved x29/x30 or caller frame for " + tgt)
            elif ((x9s < 0) and (boff < al_wrap((x9s + 16))) and (end > x9s)):
                return (fn_name + "@" + str(idx) + ": staged-array footprint [" + str(boff) + ".." + str(end) + ") overlaps saved x9/x30 spill for " + tgt)
            elif al_truthy(xav_us_hit_p(al_at(st, 32), boff, end)):
                return (fn_name + "@" + str(idx) + ": staged-array footprint [" + str(boff) + ".." + str(end) + ") contains unwritten stack bytes for " + tgt)
            elif al_truthy(xav_a64_word_bit_overlap_p(al_at(st, 23), boff, end, 12)):
                return (fn_name + "@" + str(idx) + ": staged-array footprint [" + str(boff) + ".." + str(end) + ") contains dead scratch spill for " + tgt)
            else:
                return ""

# Format the diagnostic for passing a pointer or call-clobbered dead register in `bad` (`x0..x30`) to `tgt`.
# local
def xav_a64_arg_bad_msg(bad: int, pm_ptr: int, tgt: str, fn_name: str, idx: int) -> str:
    r = xav_first_bit_loop(bad, 0)
    return (fn_name + "@" + str(idx) + ": " + (
        "frame/stack/TC pointer passed in x"
        if (not al_num_eq((pm_ptr & xav_bit(r)), 0))
        else "call-clobbered dead register passed in x"
    ) + str(r) + " to " + tgt)

# Check argument pointer and call-clobbered-dead provenance for direct `rt_*` and user calls/tail branches on AArch64:
# enforces staged-array windows on variadic `rt_b_*` and `rt_call_clo`, verified catch-top on `rt_arena_unwind_to`, and
# rejects frame/stack/TC/catch pointers or call-clobbered dead values in active argument GPRs of fixed-arity `rt_*`
# helpers and user callees (`ctx` holds `(vec arg-masks raw-mv-map cfgm)`). "" or why.
# local
def xav_a64_rt_arg_err(tgt: str, st: list[Any], ctx: list[Any], fn_name: str, idx: int) -> str:
    pm_ptr = xav_a64_all_ptr_mask(st)
    pm = (pm_ptr | (al_at(st, 33) & 2147483647))
    pm8 = (pm & 255)
    if (not al_truthy(xav_str_starts_with_p(tgt, "rt_"))):
        pe = (
            ""
            if al_num_eq(pm8, 0)
            else (
                lambda am:
                    (
                        lambda rmv_m:
                            (
                                lambda cfgm:
                                    (
                                        lambda t2_pm:
                                            (
                                                lambda has_t2:
                                                    (
                                                        lambda pm_cap:
                                                            (
                                                                lambda need:
                                                                    (
                                                                        lambda bad:
                                                                            ("" if al_num_eq(bad, 0) else xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx))
                                                                    )((pm8 & need))
                                                            )((pm_cap if (al_truthy(has_t2) and (not (rmv_m is None)) and (tgt in rmv_m)) else ((am.get(tgt) & pm_cap) if ((not (am is None)) and (tgt in am)) else ((0 if al_num_eq((pm8 & pm_cap), 0) else (xav_a64_arg_mask_for(tgt, cfgm) & pm_cap)) if ((am is None) and (not (cfgm is None)) and (tgt in cfgm)) else pm_cap))))
                                                    )((t2_pm.get(tgt) if al_truthy(has_t2) else 255))
                                            )((al_bool((not (t2_pm is None))) and al_bool((tgt in t2_pm))))
                                    )(al_at(ctx, 5))
                            )(al_at(ctx, 2))
                    )(al_at(ctx, 1))
            )(al_at(ctx, 0))
        )
        if al_equal(pe, ""):
            return xav_a64_sa_param_store_err(tgt, st, ctx, fn_name, idx)
        else:
            return pe
    elif al_equal(tgt, "rt_call_clo"):
        we = xav_a64_staged_window_err(st, 1, 2, tgt, fn_name, idx)
        if (not al_equal(we, "")):
            return we
        elif (not al_num_eq((pm8 & 1), 0)):
            return xav_a64_arg_bad_msg(1, pm_ptr, tgt, fn_name, idx)
        else:
            return xav_a64_sa_ind_disp_err(tgt, st, ctx, 1, 2, 0, fn_name, idx)
    elif al_truthy(xav_rt_variadic_name_p(tgt)):
        we = xav_a64_staged_window_err(st, 0, 1, tgt, fn_name, idx)
        if (al_equal(we, "") and (al_equal(tgt, "rt_b_funcall") or al_equal(tgt, "rt_b_apply"))):
            return xav_a64_sa_ind_disp_err(tgt, st, ctx, 0, 1, 1, fn_name, idx)
        else:
            return we
    elif al_equal(tgt, "rt_arena_unwind_to"):
        if ((not al_num_eq((al_at(st, 20) & 2), 0)) and (not al_num_eq((al_at(st, 17) & 2), 0))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": rt_arena_unwind_to called without verified non-null catch top in x1")
    elif al_equal(tgt, "rt_alloc_clo"):
        bad = (pm8 & 15)
        if al_num_eq(bad, 0):
            return ""
        else:
            return xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx)
    elif al_equal(tgt, "rt_tail_guard_chk"):
        bad = (pm & 2049)
        if al_num_eq(bad, 0):
            return ""
        else:
            return xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx)
    elif al_num_eq(pm8, 0):
        return ""
    elif al_equal(tgt, "rt_err_i64_val"):
        if al_num_eq((pm8 & 1), 0):
            return ""
        else:
            return xav_a64_arg_bad_msg(1, pm_ptr, tgt, fn_name, idx)
    elif (al_equal(tgt, "rt_tail_guard") or
        al_equal(tgt, "rt_unwind_return") or
        al_truthy(xav_a64_trap_lbl_p(tgt))):
        return ""
    else:
        ar = xav_amir_rt_arity(tgt)
        bad = (0 if (ar <= 0) else (pm8 & al_wrap((al_wrap((1 << (ar & 63))) - 1))))
        if al_num_eq(bad, 0):
            return ""
        else:
            return xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx)

# True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives a closure-eligible target: x0 eligible
# (kind 1), or for the variadic kind 2 either argc x0 = 0 or `argv[0]` (x1 an exact stack pointer) an eligible word.
# local
def xav_a64_clo_elig_ok_p(k: int, st: list[Any]) -> bool:
    if al_num_eq(k, 1):
        return xav_a64_elig_reg_p(0, al_at(st, 22))
    else:
        return (
            (al_bool((0 in al_at(st, 13))) and al_bool(al_num_eq((al_at(st, 13)).get(0), 0))) or
            (
                al_bool((1 in al_at(st, 15))) and
                al_bool(al_num_eq((al_map_get_or(al_at(st, 23), (al_at(st, 15)).get(1), 0) & 1), 1))
            )
        )

# True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives both a verified closure and a valid
# staged-array window (used for `rt_tail_guard` targets).
def xav_a64_clo_disp_ok_p(k: int, st: list[Any]) -> bool:
    return (
        (
            (
                al_bool(al_num_eq(((xav_a64_all_ptr_mask(st) | al_at(st, 33)) & 1), 0)) and
                al_equal(xav_a64_staged_window_err(st, 1, 2, "rt_call_clo", "", 0), "")
            )
            if al_num_eq(k, 1)
            else al_equal(xav_a64_staged_window_err(st, 0, 1, "rt_b_funcall", "", 0), "")
        )
        if al_truthy(xav_a64_clo_elig_ok_p(k, st))
        else None
    )

# Check `x0..x7` and guard-kind `x11` forwarded through a verified `rt_tail_guard` transfer (closure code word in `x10`
# checks the guarded closure's arity mask; direct function entry in `x10` checks that callee's argument mask). "" or why.
# local
def xav_a64_tg_arg_err(st: list[Any], ctx: list[Any], m10: int, fn_name: str, idx: int) -> str:
    pm_ptr = xav_a64_all_ptr_mask(st)
    pm = (pm_ptr | (al_at(st, 33) & 2147483647))
    pm8 = (pm & 255)
    if (not al_num_eq((pm & 2048), 0)):
        return xav_a64_arg_bad_msg(2048, pm_ptr, "rt_tail_guard", fn_name, idx)
    elif al_num_eq(m10, xav_a64_disp_mark(1)):
        return xav_a64_sa_ind_disp_err("rt_call_clo", st, ctx, 1, 2, 0, fn_name, idx)
    elif al_num_eq(m10, xav_a64_disp_mark(2)):
        return xav_a64_sa_ind_disp_err("rt_b_funcall", st, ctx, 0, 1, 1, fn_name, idx)
    elif ((not al_num_eq((al_at(st, 12) & xav_bit(10)), 0)) and
        (not al_num_eq((al_at(st, 11) & xav_bit(9)), 0)) and
        al_truthy(xav_a64_env_wr_p(st, 10))):
        am = (
            xav_env_a_clo_use(al_at(ctx, 3), al_wrap((idx - 1)), 32, 10, True)
            if ((not al_num_eq(pm8, 0)) or (not al_num_eq(al_at(al_at(ctx, 9), 4), 0)))
            else 0
        )
        bad = (pm8 & am)
        if (not al_num_eq(bad, 0)):
            return xav_a64_arg_bad_msg(bad, pm_ptr, "rt_tail_guard", fn_name, idx)
        else:
            return xav_a64_sa_ind_store_err(st, ctx, am, fn_name, idx, "rt_tail_guard")
    else:
        tg = (
            None
            if (al_at(ctx, 3) is None)
            else xav_a64_blk_reg_src(al_at(ctx, 3), al_wrap((idx - 1)), 10, 256, True)
        )
        if stringp(tg):
            return xav_a64_rt_arg_err(tg, st, ctx, fn_name, idx)
        elif (not al_num_eq(pm8, 0)):
            return xav_a64_arg_bad_msg(pm8, pm_ptr, "rt_tail_guard", fn_name, idx)
        else:
            return xav_a64_sa_ind_store_err(st, ctx, 255, fn_name, idx, "rt_tail_guard")

# Check a direct call or tail branch to a runtime routine or closure/environment sink (A7 + staged-array + pointer args).
def xav_a64_sink_err(tgt, st: list[Any], fn_entries: XaiStrSet, ctx: list[Any], fn_name: str, idx: int) -> str:
    consts = al_at(st, 13)
    if (not stringp(tgt)):
        return ""
    elif (al_truthy(xav_a64_env_fn_p(tgt, fn_entries)) and
        (not (al_equal(tgt, fn_name) and al_truthy(xav_a64_env_en_p(st))))):
        return (fn_name + "@" + str(idx) + ": function " + tgt + " reads x9 as its closure environment but is entered " + xav_a64_env_entry_why(st, al_equal(tgt, fn_name)))
    elif (al_equal(tgt, "rt_tail_guard") and
        al_num_eq(al_map_get_or(consts, 10, 0), xav_a64_env_entry_mark()) and
        al_truthy(xav_a64_env_x9_ok_p(st))):
        return (fn_name + "@" + str(idx) + ": rt_tail_guard target x10 is the entry of another function that reads x9 as its closure" + " environment, entered directly, not through the code word of its own closure")
    elif (xav_a64_clo_disp_kind(tgt) > 0):
        if (not al_truthy(xav_a64_clo_elig_ok_p(xav_a64_clo_disp_kind(tgt), st))):
            return (fn_name + "@" + str(idx) + ": closure dispatcher " + tgt + " called with an unverified closure value in " + ("x0" if al_num_eq(xav_a64_clo_disp_kind(tgt), 1) else "argv[0]"))
        else:
            return xav_a64_rt_arg_err(tgt, st, ctx, fn_name, idx)
    elif al_equal(tgt, "rt_alloc_clo"):
        ae = xav_a64_rt_arg_err(tgt, st, ctx, fn_name, idx)
        if (not al_equal(ae, "")):
            return ae
        elif ((0 in consts) and
            (al_num_eq(consts.get(0), xav_a64_fn_entry_mark()) or
                al_num_eq(consts.get(0), xav_a64_env_entry_mark()) or
                al_num_eq(consts.get(0), xav_a64_self_entry_mark()))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": rt_alloc_clo code pointer x0 is not a verified function entry")
    elif (al_equal(tgt, "rt_tail_guard") and
        (not al_num_eq((al_at(st, 12) & xav_bit(10)), 0)) and
        (not al_num_eq((al_at(st, 11) & xav_bit(9)), 0)) and
        (not al_truthy(xav_a64_env_wr_p(st, 10)))):
        return (fn_name + "@" + str(idx) + ": rt_tail_guard through x10 with the code word of a guarded closure other than the" + " closure environment x9 (mixed closure code word and environment)")
    elif al_equal(tgt, "rt_tail_guard"):
        m10 = al_map_get_or(consts, 10, 0)
        if (((not al_num_eq((al_at(st, 12) & xav_bit(10)), 0)) and
                (not al_num_eq((al_at(st, 11) & xav_bit(9)), 0)) and
                al_truthy(xav_a64_env_wr_p(st, 10))) or
            al_num_eq(m10, xav_a64_fn_entry_mark()) or
            (al_num_eq(m10, xav_a64_self_entry_mark()) and al_truthy(xav_a64_env_en_p(st))) or
            (al_num_eq(m10, xav_a64_disp_mark(1)) and al_truthy(xav_a64_clo_disp_ok_p(1, st))) or
            (al_num_eq(m10, xav_a64_disp_mark(2)) and al_truthy(xav_a64_clo_disp_ok_p(2, st)))):
            return xav_a64_tg_arg_err(st, ctx, m10, fn_name, idx)
        else:
            return (fn_name + "@" + str(idx) + ": rt_tail_guard target x10 is not a verified closure code word or function entry")
    else:
        return xav_a64_rt_arg_err(tgt, st, ctx, fn_name, idx)

# True when `ins` is a whole-word GPR store (`str-x`, `stur-x`, `stp-off`) whose stored reg(s) hit `cd-m` and target
# an own aligned stack word inside `[sp, lim)`.
def xav_a64_cd_own_spill_p(ins: list[Any], st: list[Any]) -> bool:
    op = head(ins)
    return (
        (
            (
                lambda is_st, sb, lo, hi:
                    (
                        (
                            (
                                lambda is_stk, boff:
                                    (
                                        lambda elo, ehi, lim:
                                            (
                                                (
                                                    al_bool(al_num_eq((elo & 7), 0)) and
                                                    (al_bool((elo >= al_at(st, 0))) and al_bool((ehi <= lim)))
                                                )
                                                if al_truthy(is_stk)
                                                else None
                                            )
                                    )(al_wrap((boff + lo)), al_wrap((boff + hi)), (al_at(st, 3) if (al_truthy(al_at(st, 1)) or al_truthy(al_at(st, 2))) else 0))
                            )(*(xav_a64_stk_base_off(sb, st)))
                            if al_truthy(fixnump(sb))
                            else None
                        )
                        if al_truthy(is_st)
                        else None
                    )
            )(*(xav_a64_store_span(ins)))
            if al_truthy((
                lambda cd, r1:
                    (
                        (
                            al_bool((r1 >= 0)) and
                            (al_bool((r1 < 31)) and al_bool((not al_num_eq((cd & xav_bit(r1)), 0))))
                        ) or
                        (
                            al_eq(op, sym("stp-off")) and
                            (
                                al_bool((xav_i2(ins) >= 0)) and
                                (al_bool((xav_i2(ins) < 31)) and al_bool((not al_num_eq((cd & xav_bit(xav_i2(ins))), 0))))
                            )
                        )
                    )
            )(al_at(st, 33), xav_i1(ins)))
            else None
        )
        if (al_eq(op, sym("str-x")) or al_eq(op, sym("stur-x")) or al_eq(op, sym("stp-off")))
        else None
    )

# Mark the own-stack words of a `cd`-dead whole-word GPR store with `eslots` bit 8 and set sticky bit 31 in `cd-m`.
# local
def xav_a64_mark_cd_own(ins: list[Any], st: list[Any], nst: list[Any]) -> list[Any]:
    _s, sb, lo, _hi = xav_a64_store_span(ins)
    _k, boff = xav_a64_stk_base_off(sb, st)
    cd = al_at(st, 33)
    w0 = al_wrap((boff + lo))
    es0 = al_at(nst, 23)
    r1 = xav_i1(ins)
    es1 = (
        map_put(es0, w0, (al_map_get_or(es0, w0, 0) | 8))
        if ((r1 < 31) and (not al_num_eq((cd & xav_bit(r1)), 0)))
        else es0
    )
    es2 = (
        map_put(es1, al_wrap((w0 + 8)), (al_map_get_or(es1, al_wrap((w0 + 8)), 0) | 8))
        if (al_eq(head(ins), sym("stp-off")) and
            (xav_i2(ins) < 31) and
            (not al_num_eq((cd & xav_bit(xav_i2(ins))), 0)))
        else es1
    )
    if al_eq(es2, es0):
        return nst
    else:
        return map_put(map_put(nst, 23, es2), 33, (al_at(nst, 33) | 2147483648))

# Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer or call-clobbered dead register
# into unchecked memory (dead scratch or `cd`-dead registers may only be spilled whole to an own aligned stack word).
def xav_a64_check_ptr_escape(ins: list[Any], st: list[Any], base: int, lo: int, fn_name: str, idx: int) -> str:
    op = head(ins)
    vrm = (lambda __xar_k: (xav_a64_reg_bit(xav_i2(ins), None) if al_equal(__xar_k, sym("casal-x")) or al_equal(__xar_k, sym("casal-w")) or al_equal(__xar_k, sym("casal-h")) or al_equal(__xar_k, sym("casal-b")) else xav_a64_gpr_val_read_mask(ins)))(op)
    pm = xav_a64_all_ptr_mask(st)
    esc = (vrm & pm)
    cd_esc = (vrm & al_at(st, 33))
    if (al_num_eq(esc, 0) and al_num_eq(cd_esc, 0)):
        return ""
    elif (al_num_eq(esc, 0) and
        (al_truthy(xav_a64_cd_stp_pre_p(ins)) or al_truthy(xav_a64_cd_own_spill_p(ins, st)))):
        return ""
    elif al_num_eq(esc, 0):
        return (fn_name + "@" + str(idx) + ": forbidden store of call-clobbered dead register to memory")
    else:
        tc_ptrs = al_at(st, 14)
        crec_m = al_at(st, 19)
        is_tc = (al_bool(al_num_eq(base, 28)) or al_bool((base in tc_ptrs)))
        tc_off = (al_wrap(((0 if al_num_eq(base, 28) else tc_ptrs.get(base)) + lo)) if al_truthy(is_tc) else -1)
        is_crec = (
            True
            if ((base < 31) and (not al_num_eq((crec_m & xav_bit(base)), 0)))
            else ((al_bool((tc_off >= 8704)) and al_bool((tc_off <= 8728))) if al_truthy(is_tc) else None)
        )
        if (al_eq(head(ins), sym("stp-pre")) and al_equal(ins, [sym("stp-pre"), 29, 30, 31, -2])):
            return ""
        elif (al_eq(head(ins), sym("stp-pre")) and
            al_equal(ins, [sym("stp-pre"), 9, 30, 31, -2]) and
            (not al_num_eq((al_at(st, 20) & 2), 0))):
            return ""
        elif (al_eq(op, sym("str-x")) and
            al_truthy(is_tc) and
            al_num_eq(tc_off, 224) and
            ((xav_i1(ins) in al_at(st, 15)) or
                al_num_eq(xav_i1(ins), 29) or
                al_truthy(xav_a64_unk_ptr_reg_p(xav_i1(ins), st)))):
            return ""
        elif (al_eq(op, sym("str-x")) and
            al_truthy(is_tc) and
            al_num_eq(tc_off, 208) and
            ((not al_num_eq(((crec_m | al_at(st, 17)) & xav_bit(xav_i1(ins))), 0)) or
                ((xav_i1(ins) in tc_ptrs) and al_num_eq(tc_ptrs.get(xav_i1(ins)), 8704)))):
            return ""
        elif (al_eq(op, sym("str-x")) and
            al_truthy(is_crec) and
            ((al_num_eq(lo, 0) and (not al_num_eq((al_at(st, 17) & xav_bit(xav_i1(ins))), 0))) or
                (al_num_eq(lo, 8) and al_num_eq(xav_i1(ins), 29)) or
                (al_num_eq(lo, 16) and (xav_i1(ins) in al_at(st, 15))))):
            return ""
        elif al_truthy(xav_a64_dead_spill_p(ins, st)):
            return ""
        elif (al_eq(op, sym("stp-off")) and
            al_truthy(is_crec) and
            ((al_num_eq(lo, 0) and
                    al_num_eq(xav_i2(ins), 29) and
                    (not al_num_eq((al_at(st, 17) & xav_bit(xav_i1(ins))), 0))) or
                (al_num_eq(lo, 16) and
                    (xav_i1(ins) in al_at(st, 15)) and
                    (xav_i2(ins) in al_at(st, 13)) and
                    al_num_eq((al_at(st, 13)).get(xav_i2(ins)), xav_a64_code_lbl_mark())))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": forbidden store escaping TC/frame/stack pointer to memory")

# True when `ins` is one of the 4 `h.catch-ret` `rt_arena_unwind_to` stack pushes saving `x0..x7` (`stp-pre r r+1 31 -2`).
def xav_a64_cd_stp_pre_p(ins: list[Any]) -> bool:
    return (
        al_eq(head(ins), sym("stp-pre")) and
        (
            al_equal(xav_i3(ins), 31) and
            (
                al_equal(xav_i4(ins), -2) and
                (
                    (al_equal(xav_i1(ins), 0) and al_equal(xav_i2(ins), 1)) or
                    (
                        (al_equal(xav_i1(ins), 2) and al_equal(xav_i2(ins), 3)) or
                        (
                            (al_equal(xav_i1(ins), 4) and al_equal(xav_i2(ins), 5)) or
                            (al_equal(xav_i1(ins), 6) and al_equal(xav_i2(ins), 7))
                        )
                    )
                )
            )
        )
    )

# Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, `unk-m`, `sa-m`, or `cd-m`
# for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, non-x28 MV stores, and pointer escape.
def xav_a64_check_store(ins: list[Any], st: list[Any], strict_p: bool, fn_name: str, idx: int, in_pat: bool, raw_mv_p: bool) -> str:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("lbl")) or al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")):
        return ""
    else:
        tc_ptrs = al_at(st, 14)
        stk_ptrs = al_at(st, 15)
        unk_m = al_at(st, 16)
        crec_m = al_at(st, 19)
        dbase = xav_a64_dyn_store_base(ins)
        didx = (xav_a64_dyn_index(ins) if (dbase >= 0) else -1)
        sa_raw = al_at(st, 25)
        sa_all = (0 if al_num_eq(sa_raw, 0) else ((sa_raw & 1073741823) | (sa_raw >> 30)))
        if ((didx >= 0) and (didx < 31) and (not al_num_eq((sa_all & xav_bit(didx)), 0))):
            return (fn_name + "@" + str(idx) + ": forbidden store through static code/data label address x" + str(didx))
        elif ((didx >= 0) and (didx < 31) and (not al_num_eq((al_at(st, 33) & xav_bit(didx)), 0))):
            return (fn_name + "@" + str(idx) + ": forbidden store through call-clobbered dead register x" + str(didx))
        elif ((didx >= 0) and (didx < 31) and al_truthy(xav_a64_frame_ptr_reg_p(didx, st))):
            return (fn_name + "@" + str(idx) + ": forbidden indexed store with frame/stack/TC index x" + str(didx))
        elif (dbase >= 0):
            if ((dbase < 31) and (not al_num_eq((sa_all & xav_bit(dbase)), 0))):
                return (fn_name + "@" + str(idx) + ": forbidden store through static code/data label address x" + str(dbase))
            elif ((dbase < 31) and (not al_num_eq((al_at(st, 33) & xav_bit(dbase)), 0))):
                return (fn_name + "@" + str(idx) + ": forbidden store through call-clobbered dead register x" + str(dbase))
            elif (al_num_eq(dbase, 31) or al_truthy(xav_a64_frame_ptr_reg_p(dbase, st))):
                return (fn_name + "@" + str(idx) + ": forbidden indexed/atomic store through frame/stack/TC base x" + str(dbase))
            else:
                return xav_a64_check_ptr_escape(ins, st, dbase, 0, fn_name, idx)
        else:
            is_st, base, lo, hi = xav_a64_store_span(ins)
            if (not al_truthy(is_st)):
                return ""
            elif ((base >= 0) and (base < 31) and (not al_num_eq((sa_all & xav_bit(base)), 0))):
                return (fn_name + "@" + str(idx) + ": forbidden store through static code/data label address x" + str(base))
            else:
                e_esc = xav_a64_check_ptr_escape(ins, st, base, lo, fn_name, idx)
                if (not al_equal(e_esc, "")):
                    return e_esc
                elif (al_eq(op, sym("stp-pre")) and al_equal(ins, [sym("stp-pre"), 29, 30, 31, -2])):
                    return ""
                elif (al_eq(op, sym("stp-pre")) and al_num_eq(base, 31)):
                    nsp = al_wrap((al_at(st, 0) + lo))
                    lim = (al_at(st, 3) if (al_truthy(al_at(st, 1)) or al_truthy(al_at(st, 2))) else 0)
                    if ((lo < 0) and al_num_eq((nsp & 15), 0) and (al_wrap((nsp + 16)) <= lim)):
                        return ""
                    else:
                        return (fn_name + "@" + str(idx) + ": unbalanced or out-of-frame stp-pre on sp")
                elif (al_num_eq(base, 31) or al_num_eq(base, 29) or (base in stk_ptrs)):
                    if (al_num_eq(base, 29) and (not al_truthy(al_at(st, 1)))):
                        return (fn_name + "@" + str(idx) + ": store through x29 in unframed function")
                    else:
                        okb, boff = xav_a64_stk_base_off(base, st)
                        elo = al_wrap((boff + lo))
                        ehi = al_wrap((boff + hi))
                        lim = (al_at(st, 3) if (al_truthy(al_at(st, 1)) or al_truthy(al_at(st, 2))) else 0)
                        if (al_num_eq(base, 31) and (not al_num_eq((al_at(st, 0) & 15), 0))):
                            return (fn_name + "@" + str(idx) + ": unaligned stack pointer sp on sp-relative store")
                        elif (elo < al_at(st, 0)):
                            return (fn_name + "@" + str(idx) + ": write below stack pointer sp at offset " + str(elo))
                        elif (ehi > lim):
                            return (fn_name + "@" + str(idx) + ": store overwrites saved x29/x30 or caller frame")
                        else:
                            return ""
                elif (al_num_eq(base, 28) or (base in tc_ptrs)):
                    boff = (0 if al_num_eq(base, 28) else tc_ptrs.get(base))
                    elo = al_wrap((boff + lo))
                    ehi = al_wrap((boff + hi))
                    if ((not al_num_eq(base, 28)) and (elo < 232) and (ehi > 216)):
                        return (fn_name + "@" + str(idx) + ": forbidden MV count/marker store through non-x28 TC copy [x28 + " + str(elo) + "]")
                    elif (al_truthy(raw_mv_p) and (not al_num_eq(base, 28)) and (elo < 264) and (ehi > 216)):
                        return (fn_name + "@" + str(idx) + ": raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + " + str(elo) + "]")
                    elif ((elo < 232) and (ehi > 216) and (not (al_eq(op, sym("str-x")) or al_eq(op, sym("stur-x"))))):
                        return (fn_name + "@" + str(idx) + ": forbidden non-qword-GPR store to MV count/marker [x28 + " + str(elo) + "]")
                    elif (not al_truthy(xav_a64_tc_store_span_ok_p(elo, ehi, strict_p))):
                        return (fn_name + "@" + str(idx) + ": forbidden write to private TC slot [x28 + " + str(elo) + "]")
                    elif ((elo < 336) and (ehi > 328) and (not al_truthy(xav_a64_fuel_store_ok_p(ins, st, elo)))):
                        return (fn_name + "@" + str(idx) + ": sandbox fuel [x28 + 328] written with a value that is not the current" + " fuel minus a positive immediate")
                    elif ((elo < 8736) and
                        (ehi > 8704) and
                        (not al_truthy(xav_a64_crec_store_ok_p(ins, al_wrap((elo - 8704)), st)))):
                        return (fn_name + "@" + str(idx) + ": unverified catch record field store at [x28 + " + str(elo) + "]")
                    elif ((elo < 8736) and (ehi > 8704) and (not al_truthy(in_pat))):
                        return (fn_name + "@" + str(idx) + ": catch record field store outside the verified catch-enter sequence")
                    elif ((elo < 216) and
                        (ehi > 208) and
                        ((not al_num_eq(elo, 208)) or
                            (not al_num_eq(ehi, 216)) or
                            (not al_truthy(xav_a64_catch_top_src_ok_p(ins, st))))):
                        return (fn_name + "@" + str(idx) + ": catch top [x28 + 208] set to an unverified catch record")
                    elif (al_num_eq(elo, 208) and
                        (not al_truthy(in_pat)) and
                        al_truthy(xav_a64_crec_install_src_p(xav_i1(ins), st))):
                        return (fn_name + "@" + str(idx) + ": catch record installed outside the verified catch-enter sequence")
                    else:
                        return ""
                elif ((base < 31) and (not al_num_eq((crec_m & xav_bit(base)), 0))):
                    if (not al_truthy(xav_a64_crec_store_ok_p(ins, lo, st))):
                        return (fn_name + "@" + str(idx) + ": unverified catch record field store at offset " + str(lo))
                    elif (not al_truthy(in_pat)):
                        return (fn_name + "@" + str(idx) + ": catch record field store outside the verified catch-enter sequence")
                    else:
                        return ""
                elif ((base < 31) and
                    (al_num_eq(base, 30) or
                        (not al_num_eq(((unk_m | (al_at(st, 17) | al_at(st, 18))) & xav_bit(base)), 0)))):
                    return (fn_name + "@" + str(idx) + ": store through unknown-offset frame/TC pointer x" + str(base))
                elif ((base >= 0) and (base < 31) and (not al_num_eq((al_at(st, 33) & xav_bit(base)), 0))):
                    return (fn_name + "@" + str(idx) + ": forbidden store through call-clobbered dead register x" + str(base))
                else:
                    return ""

# Reject any memory load whose base or index register is call-clobbered-dead (`cd-m`, slot 33) or any FP/SIMD load
# reading a stack word holding a spilled call-clobbered-dead register (`eslots` bit 8; sticky bit 31 in `cd-m`).
# local
def xav_a64_cd_load_err(ins: list[Any], st: list[Any], fn_name: str, idx: int) -> str:
    cd = al_at(st, 33)
    if al_num_eq(cd, 0):
        return ""
    else:
        op = head(ins)
        w = xav_a64_load_width(op)
        if al_num_eq(w, 0):
            return ""
        else:
            di = xav_a64_dyn_index(ins)
            b = (
                xav_i3(ins)
                if ((di < 0) and
                    (al_eq(op, sym("ldp-off")) or
                        al_eq(op, sym("ldp-post")) or
                        al_eq(op, sym("ldp-d-off")) or
                        al_eq(op, sym("ldp-q-off"))))
                else xav_i2(ins)
            )
            if ((b >= 0) and (b < 31) and (not al_num_eq((cd & xav_bit(b)), 0))):
                return (fn_name + "@" + str(idx) + ": memory load through call-clobbered dead register x" + str(b))
            elif ((di >= 0) and (di < 31) and (not al_num_eq((cd & xav_bit(di)), 0))):
                return (fn_name + "@" + str(idx) + ": memory load through call-clobbered dead index register x" + str(di))
            elif ((di < 0) and (not al_num_eq((cd & 2147483648), 0)) and al_truthy(xav_a64_fp_load_op_p(op))):
                is_stk, boff = xav_a64_stk_base_off(b, st)
                lo = al_wrap((boff + xav_a64_load_off(ins)))
                if (al_truthy(is_stk) and
                    al_truthy(xav_a64_word_bit_overlap_p(al_at(st, 23), lo, al_wrap((lo + w)), 8))):
                    return (fn_name + "@" + str(idx) + ": call-clobbered dead register escapes into an FP/SIMD register")
                else:
                    return ""
            else:
                return ""

# Advance the AArch64 call-clobbered-dead GPR mask (state slot 33, `cd-m`, mirroring x86-64 slot 13; bit 31 is a
# sticky marker that some `eslots` word holds a bit-8 `cd-m` spill): on `bl`/`blr`, EVERY caller-saved `x0..x15` is
# marked dead unless overwritten by a guaranteed return lane (`x0`, except void `rt_arena_enter`/`rt_arena_unwind_to`,
# plus AIR-L bound and `ret`-verified `raw-mv` GPR return lanes `rmv-m`), while callee-saved `cd-m` bits and bit 31 survive.
def xav_a64_step_cd(ins: list[Any], st: list[Any], wmask: int, rmv_m: XaiStrIntMap) -> int:
    op = head(ins)
    cd0 = al_at(st, 33)
    if (al_eq(op, sym("bl")) or al_eq(op, sym("blr"))):
        cd_hi = ((cd0 & 2147483648) | (cd0 & (262143 ^ 2147483647)))
        tgt = (xav_i1(ins) if al_eq(op, sym("bl")) else None)
        ret_m = (1 if (not stringp(tgt)) else (0 if (al_equal(tgt, "rt_arena_enter") or al_equal(tgt, "rt_arena_unwind_to")) else (rmv_m.get(tgt) if (tgt in rmv_m) else 1)))
        cd_lo = (65535 & (ret_m ^ 65535))
        return (cd_hi | cd_lo)
    elif al_num_eq(cd0, 0):
        return 0
    elif al_num_eq((wmask & 2147483647), 0):
        return cd0
    else:
        sp_bit = (cd0 & 2147483648)
        cd_gpr = (cd0 & 2147483647)
        cd_keep = (sp_bit | (cd_gpr & (wmask ^ 2147483647)))
        if al_num_eq(sp_bit, 0):
            __xar_case_k = op
            if al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("ldp-post")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")):
                return cd_keep
            elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")):
                s = xav_i2(ins)
                if ((s >= 0) and (s < 31) and (not al_num_eq((cd_gpr & xav_bit(s)), 0))):
                    return (cd_keep | (wmask & 2147483647))
                else:
                    return cd_keep
            elif al_equal(__xar_case_k, sym("movk")):
                s = xav_i1(ins)
                if ((s >= 0) and (s < 31) and (not al_num_eq((cd_gpr & xav_bit(s)), 0))):
                    return (cd_keep | (wmask & 2147483647))
                else:
                    return cd_keep
            elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("mul")):
                s1 = xav_i2(ins)
                s2 = xav_i3(ins)
                if ((al_eq(op, sym("eor-r")) or al_eq(op, sym("sub-r"))) and al_equal(s1, s2)):
                    return cd_keep
                elif (((s1 >= 0) and (s1 < 31) and (not al_num_eq((cd_gpr & xav_bit(s1)), 0))) or
                    ((s2 >= 0) and (s2 < 31) and (not al_num_eq((cd_gpr & xav_bit(s2)), 0)))):
                    return (cd_keep | (wmask & 2147483647))
                else:
                    return cd_keep
            else:
                if (not al_num_eq((xav_a64_gpr_val_read_mask(ins) & cd_gpr), 0)):
                    return (cd_keep | (wmask & 2147483647))
                else:
                    return cd_keep
        elif (al_eq(op, sym("ldp-post")) or al_eq(op, sym("ldp-off"))):
            is_stk, boff = xav_a64_stk_base_off(xav_i3(ins), st)
            if (not al_truthy(is_stk)):
                return cd_keep
            else:
                es = al_at(st, 23)
                lo = al_wrap((boff + (al_wrap((8 * xav_i4(ins))) if al_eq(op, sym("ldp-off")) else 0)))
                r1 = xav_i1(ins)
                r2 = xav_i2(ins)
                b1 = (
                    xav_bit(r1)
                    if ((r1 >= 0) and
                        (r1 < 31) and
                        al_truthy(xav_a64_word_bit_overlap_p(es, lo, al_wrap((lo + 8)), 8)))
                    else 0
                )
                b2 = (
                    xav_bit(r2)
                    if ((r2 >= 0) and
                        (r2 < 31) and
                        al_truthy(xav_a64_word_bit_overlap_p(es, al_wrap((lo + 8)), al_wrap((lo + 16)), 8)))
                    else 0
                )
                return (cd_keep | (b1 | b2))
        elif ((xav_a64_load_width(op) > 0) and (xav_a64_dyn_index(ins) < 0)):
            is_stk, boff = xav_a64_stk_base_off(xav_i2(ins), st)
            lo = al_wrap((boff + xav_a64_load_off(ins)))
            if (al_truthy(is_stk) and
                al_truthy(xav_a64_word_bit_overlap_p(al_at(st, 23), lo, al_wrap((lo + xav_a64_load_width(op))), 8))):
                return (cd_keep | (wmask & 2147483647))
            else:
                return cd_keep
        elif al_num_eq(cd_gpr, 0):
            return sp_bit
        elif ((al_eq(op, sym("eor-r")) or al_eq(op, sym("sub-r"))) and al_equal(xav_i2(ins), xav_i3(ins))):
            return cd_keep
        elif (not al_num_eq((xav_a64_gpr_val_read_mask(ins) & cd_gpr), 0)):
            return (cd_keep | (wmask & 2147483647))
        else:
            return cd_keep

# Per-instruction policy of the AArch64 step: single opcode dispatch covering D4a privileged ops under `--strict-unpriv`,
# unwritten stack reads, call-clobbered dead load bases/FP spills, FP/SIMD frame-link/TC loads, `rt_unwind_return`
# delivery, and `xav-a64-check-inst-policy`. "" or why.
def xav_a64_inst_policy_err(ins: list[Any], st: list[Any], fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: str, idx: int, t2_in_b: int, ctx: list[Any]) -> str:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("lbl")) or al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stp-pre")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("bic-r")):
        return ""
    elif al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("adr-str-x")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("v-dup-gpr")):
        if (al_eq(op, sym("bl")) and (not al_equal(xav_a64_unwind_deliver_err(xav_i1(ins), st), ""))):
            return (fn_name + "@" + str(idx) + ": " + xav_a64_unwind_deliver_err(xav_i1(ins), st))
        else:
            return xav_a64_check_inst_policy(ins, st, fn_entries, local_lbls, strict_p, fn_name, idx, ctx)
    elif al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldar-x")) or al_equal(__xar_case_k, sym("ldar-w")) or al_equal(__xar_case_k, sym("ldar-h")) or al_equal(__xar_case_k, sym("ldar-b")) or al_equal(__xar_case_k, sym("ldaxr-x")) or al_equal(__xar_case_k, sym("ldaxr-w")) or al_equal(__xar_case_k, sym("ldaxr-h")) or al_equal(__xar_case_k, sym("ldaxr-b")):
        ue = ("" if (al_at(st, 32) is None) else xav_a64_unwritten_read_err(ins, st, fn_name, idx))
        b = xav_i2(ins)
        if (not al_equal(ue, "")):
            return ue
        elif ((b >= 0) and (b < 31) and (not al_num_eq((al_at(st, 33) & xav_bit(b)), 0))):
            return (fn_name + "@" + str(idx) + ": memory load through call-clobbered dead register x" + str(b))
        else:
            return ""
    elif al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("ldp-post")):
        ue = ("" if (al_at(st, 32) is None) else xav_a64_unwritten_read_err(ins, st, fn_name, idx))
        b = xav_i3(ins)
        if (not al_equal(ue, "")):
            return ue
        elif ((b >= 0) and (b < 31) and (not al_num_eq((al_at(st, 33) & xav_bit(b)), 0))):
            return (fn_name + "@" + str(idx) + ": memory load through call-clobbered dead register x" + str(b))
        else:
            return ""
    elif al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")):
        if al_num_eq(al_at(st, 33), 0):
            return ""
        else:
            return xav_a64_cd_load_err(ins, st, fn_name, idx)
    elif al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("ldp-q-off")):
        ue = ("" if (al_at(st, 32) is None) else xav_a64_unwritten_read_err(ins, st, fn_name, idx))
        ce = ("" if al_num_eq(al_at(st, 33), 0) else xav_a64_cd_load_err(ins, st, fn_name, idx))
        k = xav_a64_link_load_kind(ins, st, t2_in_b)
        if (not al_equal(ue, "")):
            return ue
        elif al_num_eq(k, 1):
            return (fn_name + "@" + str(idx) + ": saved frame link escapes into an FP/SIMD register")
        elif al_num_eq(k, 2):
            return (fn_name + "@" + str(idx) + ": private thread-context word escapes into an FP/SIMD register")
        elif (not al_equal(ce, "")):
            return ce
        else:
            return ""
    elif al_equal(__xar_case_k, sym("mrs-sysreg")) or al_equal(__xar_case_k, sym("msr-sysreg")) or al_equal(__xar_case_k, sym("hvc")) or al_equal(__xar_case_k, sym("smc")) or al_equal(__xar_case_k, sym("wfi")) or al_equal(__xar_case_k, sym("dc-cvac")) or al_equal(__xar_case_k, sym("dc-civac")) or al_equal(__xar_case_k, sym("dc-ivac")) or al_equal(__xar_case_k, sym("ic-ivau")) or al_equal(__xar_case_k, sym("tlbi-aside1is")) or al_equal(__xar_case_k, sym("tlbi-vae1is")) or al_equal(__xar_case_k, sym("msr-daifset")) or al_equal(__xar_case_k, sym("msr-daifclr")):
        if al_truthy(strict_p):
            return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + str(op))
        elif ((al_eq(op, sym("msr-sysreg")) or
                al_eq(op, sym("tlbi-aside1is")) or
                al_eq(op, sym("tlbi-vae1is"))) and
            (al_truthy(xav_a64_tc_reg_p(xav_i1(ins), st)) or
                al_truthy(xav_a64_unk_ptr_reg_p(xav_i1(ins), st)))):
            return (fn_name + "@" + str(idx) + ": forbidden " + str(op) + " from TC/unknown pointer x" + str(xav_i1(ins)))
        else:
            return ""
    else:
        return ""

# Result and multi-value publication check at a function exit `what` (`ret-m` is the function's verified GPR return lane
# mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication
# or forward (`mv-bad-pub`, `mv-pub-chk`, `mv-fwd`); `ret` rejects `mv-bad-pub`, checks every returned lane (`x0`,
# published MV lanes, forwarded overwritten lanes `fwd-chk`, and `raw-mv` lanes) holds no tracked pointer, and checks
# `x0`, published MV lanes, and `fwd-chk` lanes hold no call-clobbered dead register (enforcing `cd-m` on `raw-mv`
# `x1..x7` awaits fixing the AArch64 peephole `seen-clr` DCE bug on `raw-mv` `ret`).
def xav_a64_exit_ptr_err(st: list[Any], what: str, ret_m: int) -> str:
    if (not al_equal(what, "ret")):
        if al_num_eq((al_at(st, 20) & 98336), 0):
            return ""
        else:
            return (what + " after unchecked multi-value marker [x28 + 224] publication")
    else:
        fl = al_at(st, 20)
        bad_pub = (al_bool(((ret_m & 255) <= 1)) and al_bool((not al_num_eq((fl & 32), 0))))
        pub_p = al_bool((not al_num_eq((fl & 32768), 0)))
        k = (((fl >> 6) & 15) if al_truthy(pub_p) else 0)
        pub_m = (0 if (not al_truthy(pub_p)) else (al_wrap((xav_bit(k) - 1)) if ((k >= 1) and (k <= 8)) else 255))
        fwd_m = (((fl >> 17) & 255) if (not al_num_eq((fl & 65536), 0)) else 0)
        mv_m = (pub_m | fwd_m)
        chk_m = ((1 | (ret_m & 255)) | mv_m)
        pm = (chk_m & xav_a64_all_ptr_mask(st))
        cm = ((1 | mv_m) & al_at(st, 33))
        if (not al_num_eq(pm, 0)):
            return (what + " returns a frame/stack/TC pointer in x" + str(xav_first_bit_loop(pm, 0)))
        elif (not al_num_eq(cm, 0)):
            return (what + " returns a call-clobbered dead register in x" + str(xav_first_bit_loop(cm, 0)))
        elif al_truthy(bad_pub):
            return "ret returns after unverified multi-value marker [x28 + 224] publication"
        else:
            return ""

# Scan one AArch64 function `imap[i..n)` (`l2b` its local labels) for direct MV-marker publication (`str-x`/`stur-x` of
# non-`xzr` to `[x28 + 224]`, non-jtbl non-catch-tail `br`, or tail branch to an MV dispatcher / unknown external) and
# collect local tail-call targets `(values direct-pub tail-tgts)`.
# local
def xav_a64_scan_mv_pub(imap: list[Any], i: int, n: int, l2b: XaiStrIntMap, cfgm: dict[Any, Any], pub: bool, ttgts: list[Any]) -> tuple[bool, list[Any]]:
    if (al_truthy(pub) or (i >= n)):
        return (pub, ttgts)
    else:
        ins = al_at(imap, i)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stur-x")):
            if (al_equal(xav_i3(ins), 224) and (not al_equal(xav_i1(ins), 31))):
                return (True, ttgts)
            else:
                return xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub, ttgts)
        elif al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("stp-q-off")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-b")):
            is_st, b, lo, hi = xav_a64_store_span(ins)
            if (al_truthy(is_st) and al_equal(b, 28) and (lo < 232) and (hi > 224)):
                return (True, ttgts)
            else:
                return xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub, ttgts)
        elif al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
            tgt = (lambda __xar_k: (xav_i1(ins) if al_equal(__xar_k, sym("b")) else (xav_i3(ins) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) else xav_i2(ins))))(op)
            if (stringp(tgt) and (not (xav_lbl_key(tgt) in l2b)) and (not al_truthy(xav_a64_trap_lbl_p(tgt)))):
                tg = (
                    xav_a64_blk_reg_src(imap, al_wrap((i - 1)), 10, 256, True)
                    if al_equal(tgt, "rt_tail_guard")
                    else tgt
                )
                if ((not stringp(tg)) or
                    al_equal(tg, "rt_call_clo") or
                    al_equal(tg, "rt_b_funcall") or
                    al_equal(tg, "rt_b_apply") or
                    al_equal(tg, "rt_tail_guard")):
                    return (True, ttgts)
                elif al_truthy(xav_str_starts_with_p(tg, "rt_")):
                    return xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub, ttgts)
                elif (not (tg in cfgm)):
                    return (True, ttgts)
                else:
                    return xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub, cons(tg, ttgts))
            else:
                return xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub, ttgts)
        elif al_equal(__xar_case_k, sym("br")):
            if (al_truthy(xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins))) or
                (xav_a64_catch_unwind_len(imap, (al_wrap((i - 5)) if (i > 5) else 0), al_wrap((i + 1))) > 0)):
                return xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub, ttgts)
            else:
                return (True, ttgts)
        else:
            return xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub, ttgts)

# Collect initial `(values pub-set tail-edges)` across `cfgs` for module-wide O(1) MV-publication lookup.
# local
def xav_a64_mv_pub_init(cfgs: list[Any], cfgm: dict[Any, Any], pubs: XaiStrSet, edges: list[Any]) -> tuple[XaiStrSet, list[Any]]:
    if (cfgs is None):
        return (pubs, edges)
    else:
        c = head(cfgs)
        nm = head(c)
        cfg = tail(c)
        if (not pairp(cfg)):
            return xav_a64_mv_pub_init(tail(cfgs), cfgm, map_put(pubs, nm, True), edges)
        else:
            pub, tt = xav_a64_scan_mv_pub(nth(0, cfg), 0, al_len(nth(0, cfg)), nth(3, cfg), cfgm, None, None)
            return xav_a64_mv_pub_init(tail(cfgs), cfgm, (map_put(pubs, nm, True) if al_truthy(pub) else pubs), (edges if (al_truthy(pub) or (tt is None)) else cons(cons(nm, tt), edges)))

# True when any target in `ts` is already in `pubs`.
# local
def xav_a64_any_in_set_p(ts: list[Any], pubs: XaiStrSet) -> bool:
    if (ts is None):
        return None
    elif (head(ts) in pubs):
        return True
    else:
        return xav_a64_any_in_set_p(tail(ts), pubs)

# One propagation pass over tail-call edges `edges` for `xav-a64-build-mv-pub-set`.
# local
def xav_a64_mv_pub_pass(edges: list[Any], pubs: XaiStrSet, rem: list[Any], chg: bool) -> tuple[XaiStrSet, list[Any], bool]:
    if (edges is None):
        return (pubs, rem, chg)
    else:
        e = head(edges)
        if al_truthy(xav_a64_any_in_set_p(tail(e), pubs)):
            return xav_a64_mv_pub_pass(tail(edges), map_put(pubs, head(e), True), rem, True)
        else:
            return xav_a64_mv_pub_pass(tail(edges), pubs, cons(e, rem), chg)

# Fixpoint closure of `xav-a64-mv-pub-pass` (bounded by `k` rounds; fails closed by adding remaining edges on exhaustion).
# local
def xav_a64_mv_pub_fix(edges: list[Any], pubs: XaiStrSet, k: int) -> XaiStrSet:
    if (edges is None):
        return pubs
    elif (k <= 0):
        return xav_list_fold((lambda acc, e: map_put(acc, head(e), True)), pubs, edges)
    else:
        p2, r2, chg = xav_a64_mv_pub_pass(edges, pubs, None, None)
        if al_truthy(chg):
            return xav_a64_mv_pub_fix(r2, p2, al_wrap((k - 1)))
        else:
            return p2

# Precompute once per module the set of AArch64 functions that may write a non-zero marker to `[x28 + 224]` directly or
# through a chain of tail calls.
def xav_a64_build_mv_pub_set(cfgs: list[Any], cfgm: dict[Any, Any]) -> XaiStrSet:
    pubs, edges = xav_a64_mv_pub_init(cfgs, cfgm, {}, None)
    return xav_a64_mv_pub_fix(edges, pubs, al_wrap((2 + xav_list_len(edges))))

# True when function `imap[i..n)` loads the TC multi-value marker `[tc + 224]` (via `ldp-off _ _ _ 27` or
# `ldr-x`/`ldur-x _ _ 224`), the only way `xav-a64-hdlv-revive-p` can ever revive call-clobbered MV lanes.
def xav_a64_fn_reads_mv_p(imap: list[Any], i: int, n: int) -> bool:
    if (i >= n):
        return None
    else:
        ins = al_at(imap, i)
        op = head(ins)
        if (al_eq(op, sym("ldp-off")) and al_equal(xav_i4(ins), 27)):
            return True
        elif ((al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x"))) and al_equal(xav_i3(ins), 224)):
            return True
        else:
            return xav_a64_fn_reads_mv_p(imap, al_wrap((i + 1)), n)

# Helper returning true when `br r` at `imap[i]` is a verified jump-table dispatch (scanning back to block start).
# local
def xav_a64_match_jtbl_br_p(imap: list[Any], i: int, r) -> bool:
    jt, _l, _r = xav_a64_match_jtbl_br(imap, (al_wrap((i - 16)) if (i > 16) else 0), i, r)
    return jt

# Merge `flags` (slot 20, bits 0..24) at a CFG join: bits 0..4 (`after-rt-alloc`, `x9-ctop`, `x9-spilled`, `ztop`,
# `mv-clean`) intersect; bits 5 (`mv-bad-pub`), 15 (`mv-pub-chk`), 16 (`mv-fwd`), and 17..24 (`fwd-chk`) union;
# `mv-cnt` (bits 6..9) keeps max when `mv-pub-chk` holds else exact match; `cfp-reg` (bits 10..14) keeps match else 31.
def xav_a64_flags_merge(fa: int, fb: int, same_x9s: bool) -> int:
    lo0 = ((fa & fb) & 31)
    lo1 = (lo0 if al_truthy(same_x9s) else (lo0 & (4 ^ 31)))
    bad = ((fa | fb) & 32)
    pub = ((fa | fb) & 32768)
    fwd = ((fa | fb) & 33488896)
    ca = ((fa >> 6) & 15)
    cb = ((fb >> 6) & 15)
    cnt = (ca if al_num_eq(ca, cb) else ((ca if (ca > cb) else cb) if (not al_num_eq(pub, 0)) else 0))
    ra = ((fa >> 10) & 31)
    rb = ((fb >> 10) & 31)
    cr = (ra if al_num_eq(ra, rb) else 31)
    return (lo1 | (bad | (pub | (fwd | (al_wrap((cnt << 6)) | al_wrap((cr << 10)))))))

# True when `tgt` may publish `[x28 + 224] == caller.x29` using precomputed module set `mv-pub` and `cfgm`.
# local
def xav_a64_tgt_may_mv_p(tgt, mv_pub: XaiStrSet, cfgm: Any) -> bool:
    if (not stringp(tgt)):
        return True
    elif (al_equal(tgt, "rt_call_clo") or
        al_equal(tgt, "rt_b_funcall") or
        al_equal(tgt, "rt_b_apply") or
        al_equal(tgt, "rt_tail_guard")):
        return True
    elif al_truthy(xav_str_starts_with_p(tgt, "rt_")):
        return None
    elif (tgt in mv_pub):
        return True
    elif ((not (cfgm is None)) and (tgt in cfgm)):
        return None
    else:
        return True

# Return true for single-value AIR runtime routines whose epilogue is guaranteed to leave `[x28 + 224] == 0`
# (mirroring `xa-be-a64-peep-rt-sv-p` in the AArch64 backend).
# local
def xav_a64_rt_mv_clr_p(lbl) -> bool:
    return (
        (
            (
                (
                    (
                        (lambda __xar_k: ((
                            al_equal(lbl, "rt_add2") or
                            (al_equal(lbl, "rt_add2_fold") or (al_equal(lbl, "rt_alloc") or al_equal(lbl, "rt_alloc_slow")))
                        ) if al_equal(__xar_k, 97) else ((
                            al_equal(lbl, "rt_b_vec_ref") or
                            (
                                al_equal(lbl, "rt_b_at") or
                                (
                                    al_equal(lbl, "rt_b_cons") or
                                    (
                                        al_equal(lbl, "rt_b_equal") or
                                        (
                                            al_equal(lbl, "rt_b_bytes_skip_ws") or
                                            (
                                                al_equal(lbl, "rt_b_bytes_find_html_special") or
                                                (
                                                    al_equal(lbl, "rt_b_bytes_scan_atom") or
                                                    (
                                                        al_equal(lbl, "rt_b_bytes_find_byte") or
                                                        (
                                                            al_equal(lbl, "rt_b_map_get") or
                                                            (
                                                                al_equal(lbl, "rt_b_map_put") or
                                                                (
                                                                    al_equal(lbl, "rt_b_map_get_raw") or
                                                                    (
                                                                        al_equal(lbl, "rt_b_map_get_sym_raw") or
                                                                        (
                                                                            al_equal(lbl, "rt_b_map_get_id_sub") or
                                                                            (
                                                                                al_equal(lbl, "rt_b_map_get_str_sub") or
                                                                                (
                                                                                    al_equal(lbl, "rt_b_map_has") or
                                                                                    (
                                                                                        al_equal(lbl, "rt_b_map_del") or
                                                                                        (
                                                                                            al_equal(lbl, "rt_b_map_keys") or
                                                                                            (
                                                                                                al_equal(lbl, "rt_b_make_map") or
                                                                                                (
                                                                                                    al_equal(lbl, "rt_b_reverse") or
                                                                                                    (
                                                                                                        al_equal(lbl, "rt_b_substring") or
                                                                                                        (
                                                                                                            al_equal(lbl, "rt_b_lt") or
                                                                                                            (
                                                                                                                al_equal(lbl, "rt_b_gt") or
                                                                                                                (
                                                                                                                    al_equal(lbl, "rt_b_le") or
                                                                                                                    (
                                                                                                                        al_equal(lbl, "rt_b_ge") or
                                                                                                                        (
                                                                                                                            al_equal(lbl, "rt_b_num_eq") or
                                                                                                                            (
                                                                                                                                al_equal(lbl, "rt_b_char_code_at") or
                                                                                                                                (
                                                                                                                                    al_equal(lbl, "rt_b_char_code") or
                                                                                                                                    (
                                                                                                                                        al_equal(lbl, "rt_b_int") or
                                                                                                                                        (
                                                                                                                                            al_equal(lbl, "rt_b_string_ref") or
                                                                                                                                            (
                                                                                                                                                al_equal(lbl, "rt_b_car") or
                                                                                                                                                (
                                                                                                                                                    al_equal(lbl, "rt_b_cdr") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(lbl, "rt_b_bytes_concat") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(lbl, "rt_b_string_append") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(lbl, "rt_b_string_downcase") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(lbl, "rt_b_format_sexp") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(lbl, "rt_b_str") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(lbl, "rt_b_sym") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(lbl, "rt_b_len") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(lbl, "rt_b_length") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(lbl, "rt_b_nth") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(lbl, "rt_b_elt") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(lbl, "rt_b_member") or
                                                                                                                                                                                                (al_equal(lbl, "rt_b_append") or (al_equal(lbl, "rt_b_assoc") or al_equal(lbl, "rt_b_put")))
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
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        ) if al_equal(__xar_k, 98) else (al_equal(lbl, "rt_cmp") if al_equal(__xar_k, 99) else (al_equal(lbl, "rt_div2") if al_equal(__xar_k, 100) else (al_equal(lbl, "rt_equal_bool") if al_equal(__xar_k, 101) else ((al_equal(lbl, "rt_fbip_reverse") or al_equal(lbl, "rt_fbip_map_put")) if al_equal(__xar_k, 102) else ((al_equal(lbl, "rt_mul2") or (al_equal(lbl, "rt_mod2") or al_equal(lbl, "rt_mul2_fold"))) if al_equal(__xar_k, 109) else (al_equal(lbl, "rt_neg") if al_equal(__xar_k, 110) else ((
                            al_equal(lbl, "rt_sub2") or
                            (
                                al_equal(lbl, "rt_str_append2") or
                                (
                                    al_equal(lbl, "rt_sub2_fold") or
                                    (al_equal(lbl, "rt_str_range_to_sym") or al_equal(lbl, "rt_str_range_to_str"))
                                )
                            )
                        ) if al_equal(__xar_k, 115) else ((al_equal(lbl, "rt_tail_guard_chk") or al_equal(lbl, "rt_tail_guard")) if al_equal(__xar_k, 116) else None)))))))))))(al_at(lbl, 3))
                        if al_num_eq(al_at(lbl, 2), 95)
                        else None
                    )
                    if al_num_eq(al_at(lbl, 1), 116)
                    else None
                )
                if al_num_eq(al_at(lbl, 0), 114)
                else None
            )
            if (al_len(lbl) >= 6)
            else None
        )
        if stringp(lbl)
        else None
    )

# Step must-clear `[x28 + 224] == 0` state `clr` over block `imap[i..e)` under candidate must-clear set `sv`:
# returns `(values ok out-clr dead-p)` where `ok` is nil if a `ret` or non-trap tail branch fails must-clear.
# local
def xav_a64_mv_clr_blk(imap: list[Any], s: int, i: int, e: int, l2b: XaiStrIntMap, sv: XaiStrSet, clr: bool) -> tuple[bool, bool, bool]:
    if (i >= e):
        return (True, clr, None)
    else:
        ins = al_at(imap, i)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("ret")):
            return (clr, clr, True)
        elif al_equal(__xar_case_k, sym("brk")):
            return (True, clr, True)
        elif al_equal(__xar_case_k, sym("bl")):
            tgt = xav_i1(ins)
            if (stringp(tgt) and al_truthy(xav_a64_trap_lbl_p(tgt))):
                return (True, clr, True)
            elif (al_truthy(xav_a64_rt_mv_clr_p(tgt)) or (stringp(tgt) and (tgt in sv))):
                return xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, True)
            else:
                return xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, None)
        elif al_equal(__xar_case_k, sym("blr")):
            return xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, None)
        elif al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stur-x")):
            if al_equal(xav_i3(ins), 224):
                return xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, (al_equal(xav_i1(ins), 31) and al_equal(xav_i2(ins), 28)))
            else:
                return xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, clr)
        elif al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("stp-q-off")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-b")):
            is_st, b, lo, hi = xav_a64_store_span(ins)
            if (al_truthy(is_st) and al_equal(b, 28) and (lo < 232) and (hi > 224)):
                return xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, None)
            else:
                return xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, clr)
        elif al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
            tgt = (lambda __xar_k: (xav_i1(ins) if al_equal(__xar_k, sym("b")) else (xav_i3(ins) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) else xav_i2(ins))))(op)
            if (stringp(tgt) and (not (xav_lbl_key(tgt) in l2b)) and (not al_truthy(xav_a64_trap_lbl_p(tgt)))):
                tg = (
                    xav_a64_blk_reg_src(imap, al_wrap((i - 1)), 10, 256, True)
                    if al_equal(tgt, "rt_tail_guard")
                    else tgt
                )
                if (stringp(tg) and (al_truthy(xav_a64_rt_mv_clr_p(tg)) or (tg in sv))):
                    return (True, clr, al_eq(op, sym("b")))
                else:
                    return (None, clr, True)
            else:
                return (True, clr, al_eq(op, sym("b")))
        elif al_equal(__xar_case_k, sym("br")):
            if (al_truthy(xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins))) or
                (xav_a64_catch_unwind_len(imap, s, al_wrap((i + 1))) > 0)):
                return (True, clr, True)
            else:
                return (None, clr, True)
        else:
            return xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, clr)

# Propagate must-clear `out` to successor blocks `succs` (intersecting on revisit, seeding address-taken blocks as nil).
# local
def xav_a64_mv_clr_push(succs: list[Any], out: bool, addr: list[Any], in_m: dict[Any, Any], wl: list[Any]) -> tuple[dict[Any, Any], list[Any]]:
    if (succs is None):
        return (in_m, wl)
    else:
        sb = head(succs)
        v = (None if al_truthy(xav_amir_has_blk_p(addr, sb)) else out)
        if (not (sb in in_m)):
            return xav_a64_mv_clr_push(tail(succs), out, addr, map_put(in_m, sb, v), cons(sb, wl))
        else:
            ov = in_m.get(sb)
            if (al_truthy(ov) and (not al_truthy(v))):
                return xav_a64_mv_clr_push(tail(succs), out, addr, map_put(in_m, sb, None), cons(sb, wl))
            else:
                return xav_a64_mv_clr_push(tail(succs), out, addr, in_m, wl)

# Forward must-clear worklist over one function's CFG `cfg` under candidate set `sv`.
# local
def xav_a64_mv_clr_wl(wl: list[Any], in_m: dict[Any, Any], cfg: list[Any], sv: XaiStrSet, fuel: int) -> bool:
    if (wl is None):
        return True
    elif (fuel <= 0):
        return None
    else:
        b = head(wl)
        imap = nth(0, cfg)
        bmap = nth(1, cfg)
        br = al_at(bmap, b)
        ok, out, dead = xav_a64_mv_clr_blk(imap, head(br), head(br), tail(br), nth(3, cfg), sv, in_m.get(b))
        if (not al_truthy(ok)):
            return None
        elif al_truthy(dead):
            return xav_a64_mv_clr_wl(tail(wl), in_m, cfg, sv, al_wrap((fuel - 1)))
        else:
            succs = xav_a64_x9_succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg))
            m1, w1 = xav_a64_mv_clr_push(succs, out, nth(4, cfg), in_m, tail(wl))
            return xav_a64_mv_clr_wl(w1, m1, cfg, sv, al_wrap((fuel - 1)))

# Seed address-taken blocks (catch handlers) as nil in `in-m`/`wl` so must-clear checks handler paths too.
# local
def xav_a64_mv_clr_seed(addr: list[Any], in_m: dict[Any, Any], wl: list[Any]) -> tuple[dict[Any, Any], list[Any]]:
    if (addr is None):
        return (in_m, wl)
    else:
        b = head(addr)
        if (b in in_m):
            return xav_a64_mv_clr_seed(tail(addr), in_m, wl)
        else:
            return xav_a64_mv_clr_seed(tail(addr), map_put(in_m, b, None), cons(b, wl))

# One greatest-fixpoint pruning pass over `cfgs` removing functions not proven to return with `[x28 + 224] == 0`.
# After round 0 (`dirty` non-nil), only re-checks functions whose `tgts` (slot 6) intersect `dirty`.
# local
def xav_a64_mv_clr_pass(cfgs: list[Any], sv: XaiStrSet, dirty: Any, dropped: XaiStrSet) -> tuple[XaiStrSet, XaiStrSet]:
    if (cfgs is None):
        return (sv, dropped)
    else:
        c = head(cfgs)
        nm = head(c)
        cfg = tail(c)
        if (not (nm in sv)):
            return xav_a64_mv_clr_pass(tail(cfgs), sv, dirty, dropped)
        elif ((not pairp(cfg)) or (nth(2, cfg) <= 0)):
            return xav_a64_mv_clr_pass(tail(cfgs), map_del(sv, nm), dirty, map_put(dropped, nm, True))
        elif ((not (dirty is None)) and (not al_truthy(xav_a64_any_in_set_p(nth(6, cfg), dirty)))):
            return xav_a64_mv_clr_pass(tail(cfgs), sv, dirty, dropped)
        else:
            im0, wl0 = xav_a64_mv_clr_seed(nth(4, cfg), map_put({}, 0, None), [0])
            if al_truthy(xav_a64_mv_clr_wl(wl0, im0, cfg, sv, al_wrap((32 + al_wrap((nth(2, cfg) * 8)))))):
                return xav_a64_mv_clr_pass(tail(cfgs), sv, dirty, dropped)
            else:
                return xav_a64_mv_clr_pass(tail(cfgs), map_del(sv, nm), dirty, map_put(dropped, nm, True))

# Greatest-fixpoint loop for `xav-a64-build-mv-clr-set` (fails closed to empty set on step exhaustion).
# local
def xav_a64_mv_clr_fix(cfgs: list[Any], sv: XaiStrSet, dirty: Any, k: int) -> XaiStrSet:
    if (k <= 0):
        return {}
    else:
        sv2, dropped = xav_a64_mv_clr_pass(cfgs, sv, dirty, {})
        if (al_len(dropped) > 0):
            return xav_a64_mv_clr_fix(cfgs, sv2, dropped, al_wrap((k - 1)))
        else:
            return sv2

# Precompute once per module `(vec mv-pub-set mv-clr-set mv-reads-set)`: functions that may publish `[x28 + 224]`,
# functions proven (by greatest fixpoint) to return with `[x28 + 224] == 0` along every path (only when some function
# reads `[x28 + 224]`), and functions containing a `[x28 + 224]` multi-value receive load.
def xav_a64_build_mv_sets(cfgs: list[Any], cfgm: dict[Any, Any]) -> list[Any]:
    pubs = xav_a64_build_mv_pub_set(cfgs, cfgm)
    rds = xav_list_fold(
        (lambda acc, c: (
            map_put(acc, head(c), True)
            if (pairp(tail(c)) and
                al_truthy(xav_a64_fn_reads_mv_p(nth(0, tail(c)), 0, al_len(nth(0, tail(c))))))
            else acc
        )),
        {},
        cfgs
    )
    if al_num_eq(al_len(rds), 0):
        return [pubs, {}, rds]
    else:
        cand = xav_list_fold(
            (lambda acc, c: (map_put(acc, head(c), True) if (pairp(tail(c)) and (not (head(c) in pubs))) else acc)),
            {},
            cfgs
        )
        return [pubs, xav_a64_mv_clr_fix(cfgs, cand, None, 16), rds]

# Update `flags` bits 4..24 (`mv-clean` [4], `mv-bad-pub` [5], `mv-cnt` [6..9], `cfp-reg` [10..14], `mv-pub-chk` [15],
# `mv-fwd` [16], `fwd-chk` [17..24]) across one instruction: obligations stay sticky across non-clear calls, count
# re-stores, and post-forward lane writes (`x0..x7` writes add to `fwd-chk`), clearing only on `[x28+224]=0` or a
# proven `mv-clr`/`rt-mv-clr` call.
def xav_a64_step_mv_flags(ins: list[Any], st: list[Any], f1: int, wmask: int, mv_sets: list[Any], cfgm: Any) -> int:
    op = head(ins)
    cr0 = ((f1 >> 10) & 31)
    cr1 = (xav_i1(ins) if ((al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x"))) and
        al_truthy(al_at(st, 1)) and
        al_truthy(al_at(st, 2)) and
        al_equal(xav_i2(ins), 29) and
        al_equal(xav_i3(ins), 0) and
        al_truthy(fixnump(xav_i1(ins))) and
        (xav_i1(ins) < 30)) else (31 if (al_eq(op, sym("ldp-post")) and al_equal(ins, [sym("ldp-post"), 29, 30, 31, 2])) else (31 if ((cr0 < 30) and (not al_num_eq((wmask & xav_bit(cr0)), 0))) else cr0)))
    f2 = (f1 if al_num_eq(cr1, cr0) else ((f1 & 67077119) | al_wrap((cr1 << 10))))
    w8 = (wmask & 255)
    f2b = (
        (f2 | al_wrap((w8 << 17)))
        if ((not al_num_eq((f2 & 65536), 0)) and (not al_num_eq(w8, 0)))
        else f2
    )
    if al_eq(op, sym("blr")):
        return (f2b & (16 ^ 67108863))
    elif al_eq(op, sym("bl")):
        tgt = xav_i1(ins)
        mv_pub = al_at(mv_sets, 0)
        mv_clr = al_at(mv_sets, 1)
        if (al_truthy(xav_a64_rt_mv_clr_p(tgt)) or (stringp(tgt) and (tgt in mv_clr))):
            return ((f2 & (33522656 ^ 67108863)) | 16)
        elif ((not al_num_eq((f2b & 16), 0)) and al_truthy(xav_a64_tgt_may_mv_p(tgt, mv_pub, cfgm))):
            return (f2b & (16 ^ 67108863))
        else:
            return f2b
    elif ((al_eq(op, sym("str-x")) or al_eq(op, sym("stur-x"))) and
        al_equal(xav_i2(ins), 28) and
        al_equal(xav_i3(ins), 216)):
        r = xav_i1(ins)
        k = ((al_at(st, 13)).get(r) if (al_truthy(fixnump(r)) and (r in al_at(st, 13))) else 0)
        kc = (k if ((k >= 1) and (k <= 8)) else 0)
        if (not al_num_eq((f2b & 65536), 0)):
            return ((f2b & (960 ^ 67108863)) | (960 | 33423360))
        elif al_num_eq((f2b & 32768), 0):
            return ((f2b & (33728 ^ 67108863)) | al_wrap((kc << 6)))
        else:
            ko = ((f2b >> 6) & 15)
            kn = (15 if (al_num_eq(kc, 0) or al_num_eq(ko, 0)) else (kc if (kc > ko) else ko))
            return ((f2b & (960 ^ 67108863)) | al_wrap((kn << 6)))
    elif ((al_eq(op, sym("str-x")) or al_eq(op, sym("stur-x"))) and
        al_equal(xav_i2(ins), 28) and
        al_equal(xav_i3(ins), 224)):
        r = xav_i1(ins)
        is_cfp = (
            True
            if ((not al_truthy(al_at(st, 1))) and (not al_truthy(al_at(st, 2))) and al_equal(r, 29))
            else (
                ((al_bool((cr0 < 30)) and al_equal(r, cr0)) if al_truthy(al_at(st, 2)) else None)
                if al_truthy(al_at(st, 1))
                else None
            )
        )
        if al_equal(r, 31):
            return ((f2 & (33522672 ^ 67108863)) | 16)
        elif (al_truthy(is_cfp) and (((f2 >> 6) & 15) > 0)):
            return ((f2 & (33488944 ^ 67108863)) | 32768)
        elif (al_truthy(is_cfp) and
            al_num_eq((al_at(st, 31) & 768), 768) and
            al_truthy((
                lambda ovw:
                    al_bool(al_num_eq((ovw & (xav_a64_all_ptr_mask(st) | al_at(st, 33))), 0))
            )((255 & ((al_at(st, 31) & 254) ^ 255))))):
            ovw = (255 & ((al_at(st, 31) & 254) ^ 255))
            return ((f2 & (33522672 ^ 67108863)) | (65536 | al_wrap((ovw << 17))))
        else:
            return ((f2 & (33522672 ^ 67108863)) | 32)
    else:
        return f2b

# Format the final AArch64 MIR failure message, mirroring x86-64 `xav-amir-mir-fail-msg`: when verification failed on
# an unwritten-stack read while AIR-L Tier-2 evidence is present and itself fails, report the Tier-2 diagnostic so
# layout/slot mismatches are never masked while staying strictly fail-closed.
def xav_a64_mir_fail_msg(mir_fns: list[Any], lmod, v2_p: bool, mode: str, msg_m: str) -> str:
    if ((not (lmod is None)) and (string_find(msg_m, ": read of unwritten stack bytes ", 0) >= 0)):
        ok_t2, msg_t2 = xav_a64_tier2_verify_mod(mir_fns, lmod, v2_p)
        if al_truthy(ok_t2):
            return ("[" + mode + " A64-MIR] " + msg_m)
        else:
            return ("[" + mode + " A64-MIR-T2] " + msg_t2)
    else:
        return ("[" + mode + " A64-MIR] " + msg_m)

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
    km = (268435201 if al_truthy(trap_p) else 268435200)
    sa = al_at(st, 25)
    return (65536 | ((sa & km) | al_wrap((((sa >> 30) & km) << 30))))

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
    elif (not al_num_eq((1 & al_at(st, 33)), 0)):
        return "catch-return value x0 is a call-clobbered dead register"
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

# Delivered multi-value lane bitmask (`x0..x(K-1)`) published by `[x28 + 216]` in `imap[s..e)`, or `255` when unknown.
# local
def xav_a64_catch_deliv_mask(imap: list[Any], s: int, i: int, acc: int) -> int:
    if (i < s):
        return acc
    else:
        ins = al_at(imap, i)
        if (pairp(ins) and
            (al_eq(head(ins), sym("str-x")) or al_eq(head(ins), sym("stur-x"))) and
            al_equal(xav_i2(ins), 28) and
            al_equal(xav_i3(ins), 216)):
            k = (xav_a64_blk_reg_src(imap, al_wrap((i - 1)), xav_i1(ins), 64, None) if (i > s) else None)
            if (al_truthy(fixnump(k)) and (k >= 1) and (k <= 8)):
                return al_wrap((xav_bit(k) - 1))
            else:
                return 255
        else:
            return xav_a64_catch_deliv_mask(imap, s, al_wrap((i - 1)), acc)

# "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of block `[s, body-end)` in state `st` may not
# transfer: x9 must be a verified non-null catch top, no own record may still be installed, `x0..x7` may hold no
# frame/stack/TC/catch pointer or forged closure constant, and delivered lanes `x0..x(K-1)` may hold no
# call-clobbered dead register.
def xav_a64_catch_tail_err(st: list[Any], imap: list[Any], s: int, body_end: int) -> str:
    pm = (255 & xav_a64_all_ptr_mask(st))
    cm = (xav_a64_catch_deliv_mask(imap, s, al_wrap((body_end - 1)), 255) & al_at(st, 33))
    fm = xav_a64_forged_lanes(st, 0, 0)
    if (not ((not al_num_eq((al_at(st, 20) & 2), 0)) and (not al_num_eq((al_at(st, 17) & xav_bit(9)), 0)))):
        return "catch unwind tail without verified non-null catch-top in x9"
    elif al_truthy(xav_a64_hstk_live_p(al_at(st, 26))):
        return "catch unwind tail with own catch record still installed"
    elif (not al_num_eq(pm, 0)):
        return ("catch unwind tail delivers a frame/stack/TC pointer in x" + str(xav_first_bit_loop(pm, 0)))
    elif (not al_num_eq(cm, 0)):
        return ("catch unwind tail delivers a call-clobbered dead register in x" + str(xav_first_bit_loop(cm, 0)))
    elif (not al_num_eq(fm, 0)):
        return ("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x" + str(xav_first_bit_loop(fm, 0)))
    else:
        return ""

# Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an
# `rt_arena_unwind_to` `stp-pre` save held call-clobbered-dead values (`cd-m`), setting sticky bit 31 in `cd-m`.
# local
def xav_a64_mark_cd_stp(ins: list[Any], st: list[Any], nst: list[Any]) -> list[Any]:
    cd = al_at(st, 33)
    es0 = al_at(nst, 23)
    nsp = al_at(nst, 0)
    r1 = xav_i1(ins)
    r2 = xav_i2(ins)
    es1 = (
        map_put(es0, nsp, (al_map_get_or(es0, nsp, 0) | 8))
        if (not al_num_eq((cd & xav_bit(r1)), 0))
        else es0
    )
    es2 = (
        map_put(es1, al_wrap((nsp + 8)), (al_map_get_or(es1, al_wrap((nsp + 8)), 0) | 8))
        if (not al_num_eq((cd & xav_bit(r2)), 0))
        else es1
    )
    if al_eq(es2, es0):
        return nst
    else:
        return map_put(map_put(nst, 23, es2), 33, (al_at(nst, 33) | 2147483648))

# Check whether a `raw-mv` function (`ret-m > 1`) may tail-transfer to `tgt` (must be in `rmv-m` covering `ret-m`).
def xav_a64_rmv_tail_err(tgt, rmv_m: XaiStrIntMap, ret_m: int, fn_name: str, idx: int) -> str:
    if ((ret_m <= 1) or (stringp(tgt) and al_truthy(xav_a64_trap_lbl_p(tgt)))):
        return ""
    elif (stringp(tgt) and (tgt in rmv_m) and al_num_eq((rmv_m.get(tgt) & ret_m), ret_m)):
        return ""
    else:
        return (fn_name + "@" + str(idx) + ": raw-mv function tail-transfers to target " + str(tgt) + " that does not return all required GPR lanes")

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

