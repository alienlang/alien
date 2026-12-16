# [Alien pure view (python) | 167 fns, 0 structs | 0 effectful]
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

# Return true when `op` is in the narrow Typed Alien-S `l.isa` privileged AArch64 MIR allowlist (excludes TLBI and DAIF).
def xav_a64_fs_priv_op_p(op) -> bool:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mrs-sysreg")) or al_equal(__xar_case_k, sym("msr-sysreg")) or al_equal(__xar_case_k, sym("hvc")) or al_equal(__xar_case_k, sym("smc")) or al_equal(__xar_case_k, sym("wfi")) or al_equal(__xar_case_k, sym("dc-cvac")) or al_equal(__xar_case_k, sym("dc-civac")) or al_equal(__xar_case_k, sym("dc-ivac")) or al_equal(__xar_case_k, sym("ic-ivau")):
        return True
    else:
        return None

# True when 15-bit AArch64 sysreg encoding `enc` is readable (`ro` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
# local
def xav_a64_fs_sysreg_readable_p(enc: int) -> bool:
    __xar_case_k = enc
    if al_equal(__xar_case_k, 16389) or al_equal(__xar_case_k, 16432) or al_equal(__xar_case_k, 16944) or al_equal(__xar_case_k, 17984) or al_equal(__xar_case_k, 17986) or al_equal(__xar_case_k, 17987) or al_equal(__xar_case_k, 18011) or al_equal(__xar_case_k, 18016) or al_equal(__xar_case_k, 18018) or al_equal(__xar_case_k, 18019) or al_equal(__xar_case_k, 18020) or al_equal(__xar_case_k, 18021) or al_equal(__xar_case_k, 18022) or al_equal(__xar_case_k, 18023) or al_equal(__xar_case_k, 22816) or al_equal(__xar_case_k, 22817) or al_equal(__xar_case_k, 24320) or al_equal(__xar_case_k, 24322) or al_equal(__xar_case_k, 24344) or al_equal(__xar_case_k, 24345) or al_equal(__xar_case_k, 24346):
        return True
    else:
        return None

# True when 15-bit AArch64 sysreg encoding `enc` is writable (`wo` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
# local
def xav_a64_fs_sysreg_writable_p(enc: int) -> bool:
    __xar_case_k = enc
    if al_equal(__xar_case_k, 16944) or al_equal(__xar_case_k, 17985) or al_equal(__xar_case_k, 17987) or al_equal(__xar_case_k, 18009) or al_equal(__xar_case_k, 18013) or al_equal(__xar_case_k, 18014) or al_equal(__xar_case_k, 18015) or al_equal(__xar_case_k, 18017) or al_equal(__xar_case_k, 18019) or al_equal(__xar_case_k, 18020) or al_equal(__xar_case_k, 18021) or al_equal(__xar_case_k, 18022) or al_equal(__xar_case_k, 18023) or al_equal(__xar_case_k, 24344) or al_equal(__xar_case_k, 24345) or al_equal(__xar_case_k, 24346):
        return True
    else:
        return None

# True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with read access.
# local
def xav_a64_sysreg_readable_p(enc: int) -> bool:
    return (True if al_num_eq(enc, 16640) else xav_a64_fs_sysreg_readable_p(enc))

# True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with write access.
# local
def xav_a64_sysreg_writable_p(enc: int) -> bool:
    return (True if al_num_eq(enc, 16640) else xav_a64_fs_sysreg_writable_p(enc))

# Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
# reject every D4a op under plain `--strict-unpriv`, and permit only the narrow Typed Alien-S `l.isa` matrix under `--strict-unpriv --allow-priv-isa`.
def xav_a64_chk_d4a_op(ins: list[Any], fn_name: str, idx: int, strict_p: bool, allow_priv: bool) -> str:
    if (al_truthy(strict_p) and (not al_truthy(allow_priv))):
        return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + str(head(ins)))
    elif (al_truthy(strict_p) and
        al_truthy(allow_priv) and
        (not al_truthy(xav_a64_fs_priv_op_p(head(ins))))):
        return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction under --strict-unpriv --allow-priv-isa: " + str(head(ins)))
    else:
        op = head(ins)
        n = xav_list_len(ins)
        fs_p = (allow_priv if al_truthy(strict_p) else None)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("mrs-sysreg")):
            if (not (al_num_eq(n, 3) and
                al_truthy(xav_a64_gpr30_p(xav_i1(ins))) and
                al_truthy(xav_a64_fx_p(xav_i2(ins))) and
                (xav_i2(ins) >= 0) and
                (xav_i2(ins) <= 65535))):
                return (fn_name + "@" + str(idx) + ": invalid mrs-sysreg operands")
            elif (not al_truthy((
                xav_a64_fs_sysreg_readable_p(xav_i2(ins))
                if al_truthy(fs_p)
                else xav_a64_sysreg_readable_p(xav_i2(ins))
            ))):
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
            elif (not al_truthy((
                xav_a64_fs_sysreg_writable_p(xav_i2(ins))
                if al_truthy(fs_p)
                else xav_a64_sysreg_writable_p(xav_i2(ins))
            ))):
                return (fn_name + "@" + str(idx) + ": disallowed msr-sysreg encoding: " + str(xav_i2(ins)))
            else:
                return ""
        elif al_equal(__xar_case_k, sym("hvc")) or al_equal(__xar_case_k, sym("smc")):
            if (not (al_num_eq(n, 2) and
                al_truthy(xav_a64_fx_p(xav_i1(ins))) and
                (xav_i1(ins) >= 0) and
                (xav_i1(ins) <= 65535))):
                return (fn_name + "@" + str(idx) + ": invalid " + str(op) + " immediate")
            elif (al_truthy(fs_p) and (not al_num_eq(xav_i1(ins), 0))):
                return (fn_name + "@" + str(idx) + ": disallowed " + str(op) + " immediate under --allow-priv-isa (only #0 allowed): " + str(xav_i1(ins)))
            else:
                return ""
        elif al_equal(__xar_case_k, sym("wfi")):
            if al_num_eq(n, 1):
                return ""
            else:
                return (fn_name + "@" + str(idx) + ": unexpected operand on wfi")
        elif al_equal(__xar_case_k, sym("dc-cvac")) or al_equal(__xar_case_k, sym("dc-civac")) or al_equal(__xar_case_k, sym("dc-ivac")) or al_equal(__xar_case_k, sym("ic-ivau")):
            if (not (al_num_eq(n, 2) and al_truthy(xav_a64_gpr30_p(xav_i1(ins))))):
                return (fn_name + "@" + str(idx) + ": invalid " + str(op) + " register operand")
            elif al_num_eq(xav_i1(ins), 28):
                return (fn_name + "@" + str(idx) + ": forbidden " + str(op) + " from x28")
            elif (al_eq(op, sym("dc-ivac")) and al_num_eq(xav_i1(ins), 29)):
                return (fn_name + "@" + str(idx) + ": forbidden dc-ivac from frame pointer x29")
            else:
                return ""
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

# True when `tgt` is `rt_err_val`/`rt_err_i64_val` and `x0` holds a raw/unboxed/forged-tag value (`rr` bit 0).
def xav_a64_gc_err_val_bad_p(tgt: Any, st: list[Any]) -> bool:
    return (
        stringp(tgt) and
        (
            (al_equal(tgt, "rt_err_val") or al_equal(tgt, "rt_err_i64_val")) and
            al_bool((not al_num_eq((al_at(st, 4) & 1), 0)))
        )
    )

# True when `st` proves `x0` holds an exact integer constant (`k48`) with a forged heap-pointer tag (`1..6`, excl. `nil`=7; `t` is `rt_val_t`).
# local
def xav_a64_forged_val_p(st: list[Any]) -> bool:
    return (
        (
            lambda v:
                (
                    lambda tg:
                        (
                            (al_bool((not al_num_eq(tg, 0))) and al_bool((not al_num_eq(v, 7))))
                            if al_truthy(xav_a64_k48_p(v))
                            else None
                        )
                )((v & 7))
        )((al_at(st, 13)).get(0))
        if (0 in al_at(st, 13))
        else None
    )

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
    elif (al_equal(tgt, "rt_err_i64_val") or al_equal(tgt, "rt_err_val")):
        if (not al_num_eq((pm8 & 1), 0)):
            return xav_a64_arg_bad_msg(1, pm_ptr, tgt, fn_name, idx)
        elif al_truthy(xav_a64_forged_val_p(st)):
            return (fn_name + "@" + str(idx) + ": forged tagged constant in x0 passed to " + tgt)
        else:
            return ""
    elif al_num_eq(pm8, 0):
        return ""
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

# True when `ins` is an own-stack `stp-pre r1 r2 31 -2` saving `x0..x15` (`rt_arena_unwind_to` or LL/SC atomic scratch
# save/restore): `esc == 0` blocks tracked pointers and `xav-a64-mark-cd-stp` taints the pushed stack words with bit 8.
def xav_a64_cd_stp_pre_p(ins: list[Any]) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            al_bool((xav_i1(ins) >= 0)) and
                            (al_bool((xav_i1(ins) < 16)) and (al_bool((xav_i2(ins) >= 0)) and al_bool((xav_i2(ins) < 16))))
                        )
                        if al_truthy(fixnump(xav_i2(ins)))
                        else None
                    )
                    if al_truthy(fixnump(xav_i1(ins)))
                    else None
                )
                if al_equal(xav_i4(ins), -2)
                else None
            )
            if al_equal(xav_i3(ins), 31)
            else None
        )
        if al_eq(head(ins), sym("stp-pre"))
        else None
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
        allow_priv = (al_bool((al_len(ctx) > 11)) and al_bool((not (al_at(ctx, 11) is None))))
        if (al_truthy(strict_p) and
            ((not al_truthy(allow_priv)) or (not al_truthy(xav_a64_fs_priv_op_p(op))))):
            return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction under --strict-unpriv: " + str(op))
        elif (al_eq(op, sym("dc-ivac")) and al_truthy(xav_a64_frame_addr_reg_p(xav_i1(ins), st))):
            return (fn_name + "@" + str(idx) + ": forbidden dc-ivac from frame/stack/TC/unknown pointer x" + str(xav_i1(ins)))
        elif ((al_eq(op, sym("msr-sysreg")) or
                al_eq(op, sym("tlbi-aside1is")) or
                al_eq(op, sym("tlbi-vae1is")) or
                al_eq(op, sym("dc-cvac")) or
                al_eq(op, sym("dc-civac")) or
                al_eq(op, sym("ic-ivau"))) and
            (al_truthy(xav_a64_tc_reg_p(xav_i1(ins), st)) or
                al_truthy(xav_a64_unk_ptr_reg_p(xav_i1(ins), st)))):
            return (fn_name + "@" + str(idx) + ": forbidden " + str(op) + " from TC/unknown pointer x" + str(xav_i1(ins)))
        else:
            return ""
    else:
        return ""

# Result and multi-value publication check at a function exit `what` (`ret-m` is the function's verified GPR return lane
# mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication;
# `ret` rejects `mv-bad-pub` and checks every returned lane (`x0`, published MV lanes, forwarded overwritten lanes
# `fwd-chk`, and `raw-mv` lanes) holds neither a tracked pointer nor a call-clobbered dead register (`cd-m`).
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
        cm = (chk_m & al_at(st, 33))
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
                                        al_equal(lbl, "rt_b_vec2") or
                                        (
                                            al_equal(lbl, "rt_b_equal") or
                                            (
                                                al_equal(lbl, "rt_b_str_eq") or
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

# True when a tracked stack/TC byte offset lies inside `[-10^9, 10^9]`, preventing 61-bit fixnum wraparound.
def xav_a64_off_ok_p(x: int) -> bool:
    return (al_bool((x >= -1000000000)) and al_bool((x <= 1000000000)))

# Add signed byte offsets `bo` and `delta`, returning `bo + delta` when both inputs and sum fit `[-10^9, 10^9]`, else nil.
def xav_a64_off_add(bo: int, delta: int) -> int | None:
    if (al_truthy(xav_a64_off_ok_p(bo)) and al_truthy(xav_a64_off_ok_p(delta))):
        s = al_wrap((bo + delta))
        if al_truthy(xav_a64_off_ok_p(s)):
            return s
        else:
            return None
    else:
        return None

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

# Exact signed 48-bit constant (`[-2^48, 2^48 - 1]`) written by `movz`/`movn` (`imm` in 0..65535, `hw` in 0..3),
# or nil when bits 48..63 are neither all-0 nor all-1 (preventing 61-bit `fxshl` wrap on `hw = 3`).
def xav_a64_movw_k48(op, imm: int, hw: int) -> int | None:
    if (not ((imm >= 0) and (imm <= 65535) and (hw >= 0) and (hw <= 3))):
        return None
    else:
        lo = xav_a64_movw_lo(op, imm, hw)
        hi = xav_a64_movw_hi(op, imm, hw)
        if al_num_eq(hi, 0):
            return lo
        elif al_num_eq(hi, 65535):
            return al_wrap((lo - 281474976710656))
        else:
            return None

# Exact signed 48-bit constant after `movk` (`imm` in 0..65535, `hw` in 0..3) onto prior `k48` value `old`, or nil
# when the resulting 64-bit word leaves `[-2^48, 2^48 - 1]` (preventing 61-bit `fxshl` wrap on `hw = 3`).
def xav_a64_movk_k48(old: int, imm: int, hw: int) -> int | None:
    if (not (al_truthy(xav_a64_k48_p(old)) and (imm >= 0) and (imm <= 65535) and (hw >= 0) and (hw <= 3))):
        return None
    else:
        lo0 = (old & 281474976710655)
        if (hw <= 2):
            sh = al_wrap((hw * 16))
            lo = ((lo0 & (al_wrap((65535 << (sh & 63))) ^ 281474976710655)) | al_wrap((imm << (sh & 63))))
            if (old < 0):
                return al_wrap((lo - 281474976710656))
            else:
                return lo
        elif al_num_eq(imm, 0):
            return lo0
        elif al_num_eq(imm, 65535):
            return al_wrap((lo0 - 281474976710656))
        else:
            return None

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

# Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an own-stack
# `stp-pre` save (`rt_arena_unwind_to` or LL/SC atomic scratch) held call-clobbered-dead values (`cd-m`), setting bit 31.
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

# True when AIR-L operand `a` is a proven tagged fixnum for `l.select` (`(i 0)` or an SSA var already in `acc`).
# local
def xav_a64_gc_lsel_arm_fix_p(a, acc: XaiStrSet) -> bool:
    return (
        True
        if (pairp(a) and al_equal(xav_air_id(head(a)), "i") and pairp(tail(a)) and al_equal(nth(1, a), 0))
        else (lambda sn: (stringp(sn) and al_bool((sn in acc))))(xav_air_id(a))
    )

# True when `dst = rhs` is a `val`-typed `(l.select cond t-val f-val)` whose two value arms are both proven fixnums.
def xav_a64_gc_lsel_fix_p(dst, rhs, acc: XaiStrSet) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                xav_a64_gc_lsel_arm_fix_p(nth(3, rhs), acc)
                                if al_truthy(xav_a64_gc_lsel_arm_fix_p(nth(2, rhs), acc))
                                else None
                            )
                            if al_num_eq(xav_list_len(rhs), 4)
                            else None
                        )
                        if al_equal(xav_air_id(head(rhs)), "l.select")
                        else None
                    )
                    if pairp(rhs)
                    else None
                )
                if al_equal(xav_air_id(nth(1, dst)), "val")
                else None
            )
            if pairp(tail(dst))
            else None
        )
        if pairp(dst)
        else None
    )

# True when any block in AIR-L block list `blks` carries a `(attrs ... handler ...)` clause.
# local
def xav_a64_gc_any_handler_p(blks) -> bool:
    if (not pairp(blks)):
        return None
    elif al_truthy((
        lambda b:
            (
                lambda body:
                    (
                        (
                            (
                                xav_a64_gc_attrs_has_p(tail(head(body)), "handler")
                                if al_equal(xav_air_id(head(head(body))), "attrs")
                                else None
                            )
                            if pairp(head(body))
                            else None
                        )
                        if pairp(body)
                        else None
                    )
            )((
                    tail(tail(tail(b)))
                    if (pairp(b) and al_equal(xav_air_id(head(b)), "block") and (xav_list_len(b) >= 4))
                    else None
                ))
    )(head(blks))):
        return True
    else:
        return xav_a64_gc_any_handler_p(tail(blks))

# Build `(values entry-name bmap pred-cnt)` across AIR-L `blks` (counting incoming terminator/operand edges per block).
# local
def xav_a64_gc_entry_cfg(blks, entry, bm: dict[Any, Any], pc: XaiStrIntMap) -> tuple[Any, dict[Any, Any], XaiStrIntMap]:
    if (not pairp(blks)):
        return (entry, bm, pc)
    else:
        b = head(blks)
        if (pairp(b) and al_equal(xav_air_id(head(b)), "block") and (xav_list_len(b) >= 4)):
            bn = xav_air_id(nth(1, b))
            body = tail(tail(tail(b)))
            tm = xav_a64_gc_last_elem(body)
            pc1 = xav_a64_gc_inc_refs(xav_a64_gc_bparam_term_edges(tm), pc)
            return xav_a64_gc_entry_cfg(tail(blks), (bn if (entry is None) else entry), (map_put(bm, bn, b) if stringp(bn) else bm), pc1)
        else:
            return xav_a64_gc_entry_cfg(tail(blks), entry, bm, pc)

# Increment incoming-edge counts in `pc` for each `(bname . args)` edge in `refs`.
# local
def xav_a64_gc_inc_refs(refs: list[Any], pc: XaiStrIntMap) -> XaiStrIntMap:
    if (refs is None):
        return pc
    else:
        bn = head(head(refs))
        return xav_a64_gc_inc_refs(tail(refs), (map_put(pc, bn, al_wrap((al_map_get_or(pc, bn, 0) + 1))) if stringp(bn) else pc))

# True when block `bn` in `bm` is a pure trap block with zero instructions before `(trap ...)`.
# local
def xav_a64_gc_pure_trap_p(bm: dict[Any, Any], bn: str) -> bool:
    b = al_map_get_or(bm, bn, None)
    if (not (pairp(b) and (xav_list_len(b) >= 4))):
        return None
    else:
        body0 = tail(tail(tail(b)))
        body = (
            tail(body0)
            if (pairp(body0) and pairp(head(body0)) and al_equal(xav_air_id(head(head(body0))), "attrs"))
            else body0
        )
        return (
            pairp(body) and
            (
                al_bool((tail(body) is None)) and
                (pairp(head(body)) and al_equal(xav_air_id(head(head(body))), "trap"))
            )
        )

# True when block body `insts` (excluding its terminator) contains no calls or catch-enter ops.
# local
def xav_a64_gc_guard_body_pure_p(insts) -> bool:
    if ((not pairp(insts)) or (tail(insts) is None)):
        return True
    else:
        it = head(insts)
        rhs = (
            nth(2, it)
            if (pairp(it) and al_equal(xav_air_id(head(it)), "=") and (xav_list_len(it) >= 3))
            else it
        )
        op = (xav_air_id(head(rhs)) if pairp(rhs) else "")
        if (al_equal(op, "call") or
            al_equal(op, "call.u") or
            al_equal(op, "call.clo") or
            al_equal(op, "call.rt") or
            al_equal(op, "h.catch.enter") or
            al_equal(op, "l.catch.enter")):
            return None
        else:
            return xav_a64_gc_guard_body_pure_p(tail(insts))

# Extract the plain block name of a zero-argument `br` target `ref` (`bname` or `(bname)`), else nil.
# local
def xav_a64_gc_plain_bref(ref) -> Any:
    if pairp(ref):
        if (tail(ref) is None):
            return xav_air_id(head(ref))
        else:
            return None
    else:
        return xav_air_id(ref)

# Match `(= (cond-nm b1) (want-op (l.and (l.val.bits V) (i 7)) (i 0)))` in `defs`, returning SSA var `V` or nil.
# local
def xav_a64_gc_match_fix_guard(defs: dict[Any, Any], cond_nm: str, want_op: str) -> Any:
    p1 = al_map_get_or(defs, cond_nm, None)
    if (not (pairp(p1) and al_equal(xav_air_id(head(p1)), want_op) and al_num_eq(xav_list_len(p1), 3))):
        return None
    else:
        a1 = nth(1, p1)
        a2 = nth(2, p1)
        mnm = (xav_air_id(a1) if (pairp(a2) and al_equal(xav_air_id(head(a2)), "i") and al_equal(nth(1, a2), 0)) else (xav_air_id(a2) if (pairp(a1) and al_equal(xav_air_id(head(a1)), "i") and al_equal(nth(1, a1), 0)) else None))
        p2 = (al_map_get_or(defs, mnm, None) if stringp(mnm) else None)
        if (not (pairp(p2) and al_equal(xav_air_id(head(p2)), "l.and") and al_num_eq(xav_list_len(p2), 3))):
            return None
        else:
            b1 = nth(1, p2)
            b2 = nth(2, p2)
            bnm = (xav_air_id(b1) if (pairp(b2) and al_equal(xav_air_id(head(b2)), "i") and al_equal(nth(1, b2), 7)) else (xav_air_id(b2) if (pairp(b1) and al_equal(xav_air_id(head(b1)), "i") and al_equal(nth(1, b1), 7)) else None))
            p3 = (al_map_get_or(defs, bnm, None) if stringp(bnm) else None)
            if (pairp(p3) and al_equal(xav_air_id(head(p3)), "l.val.bits") and al_num_eq(xav_list_len(p3), 2)):
                return xav_air_id(nth(1, p3))
            else:
                return None

# Collect `dnm -> rhs` map over non-terminator instructions of block body `insts`.
# local
def xav_a64_gc_blk_defs(insts, m: dict[Any, Any]) -> dict[Any, Any]:
    if ((not pairp(insts)) or (tail(insts) is None)):
        return m
    else:
        it = head(insts)
        m1 = (
            (lambda dnm: (map_put(m, dnm, nth(2, it)) if stringp(dnm) else m))(xav_air_id(head(nth(1, it))))
            if (pairp(it) and
                al_equal(xav_air_id(head(it)), "=") and
                (xav_list_len(it) >= 3) and
                pairp(nth(1, it)) and
                (not pairp(head(nth(1, it)))))
            else m
        )
        return xav_a64_gc_blk_defs(tail(insts), m1)

# Walk the straight-line single-predecessor entry trap-guard chain from `bn`, adding guarded fixnum vars to `acc`.
# local
def xav_a64_gc_entry_guards_loop(bm: dict[Any, Any], pc: XaiStrIntMap, bn, vis: XaiStrSet, fuel: int, acc: XaiStrSet) -> XaiStrSet:
    if ((fuel <= 0) or (not stringp(bn)) or (bn in vis) or (not (bn in bm))):
        return acc
    else:
        b = bm.get(bn)
        body0 = tail(tail(tail(b)))
        body = (
            tail(body0)
            if (pairp(body0) and pairp(head(body0)) and al_equal(xav_air_id(head(head(body0))), "attrs"))
            else body0
        )
        tm = xav_a64_gc_last_elem(body)
        if (not (al_truthy(xav_a64_gc_guard_body_pure_p(body)) and
            pairp(tm) and
            al_equal(xav_air_id(head(tm)), "br") and
            al_num_eq(xav_list_len(tm), 4))):
            return acc
        else:
            cn = xav_air_id(nth(1, tm))
            t0 = xav_a64_gc_plain_bref(nth(2, tm))
            t1 = xav_a64_gc_plain_bref(nth(3, tm))
            tr0 = (xav_a64_gc_pure_trap_p(bm, t0) if stringp(t0) else None)
            tr1 = (xav_a64_gc_pure_trap_p(bm, t1) if stringp(t1) else None)
            defs = (xav_a64_gc_blk_defs(body, {}) if (stringp(cn) and (al_truthy(tr0) or al_truthy(tr1))) else {})
            if (al_truthy(tr1) and
                (not al_truthy(tr0)) and
                stringp(t0) and
                al_num_eq(al_map_get_or(pc, t0, 0), 1)):
                v = (xav_a64_gc_match_fix_guard(defs, cn, "l.eq") if stringp(cn) else None)
                return xav_a64_gc_entry_guards_loop(bm, pc, t0, map_put(vis, bn, True), al_wrap((fuel - 1)), (map_put(acc, v, True) if stringp(v) else acc))
            elif (al_truthy(tr0) and
                (not al_truthy(tr1)) and
                stringp(t1) and
                al_num_eq(al_map_get_or(pc, t1, 0), 1)):
                v = (xav_a64_gc_match_fix_guard(defs, cn, "l.ne") if stringp(cn) else None)
                return xav_a64_gc_entry_guards_loop(bm, pc, t1, map_put(vis, bn, True), al_wrap((fuel - 1)), (map_put(acc, v, True) if stringp(v) else acc))
            else:
                return acc

# Add entry-dominating fixnum trap-guard variables of AIR-L `blks` into `acc` (skipped when any `handler` block exists).
def xav_a64_gc_entry_fix_guards(blks, acc: XaiStrSet) -> XaiStrSet:
    if ((not pairp(blks)) or al_truthy(xav_a64_gc_any_handler_p(blks))):
        return acc
    else:
        entry, bm, pc = xav_a64_gc_entry_cfg(blks, None, {}, {})
        if (stringp(entry) and al_num_eq(al_map_get_or(pc, entry, 0), 0)):
            return xav_a64_gc_entry_guards_loop(bm, pc, entry, {}, 16, acc)
        else:
            return acc

# Save spilled `500+r` unsigned upper bounds into `7000+off` (`6000..6999`) across `x29` frame stores (`-1000 <= off < 0`).
def xav_a64_sa_spoff_ub_store(op: str, ins: list[Any], so_in, so_out):
    if (so_in is None):
        return so_out
    elif ((al_eq(op, sym("stur-x")) or al_eq(op, sym("str-x"))) and
        al_equal(xav_i2(ins), 29) and
        (xav_i3(ins) < 0) and
        (xav_i3(ins) >= -1000) and
        al_truthy(fixnump(xav_i1(ins))) and
        (al_wrap((500 + xav_i1(ins))) in so_in)):
        return map_put(({} if (so_out is None) else so_out), al_wrap((7000 + xav_i3(ins))), so_in.get(al_wrap((500 + xav_i1(ins)))))
    elif (al_eq(op, sym("stp-off")) and
        al_equal(xav_i3(ins), 29) and
        al_truthy(fixnump(xav_i4(ins))) and
        (xav_i4(ins) < 0) and
        (xav_i4(ins) >= -125)):
        o1 = al_wrap((8 * xav_i4(ins)))
        o2 = al_wrap((o1 + 8))
        r1 = xav_i1(ins)
        r2 = xav_i2(ins)
        s1 = (
            map_put(({} if (so_out is None) else so_out), al_wrap((7000 + o1)), so_in.get(al_wrap((500 + r1))))
            if (al_truthy(fixnump(r1)) and (al_wrap((500 + r1)) in so_in))
            else so_out
        )
        if (al_truthy(fixnump(r2)) and (al_wrap((500 + r2)) in so_in)):
            return map_put(({} if (s1 is None) else s1), al_wrap((7000 + o2)), so_in.get(al_wrap((500 + r2))))
        else:
            return s1
    else:
        return so_out

# Record raw 1-byte unsigned load marker `550+d -> 1` (`0..255`, preserved only across `mov-rr`, cleared on any other op).
def xav_a64_sa_step_u8idx(op: str, ins: list[Any], so_in, so_out):
    d = xav_i1(ins)
    if (not (al_truthy(fixnump(d)) and (d >= 0) and (d < 30))):
        return so_out
    elif (al_eq(op, sym("ldr-b")) or al_eq(op, sym("ldur-b")) or al_eq(op, sym("ldr-rb"))):
        return map_put(({} if (so_out is None) else so_out), al_wrap((550 + d)), 1)
    elif (al_eq(op, sym("mov-rr")) and
        (not (so_in is None)) and
        al_truthy(fixnump(xav_i2(ins))) and
        (al_wrap((550 + xav_i2(ins))) in so_in)):
        return map_put(({} if (so_out is None) else so_out), al_wrap((550 + d)), 1)
    else:
        return so_out

# Full fail-closed 10-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks, TC & CS).
def xav_a64_sa_top_sum(rm: int) -> list[Any]:
    return [
        (rm | (al_wrap((4294902015 << 8)) | (1099511627776 | 6597069766656))),
        1099511627775,
        1099511627775,
        1099511627775,
        1099511627775,
        (1048575 | (al_wrap((1023 << 20)) | al_wrap((65535 << 30)))),
        -281474976710657,
        8589934591,
        561850441793536,
        126100789566636031
    ]

# Pointwise union of two 10-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
def xav_a64_sa_sum_or(a: list[Any], b: list[Any]) -> list[Any]:
    ta = al_at(a, 7)
    tb = al_at(b, 7)
    ha = ((ta >> 51) & 255)
    hb = ((tb >> 51) & 255)
    tlo = (((ta & 8589934591) | (tb & 8589934591)) | al_wrap(((ha if (ha > hb) else hb) << 51)))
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
        t7,
        (al_at(a, 8) | al_at(b, 8)),
        (al_at(a, 9) | al_at(b, 9))
    ]

# True when 1-source ALU opcode `op` reads `SP` (rather than `XZR`) for register operand `31`.
def xav_a64_sa_alu1_sp_p(op: str) -> bool:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")):
        return True
    else:
        return None

# Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
def xav_a64_sa_fail_closed(order: list[Any], sums: dict[Any, Any]) -> tuple[dict[Any, Any], int, int, XaiIntIntMap, int]:
    top = xav_a64_sa_top_sum(255)
    return (xav_list_fold((lambda acc, nm: map_put(acc, nm, top)), sums, order), al_at(top, 0), 1023, map_put({}, -1, 1023), al_at(top, 9))

# Update `tcm[30..58]` across `(ldp-off/ldp-post r1 r2 b imm)`, clearing overwritten `r1`/`r2` bits and restoring `380`.
def xav_a64_sa_ldp_tcm(op: str, r1: int, r2: int, b: int, off: int, sp_off, tcm0: int) -> int:
    t1 = xav_a64_tcm_set_nt5(xav_a64_tcm_set_nt5(tcm0, r1, None), r2, None)
    if (al_eq(op, sym("ldp-off")) and al_equal(b, 29) and (not (sp_off is None)) and (380 in sp_off)):
        if al_num_eq(sp_off.get(380), off):
            return xav_a64_tcm_set_nt5(t1, r1, True)
        elif al_num_eq(sp_off.get(380), al_wrap((off + 8))):
            return xav_a64_tcm_set_nt5(t1, r2, True)
        else:
            return t1
    else:
        return t1

# Scan backward from `j` down to `s` (stopping at any label, call, or write to `x1`) to find a spill `(stur-x 1 29 off)`
# matching `off < 0` so a `:ok`/`:err` MV-discriminant clearing `x1` also clears its spilled frame copy.
def xav_a64_sa_find_x1_spill(imap: list[Any], s: int, j: int) -> int:
    if (j < s):
        return 0
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if ((al_eq(op, sym("stur-x")) or al_eq(op, sym("str-x"))) and
            al_equal(xav_i1(ins), 1) and
            al_equal(xav_i2(ins), 29) and
            al_truthy(fixnump(xav_i3(ins))) and
            (xav_i3(ins) < 0)):
            return xav_i3(ins)
        elif (al_eq(op, sym("lbl")) or
            al_eq(op, sym("bl")) or
            al_eq(op, sym("blr")) or
            al_eq(op, sym("b")) or
            al_eq(op, sym("br")) or
            al_eq(op, sym("ret"))):
            return 0
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & 2), 0)):
            return 0
        else:
            return xav_a64_sa_find_x1_spill(imap, s, al_wrap((j - 1)))

# Extract the effective TC store-sink mask from summary slot `tr` (using probed `tsink[0..7]` when bit 41 is set,
# probed `tsink[8..15]` when bit 50 is set, preserving high slot count `hi-n` in bits 51..58, and falling back otherwise).
def xav_a64_sa_tsink_mask(tr: int) -> int:
    lo = (((tr >> 33) & 255) if (not al_num_eq((tr & 2199023255552), 0)) else (tr & 255))
    hi = (
        al_wrap((((tr >> 42) & 255) << 8))
        if (not al_num_eq((tr & 1125899906842624), 0))
        else (tr & 65280)
    )
    hn = al_wrap((((tr >> 51) & 255) << 51))
    return (lo | (hi | (hn | (tr & 8589869056))))

# Update `sp-off` across generic `stp-off` frame-slot spills for `380` (`may-t5 == 0` slot), only recording `380` when
# the spilled register actually carries `gen` (bit 10) AND `nt5` in `tcm`.
def xav_a64_sa_generic_spoff(op: str, ins: list[Any], sp_off, tcm: int, p0: int, p1: int, p2: int, p3: int, p4: int, p5: int):
    if (al_eq(op, sym("stp-off")) and
        al_equal(xav_i3(ins), 29) and
        al_truthy(fixnump(xav_i4(ins))) and
        (xav_i4(ins) < 0)):
        o1 = al_wrap((8 * xav_i4(ins)))
        o2 = al_wrap((o1 + 8))
        r1 = xav_i1(ins)
        r2 = xav_i2(ins)
        k2 = (
            (
                al_bool((not al_num_eq((xav_a64_p_get(r2, p0, p1, p2, p3, p4, p5) & 1024), 0)))
                if al_truthy(xav_a64_tcm_nt5_p(tcm, r2))
                else None
            )
            if al_truthy(fixnump(r2))
            else None
        )
        k1 = (
            (
                al_bool((not al_num_eq((xav_a64_p_get(r1, p0, p1, p2, p3, p4, p5) & 1024), 0)))
                if al_truthy(xav_a64_tcm_nt5_p(tcm, r1))
                else None
            )
            if al_truthy(fixnump(r1))
            else None
        )
        if al_truthy(k2):
            return map_put(({} if (sp_off is None) else sp_off), 380, o2)
        elif al_truthy(k1):
            return map_put(({} if (sp_off is None) else sp_off), 380, o1)
        elif ((not (sp_off is None)) and
            (380 in sp_off) and
            (al_num_eq(sp_off.get(380), o1) or al_num_eq(sp_off.get(380), o2))):
            return map_del(sp_off, 380)
        else:
            return sp_off
    else:
        return sp_off

# True when `c` is an exact unshifted `xstr_* + 2` tagged-base marker (verified length, empty `bl == 0`, or unshifted `xstr_* + 2`).
def xav_a64_sa_str_base_mark_p(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, -281474976720000)) or
        (al_bool(al_num_eq(c, -281474976710668)) or al_bool((xav_a64_xstr_base_len(c) > 0)))
    )

# True when `c` is an exact unshifted tagged static object literal marker (`xstr_* + 2`, `xclo* + 4`, or merged vec-base).
def xav_a64_sa_vec_base_mark_p(c: int) -> bool:
    return al_or(
        xav_a64_sa_str_base_mark_p(c),
        lambda: al_or(xav_a64_sclo_mark_p(c), lambda: al_bool(al_num_eq(c, -281474976710669)))
    )

# True when GPR `r` (0..29) has been modified by ALU arithmetic on static provenance (`sp-off[395]` bit `r`).
def xav_a64_sa_reg_shifted_p(sp_off, r: int) -> bool:
    return (
        al_bool((not (sp_off is None))) and
        (
            al_bool((r >= 0)) and
            (
                al_bool((r < 30)) and
                al_bool((not al_num_eq((al_map_get_or(sp_off, 395, 0) & xav_bit(r)), 0)))
            )
        )
    )

# Update bit `b` (0..32) of `so[395]` (shifted GPRs `0..29`, TC-shifted `30`, unknown-stack-shifted `31`, any-slot-shifted `32`).
def xav_a64_sa_sh_set(so, b: int, flag: bool):
    cur = (0 if (so is None) else al_map_get_or(so, 395, 0))
    if ((not al_truthy(flag)) and al_num_eq(cur, 0)):
        return so
    elif al_truthy(flag):
        nv = (cur | xav_bit(b))
        if al_num_eq(nv, cur):
            return so
        else:
            return map_put(({} if (so is None) else so), 395, nv)
    else:
        nv = (cur & (xav_bit(b) ^ 8589934591))
        if al_num_eq(nv, cur):
            return so
        elif al_num_eq(nv, 0):
            m = map_del(so, 395)
            if al_num_eq(al_len(m), 0):
                return None
            else:
                return m
        else:
            return map_put(so, 395, nv)

# Track shifted-pointer state in `so-out[395]` across a 1-source GPR ALU op writing `d` from `sr` with provenance `v`.
def xav_a64_sa_sh_alu1(op: str, d: int, sr, v: int, so_in, so_out):
    if ((d < 0) or (d >= 30)):
        return so_out
    elif al_num_eq(v, 0):
        return xav_a64_sa_sh_set(so_out, d, None)
    elif al_eq(op, sym("mov-rr")):
        return xav_a64_sa_sh_set(so_out, d, (xav_a64_sa_reg_shifted_p(so_in, sr) if al_truthy(fixnump(sr)) else None))
    else:
        return xav_a64_sa_sh_set(so_out, d, True)

# Track shifted-pointer state in `so-out[395]` across a 2-source GPR ALU/`csel` op writing `d` with provenance `v`.
def xav_a64_sa_sh_alu2(op: str, d: int, s1, s2, v: int, so_in, so_out):
    if ((d < 0) or (d >= 30)):
        return so_out
    elif al_num_eq(v, 0):
        return xav_a64_sa_sh_set(so_out, d, None)
    elif al_eq(op, sym("csel")):
        return xav_a64_sa_sh_set(so_out, d, al_or(
            (xav_a64_sa_reg_shifted_p(so_in, s1) if al_truthy(fixnump(s1)) else None),
            lambda: (xav_a64_sa_reg_shifted_p(so_in, s2) if al_truthy(fixnump(s2)) else None)
        ))
    else:
        return xav_a64_sa_sh_set(so_out, d, True)

# Track shifted-pointer state in `so-out[395]` across `movk d imm hw`.
def xav_a64_sa_sh_movk(d, so_out, p0: int, p1: int, p2: int, p3: int, p4: int, p5: int):
    if (al_truthy(fixnump(d)) and
        (d >= 0) and
        (d < 30) and
        (not al_num_eq(xav_a64_p_get(d, p0, p1, p2, p3, p4, p5), 0))):
        return xav_a64_sa_sh_set(so_out, d, True)
    else:
        return so_out

# Mark every 8-byte aligned frame word in `[w..hi)` (`w < 0`, `w >= -1000`) as shifted in `so` (`8000+w -> 1`).
# local
def xav_a64_sa_sh_mark_span(so, w: int, hi: int):
    if ((w >= hi) or (w >= 0) or (w < -1000)):
        return so
    else:
        return xav_a64_sa_sh_mark_span(map_put(so, al_wrap((8000 + w)), 1), al_wrap((w + 8)), hi)

# Record per-slot (`7000..7999` + bit 32), unknown-stack (bit 31), or TC (bit 30) shifted-spill state for store `ins`.
# Treats all FP/SIMD stores (`fp-st`) as shifted-tainted, covering fixed-offset, multi-word, sub-word, indexed, and atomic stores.
def xav_a64_sa_sh_store(op: str, ins: list[Any], sp_rel: int, spm: int, tcm: int, so_in, so_out):
    sh = (0 if (so_in is None) else al_map_get_or(so_in, 395, 0))
    fp_st = al_or(
        xav_a64_fp_store_op_p(op),
        lambda: (al_eq(op, sym("str-rd")) or (al_eq(op, sym("str-rs")) or al_eq(op, sym("str-rq"))))
    )
    r1 = (-1 if al_truthy(fp_st) else xav_i1(ins))
    r2 = (
        xav_i2(ins)
        if (al_eq(op, sym("stp-off")) or
            al_eq(op, sym("stp-pre")) or
            al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("stlxr-x")) or al_equal(__xar_k, sym("stlxr-w")) or al_equal(__xar_k, sym("stlxr-h")) or al_equal(__xar_k, sym("stlxr-b")) or al_equal(__xar_k, sym("casal-x")) or al_equal(__xar_k, sym("casal-w")) or al_equal(__xar_k, sym("casal-h")) or al_equal(__xar_k, sym("casal-b")) else None))(op)))
        else -1
    )
    h1 = (
        fp_st
        if al_truthy(fp_st)
        else (
            (
                al_bool((r1 >= 0)) and
                (al_bool((r1 < 30)) and al_bool((not al_num_eq((sh & xav_bit(r1)), 0))))
            )
            if al_truthy(fixnump(r1))
            else None
        )
    )
    h2 = (
        fp_st
        if al_truthy(fp_st)
        else (
            (
                al_bool((r2 >= 0)) and
                (al_bool((r2 < 30)) and al_bool((not al_num_eq((sh & xav_bit(r2)), 0))))
            )
            if al_truthy(fixnump(r2))
            else None
        )
    )
    if (not (al_truthy(h1) or al_truthy(h2))):
        return so_out
    else:
        db = xav_a64_dyn_store_base(ins)
        if (db >= 0):
            di = xav_a64_dyn_index(ins)
            sp_hit = (
                al_bool(al_num_eq(db, 29)) or
                (
                    al_bool(al_num_eq(db, 31)) or
                    (
                        (
                            al_bool((db >= 0)) and
                            (al_bool((db < 31)) and al_bool((not al_num_eq((spm & xav_bit(db)), 0))))
                        ) or
                        (
                            al_bool(al_num_eq(di, 29)) or
                            (
                                al_bool(al_num_eq(di, 31)) or
                                (
                                    al_bool((di >= 0)) and
                                    (al_bool((di < 31)) and al_bool((not al_num_eq((spm & xav_bit(di)), 0))))
                                )
                            )
                        )
                    )
                )
            )
            tc_hit = (
                al_bool(al_num_eq(db, 28)) or
                (
                    (
                        al_bool((db >= 0)) and
                        (al_bool((db < 31)) and al_bool((not al_num_eq((tcm & xav_bit(db)), 0))))
                    ) or
                    (
                        al_bool(al_num_eq(di, 28)) or
                        (
                            al_bool((di >= 0)) and
                            (al_bool((di < 31)) and al_bool((not al_num_eq((tcm & xav_bit(di)), 0))))
                        )
                    )
                )
            )
            s1 = (xav_a64_sa_sh_set(so_out, 31, True) if al_truthy(sp_hit) else so_out)
            if al_truthy(tc_hit):
                return xav_a64_sa_sh_set(s1, 30, True)
            else:
                return s1
        else:
            is_st, base, lo, hi = xav_a64_store_span(ins)
            if (not al_truthy(is_st)):
                return so_out
            else:
                has_x = (
                    al_bool(al_num_eq(base, 29)) or
                    (
                        (al_bool(al_num_eq(base, 31)) and al_bool((sp_rel <= 0))) or
                        (al_bool((not (so_in is None))) and al_bool((base in so_in)))
                    )
                )
                xlo = (lo if al_num_eq(base, 29) else (al_wrap((sp_rel + lo)) if al_num_eq(base, 31) else (al_wrap((so_in.get(base) + lo)) if al_truthy(has_x) else 0)))
                xhi = al_wrap((xlo + al_wrap((hi - lo))))
                w0 = (xlo & -8)
                if (al_truthy(has_x) and (xlo < 0) and (w0 >= -1000) and (xhi <= 0)):
                    s0 = xav_a64_sa_sh_set(so_out, 32, True)
                    if ((not al_truthy(fp_st)) and
                        (al_eq(op, sym("stp-off")) or al_eq(op, sym("stp-pre"))) and
                        al_num_eq((xlo & 7), 0)):
                        s1 = (map_put(s0, al_wrap((8000 + xlo)), 1) if al_truthy(h1) else s0)
                        if (al_truthy(h2) and (al_wrap((xlo + 8)) < 0)):
                            return map_put(s1, al_wrap((8008 + xlo)), 1)
                        else:
                            return s1
                    else:
                        s1 = xav_a64_sa_sh_mark_span(s0, w0, xhi)
                        if al_num_eq((xlo & 7), 0):
                            return s1
                        else:
                            return map_put(s1, al_wrap((8000 + xlo)), 1)
                elif (al_truthy(has_x) or
                    al_num_eq(base, 31) or
                    ((base >= 0) and (base < 31) and (not al_num_eq((spm & xav_bit(base)), 0)))):
                    return xav_a64_sa_sh_set(so_out, 31, True)
                elif (al_num_eq(base, 28) or
                    ((base >= 0) and (base < 31) and (not al_num_eq((tcm & xav_bit(base)), 0)))):
                    return xav_a64_sa_sh_set(so_out, 30, True)
                else:
                    return so_out

# Mark every GPR written by generic op `ins` as shifted in `so1[395]` when its resulting provenance in `nv` is non-zero.
# local
def xav_a64_sa_sh_gen_loop(w30: int, nv: list[Any], so):
    if al_num_eq(w30, 0):
        return so
    else:
        r = xav_a64_first_bit(w30, 0)
        v = xav_a64_p_get(r, al_at(nv, 0), al_at(nv, 1), al_at(nv, 2), al_at(nv, 3), al_at(nv, 4), al_at(nv, 5))
        return xav_a64_sa_sh_gen_loop((w30 & al_wrap((w30 - 1))), nv, (so if al_num_eq(v, 0) else xav_a64_sa_sh_set(so, r, True)))

# Compute `(values so1 acc1 xk1)` for the `else` generic-instruction arm of `xav-a64-sa-blk-step`.
def xav_a64_sa_blk_gen_post(op: str, ins: list[Any], imap: list[Any], i: int, is_ro: bool, sp_off, sp_rel: int, nv: list[Any], st1: int, tr1: int, pk: int, vb0: int, x0k: int, acc: list[Any]):
    st_m = ((st1 & 1023) | (0 if al_num_eq((st1 & 2048), 0) else 512))
    tr_m = (tr1 if al_num_eq((st1 & 2048), 0) else (tr1 | 4294967296))
    acc0a = (xav_a64_sa_oc_record(acc, 1, vb0) if al_num_eq(pk, 2) else acc)
    acc0 = (acc0a if al_num_eq(st_m, 0) else map_put(acc0a, 5, (al_at(acc0a, 5) | st_m)))
    acc1 = (acc0 if al_num_eq(tr_m, 0) else map_put(acc0, 7, xav_a64_sa_tr_or(al_at(acc0, 7), tr_m)))
    so0 = xav_a64_sa_step_u8idx(op, ins, sp_off, (
        xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, al_at(nv, 15))
        if al_truthy(is_ro)
        else al_at(nv, 15)
    ))
    so1 = xav_a64_sa_sh_generic(op, ins, sp_rel, al_at(nv, 9), al_at(nv, 10), sp_off, so0, nv)
    xk1 = (x0k if al_num_eq((xav_a64_gpr_write_mask(ins) & 1), 0) else -281474976710657)
    return (so1, acc1, xk1)

# Track shifted-pointer state across generic `step-generic` instructions (`madd`, `fmov-xd`, `ldr-rx`, `stp-pre`, etc.).
def xav_a64_sa_sh_generic(op: str, ins: list[Any], sp_rel: int, spm: int, tcm: int, so_in, so_out, nv: list[Any]):
    s1 = xav_a64_sa_sh_store(op, ins, sp_rel, spm, tcm, so_in, so_out)
    w30 = (xav_a64_gpr_write_mask(ins) & 1073741823)
    if al_num_eq(w30, 0):
        return s1
    else:
        return xav_a64_sa_sh_gen_loop(w30, nv, s1)

# Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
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

# Track shifted-pointer state across a memory load `(ldur-x/ldp d rb off)`: exact `[x29+off]` frame reloads check
# per-slot `8000+off` (and overlapping aligned words, or bit 31), unknown stack checks bits 31|32, TC checks bit 30,
# and heap loads always mark `d` shifted.
def xav_a64_sa_sh_load_mem(d, rb, off: int, v: int, sp_rel: int, spm: int, tcm: int, so_in, so_out):
    if ((not al_truthy(fixnump(d))) or (d < 0) or (d >= 30) or al_num_eq(v, 0)):
        return so_out
    else:
        sh = (0 if (so_in is None) else al_map_get_or(so_in, 395, 0))
        has_x = (
            True
            if al_equal(rb, 29)
            else (
                True
                if (al_equal(rb, 31) and (sp_rel <= 0))
                else (
                    (al_bool((rb in so_in)) if al_truthy(fixnump(rb)) else None)
                    if (not (so_in is None))
                    else None
                )
            )
        )
        if al_truthy(has_x):
            xlo = (off if al_equal(rb, 29) else (al_wrap((sp_rel + off)) if al_equal(rb, 31) else al_wrap((so_in.get(rb) + off))))
            w0 = (xlo & -8)
            if ((not al_num_eq((sh & 2147483648), 0)) or
                ((not (so_in is None)) and
                    (((xlo < 0) and (xlo >= -1000) and (al_wrap((8000 + xlo)) in so_in)) or
                        ((w0 < 0) and (w0 >= -1000) and (al_wrap((8000 + w0)) in so_in)) or
                        ((not al_num_eq((xlo & 7), 0)) and
                            (al_wrap((w0 + 8)) < 0) and
                            (al_wrap((w0 + 8)) >= -1000) and
                            (al_wrap((8008 + w0)) in so_in))))):
                return xav_a64_sa_sh_set(so_out, d, True)
            else:
                return so_out
        elif (al_equal(rb, 31) or
            (al_truthy(fixnump(rb)) and (rb >= 0) and (rb < 31) and (not al_num_eq((spm & xav_bit(rb)), 0)))):
            if (not al_num_eq((sh & 6442450944), 0)):
                return xav_a64_sa_sh_set(so_out, d, True)
            else:
                return so_out
        elif (al_equal(rb, 28) or
            (al_truthy(fixnump(rb)) and (rb >= 0) and (rb < 31) and (not al_num_eq((tcm & xav_bit(rb)), 0)))):
            if (not al_num_eq((sh & 1073741824), 0)):
                return xav_a64_sa_sh_set(so_out, d, True)
            else:
                return so_out
        else:
            return xav_a64_sa_sh_set(so_out, d, True)

# Collect return-GPR shifted bits `0..7` for `r` in `ret-m` with both `sp-off[395]` bit `r` and non-zero provenance.
# local
def xav_a64_sa_ret_sh_loop(r: int, ret_m: int, sh: int, p0: int, p1: int, acc: int) -> int:
    if (r >= 8):
        return acc
    else:
        rb = xav_bit(r)
        hit = (
            al_bool((not al_num_eq((ret_m & rb), 0))) and
            (
                al_bool((not al_num_eq((sh & rb), 0))) and
                al_bool((not al_num_eq(xav_a64_p_get(r, p0, p1, 0, 0, 0, 0), 0)))
            )
        )
        return xav_a64_sa_ret_sh_loop(al_wrap((r + 1)), ret_m, sh, p0, p1, ((acc | rb) if al_truthy(hit) else acc))

# Compute `sv[8]` bits `40..48` (`ret-sh-gpr` + `ret-sh-tc`) for a `ret` instruction.
def xav_a64_sa_ret_sh_bits(p0: int, p1: int, tc, sp_off, ret_m: int) -> int:
    sh = (0 if (sp_off is None) else al_map_get_or(sp_off, 395, 0))
    if al_num_eq(sh, 0):
        return 0
    else:
        g = xav_a64_sa_ret_sh_loop(0, ret_m, sh, p0, p1, 0)
        tcb = (
            256
            if ((not al_num_eq((sh & 1073741824), 0)) and (not al_num_eq(xav_a64_sa_tc_out(tc), 0)))
            else 0
        )
        return al_wrap(((g | tcb) << 40))

# OR `bits` into `acc[8]` when non-zero (returns `acc` unchanged when `bits == 0`).
def xav_a64_sa_acc_sh(acc: list[Any], bits: int) -> list[Any]:
    if al_num_eq(bits, 0):
        return acc
    else:
        return map_put(acc, 8, (al_at(acc, 8) | bits))

# Loop over return GPRs `0..7` marking `r` shifted when callee shifted `x_r` or returned a caller-shifted input.
# local
def xav_a64_sa_call_ret_sh_loop(r: int, rsh: int, sh_in: int, g0: int, g1: int, np0: int, np1: int, acc: int) -> int:
    if (r >= 8):
        return acc
    else:
        rb = xav_bit(r)
        npr = xav_a64_p_get(r, np0, np1, 0, 0, 0, 0)
        hit = (
            (
                True
                if (not al_num_eq((rsh & rb), 0))
                else (
                    lambda dep:
                        al_bool((not al_num_eq((dep & sh_in), 0)))
                )((
                        ((g0 >> (al_wrap((r * 10)) & 63)) & 1023)
                        if (r < 5)
                        else ((g1 >> (al_wrap((al_wrap((r - 5)) * 10)) & 63)) & 1023)
                    ))
            )
            if (not al_num_eq(npr, 0))
            else None
        )
        return xav_a64_sa_call_ret_sh_loop(al_wrap((r + 1)), rsh, sh_in, g0, g1, np0, np1, ((acc | rb) if al_truthy(hit) else acc))

# Compute 9-bit post-call shifted mask (`0..7` = return GPRs, bit `8` = TC-out) across a direct, tail, or `rt_*` call.
def xav_a64_sa_call_ret_sh(sv, rt_pm: int, sp_off, np0: int, np1: int, ntc) -> int:
    if (not vecp(sv)):
        if ((not al_num_eq(rt_pm, 0)) and (not al_num_eq((np0 & 4095), 0))):
            return 1
        else:
            return 0
    else:
        sh0 = (0 if (sp_off is None) else al_map_get_or(sp_off, 395, 0))
        sh_in = ((sh0 & 255) | (0 if al_num_eq((sh0 & 1073741824), 0) else 768))
        rsh = (((al_at(sv, 8) >> 40) & 511) if (al_len(sv) >= 9) else 0)
        if (al_num_eq(rsh, 0) and al_num_eq(sh_in, 0)):
            return 0
        else:
            g = xav_a64_sa_call_ret_sh_loop(0, rsh, sh_in, al_at(sv, 1), al_at(sv, 2), np0, np1, 0)
            tco_dep = ((al_at(sv, 5) >> 10) & 1023)
            tcb = (
                256
                if ((not al_num_eq(xav_a64_sa_tc_out(ntc), 0)) and
                    ((not al_num_eq((rsh & 256), 0)) or (not al_num_eq((tco_dep & sh_in), 0))))
                else 0
            )
            return (g | tcb)

# Apply 9-bit post-call shifted mask `out-sh` into `so[395]` (bits `0..7` directly; bit `8` sets spilled-shift bit 30).
def xav_a64_sa_sh_apply_call(so, out_sh: int):
    if al_num_eq(out_sh, 0):
        return so
    else:
        m = ((out_sh & 255) | (0 if al_num_eq((out_sh & 256), 0) else 1073741824))
        cur = (0 if (so is None) else al_map_get_or(so, 395, 0))
        nv = (cur | m)
        if al_num_eq(nv, cur):
            return so
        else:
            return map_put(({} if (so is None) else so), 395, nv)

# Classify whether `(ldur-x d rb off)` cleanly reads a string length (`1`) or guarded tag-5 vector length (`2`), else `0`.
# Rejects shifted bases (`sp-off[395]`), frame/TC bases, and locally generated non-object static addresses (`v0 & 1024`).
def xav_a64_sa_str_len_ld_k(op: str, off: int, rb, v0: int, xlens: XaiStrIntMap, spm: int, tcm: int, sp_off, imap: list[Any], idx: int) -> int:
    if (not (al_eq(op, sym("ldur-x")) and
        al_truthy(fixnump(rb)) and
        (rb >= 0) and
        (rb < 28) and
        al_num_eq(((spm | tcm) & xav_bit(rb)), 0) and
        ((sp_off is None) or (not (rb in sp_off))) and
        (not al_truthy(xav_a64_sa_reg_shifted_p(sp_off, rb))))):
        return 0
    else:
        gen_p = al_bool((not al_num_eq((v0 & 1024), 0)))
        bc = (0 if (sp_off is None) else al_map_get_or(sp_off, al_wrap((300 + rb)), 0))
        if (al_num_eq(off, 6) and
            (al_len(xlens) > 0) and
            ((not al_truthy(gen_p)) or al_truthy(xav_a64_sa_str_base_mark_p(bc)))):
            return 1
        elif (al_num_eq(off, 3) and
            (idx > 5) and
            al_truthy(xav_a64_sa_vec_len_guard_p(
                imap,
                al_wrap((idx - 1)),
                (al_wrap((idx - 24)) if (al_wrap((idx - 24)) > 0) else 0),
                rb,
                None
            )) and
            ((not al_truthy(gen_p)) or al_truthy(xav_a64_sa_vec_base_mark_p(bc)))):
            return 2
        else:
            return 0

# Record object-cleansed parameter bits (`1`: `oc-str` bits 0..9; `2`: `oc-vec` bits 10..19) into summary slot `acc[8]`.
def xav_a64_sa_oc_record(acc: list[Any], oc_k: int, v0: int) -> list[Any]:
    p = (v0 & 1023)
    if (al_num_eq(oc_k, 0) or al_num_eq(p, 0)):
        return acc
    else:
        bits = (p if al_num_eq(oc_k, 1) else al_wrap((p << 10)))
        return map_put(acc, 8, (al_at(acc, 8) | bits))

# Union all 10-bit parameter dependency lanes packed in summary words `w0` (lanes 0..4) and `w1` (lanes 5..7).
def xav_a64_sa_sum_p10_union(w0: int, w1: int) -> int:
    a = ((w0 & 1023) | (((w0 >> 10) & 1023) | (((w0 >> 20) & 1023) | (((w0 >> 30) & 1023) | ((w0 >> 40) & 1023)))))
    b = ((w1 & 1023) | (((w1 >> 10) & 1023) | ((w1 >> 20) & 1023)))
    return (a | b)

# Finalize `res[8]` using the no-cleansing probe summary `rno`, keeping only `oc` params reaching a store or return.
def xav_a64_sa_finalize_oc(res: list[Any], rno: list[Any]) -> list[Any]:
    oc0 = al_at(res, 8)
    oc_s = (oc0 & 1023)
    oc_v = ((oc0 >> 10) & 1023)
    oc_all = (oc_s | oc_v)
    rsh = (oc0 & 561850441793536)
    oc_wr = ((al_at(rno, 5) & 1023) & oc_all)
    ret_g = xav_a64_sa_sum_p10_union(al_at(rno, 1), al_at(rno, 2))
    ret_f = (xav_a64_sa_sum_p10_union(al_at(rno, 3), al_at(rno, 4)) | ((al_at(rno, 5) >> 20) & 1023))
    ret_tc = ((al_at(rno, 5) >> 10) & 1023)
    oc_ret = ((ret_g | (ret_f | ret_tc)) & oc_all)
    keep = (oc_wr | oc_ret)
    rfp = (0 if al_num_eq((ret_f & oc_all), 0) else 562949953421312)
    rtc = (0 if al_num_eq((ret_tc & oc_all), 0) else 1125899906842624)
    oc1 = ((oc_s & keep) | (al_wrap(((oc_v & keep) << 10)) | (al_wrap((oc_wr << 20)) | (al_wrap((oc_ret << 30)) | (rsh | (rfp | rtc))))))
    if al_num_eq(oc1, oc0):
        return res
    else:
        return map_put(res, 8, oc1)

# Fold `oc` from callee `sv[8]` across caller args `k..7` in summary pass, returning `(values bwr bret ns nv)`.
# local
def xav_a64_sa_call_oc_loop(k: int, oc_s: int, oc_v: int, oc_wr: int, oc_ret: int, p0: int, p1: int, sp_off, no_oc: bool, bwr: int, bret: int, ns: int, nv: int) -> tuple[int, int, int, int]:
    if (k >= 8):
        return (bwr, bret, ns, nv)
    else:
        kb = xav_bit(k)
        in_s = al_bool((not al_num_eq((oc_s & kb), 0)))
        in_v = al_bool((not al_num_eq((oc_v & kb), 0)))
        in_wr = al_bool((not al_num_eq((oc_wr & kb), 0)))
        in_ret = al_bool((not al_num_eq((oc_ret & kb), 0)))
        if (not ((al_truthy(in_s) or al_truthy(in_v)) and (al_truthy(in_wr) or al_truthy(in_ret)))):
            return xav_a64_sa_call_oc_loop(al_wrap((k + 1)), oc_s, oc_v, oc_wr, oc_ret, p0, p1, sp_off, no_oc, bwr, bret, ns, nv)
        else:
            pk = xav_a64_p_get(k, p0, p1, 0, 0, 0, 0)
            p10 = (pk & 1023)
            gen_p = al_bool((not al_num_eq((pk & 1024), 0)))
            ck = (0 if (sp_off is None) else al_map_get_or(sp_off, al_wrap((300 + k)), 0))
            gen_bad = (
                al_or(
                    (al_bool((not al_truthy(xav_a64_sa_str_base_mark_p(ck)))) if al_truthy(in_s) else None),
                    lambda: (al_bool((not al_truthy(xav_a64_sa_vec_base_mark_p(ck)))) if al_truthy(in_v) else None)
                )
                if al_truthy(gen_p)
                else None
            )
            sh_p = (
                (no_oc if al_truthy(no_oc) else xav_a64_sa_reg_shifted_p(sp_off, k))
                if (not al_num_eq(p10, 0))
                else None
            )
            bk = ((1024 if al_truthy(gen_bad) else 0) | (p10 if al_truthy(sh_p) else 0))
            bwr1 = ((bwr | (bk & 1023)) if al_truthy(in_wr) else bwr)
            bret1 = ((bret | bk) if al_truthy(in_ret) else bret)
            ns1 = ((ns | p10) if ((not al_truthy(no_oc)) and al_truthy(in_s) and (not al_truthy(sh_p))) else ns)
            nv1 = ((nv | p10) if ((not al_truthy(no_oc)) and al_truthy(in_v) and (not al_truthy(sh_p))) else nv)
            return xav_a64_sa_call_oc_loop(al_wrap((k + 1)), oc_s, oc_v, oc_wr, oc_ret, p0, p1, sp_off, no_oc, bwr1, bret1, ns1, nv1)

# Propagate callee `sv[8]` object-cleansing contract in summary pass, scoping store/return taint strictly to `oc-wr`/`oc-ret`.
def xav_a64_sa_call_oc(sv, p0: int, p1: int, fp0: int, fp1: int, fph: int, tc, sp_off, np0: int, np1: int, nfp0: int, nfp1: int, ntc, no_oc: bool, acc: list[Any]) -> tuple[int, int, int, int, tuple[XaiIntIntMap, int] | None, list[Any]]:
    if (not (vecp(sv) and (al_len(sv) >= 9) and (not al_num_eq((al_at(sv, 8) & 1048575), 0)))):
        return (np0, np1, nfp0, nfp1, ntc, acc)
    else:
        oc = al_at(sv, 8)
        oc_s = (oc & 1023)
        oc_v = ((oc >> 10) & 1023)
        oc_wr = ((oc >> 20) & 1023)
        oc_ret = ((oc >> 30) & 1023)
        oc_eff = (oc_wr | oc_ret)
        if al_num_eq(oc_eff, 0):
            return (np0, np1, nfp0, nfp1, ntc, acc)
        else:
            bwr0, bret0, ns0, nv0 = xav_a64_sa_call_oc_loop(0, oc_s, oc_v, oc_wr, oc_ret, p0, p1, sp_off, no_oc, 0, 0, 0, 0)
            fp_in = (
                xav_a64_fp_caller_union(fp0, fp1, fph)
                if ((not al_num_eq((oc_eff & 256), 0)) and
                    ((not al_num_eq(fp0, 0)) or (not al_num_eq(fp1, 0)) or (not al_num_eq(fph, 0))))
                else 0
            )
            tc_in = (xav_a64_sa_tc_out(tc) if (not al_num_eq((oc_eff & 512), 0)) else 0)
            tc_p10 = (tc_in & 1023)
            tc_sh = (
                (
                    no_oc
                    if al_truthy(no_oc)
                    else (
                        al_bool((not (sp_off is None))) and
                        al_bool((not al_num_eq((al_map_get_or(sp_off, 395, 0) & 1073741824), 0)))
                    )
                )
                if (not al_num_eq(tc_p10, 0))
                else None
            )
            tc_bad = ((tc_in & 1024) | (tc_p10 if al_truthy(tc_sh) else 0))
            ns = (
                (ns0 | tc_p10)
                if ((not al_truthy(no_oc)) and (not al_truthy(tc_sh)) and (not al_num_eq((oc_s & 512), 0)))
                else ns0
            )
            nv = (
                (nv0 | tc_p10)
                if ((not al_truthy(no_oc)) and (not al_truthy(tc_sh)) and (not al_num_eq((oc_v & 512), 0)))
                else nv0
            )
            bwr = (bwr0 | ((0 if al_num_eq((oc_wr & 256), 0) else (fp_in & 1023)) | (0 if al_num_eq((oc_wr & 512), 0) else (tc_bad & 1023))))
            bret = (bret0 | ((0 if al_num_eq((oc_ret & 256), 0) else fp_in) | (0 if al_num_eq((oc_ret & 512), 0) else tc_bad)))
            p5 = (
                0
                if al_num_eq(bret, 0)
                else (bret | (al_wrap((bret << 12)) | (al_wrap((bret << 24)) | (al_wrap((bret << 36)) | al_wrap((bret << 48))))))
            )
            p3 = (0 if al_num_eq(bret, 0) else (bret | (al_wrap((bret << 12)) | al_wrap((bret << 24)))))
            t0 = (np0 if al_num_eq(bret, 0) else (np0 | p5))
            t1 = (np1 if al_num_eq(bret, 0) else (np1 | p3))
            tfp0 = (
                (nfp0 | p5)
                if ((not al_num_eq(bret, 0)) and (not al_num_eq((oc & 562949953421312), 0)))
                else nfp0
            )
            tfp1 = (
                (nfp1 | p3)
                if ((not al_num_eq(bret, 0)) and (not al_num_eq((oc & 562949953421312), 0)))
                else nfp1
            )
            ttc = (
                xav_a64_sa_tc_or_unk(ntc, bret)
                if ((not al_num_eq(bret, 0)) and (not al_num_eq((oc & 1125899906842624), 0)))
                else ntc
            )
            acc0 = (acc if al_num_eq(bwr, 0) else map_put(acc, 5, (al_at(acc, 5) | bwr)))
            noc = (0 if al_truthy(no_oc) else (ns | al_wrap((nv << 10))))
            acc1 = (acc0 if al_num_eq(noc, 0) else map_put(acc0, 8, (al_at(acc0, 8) | noc)))
            return (t0, t1, tfp0, tfp1, ttc, acc1)

# Compute bitmask of caller inputs `0..9` violating callee `sv[8]` unshifted static-object cleansing contract in main pass.
# local
def xav_a64_sa_oc_bad_loop(k: int, sa8: int, oc_s: int, oc_v: int, consts: XaiIntIntMap, bad: int) -> int:
    if (k >= 8):
        return bad
    else:
        kb = xav_bit(k)
        if al_num_eq((sa8 & kb), 0):
            return xav_a64_sa_oc_bad_loop(al_wrap((k + 1)), sa8, oc_s, oc_v, consts, bad)
        else:
            ck = al_map_get_or(consts, k, 0)
            fail = (
                (
                    al_bool((not al_num_eq((oc_s & kb), 0))) and
                    al_bool((not al_truthy(xav_a64_sa_str_base_mark_p(ck))))
                ) or
                (
                    al_bool((not al_num_eq((oc_v & kb), 0))) and
                    al_bool((not al_truthy(xav_a64_sa_vec_base_mark_p(ck))))
                )
            )
            return xav_a64_sa_oc_bad_loop(al_wrap((k + 1)), sa8, oc_s, oc_v, consts, ((bad | kb) if al_truthy(fail) else bad))

# Non-zero mask of caller inputs violating `sv[8]` object-cleansing contract (0 when satisfied or `sv[8] == 0`).
def xav_a64_sa_oc_bad_mask(sv, st: list[Any], sa8: int, fsa: int, tcin: int) -> int:
    if (not (vecp(sv) and (al_len(sv) >= 9) and (not al_num_eq((al_at(sv, 8) & 1048575), 0)))):
        return 0
    else:
        oc = al_at(sv, 8)
        oc_s = (oc & 1023)
        oc_v = ((oc >> 10) & 1023)
        oc_all = (oc_s | oc_v)
        b0 = xav_a64_sa_oc_bad_loop(0, sa8, oc_s, oc_v, al_at(st, 13), 0)
        b1 = ((b0 | 256) if ((not al_num_eq(fsa, 0)) and (not al_num_eq((oc_all & 256), 0))) else b0)
        if ((not al_num_eq(tcin, 0)) and (not al_num_eq((oc_all & 512), 0))):
            return (b1 | 512)
        else:
            return b1

# Effective store-sink mask of `sv` in `xav-a64-sa-param-store-err`: adds `oc` violation bits strictly within `oc-wr`.
def xav_a64_sa_oc_hit(sv, st: list[Any], sa8: int, fsa: int, tcin_oc: int, hit0: int) -> int:
    if (not al_num_eq(hit0, 0)):
        return hit0
    else:
        oc_w = (((al_at(sv, 8) >> 20) & 1023) if (vecp(sv) and (al_len(sv) >= 9)) else 0)
        if al_num_eq(oc_w, 0):
            return 0
        else:
            return (xav_a64_sa_oc_bad_mask(sv, st, sa8, fsa, tcin_oc) & oc_w)

# Fail-closed return taint override for `xav-a64-call-sa-pack` when caller violates an `oc-ret` lane of callee `sv[8]`.
def xav_a64_sa_oc_pack(sv, st: list[Any], sa8: int, fsa: int, tcin: int, pack: int) -> int:
    if (not (vecp(sv) and (al_len(sv) >= 9))):
        return pack
    else:
        oc = al_at(sv, 8)
        oc_ret = ((oc >> 30) & 1023)
        if al_num_eq(oc_ret, 0):
            return pack
        else:
            tcin1 = (
                512
                if ((not al_num_eq((oc_ret & 512), 0)) and al_truthy(xav_a64_tcf_has_sa_p(al_at(st, 24))))
                else tcin
            )
            if al_num_eq((xav_a64_sa_oc_bad_mask(sv, st, sa8, fsa, tcin1) & oc_ret), 0):
                return pack
            else:
                fp_b = (0 if al_num_eq((oc & 562949953421312), 0) else al_wrap((4294902015 << 8)))
                tc_b = (0 if al_num_eq((oc & 1125899906842624), 0) else 1099511627776)
                return ((pack & 1152914907537080319) | (255 | (fp_b | tc_b)))

# Additional indirect-call `clo-stin` bits for an address-taken function `nv` whose `oc` params can reach a store.
def xav_a64_sa_oc_ataken_stin(nv: list[Any]) -> int:
    if (al_len(nv) >= 9):
        return ((al_at(nv, 8) >> 20) & 1023)
    else:
        return 0

# Preserve unshifted `xstr_*` (`-281474976720000`) or vec-object (`-281474976710669`) base marker across CFG merges
# whenever every tainted incoming edge holds a matching unshifted base marker (clean edges `sa == 0` hold non-static values).
# local
def xav_a64_merge_oc_loop(m: int, saa: int, sab: int, ca: XaiIntIntMap, cb: XaiIntIntMap, acc: XaiIntIntMap) -> XaiIntIntMap:
    if al_num_eq(m, 0):
        return acc
    else:
        r = xav_a64_first_bit(m, 0)
        m1 = (m & al_wrap((m - 1)))
        if (r in acc):
            return xav_a64_merge_oc_loop(m1, saa, sab, ca, cb, acc)
        else:
            rb = xav_bit(r)
            ac = al_bool(al_num_eq((saa & rb), 0))
            bc = al_bool(al_num_eq((sab & rb), 0))
            va = al_map_get_or(ca, r, 0)
            vb = al_map_get_or(cb, r, 0)
            nv = (-281474976720000 if ((al_truthy(ac) or al_truthy(xav_a64_sa_str_base_mark_p(va))) and
                (al_truthy(bc) or al_truthy(xav_a64_sa_str_base_mark_p(vb)))) else (-281474976710669 if ((al_truthy(ac) or al_truthy(xav_a64_sa_vec_base_mark_p(va))) and
                (al_truthy(bc) or al_truthy(xav_a64_sa_vec_base_mark_p(vb)))) else 0))
            return xav_a64_merge_oc_loop(m1, saa, sab, ca, cb, (acc if al_num_eq(nv, 0) else map_put(acc, r, nv)))

# Merge unshifted static-object base markers into `consts` for tainted registers whose paths are all clean or valid base markers.
def xav_a64_merge_oc_consts(c: XaiIntIntMap, ca: XaiIntIntMap, cb: XaiIntIntMap, sa_a: int, sa_b: int) -> XaiIntIntMap:
    saa = ((sa_a & 1073741823) | (sa_a >> 30))
    sab = ((sa_b & 1073741823) | (sa_b >> 30))
    m = (saa | sab)
    if al_num_eq(m, 0):
        return c
    else:
        return xav_a64_merge_oc_loop(m, saa, sab, ca, cb, c)

# Additional indirect-call `clo-gen` bits for an address-taken function `nv` whose `oc` params can reach a return.
def xav_a64_sa_oc_ataken_gen(nv: list[Any]) -> int:
    oc = (al_at(nv, 8) if (al_len(nv) >= 9) else 0)
    oc_ret = ((oc >> 30) & 1023)
    if al_num_eq(oc_ret, 0):
        return 0
    else:
        return (255 | ((0 if al_num_eq((oc & 562949953421312), 0) else al_wrap((4294902015 << 8))) | (0 if al_num_eq((oc & 1125899906842624), 0) else 1099511627776)))

# Find the single `(lbl Lbody)` immediately above `idx` (within 6 insts, no call/branch/write to `didx`), returning `(values pos lbl)` or `(values -1 nil)`.
# local
def xav_a64_bcs_bce_find_lbl(imap: list[Any], j: int, lim: int, didx: int):
    if (j < lim):
        return (-1, None)
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if al_eq(op, sym("lbl")):
            return (j, xav_i1(ins))
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return (-1, None)
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(didx)), 0)):
            return (-1, None)
        else:
            return xav_a64_bcs_bce_find_lbl(imap, al_wrap((j - 1)), lim, didx)

# True when any instruction in `imap[i..n)` reads `x29` or `sp` (`x31`) as a value operand outside prologue/epilogue
# (`stp-pre 29 30 31 _`, `mov-rr 29 31`, `mov-rr 31 29`, `add-i/sub-i 31 31 _`), flag-only compares, or dead trap args.
# local
def xav_a64_bcs_frame_esc_p(imap: list[Any], i: int, n: int) -> bool:
    if (i >= n):
        return None
    else:
        ins = al_at(imap, i)
        op = head(ins)
        vrm = xav_a64_gpr_val_read_mask(ins)
        if al_num_eq((vrm & 2684354560), 0):
            return xav_a64_bcs_frame_esc_p(imap, al_wrap((i + 1)), n)
        else:
            safe = (
                True
                if (al_eq(op, sym("stp-pre")) and
                    al_equal(xav_i1(ins), 29) and
                    al_equal(xav_i2(ins), 30) and
                    al_equal(xav_i3(ins), 31) and
                    (al_wrap((i + 1)) < n) and
                    al_equal(al_at(imap, al_wrap((i + 1))), [sym("mov-rr"), 29, 31]))
                else (
                    True
                    if al_equal(ins, [sym("mov-rr"), 29, 31])
                    else (
                        True
                        if al_equal(ins, [sym("mov-rr"), 31, 29])
                        else al_or(
                            (
                                (al_equal(xav_i1(ins), 31) and al_equal(xav_i2(ins), 31))
                                if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("add-i")) or al_equal(__xar_k, sym("sub-i")) or al_equal(__xar_k, sym("add-i12")) or al_equal(__xar_k, sym("sub-i12")) else None))(op))
                                else None
                            ),
                            lambda: al_or(
                                (lambda __xar_k: (True if al_equal(__xar_k, sym("cmp-r")) or al_equal(__xar_k, sym("cmp-sp")) or al_equal(__xar_k, sym("cmp-i")) or al_equal(__xar_k, sym("cmp-i12")) or al_equal(__xar_k, sym("cmn-i")) or al_equal(__xar_k, sym("cmn-i12")) or al_equal(__xar_k, sym("ccmp-i")) or al_equal(__xar_k, sym("tst-r")) or al_equal(__xar_k, sym("tst-r-lsl")) or al_equal(__xar_k, sym("tst-r-lsr")) or al_equal(__xar_k, sym("tst-r-asr")) or al_equal(__xar_k, sym("tst-bm")) or al_equal(__xar_k, sym("tst-bm0")) else None))(op),
                                lambda: (
                                    (
                                        (
                                            (
                                                xav_a64_trap_lbl_p(xav_i1(al_at(imap, al_wrap((i + 1)))))
                                                if al_eq(head(al_at(imap, al_wrap((i + 1)))), sym("bl"))
                                                else None
                                            )
                                            if (al_wrap((i + 1)) < n)
                                            else None
                                        )
                                        if al_equal(xav_i2(ins), 31)
                                        else None
                                    )
                                    if al_eq(op, sym("mov-rr"))
                                    else None
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy(safe):
                return xav_a64_bcs_frame_esc_p(imap, al_wrap((i + 1)), n)
            else:
                return True

# True when `ins` may overwrite frame slot `[x29 + off .. x29 + off + 8)` (via `x29` write/overlap or any `sp`-based store).
# local
def xav_a64_bcs_slot_clob_p(ins: list[Any], off: int) -> bool:
    if (not al_num_eq((xav_a64_gpr_write_mask(ins) & 536870912), 0)):
        return True
    else:
        db = xav_a64_dyn_store_base(ins)
        if (db >= 0):
            return (al_bool(al_num_eq(db, 29)) or al_bool(al_num_eq(db, 31)))
        else:
            is_st, base, lo, hi = xav_a64_store_span(ins)
            return (
                (
                    al_bool(al_num_eq(base, 31)) or
                    (al_bool(al_num_eq(base, 29)) and (al_bool((lo < al_wrap((off + 8)))) and al_bool((hi > off))))
                )
                if al_truthy(is_st)
                else None
            )

# True when `ins` neither performs an indirect branch/call nor overwrites `rstr` (or `[x29 + ssl]` when `ssl < 0`).
# local
def xav_a64_bcs_bce_rstr_ok_p(ins: list[Any], rstr: int, ssl: int) -> bool:
    op = head(ins)
    return (
        (
            (
                al_bool((not al_truthy(xav_a64_bcs_slot_clob_p(ins, ssl))))
                if (ssl < 0)
                else al_bool(al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(rstr)), 0))
            )
            if (not al_eq(op, sym("blr")))
            else None
        )
        if (not al_eq(op, sym("br")))
        else None
    )

# True when every branch in `imap[i..n)` targeting `lbl` originates within one `(lo . hi)` interval in `ranges`.
# local
def xav_a64_bcs_bce_in_ranges_p(p: int, ranges: list[Any]) -> bool:
    if (ranges is None):
        return None
    elif ((p >= head(head(ranges))) and (p < tail(head(ranges)))):
        return True
    else:
        return xav_a64_bcs_bce_in_ranges_p(p, tail(ranges))

# Scan `imap[i..n)` ensuring every branch targeting `lbl` comes from an interval in `ranges` (zero direct/indirect side-entry).
# local
def xav_a64_bcs_bce_lbl_closed_p(imap: list[Any], i: int, n: int, lbl, ranges: list[Any], l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> bool:
    if (al_num_eq(i, 0) and
        al_truthy(xav_a64_bcs_ind_hit_p(imap, str(xav_lbl_key(lbl)), l2b, ind_blks))):
        return None
    elif (i >= n):
        return True
    else:
        ins = al_at(imap, i)
        op = head(ins)
        tg = (lambda __xar_k: (xav_i1(ins) if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) else (xav_i2(ins) if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) else (xav_i3(ins) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) else None))))(op)
        if ((not (tg is None)) and
            al_equal(tg, lbl) and
            (not al_truthy(xav_a64_bcs_bce_in_ranges_p(i, ranges)))):
            return None
        else:
            return xav_a64_bcs_bce_lbl_closed_p(imap, al_wrap((i + 1)), n, lbl, ranges, l2b, ind_blks)

# Scan straight-line backward `imap[j..lim)` from `(ldur-x rl oreg 6)` for exact `(mov-rr rstr oreg)` with no label,
# call, branch, or intervening write to `rstr` or `oreg`.
# local
def xav_a64_bcs_bce_mov_oreg_p(imap: list[Any], j: int, lim: int, rstr: int, oreg: int) -> bool:
    if (j < lim):
        return None
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if al_equal(ins, [sym("mov-rr"), rstr, oreg]):
            return True
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return None
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & (xav_bit(rstr) | xav_bit(oreg))), 0)):
            return None
        else:
            return xav_a64_bcs_bce_mov_oreg_p(imap, al_wrap((j - 1)), lim, rstr, oreg)

# Scan straight-line backward `imap[j..lim)` from `(ldur-x/ldp-off iv-t 29 off)` for an unchanged save of `iv-t` to
# `[x29 + off]`, returning the save index or `-1`.
# local
def xav_a64_bcs_bce_find_save(imap: list[Any], j: int, lim: int, iv_t: int, off: int, rstr: int, ssl: int) -> int:
    if (j < lim):
        return -1
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))):
            return -1
        elif ((al_eq(op, sym("stur-x")) or al_eq(op, sym("str-x"))) and
            al_equal(xav_i2(ins), 29) and
            al_equal(xav_i3(ins), off)):
            if al_equal(xav_i1(ins), iv_t):
                return j
            else:
                return -1
        elif (al_eq(op, sym("stp-off")) and al_equal(xav_i3(ins), 29) and al_truthy(fixnump(xav_i4(ins)))):
            o0 = al_wrap((8 * xav_i4(ins)))
            if al_num_eq(o0, off):
                if al_equal(xav_i1(ins), iv_t):
                    return j
                else:
                    return -1
            elif al_num_eq(al_wrap((o0 + 8)), off):
                if al_equal(xav_i2(ins), iv_t):
                    return j
                else:
                    return -1
            else:
                return xav_a64_bcs_bce_find_save(imap, al_wrap((j - 1)), lim, iv_t, off, rstr, ssl)
        elif al_truthy(xav_a64_bcs_slot_clob_p(ins, off)):
            return -1
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return -1
        else:
            return xav_a64_bcs_bce_find_save(imap, al_wrap((j - 1)), lim, iv_t, off, rstr, ssl)

# Scan backward `imap[j..lim)` from a cold backedge's `(add-i iv-t iv-t 8)` to its starting `(lbl Lc)`, ensuring no
# fallthrough into `Lc`, no `rstr`/`ssl` write, no `br`/`blr`, and no `iv-t` write except verified spill-across-call.
# local
def xav_a64_bcs_bce_cold_prefix(imap: list[Any], j: int, lim: int, iv_t: int, rstr: int, ssl: int, fesc: bool) -> int:
    if (j < lim):
        return -1
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if al_eq(op, sym("lbl")):
            if ((j >= 1) and
                al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(al_at(imap, al_wrap((j - 1))))))):
                return j
            else:
                return -1
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) or al_equal(__xar_k, sym("blr")) else None))(op)):
            return -1
        elif (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))):
            return -1
        elif al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)), 0):
            return xav_a64_bcs_bce_cold_prefix(imap, al_wrap((j - 1)), lim, iv_t, rstr, ssl, fesc)
        elif ((not al_truthy(fesc)) and
            al_eq(op, sym("ldur-x")) and
            al_equal(xav_i1(ins), iv_t) and
            al_equal(xav_i2(ins), 29) and
            al_truthy(fixnump(xav_i3(ins))) and
            (xav_i3(ins) < 0)):
            sv = xav_a64_bcs_bce_find_save(imap, al_wrap((j - 1)), lim, iv_t, xav_i3(ins), rstr, ssl)
            if (sv < 0):
                return -1
            else:
                return xav_a64_bcs_bce_cold_prefix(imap, al_wrap((sv - 1)), lim, iv_t, rstr, ssl, fesc)
        elif ((not al_truthy(fesc)) and
            al_eq(op, sym("ldp-off")) and
            al_equal(xav_i3(ins), 29) and
            al_truthy(fixnump(xav_i4(ins))) and
            (xav_i4(ins) < 0) and
            (al_equal(xav_i1(ins), iv_t) or al_equal(xav_i2(ins), iv_t)) and
            (not al_equal(xav_i1(ins), xav_i2(ins)))):
            o0 = al_wrap((8 * xav_i4(ins)))
            off = (o0 if al_equal(xav_i1(ins), iv_t) else al_wrap((o0 + 8)))
            sv = xav_a64_bcs_bce_find_save(imap, al_wrap((j - 1)), lim, iv_t, off, rstr, ssl)
            if (sv < 0):
                return -1
            else:
                return xav_a64_bcs_bce_cold_prefix(imap, al_wrap((sv - 1)), lim, iv_t, rstr, ssl, fesc)
        else:
            return -1

# Scan straight-line backward `imap[j..lim)` from `(ldur-x iv-t 29 off)` for `(add-i iv-t iv-t 8) (stur-x iv-t 29 off)`
# with no `rstr`/`ssl` write or conflicting store to `[x29 + off]`, returning the `add-i` index or `-1`.
# local
def xav_a64_bcs_bce_slot_step(imap: list[Any], j: int, lim: int, iv_t: int, off: int, rstr: int, ssl: int) -> int:
    if (j < lim):
        return -1
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))):
            return -1
        elif ((al_eq(op, sym("stur-x")) or al_eq(op, sym("str-x"))) and
            al_equal(xav_i2(ins), 29) and
            al_equal(xav_i3(ins), off)):
            if (al_equal(xav_i1(ins), iv_t) and
                (j >= 1) and
                al_equal(al_at(imap, al_wrap((j - 1))), [sym("add-i"), iv_t, iv_t, 8])):
                return al_wrap((j - 1))
            else:
                return -1
        elif al_truthy(xav_a64_bcs_slot_clob_p(ins, off)):
            return -1
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return -1
        else:
            return xav_a64_bcs_bce_slot_step(imap, al_wrap((j - 1)), lim, iv_t, off, rstr, ssl)

# Scan backward `imap[j..lim)` from a BCE preheader `(b lhdr)` for an exact straight-line `(ldur-x rl r 6) (cmp-i rl k2)
# (bcond "le" _)` (`k <= k2 < 4096`) length guard on `rstr`, straight-line copied `oreg`, or `[x29+ssl]` with `rstr` unwritten.
# local
def xav_a64_bcs_bce_guard_scan(imap: list[Any], j: int, lim: int, k: int, rstr: int, oreg: int, ssl: int) -> bool:
    if (j < lim):
        return None
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))):
            return None
        elif (al_eq(op, sym("bcond")) and al_equal(xav_i1(ins), "le") and (j >= 2)):
            c1 = al_at(imap, al_wrap((j - 1)))
            c2 = al_at(imap, al_wrap((j - 2)))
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
                                                    al_bool((j >= 3)) and
                                                    al_equal(al_at(imap, al_wrap((j - 3))), [sym("ldur-x"), xav_i2(c2), 29, ssl])
                                                )
                                                if (ssl < 0)
                                                else (
                                                    True
                                                    if al_equal(xav_i2(c2), rstr)
                                                    else (
                                                        (
                                                            xav_a64_bcs_bce_mov_oreg_p(imap, al_wrap((j - 3)), (al_wrap((j - 12)) if (al_wrap((j - 12)) > 0) else 0), rstr, oreg)
                                                            if al_equal(xav_i2(c2), oreg)
                                                            else None
                                                        )
                                                        if (oreg >= 0)
                                                        else None
                                                    )
                                                )
                                            )
                                            if ((ssl < 0) or (not al_equal(xav_i1(c2), rstr)))
                                            else None
                                        )
                                        if al_equal(xav_i3(c2), 6)
                                        else None
                                    )
                                    if al_equal(xav_i1(c2), xav_i1(c1))
                                    else None
                                )
                                if al_eq(head(c2), sym("ldur-x"))
                                else None
                            )
                            if (xav_i2(c1) < 4096)
                            else None
                        )
                        if (xav_i2(c1) >= k)
                        else None
                    )
                    if al_truthy(fixnump(xav_i2(c1)))
                    else None
                )
                if al_eq(head(c1), sym("cmp-i"))
                else None
            )
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return None
        else:
            return xav_a64_bcs_bce_guard_scan(imap, al_wrap((j - 1)), lim, k, rstr, oreg, ssl)

# True when `imap[0..jb)` has a preheader `(movz didx 0 0) ... (b lhdr)` guarded by `(ldur-x rl r 6) (cmp-i rl k2) (bcond "le" _)`.
# local
def xav_a64_bcs_bce_pre_p(imap: list[Any], jb: int, didx: int, k: int, rstr: int, oreg: int, ssl: int) -> bool:
    n = al_len(imap)
    has_z0 = (
        (
            True
            if al_equal(al_at(imap, al_wrap((jb - 1))), [sym("movz"), didx, 0, 0])
            else (
                (
                    (
                        lambda m1:
                            (
                                (
                                    al_bool((not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(m1)))))
                                    if al_truthy(xav_a64_bcs_bce_rstr_ok_p(m1, rstr, ssl))
                                    else None
                                )
                                if al_num_eq((xav_a64_gpr_write_mask(m1) & xav_bit(didx)), 0)
                                else None
                            )
                    )(al_at(imap, al_wrap((jb - 1))))
                    if al_equal(al_at(imap, al_wrap((jb - 2))), [sym("movz"), didx, 0, 0])
                    else None
                )
                if (jb >= 2)
                else None
            )
        )
        if (jb >= 1)
        else None
    )
    if ((not al_truthy(has_z0)) or (jb >= n)):
        return None
    else:
        return xav_a64_bcs_bce_guard_scan(imap, al_wrap((jb - 1)), (al_wrap((jb - 8)) if (al_wrap((jb - 8)) > 0) else 0), k, rstr, oreg, ssl)

# Scan straight-line backward `imap[j..lim)` from a `bl` (stopping on any label, branch, or write to `iv-t`/`rstr`/`ssl`)
# for `(add-i iv-t iv-t 8)`, returning its index or `-1`.
# local
def xav_a64_bcs_bce_cs_step(imap: list[Any], j: int, lim: int, iv_t: int, rstr: int, ssl: int) -> int:
    if (j < lim):
        return -1
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if al_equal(ins, [sym("add-i"), iv_t, iv_t, 8]):
            return j
        elif (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))):
            return -1
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return -1
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)), 0)):
            return -1
        else:
            return xav_a64_bcs_bce_cs_step(imap, al_wrap((j - 1)), lim, iv_t, rstr, ssl)

# Verify a cold backedge `(b lhdr)` at `imap[k]` computes `didx = (iv_t + 8) >> 3` from an untouched `iv_t` and `rstr`,
# returning `(values c-start step-pos)` for its cold block or `(values -1 -1)`.
# local
def xav_a64_bcs_bce_back_span(imap: list[Any], k: int, didx: int, iv_t: int, rstr: int, ssl: int, fesc: bool) -> tuple[int, int]:
    sp = (al_wrap((k - 2)) if ((k >= 2) and al_equal(al_at(imap, al_wrap((k - 1))), [sym("sbfm"), didx, iv_t, 3, 63])) else (al_wrap((k - 3)) if ((k >= 3) and
        al_equal(al_at(imap, al_wrap((k - 1))), [sym("mov-rr"), didx, iv_t]) and
        al_equal(al_at(imap, al_wrap((k - 2))), [sym("sbfm"), iv_t, iv_t, 3, 63])) else (al_wrap((k - 4)) if ((k >= 4) and
        al_equal(al_at(imap, al_wrap((k - 1))), [sym("mov-rr"), didx, iv_t]) and
        al_equal(al_at(imap, al_wrap((k - 3))), [sym("sbfm"), iv_t, iv_t, 3, 63]) and
        al_truthy((
            lambda m2:
                (
                    (
                        al_bool((not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(m2)))))
                        if al_truthy(xav_a64_bcs_bce_rstr_ok_p(m2, rstr, ssl))
                        else None
                    )
                    if al_num_eq((xav_a64_gpr_write_mask(m2) & xav_bit(iv_t)), 0)
                    else None
                )
        )(al_at(imap, al_wrap((k - 2)))))) else -1)))
    if (sp < 0):
        return (-1, -1)
    else:
        p = al_at(imap, sp)
        st_pos = (sp if al_equal(p, [sym("add-i"), iv_t, iv_t, 8]) else (xav_a64_bcs_bce_cs_step(imap, al_wrap((sp - 1)), (al_wrap((sp - 24)) if (al_wrap((sp - 24)) > 0) else 0), iv_t, rstr, ssl) if ((iv_t >= 19) and
            (iv_t <= 25) and
            al_eq(head(p), sym("bl")) and
            al_truthy(xav_a64_bcs_bce_rstr_ok_p(p, rstr, ssl))) else (xav_a64_bcs_bce_slot_step(imap, al_wrap((sp - 1)), (al_wrap((sp - 24)) if (al_wrap((sp - 24)) > 0) else 0), iv_t, xav_i3(p), rstr, ssl) if ((not al_truthy(fesc)) and
            al_eq(head(p), sym("ldur-x")) and
            al_equal(xav_i1(p), iv_t) and
            al_equal(xav_i2(p), 29) and
            al_truthy(fixnump(xav_i3(p))) and
            (xav_i3(p) < 0)) else -1)))
        if (st_pos < 0):
            return (-1, -1)
        else:
            cs = xav_a64_bcs_bce_cold_prefix(imap, al_wrap((st_pos - 1)), (al_wrap((st_pos - 120)) if (al_wrap((st_pos - 120)) > 0) else 0), iv_t, rstr, ssl, fesc)
            if (cs < 0):
                return (-1, -1)
            else:
                return (cs, st_pos)

# Scan the inline loop body `imap[p..end)` (`lb-pos + 2 .. bj - 4`): reject any write to `iv-t` (unless exact inline
# `(add-i iv-t iv-t 8) (sbfm didx iv-t 3 63) (b lhdr)`), any write to `rstr`/`ssl` (except `jb - 1` reload when `ssl < 0`),
# any `br`/`blr`, and any internal label targeted from outside `[lb-pos .. bj]` or any jump table.
# local
def xav_a64_bcs_bce_body_ok_p(imap: list[Any], p: int, end: int, lb_pos: int, bj: int, jb: int, lhdr, didx: int, iv_t: int, rstr: int, ssl: int, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> bool:
    if (p >= end):
        return True
    else:
        ins = al_at(imap, p)
        op = head(ins)
        if (al_eq(op, sym("br")) or al_eq(op, sym("blr"))):
            return None
        elif (al_eq(op, sym("lbl")) and
            (not al_truthy(xav_a64_bcs_bce_lbl_closed_p(imap, 0, al_len(imap), xav_i1(ins), [cons(lb_pos, bj)], l2b, ind_blks)))):
            return None
        elif ((not ((ssl < 0) and al_num_eq(p, al_wrap((jb - 1))))) and
            (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl)))):
            return None
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)), 0)):
            if ((al_wrap((p + 2)) < end) and
                al_equal(ins, [sym("add-i"), iv_t, iv_t, 8]) and
                al_equal(al_at(imap, al_wrap((p + 1))), [sym("sbfm"), didx, iv_t, 3, 63]) and
                al_equal(al_at(imap, al_wrap((p + 2))), [sym("b"), lhdr])):
                return xav_a64_bcs_bce_body_ok_p(imap, al_wrap((p + 3)), end, lb_pos, bj, jb, lhdr, didx, iv_t, rstr, ssl, l2b, ind_blks)
            else:
                return None
        else:
            return xav_a64_bcs_bce_body_ok_p(imap, al_wrap((p + 1)), end, lb_pos, bj, jb, lhdr, didx, iv_t, rstr, ssl, l2b, ind_blks)

# Verify every jump into `lhdr` at `lh-pos` initializes `didx = 0` via a BCE preheader or comes from a verified cold
# backedge block, and ensure every cold block is entered solely from inside the loop body or another cold block pre-step.
# local
def xav_a64_bcs_bce_edges_ok_p(imap: list[Any], k: int, n: int, lhdr, lh_pos: int, lb_pos: int, bj: int, didx: int, lim_k: int, rstr: int, oreg: int, ssl: int, iv_t: int, has_pre: bool, cspans: list[Any], l2b: XaiStrIntMap, ind_blks: tuple[Any, Any], fesc: bool) -> bool:
    if (k >= n):
        return (
            (
                lambda allowed:
                    xav_list_fold(
                        (lambda ok, sp: (
                            xav_a64_bcs_bce_lbl_closed_p(imap, 0, n, xav_i1(al_at(imap, head(sp))), allowed, l2b, ind_blks)
                            if al_truthy(ok)
                            else None
                        )),
                        True,
                        cspans
                    )
            )(cons(cons(al_wrap((lb_pos + 2)), al_wrap((bj - 4))), cspans))
            if al_truthy(has_pre)
            else None
        )
    else:
        ins = al_at(imap, k)
        op = head(ins)
        tg = (lambda __xar_k: (xav_i1(ins) if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) else (xav_i2(ins) if al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) else (xav_i3(ins) if al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) else None))))(op)
        if ((tg is None) or (not al_equal(tg, lhdr))):
            return xav_a64_bcs_bce_edges_ok_p(imap, al_wrap((k + 1)), n, lhdr, lh_pos, lb_pos, bj, didx, lim_k, rstr, oreg, ssl, iv_t, has_pre, cspans, l2b, ind_blks, fesc)
        elif (al_eq(op, sym("b")) and
            (k < lh_pos) and
            al_truthy(xav_a64_bcs_bce_pre_p(imap, k, didx, lim_k, rstr, oreg, ssl))):
            return xav_a64_bcs_bce_edges_ok_p(imap, al_wrap((k + 1)), n, lhdr, lh_pos, lb_pos, bj, didx, lim_k, rstr, oreg, ssl, iv_t, True, cspans, l2b, ind_blks, fesc)
        elif (al_eq(op, sym("b")) and
            (k >= al_wrap((lb_pos + 2))) and
            (k < al_wrap((bj - 4))) and
            (k >= 2) and
            al_equal(al_at(imap, al_wrap((k - 1))), [sym("sbfm"), didx, iv_t, 3, 63]) and
            al_equal(al_at(imap, al_wrap((k - 2))), [sym("add-i"), iv_t, iv_t, 8])):
            return xav_a64_bcs_bce_edges_ok_p(imap, al_wrap((k + 1)), n, lhdr, lh_pos, lb_pos, bj, didx, lim_k, rstr, oreg, ssl, iv_t, has_pre, cspans, l2b, ind_blks, fesc)
        elif al_eq(op, sym("b")):
            cs, stp = xav_a64_bcs_bce_back_span(imap, k, didx, iv_t, rstr, ssl, fesc)
            if (cs < 0):
                return None
            else:
                return xav_a64_bcs_bce_edges_ok_p(imap, al_wrap((k + 1)), n, lhdr, lh_pos, lb_pos, bj, didx, lim_k, rstr, oreg, ssl, iv_t, has_pre, cons(cons(cs, stp), cspans), l2b, ind_blks, fesc)
        else:
            return None

# True when `ldr-rb` at `imap[idx]` lies in a `-O2` loop-versioned BCE fast loop (`0 <= didx <= K < len(rstr)`)
# entered solely via `(lbl lhdr) (cmp-i didx K) (bcond "le" lbody)` with `+1` tagged IV `iv_t = didx << 3`,
# `(add-i base rstr 14)` inside the loop body, untouched `rstr`/`iv_t`, and zero direct or jump-table side-entry.
# local
def xav_a64_bcs_bce_loop_p(imap: list[Any], idx: int, jb: int, didx: int, rstr: int, oreg: int, ssl: int, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> bool:
    lb_pos, lbody = xav_a64_bcs_bce_find_lbl(imap, al_wrap((idx - 1)), (al_wrap((idx - 6)) if (al_wrap((idx - 6)) > 0) else 0), didx)
    fesc = xav_a64_bcs_frame_esc_p(imap, 0, al_len(imap))
    if (((ssl < 0) and al_truthy(fesc)) or
        (lb_pos < 2) or
        (jb <= lb_pos) or
        (jb >= idx) or
        (al_wrap((lb_pos + 1)) >= al_len(imap)) or
        al_num_eq(rstr, 18) or
        al_num_eq(rstr, didx) or
        (not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(head(al_at(imap, al_wrap((lb_pos - 1)))))))):
        return None
    else:
        u = al_at(imap, al_wrap((lb_pos + 1)))
        iv_t = (
            xav_i1(u)
            if (al_eq(head(u), sym("ubfm")) and
                al_equal(xav_i2(u), didx) and
                al_equal(xav_i3(u), 61) and
                al_equal(xav_i4(u), 60) and
                al_truthy(fixnump(xav_i1(u))) and
                (xav_i1(u) >= 0) and
                (xav_i1(u) < 28) and
                (not al_equal(xav_i1(u), 18)) and
                (not al_equal(xav_i1(u), didx)) and
                (not al_equal(xav_i1(u), rstr)))
            else -1
        )
        bj = (
            xav_a64_bcs_sole_br(imap, 0, al_len(imap), str(xav_lbl_key(lbody)), -1, l2b, ind_blks)
            if (iv_t >= 0)
            else -1
        )
        if ((bj < 4) or (bj <= idx) or (al_wrap((bj - 4)) < al_wrap((lb_pos + 2)))):
            return None
        else:
            bi = al_at(imap, bj)
            ci = al_at(imap, al_wrap((bj - 1)))
            li = al_at(imap, al_wrap((bj - 2)))
            fi = al_at(imap, al_wrap((bj - 3)))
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
                                                            xav_a64_bcs_bce_edges_ok_p(imap, 0, al_len(imap), xav_i1(li), al_wrap((bj - 2)), lb_pos, bj, didx, xav_i2(ci), rstr, oreg, ssl, iv_t, None, None, l2b, ind_blks, fesc)
                                                            if al_truthy(xav_a64_bcs_bce_body_ok_p(imap, al_wrap((lb_pos + 2)), al_wrap((bj - 4)), lb_pos, bj, jb, xav_i1(li), didx, iv_t, rstr, ssl, l2b, ind_blks))
                                                            else None
                                                        )
                                                        if al_equal(al_at(imap, al_wrap((bj - 4))), [sym("add-i"), iv_t, iv_t, 8])
                                                        else None
                                                    )
                                                    if al_equal(fi, [sym("sbfm"), didx, iv_t, 3, 63])
                                                    else None
                                                )
                                                if (not al_truthy(xav_a64_bcs_ind_hit_p(imap, str(xav_lbl_key(xav_i1(li))), l2b, ind_blks)))
                                                else None
                                            )
                                            if al_eq(head(li), sym("lbl"))
                                            else None
                                        )
                                        if (xav_i2(ci) < 4096)
                                        else None
                                    )
                                    if (xav_i2(ci) >= 0)
                                    else None
                                )
                                if al_truthy(fixnump(xav_i2(ci)))
                                else None
                            )
                            if al_equal(xav_i1(ci), didx)
                            else None
                        )
                        if al_eq(head(ci), sym("cmp-i"))
                        else None
                    )
                    if al_equal(xav_i1(bi), "le")
                    else None
                )
                if al_eq(head(bi), sym("bcond"))
                else None
            )

# True when no branch or address-taking op in `imap[k..n)` targets any label inside `(ecut..m]` (`lmap` stores `lbl + 1`).
# local
def xav_a64_bcs_no_back_p(imap: list[Any], k: int, n: int, ecut: int, m: int, lmap: XaiStrIntMap) -> bool:
    if (k >= n):
        return True
    else:
        ins = al_at(imap, k)
        op = head(ins)
        tg = xav_a64_bcs_br_tgt(ins)
        ak = (
            xav_lbl_key(xav_i2(ins))
            if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("adr-lbl")) or al_equal(__xar_k, sym("adr-lbl-add")) else None))(op))
            else None
        )
        ti = (al_map_get_or(lmap, tg, -1) if stringp(tg) else -1)
        ai = (al_map_get_or(lmap, ak, -1) if stringp(ak) else -1)
        if (((ti > ecut) and (ti <= al_wrap((m + 1)))) or ((ai > ecut) and (ai <= al_wrap((m + 1))))):
            return None
        else:
            return xav_a64_bcs_no_back_p(imap, al_wrap((k + 1)), n, ecut, m, lmap)

# True when `imap[k..m)` is an acyclic forward-only prefix whose every path able to reach `idx` lands at `(lbl m)`
# with zero indirect entries, so `(lbl m)` strictly dominates `idx`.
# local
def xav_a64_bcs_fwd_dag_p(imap: list[Any], k: int, m: int, lmap: XaiStrIntMap, reach: XaiIntIntMap | None, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> bool:
    if (k >= m):
        return True
    else:
        ins = al_at(imap, k)
        op = head(ins)
        if al_eq(op, sym("br")):
            return None
        elif al_eq(op, sym("lbl")):
            lk = xav_lbl_key(xav_i1(ins))
            if (stringp(lk) and (not al_truthy(xav_a64_bcs_ind_hit_p(imap, lk, l2b, ind_blks)))):
                return xav_a64_bcs_fwd_dag_p(imap, al_wrap((k + 1)), m, lmap, reach, l2b, ind_blks)
            else:
                return None
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("cbz")) or al_equal(__xar_k, sym("cbz-far")) or al_equal(__xar_k, sym("cbnz")) or al_equal(__xar_k, sym("cbnz-far")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbz-far")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("tbnz-far")) else None))(op)):
            tg = xav_a64_bcs_br_tgt(ins)
            if (stringp(tg) and al_truthy(xav_a64_trap_lbl_p(tg))):
                return xav_a64_bcs_fwd_dag_p(imap, al_wrap((k + 1)), m, lmap, reach, l2b, ind_blks)
            elif ((reach is None) or (tg is None)):
                return None
            else:
                ts = al_map_get_or(lmap, tg, -1)
                if ((ts >= 0) and ((not (ts in reach)) or ((ts > al_wrap((k + 1))) and (ts <= al_wrap((m + 1)))))):
                    return xav_a64_bcs_fwd_dag_p(imap, al_wrap((k + 1)), m, lmap, reach, l2b, ind_blks)
                else:
                    return None
        else:
            return xav_a64_bcs_fwd_dag_p(imap, al_wrap((k + 1)), m, lmap, reach, l2b, ind_blks)

# Scan straight-line backward `[lim..j]` (stopping on any label, unconditional transfer, call, or write to `rstr`)
# for `(ldur-x rstr 29 off)` (`off < 0`), returning `(values reload-pos off)` or `(values jb 0)`.
# local
def xav_a64_bcs_find_ssl(imap: list[Any], j: int, lim: int, jb: int, rstr: int) -> tuple[int, int]:
    if (j < lim):
        return (jb, 0)
    else:
        ins = al_at(imap, j)
        op = head(ins)
        if (al_eq(op, sym("ldur-x")) and
            al_equal(xav_i1(ins), rstr) and
            al_equal(xav_i2(ins), 29) and
            al_truthy(fixnump(xav_i3(ins))) and
            (xav_i3(ins) < 0)):
            return (j, xav_i3(ins))
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("b-far")) or al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("br")) or al_equal(__xar_k, sym("brk")) else None))(op)):
            return (jb, 0)
        elif (not al_num_eq((xav_a64_gpr_write_mask(ins) & xav_bit(rstr)), 0)):
            return (jb, 0)
        else:
            return xav_a64_bcs_find_ssl(imap, al_wrap((j - 1)), lim, jb, rstr)

# Find the first acyclic forward-only post-entry dominating merge `(lbl m)` in `(ecut..lim]` whose straight-line block
# `[m+1..ecut2)` lies strictly before `jb` and `bstart`, returning `(values m ecut2)` or `(values -1 -1)`.
# local
def xav_a64_bcs_post_dom(imap: list[Any], k: int, lim: int, ecut: int, n: int, jb: int, bstart: int, lmap: XaiStrIntMap, reach: XaiIntIntMap | None, l2b: XaiStrIntMap, ind_blks: tuple[Any, Any]) -> tuple[int, int]:
    if ((reach is None) or (k > lim)):
        return (-1, -1)
    else:
        ins = al_at(imap, k)
        if (al_eq(head(ins), sym("lbl")) and
            al_truthy((
                lambda lk:
                    (stringp(lk) and al_bool((not al_truthy(xav_a64_bcs_ind_hit_p(imap, lk, l2b, ind_blks)))))
            )(xav_lbl_key(xav_i1(ins)))) and
            al_truthy(xav_a64_bcs_fwd_dag_p(imap, ecut, k, lmap, reach, l2b, ind_blks)) and
            al_truthy(xav_a64_bcs_no_back_p(imap, k, n, ecut, k, lmap))):
            e2 = xav_a64_bcs_entry_cut(imap, al_wrap((k + 1)), n, lmap, reach)
            if ((e2 > al_wrap((k + 1))) and (e2 <= jb) and (e2 <= bstart)):
                return (k, e2)
            else:
                return (-1, -1)
        else:
            return xav_a64_bcs_post_dom(imap, al_wrap((k + 1)), lim, ecut, n, jb, bstart, lmap, reach, l2b, ind_blks)

