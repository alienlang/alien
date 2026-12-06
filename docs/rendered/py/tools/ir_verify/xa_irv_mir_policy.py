# [Alien pure view (python) | 36 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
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

# Return true when `rt-tbls` carries the 7th-element `--strict-unpriv` policy flag (slot 5 is Wave-10 `mir-nhr`).
def xav_rt_strict_unpriv_p(rt_tbls: list[Any]) -> bool:
    return (al_bool((xav_list_len(rt_tbls) >= 7)) and al_bool((not (nth(6, rt_tbls) is None))))

# Construct `rt-tbls` with optional Tier B `--strict-unpriv` capability-free policy enabled (slot 5 = placeholder mir-nhr).
def xav_make_rt_tables_opts(strict_unpriv: bool) -> list[Any]:
    return append(xav_make_rt_tables(), [{}, strict_unpriv])

# Build the `xjtbl_* -> exact .data slot span` map from a function's 6th-element jump-table slot manifests.
def xav_amir_build_jspan_map(jtbls, acc: XaiStrIntMap) -> XaiStrIntMap:
    if (not pairp(jtbls)):
        return acc
    else:
        jt = head(jtbls)
        if (pairp(jt) and stringp(head(jt))):
            return xav_amir_build_jspan_map(tail(jtbls), map_put(acc, head(jt), xav_list_len(tail(jt))))
        else:
            return xav_amir_build_jspan_map(tail(jtbls), acc)

# Delete a single register `r`'s exclusive unsigned upper bound from `(ubnds, um)` in O(1).
def xav_ubnd_del_reg(ubnds: XaiIntIntMap, um: int, r: int) -> tuple[XaiIntIntMap, int]:
    bit = xav_bitm(r)
    if al_num_eq((um & bit), 0):
        return (ubnds, um)
    else:
        return (map_del(ubnds, r), (um & (bit ^ 65535)))

# Delete every register whose bit is set in `kill` from `ubnds`, stopping as soon as `kill` reaches zero.
# local
def xav_ubnd_del_kill_loop(ubnds: XaiIntIntMap, kill: int, r: int) -> XaiIntIntMap:
    if al_num_eq(kill, 0):
        return ubnds
    elif al_num_eq((kill & 1), 0):
        return xav_ubnd_del_kill_loop(ubnds, (kill >> 1), al_wrap((r + 1)))
    else:
        return xav_ubnd_del_kill_loop(map_del(ubnds, r), (kill >> 1), al_wrap((r + 1)))

# Clear all unsigned upper bounds in bitmask `mask` from `(ubnds, um)`, skipping in O(1) when disjoint.
def xav_ubnd_del_mask(ubnds: XaiIntIntMap, um: int, mask: int) -> tuple[XaiIntIntMap, int]:
    kill = (um & mask)
    if al_num_eq(kill, 0):
        return (ubnds, um)
    else:
        return (xav_ubnd_del_kill_loop(ubnds, kill, 0), (um & (kill ^ 65535)))

# Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`.
def xav_ubnd_tighten(ubnds: XaiIntIntMap, um: int, r: int, u: int) -> tuple[XaiIntIntMap, int]:
    if ((r < 0) or (r >= 16) or (u <= 0)):
        return (ubnds, um)
    else:
        bit = xav_bitm(r)
        if (not al_num_eq((um & bit), 0)):
            old = ubnds.get(r)
            if (u < old):
                return (map_put(ubnds, r, u), um)
            else:
                return (ubnds, um)
        else:
            return (map_put(ubnds, r, u), (um | bit))

# Compare active unsigned upper bounds for bitmask `m` across two maps without generic HAMT NaN scans.
# local
def xav_ubnd_eq_loop(u1: XaiIntIntMap, u2: XaiIntIntMap, m: int, r: int) -> bool:
    if al_num_eq(m, 0):
        return True
    elif al_num_eq((m & 1), 0):
        return xav_ubnd_eq_loop(u1, u2, (m >> 1), al_wrap((r + 1)))
    elif al_num_eq(u1.get(r), u2.get(r)):
        return xav_ubnd_eq_loop(u1, u2, (m >> 1), al_wrap((r + 1)))
    else:
        return None

# Fast pointer- and bitmask-first equality for separate `(ubnds, um)` pairs.
def xav_ubnd_eq_p(u1: XaiIntIntMap, m1: int, u2: XaiIntIntMap, m2: int) -> bool:
    if (not al_num_eq(m1, m2)):
        return None
    elif (al_num_eq(m1, 0) or al_eq(u1, u2)):
        return True
    else:
        return xav_ubnd_eq_loop(u1, u2, m1, 0)

# Update common keys in `acc` (started from `u1` with dropped keys removed) to `max(u1[r], u2[r])`.
# local
def xav_ubnd_merge_common(acc: XaiIntIntMap, u2: XaiIntIntMap, common: int, r: int) -> XaiIntIntMap:
    if al_num_eq(common, 0):
        return acc
    elif al_num_eq((common & 1), 0):
        return xav_ubnd_merge_common(acc, u2, (common >> 1), al_wrap((r + 1)))
    else:
        va = acc.get(r)
        vb = u2.get(r)
        return xav_ubnd_merge_common((map_put(acc, r, vb) if (vb > va) else acc), u2, (common >> 1), al_wrap((r + 1)))

# Merge two `(ubnds, um)` pairs at a CFG join (`max` on common registers, drop others), keeping `u1` eq when unchanged.
def xav_ubnd_merge(u1: XaiIntIntMap, m1: int, u2: XaiIntIntMap, m2: int) -> tuple[XaiIntIntMap, int]:
    if (al_num_eq(m1, m2) and al_eq(u1, u2)):
        return (u1, m1)
    else:
        common = (m1 & m2)
        if al_num_eq(common, 0):
            return ((u1 if al_num_eq(m1, 0) else (u2 if al_num_eq(m2, 0) else {})), 0)
        else:
            drop = (m1 & (common ^ 65535))
            u1d = (u1 if al_num_eq(drop, 0) else xav_ubnd_del_kill_loop(u1, drop, 0))
            return (xav_ubnd_merge_common(u1d, u2, common, 0), common)

# Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`).
# local
def xav_ubnd_pow2(sh: int) -> int:
    return al_wrap((1 << (sh & 63)))

# Advance per-GPR exclusive unsigned upper bounds `(ubnds, um)` across one MIR instruction.
# Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
# 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
# 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
def xav_ubnd_step_inst(ins: list[Any], ubnds: XaiIntIntMap, um: int) -> tuple[XaiIntIntMap, int]:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 60):
        return (ubnds, um)
    elif al_equal(__xar_case_k, 4):
        d = xav_i1(ins)
        imm = xav_i2(ins)
        if (numberp(imm) and (imm >= 0) and (imm <= 2147483646)):
            return (map_put(ubnds, d, al_wrap((imm + 1))), (um | xav_bitm(d)))
        else:
            return xav_ubnd_del_reg(ubnds, um, d)
    elif al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 163):
        d = xav_i1(ins)
        if al_equal(d, xav_i2(ins)):
            return (map_put(ubnds, d, 1), (um | xav_bitm(d)))
        else:
            return xav_ubnd_del_reg(ubnds, um, d)
    elif al_equal(__xar_case_k, 1):
        d = xav_i1(ins)
        s = xav_i2(ins)
        if (not al_num_eq((um & xav_bitm(s)), 0)):
            return (map_put(ubnds, d, ubnds.get(s)), (um | xav_bitm(d)))
        else:
            return xav_ubnd_del_reg(ubnds, um, d)
    elif al_equal(__xar_case_k, 31):
        d = xav_i1(ins)
        m = xav_i2(ins)
        if (numberp(m) and (m >= 0) and (m <= 2147483646)):
            return (map_put(ubnds, d, al_wrap((m + 1))), (um | xav_bitm(d)))
        else:
            return xav_ubnd_del_reg(ubnds, um, d)
    elif al_equal(__xar_case_k, 35):
        d = xav_i1(ins)
        imm = xav_i2(ins)
        k = ((imm & 63) if numberp(imm) else 0)
        if ((k >= 33) and (k <= 63)):
            return (map_put(ubnds, d, xav_ubnd_pow2(al_wrap((64 - k)))), (um | xav_bitm(d)))
        else:
            return xav_ubnd_del_reg(ubnds, um, d)
    elif al_equal(__xar_case_k, 141):
        d = xav_i1(ins)
        return (map_put(ubnds, d, 256), (um | xav_bitm(d)))
    elif al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 53):
        return xav_ubnd_del_mask(ubnds, um, 4039)
    else:
        if al_num_eq(um, 0):
            return (ubnds, 0)
        else:
            return xav_ubnd_del_mask(ubnds, um, xav_gpr_write_superset(ins))

# Detect an adjacent `cmp-ri r, K` (`op 10`, `0 <= K < 2^31`) immediately followed by an unsigned conditional
# jump (`op 5|6`, cc in ae/a/b/be/e) ending block `[s, e)` with distinct taken and fallthrough blocks.
# Returns `(values target-blk reg exclusive-ubnd)`, or `(values -1 -1 0)` when no unsigned bound is proved.
def xav_ubnd_branch_edge(imap: XaiInstVec, s: int, e: int, l2b: XaiStrIntMap, fall_blk: int):
    i0 = al_wrap((e - 1))
    if (i0 < al_wrap((s + 1))):
        return (-1, -1, 0)
    else:
        ins0 = al_at(imap, i0)
        ins1 = al_at(imap, al_wrap((i0 - 1)))
        op0 = head(ins0)
        op1 = head(ins1)
        if (not (al_num_eq(op1, 10) and
            (al_num_eq(op0, 5) or al_num_eq(op0, 6)) and
            numberp(xav_i1(ins1)) and
            (xav_i1(ins1) >= 0) and
            (xav_i1(ins1) < 16) and
            numberp(xav_i2(ins1)) and
            (xav_i2(ins1) >= 0) and
            (xav_i2(ins1) <= 2147483646))):
            return (-1, -1, 0)
        else:
            r = xav_i1(ins1)
            k = xav_i2(ins1)
            cc = xav_i1(ins0)
            tk = xav_lbl_key(xav_i2(ins0))
            tblk = (l2b.get(tk) if (tk in l2b) else -1)
            if ((tblk < 0) or al_num_eq(tblk, fall_blk)):
                return (-1, -1, 0)
            elif (al_equal(cc, "ae") and (k >= 1)):
                return (fall_blk, r, k)
            elif al_equal(cc, "a"):
                return (fall_blk, r, al_wrap((k + 1)))
            elif (al_equal(cc, "b") and (k >= 1)):
                return (tblk, r, k)
            elif al_equal(cc, "be"):
                return (tblk, r, al_wrap((k + 1)))
            elif al_equal(cc, "e"):
                return (tblk, r, al_wrap((k + 1)))
            else:
                return (-1, -1, 0)

# Apply an unsigned upper-bound refinement `(r < u)` to outgoing edges targeting `tgt-blk`.
def xav_ubnd_mark_edges(edges: XaiEdgeList, tgt_blk: int, r: int, u: int, acc: XaiEdgeList) -> XaiEdgeList:
    if (edges is None):
        return reverse(acc)
    else:
        ed = head(edges)
        b = head(ed)
        st = tail(ed)
        if al_num_eq(b, tgt_blk):
            nub, num = xav_ubnd_tighten(al_at(st, 11), al_at(st, 12), r, u)
            return xav_ubnd_mark_edges(tail(edges), tgt_blk, r, u, cons(
                cons(
                    b,
                    xav_amir_mk_st(
                        al_at(st, 0),
                        al_at(st, 1),
                        al_at(st, 2),
                        al_at(st, 3),
                        al_at(st, 4),
                        al_at(st, 5),
                        al_at(st, 6),
                        al_at(st, 7),
                        al_at(st, 8),
                        al_at(st, 9),
                        al_at(st, 10),
                        nub,
                        num
                    )
                ),
                acc
            ))
        else:
            return xav_ubnd_mark_edges(tail(edges), tgt_blk, r, u, cons(ed, acc))

# Locate the index of the `(44 dst base idx)` table-load instruction for a jump-table block ending at `e - 1`,
# returning `(values load-idx tlbl)` or `(values -1 nil)`.
def xav_amir_jtbl_load_site(imap: XaiInstVec, s: int, cur: int, dst_reg: int, rem: int):
    if ((cur < s) or (rem < 0)):
        return (-1, None)
    else:
        ins = al_at(imap, cur)
        op = head(ins)
        if (al_num_eq(op, 44) and al_num_eq(xav_i1(ins), dst_reg)):
            if ((cur > s) and al_num_eq(xav_list_len(ins), 4)):
                i2 = al_at(imap, al_wrap((cur - 1)))
                if (al_num_eq(head(i2), 15) and
                    al_num_eq(xav_i1(i2), xav_i2(ins)) and
                    stringp(xav_i2(i2)) and
                    al_truthy(xav_amir_user_ns_p(xav_i2(i2), "xjtbl_"))):
                    return (cur, xav_i2(i2))
                else:
                    return (-1, None)
            else:
                return (-1, None)
        elif (al_num_eq(op, 9) or
            al_num_eq(op, 59) or
            al_num_eq(op, 53) or
            al_num_eq(op, 54) or
            al_num_eq(op, 55)):
            return (-1, None)
        elif (not al_num_eq((xav_gpr_write_superset(ins) & xav_bitm(dst_reg)), 0)):
            return (-1, None)
        else:
            return xav_amir_jtbl_load_site(imap, s, al_wrap((cur - 1)), dst_reg, al_wrap((rem - 1)))

# Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`.
def xav_amir_jtbl_bounds_err(ins: list[Any], st: XaiAmirSt, tlbl: str, span: int, fn_name: str, idx: int) -> str:
    ireg = xav_i3(ins)
    ubnds = al_at(st, 11)
    um = al_at(st, 12)
    if (span <= 0):
        return (fn_name + "@" + str(idx) + ": jump-table dispatch " + tlbl + " has non-positive span")
    elif al_num_eq((um & xav_bitm(ireg)), 0):
        return (fn_name + "@" + str(idx) + ": jump-table dispatch " + tlbl + " index " + xav_reg_name(ireg) + " not proven in [0, " + str(span) + ")")
    elif (ubnds.get(ireg) > span):
        return (fn_name + "@" + str(idx) + ": jump-table dispatch " + tlbl + " index " + xav_reg_name(ireg) + " bound " + str(ubnds.get(ireg)) + " exceeds table span " + str(span))
    else:
        return ""

# Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
# Dispatches on byte 3 after confirming the "rt_" prefix for O(1) lookup with zero list allocation.
# local
def xav_amir_rt_core_allow_p(lbl: str) -> bool:
    if (al_len(lbl) < 6):
        return None
    else:
        __xar_case_k = al_at(lbl, 3)
        if al_equal(__xar_case_k, 97):
            return (
                al_equal(lbl, "rt_alloc") or
                (
                    al_equal(lbl, "rt_alloc_slow") or
                    (
                        al_equal(lbl, "rt_alloc_clo") or
                        (
                            al_equal(lbl, "rt_arena_enter") or
                            (
                                al_equal(lbl, "rt_arena_exit") or
                                (
                                    al_equal(lbl, "rt_arena_exit_mv") or
                                    (
                                        al_equal(lbl, "rt_arena_unwind_to") or
                                        (
                                            al_equal(lbl, "rt_arena_unwind_to_depth") or
                                            (al_equal(lbl, "rt_add2") or al_equal(lbl, "rt_add2_fold"))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        elif al_equal(__xar_case_k, 98):
            return (al_equal(lbl, "rt_bad_ret") or al_equal(lbl, "rt_big_cmp_abs"))
        elif al_equal(__xar_case_k, 99):
            return (
                al_equal(lbl, "rt_call_clo") or
                (
                    al_equal(lbl, "rt_call_clo_vec") or
                    (
                        al_equal(lbl, "rt_cmp") or
                        (
                            al_equal(lbl, "rt_cmp_i") or
                            (al_equal(lbl, "rt_cstr_to_num") or al_equal(lbl, "rt_crc32c_hw"))
                        )
                    )
                )
            )
        elif al_equal(__xar_case_k, 100):
            return (al_equal(lbl, "rt_div_zero") or al_equal(lbl, "rt_div2"))
        elif al_equal(__xar_case_k, 101):
            return (al_equal(lbl, "rt_error") or (al_equal(lbl, "rt_equal_bool") or al_equal(lbl, "rt_el_core")))
        elif al_equal(__xar_case_k, 102):
            return (
                al_equal(lbl, "rt_fx_ovf") or
                (
                    al_equal(lbl, "rt_fatal_str") or
                    (
                        al_equal(lbl, "rt_f64_both") or
                        (
                            al_equal(lbl, "rt_f64_box") or
                            (
                                al_equal(lbl, "rt_f64_box_slow") or
                                (al_equal(lbl, "rt_f64_to_str_raw") or al_equal(lbl, "rt_f64_unbox"))
                            )
                        )
                    )
                )
            )
        elif al_equal(__xar_case_k, 103):
            return al_equal(lbl, "rt_gc_oom")
        elif al_equal(__xar_case_k, 105):
            return al_equal(lbl, "rt_i64_to_val")
        elif al_equal(__xar_case_k, 109):
            return (
                al_equal(lbl, "rt_mul2") or
                (
                    al_equal(lbl, "rt_mul2_fold") or
                    (al_equal(lbl, "rt_mod2") or al_equal(lbl, "rt_map_get_str_range"))
                )
            )
        elif al_equal(__xar_case_k, 110):
            return al_equal(lbl, "rt_neg")
        elif al_equal(__xar_case_k, 114):
            return (al_equal(lbl, "rt_ryu_ent_mv") or al_equal(lbl, "rt_rem_slot"))
        elif al_equal(__xar_case_k, 115):
            return (
                al_equal(lbl, "rt_sandbox_fuel_err") or
                (
                    al_equal(lbl, "rt_sandbox_tick") or
                    (
                        al_equal(lbl, "rt_sb_cap_err") or
                        (
                            al_equal(lbl, "rt_sb_stack_err") or
                            (
                                al_equal(lbl, "rt_sub2") or
                                (
                                    al_equal(lbl, "rt_sub2_fold") or
                                    (
                                        al_equal(lbl, "rt_sha256_blocks_shani") or
                                        (
                                            al_equal(lbl, "rt_slice_chk") or
                                            (
                                                al_equal(lbl, "rt_str_append2") or
                                                (
                                                    al_equal(lbl, "rt_str_range_eq") or
                                                    (al_equal(lbl, "rt_str_range_to_str") or al_equal(lbl, "rt_str_range_to_sym"))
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
        elif al_equal(__xar_case_k, 116):
            return (
                al_equal(lbl, "rt_tail_guard") or
                (al_equal(lbl, "rt_tail_guard_chk") or al_equal(lbl, "rt_type_err"))
            )
        elif al_equal(__xar_case_k, 117):
            return (al_equal(lbl, "rt_unwind_return") or al_equal(lbl, "rt_u64_to_val"))
        elif al_equal(__xar_case_k, 118):
            return (
                al_equal(lbl, "rt_val_to_i64") or
                (
                    al_equal(lbl, "rt_val_to_raw_i64") or
                    (al_equal(lbl, "rt_vref_f64s") or al_equal(lbl, "rt_vref_i64s"))
                )
            )
        elif al_equal(__xar_case_k, 119):
            return (
                al_equal(lbl, "rt_w1d_in_nursery") or
                (al_equal(lbl, "rt_w1d_vec_writable") or al_equal(lbl, "rt_w1d_strbuf_writable"))
            )
        else:
            return None

# Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR
# (excludes scheduler/slab/uring/reactor/ctx/tc/desc internals).
# local
def xav_amir_rt_acr_allow_p(lbl: str) -> bool:
    if (al_len(lbl) < 10):
        return None
    else:
        __xar_case_k = al_at(lbl, 7)
        if al_equal(__xar_case_k, 100):
            return al_equal(lbl, "rt_acr_demonitor")
        elif al_equal(__xar_case_k, 101):
            return (al_equal(lbl, "rt_acr_exit_signal") or al_equal(lbl, "rt_acr_epoll_wait_fd"))
        elif al_equal(__xar_case_k, 102):
            return (al_equal(lbl, "rt_acr_future") or al_equal(lbl, "rt_acr_force"))
        elif al_equal(__xar_case_k, 105):
            return string_eq_at(lbl, 0, "rt_acr_io_")
        elif al_equal(__xar_case_k, 108):
            return al_equal(lbl, "rt_acr_link")
        elif al_equal(__xar_case_k, 109):
            return (al_equal(lbl, "rt_acr_monitor") or al_equal(lbl, "rt_acr_monotonic_ns"))
        elif al_equal(__xar_case_k, 110):
            return string_eq_at(lbl, 0, "rt_acr_node_")
        elif al_equal(__xar_case_k, 112):
            return (
                al_equal(lbl, "rt_acr_poll") or
                (
                    al_equal(lbl, "rt_acr_pid_alive") or
                    (
                        al_equal(lbl, "rt_acr_pmap") or
                        (
                            al_equal(lbl, "rt_acr_pmap_vec") or
                            (al_equal(lbl, "rt_acr_pfold") or al_equal(lbl, "rt_acr_par_run"))
                        )
                    )
                )
            )
        elif al_equal(__xar_case_k, 114):
            return string_eq_at(lbl, 0, "rt_acr_recv")
        elif al_equal(__xar_case_k, 115):
            return (
                al_equal(lbl, "rt_acr_spawn") or
                (
                    al_equal(lbl, "rt_acr_send") or
                    (al_equal(lbl, "rt_acr_send_move") or al_equal(lbl, "rt_acr_self"))
                )
            )
        elif al_equal(__xar_case_k, 116):
            return al_or(string_eq_at(lbl, 0, "rt_acr_tcp"), lambda: al_equal(lbl, "rt_acr_trap_exit"))
        elif al_equal(__xar_case_k, 117):
            return al_or(
                string_eq_at(lbl, 0, "rt_acr_udp_"),
                lambda: al_or(string_eq_at(lbl, 0, "rt_acr_unix_"), lambda: al_equal(lbl, "rt_acr_unlink"))
            )
        else:
            return None

# Tier A fast path for an `rt_*` string already cleared by `internal-unwind-p` and `rt-data-lbl-p`.
# local
def xav_amir_rt_callable_fast_p(lbl: str) -> bool:
    if al_truthy(string_eq_at(lbl, 0, "rt_b_")):
        return True
    elif al_truthy(xav_trap_label_p(lbl)):
        return True
    elif al_truthy(string_eq_at(lbl, 0, "rt_err_")):
        return True
    elif al_truthy(string_eq_at(lbl, 0, "rt_prim_")):
        return True
    elif al_truthy(string_eq_at(lbl, 0, "rt_fbip_")):
        return True
    elif al_truthy(string_eq_at(lbl, 0, "rt_ffi_")):
        return True
    elif al_truthy(string_eq_at(lbl, 0, "rt_acr_")):
        return xav_amir_rt_acr_allow_p(lbl)
    else:
        return xav_amir_rt_core_allow_p(lbl)

# Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
# Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
# `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
# `rt_clone_thread`, `rt_jit_invoke_tramp`, and any uncatalogued runtime symbol.
def xav_amir_rt_callable_p(lbl) -> bool:
    if (not stringp(lbl)):
        return None
    elif (not al_truthy(string_eq_at(lbl, 0, "rt_"))):
        return True
    elif al_truthy(xav_amir_internal_unwind_p(lbl)):
        return None
    elif al_truthy(xav_amir_rt_data_lbl_p(lbl)):
        return None
    else:
        return xav_amir_rt_callable_fast_p(lbl)

# True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
# Dispatches on the first byte of `suf` so pure builtins reject in 1-4 prefix checks.
# local
def xav_amir_effectful_builtin_suffix_p(suf: str) -> bool:
    if al_num_eq(al_len(suf), 0):
        return None
    else:
        __xar_case_k = al_at(suf, 0)
        if al_equal(__xar_case_k, 97):
            return string_eq_at(suf, 0, "append_file")
        elif al_equal(__xar_case_k, 98):
            return string_eq_at(suf, 0, "bytes_write_file")
        elif al_equal(__xar_case_k, 99):
            return string_eq_at(suf, 0, "cli_args")
        elif al_equal(__xar_case_k, 100):
            return string_eq_at(suf, 0, "demonitor")
        elif al_equal(__xar_case_k, 101):
            return al_or(
                string_eq_at(suf, 0, "exit_signal"),
                lambda: al_or(string_eq_at(suf, 0, "eval"), lambda: string_eq_at(suf, 0, "exit"))
            )
        elif al_equal(__xar_case_k, 102):
            return al_or(
                string_eq_at(suf, 0, "fd_"),
                lambda: al_or(
                    string_eq_at(suf, 0, "ffi_"),
                    lambda: al_or(string_eq_at(suf, 0, "future"), lambda: string_eq_at(suf, 0, "force"))
                )
            )
        elif al_equal(__xar_case_k, 103):
            return string_eq_at(suf, 0, "getenv")
        elif al_equal(__xar_case_k, 108):
            return al_or(string_eq_at(suf, 0, "link"), lambda: string_eq_at(suf, 0, "load"))
        elif al_equal(__xar_case_k, 109):
            return al_or(
                string_eq_at(suf, 0, "mmap_"),
                lambda: al_or(string_eq_at(suf, 0, "monitor"), lambda: string_eq_at(suf, 0, "monotonic_"))
            )
        elif al_equal(__xar_case_k, 110):
            return string_eq_at(suf, 0, "node_")
        elif al_equal(__xar_case_k, 112):
            return al_or(
                string_eq_at(suf, 0, "proc_"),
                lambda: al_or(
                    string_eq_at(suf, 0, "print"),
                    lambda: al_or(
                        string_eq_at(suf, 0, "pid_alive"),
                        lambda: al_or(
                            string_eq_at(suf, 0, "par_run"),
                            lambda: al_or(string_eq_at(suf, 0, "pmap"), lambda: string_eq_at(suf, 0, "pfold"))
                        )
                    )
                )
            )
        elif al_equal(__xar_case_k, 114):
            return al_or(string_eq_at(suf, 0, "read_"), lambda: string_eq_at(suf, 0, "recv"))
        elif al_equal(__xar_case_k, 115):
            return al_or(
                string_eq_at(suf, 0, "sys_"),
                lambda: al_or(
                    string_eq_at(suf, 0, "shm_"),
                    lambda: al_or(
                        string_eq_at(suf, 0, "spawn"),
                        lambda: al_or(
                            string_eq_at(suf, 0, "send"),
                            lambda: al_or(string_eq_at(suf, 0, "self"), lambda: string_eq_at(suf, 0, "sleep"))
                        )
                    )
                )
            )
        elif al_equal(__xar_case_k, 116):
            return al_or(
                string_eq_at(suf, 0, "tcp_"),
                lambda: al_or(string_eq_at(suf, 0, "tcp6_"), lambda: string_eq_at(suf, 0, "trap_exit"))
            )
        elif al_equal(__xar_case_k, 117):
            return al_or(
                string_eq_at(suf, 0, "udp_"),
                lambda: al_or(
                    string_eq_at(suf, 0, "unix_"),
                    lambda: al_or(string_eq_at(suf, 0, "uring_"), lambda: string_eq_at(suf, 0, "unlink"))
                )
            )
        elif al_equal(__xar_case_k, 119):
            return al_or(string_eq_at(suf, 0, "write_"), lambda: string_eq_at(suf, 0, "wall_"))
        elif al_equal(__xar_case_k, 120):
            return al_or(string_eq_at(suf, 0, "xa_jit_"), lambda: string_eq_at(suf, 0, "xa_try"))
        else:
            return None

# Tier B fast path for an `rt_*` string already cleared by Tier A (`xav-amir-rt-callable-fast-p`).
# local
def xav_amir_rt_strict_unpriv_fast_p(lbl: str) -> bool:
    if al_truthy(string_eq_at(lbl, 0, "rt_b_")):
        return al_bool((not al_truthy(xav_amir_effectful_builtin_suffix_p(al_sub(lbl, 5, al_len(lbl))))))
    elif al_truthy(string_eq_at(lbl, 0, "rt_ffi_")):
        return None
    elif al_truthy(string_eq_at(lbl, 0, "rt_fbip_ffi_")):
        return None
    elif al_truthy(string_eq_at(lbl, 0, "rt_acr_")):
        return None
    else:
        return True

# Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
# Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
def xav_amir_rt_strict_unpriv_p(lbl) -> bool:
    if (not al_truthy(xav_amir_rt_callable_p(lbl))):
        return None
    elif (not stringp(lbl)):
        return None
    elif (not al_truthy(string_eq_at(lbl, 0, "rt_"))):
        return True
    else:
        return xav_amir_rt_strict_unpriv_fast_p(lbl)

# Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized.
def xav_amir_clo_strict_unpriv_p(lbl) -> bool:
    if (not stringp(lbl)):
        return True
    elif al_truthy(string_eq_at(lbl, 0, "rt_acr_clo_")):
        return None
    elif (not al_truthy(string_eq_at(lbl, 0, "rt_clo_"))):
        return True
    else:
        return al_bool((not al_truthy(xav_amir_effectful_builtin_suffix_p(al_sub(lbl, 7, al_len(lbl))))))

# Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
def xav_amir_rt_variadic_p(lbl: str) -> bool:
    return xav_rt_variadic_name_p(lbl)

# Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
# unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
# MUST be a tracked frame pointer at an aligned offset inside the counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)`
# whose entire non-wrapping footprint `[off .. off + 8*N)` stays strictly below `-8`.
# local
def xav_amir_staged_window_err(st: XaiAmirSt, cnt_reg: int, base_reg: int, tgt: str, fn_name: str, idx: int) -> str:
    fpm = al_at(st, 10)
    ubnds = al_at(st, 11)
    um = al_at(st, 12)
    flags = al_at(st, 2)
    framed = xav_flag_pm(flags, 1)
    has_pushi = xav_flag_pm(flags, 2)
    nslots = al_at(st, 1)
    be = (None if al_num_eq(al_len(fpm), 0) else al_map_get_or(fpm, base_reg, None))
    if al_num_eq((um & xav_bitm(cnt_reg)), 0):
        return (fn_name + "@" + str(idx) + ": staged-array count in " + xav_reg_name(cnt_reg) + " has no proven upper bound for " + tgt)
    else:
        max_cnt = al_wrap((ubnds.get(cnt_reg) - 1))
        if (max_cnt <= 0):
            return ""
        elif ((be is None) or (not al_truthy(framed)) or (not al_truthy(has_pushi)) or (not numberp(be))):
            return (fn_name + "@" + str(idx) + ": staged-array base in " + xav_reg_name(base_reg) + " is not a counted frame pointer for " + tgt)
        else:
            rbp_off = al_wrap((be + 8))
            gc_lo = al_wrap((-8 * al_wrap((nslots + 1))))
            if ((rbp_off < gc_lo) or (rbp_off >= -8) or (not al_num_eq((rbp_off & 7), 0))):
                return (fn_name + "@" + str(idx) + ": staged-array base [rbp" + str(rbp_off) + "] outside counted GC window for " + tgt)
            elif (al_wrap((rbp_off + al_wrap((8 * max_cnt)))) > -8):
                return (fn_name + "@" + str(idx) + ": staged-array footprint [rbp" + str(rbp_off) + " + " + str(al_wrap((8 * max_cnt))) + ") overlaps protected frame header for " + tgt)
            else:
                return ""

# Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil).
# local
def xav_amir_check_arg_reg(r: int, fpm: XaiFpMap, tgt, allow_frame_r: int, allow_elbl_r: int, allow_tc_r: int, fn_name: str, idx: int) -> str:
    bit = xav_bitm(r)
    if ((not al_num_eq(r, allow_tc_r)) and (al_wrap((r + 16)) in fpm)):
        return (fn_name + "@" + str(idx) + ": thread-context pointer passed in " + xav_reg_name(r) + " to " + ("<indirect>" if (tgt is None) else str(tgt)))
    elif (not al_num_eq((al_map_get_or(fpm, 36, 0) & bit), 0)):
        return (fn_name + "@" + str(idx) + ": local code label passed in " + xav_reg_name(r) + " to " + ("<indirect>" if (tgt is None) else str(tgt)))
    elif ((not al_num_eq(r, allow_elbl_r)) and (not al_num_eq((al_map_get_or(fpm, 37, 0) & bit), 0))):
        return (fn_name + "@" + str(idx) + ": rip-relative label address passed in " + xav_reg_name(r) + " to " + ("<indirect>" if (tgt is None) else str(tgt)))
    elif ((not al_num_eq(r, allow_frame_r)) and (r in fpm)):
        return (fn_name + "@" + str(idx) + ": frame pointer passed in " + xav_reg_name(r) + " to " + ("<indirect>" if (tgt is None) else str(tgt)))
    else:
        return ""

# Check the first `n` SysV GPR argument registers (`rdi, rsi, rdx, rcx, r8, r9`) in exact order with zero list allocation.
# local
def xav_amir_check_sysv_n(n: int, fpm: XaiFpMap, tgt, allow_frame_r: int, allow_elbl_r: int, allow_tc_r: int, fn_name: str, idx: int) -> str:
    if (n <= 0):
        return ""
    else:
        e1 = xav_amir_check_arg_reg(7, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
        if ((not al_equal(e1, "")) or (n <= 1)):
            return e1
        else:
            e2 = xav_amir_check_arg_reg(6, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
            if ((not al_equal(e2, "")) or (n <= 2)):
                return e2
            else:
                e3 = xav_amir_check_arg_reg(2, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
                if ((not al_equal(e3, "")) or (n <= 3)):
                    return e3
                else:
                    e4 = xav_amir_check_arg_reg(1, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
                    if ((not al_equal(e4, "")) or (n <= 4)):
                        return e4
                    else:
                        e5 = xav_amir_check_arg_reg(8, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
                        if ((not al_equal(e5, "")) or (n <= 5)):
                            return e5
                        else:
                            return xav_amir_check_arg_reg(9, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)

# Check closure-call argument registers `(7, 6, 2, 10)` in exact order with zero list allocation.
# local
def xav_amir_check_clo_regs(fpm: XaiFpMap, tgt, allow_frame_r: int, fn_name: str, idx: int) -> str:
    e = xav_amir_check_sysv_n(3, fpm, tgt, allow_frame_r, -1, -1, fn_name, idx)
    if (not al_equal(e, "")):
        return e
    else:
        return xav_amir_check_arg_reg(10, fpm, tgt, allow_frame_r, -1, -1, fn_name, idx)

# Check `rt_tail_guard` argument registers `(7, 6, 2, 1, 8, 9, 10, 0, 11)` in exact order with zero list allocation.
# local
def xav_amir_check_tg_regs(fpm: XaiFpMap, tgt, fn_name: str, idx: int) -> str:
    e = xav_amir_check_sysv_n(6, fpm, tgt, -1, 11, -1, fn_name, idx)
    if (not al_equal(e, "")):
        return e
    else:
        e7 = xav_amir_check_arg_reg(10, fpm, tgt, -1, 11, -1, fn_name, idx)
        if (not al_equal(e7, "")):
            return e7
        else:
            e8 = xav_amir_check_arg_reg(0, fpm, tgt, -1, 11, -1, fn_name, idx)
            if (not al_equal(e8, "")):
                return e8
            else:
                return xav_amir_check_arg_reg(11, fpm, tgt, -1, 11, -1, fn_name, idx)

# Exact fixed arity for `rt_b_*` helpers (low char buckets 'a'..'i', mirroring `xa-be-x64-rt-fixed-arity-b-lo`).
# local
def xav_amir_rt_arity_b_lo(nm: str, c5: int) -> int:
    __xar_case_k = c5
    if al_equal(__xar_case_k, 97):
        if al_equal(nm, "rt_b_assoc"):
            return 2
        elif al_equal(nm, "rt_b_append_file"):
            return 2
        elif al_equal(nm, "rt_b_at"):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 98):
        if (al_equal(nm, "rt_b_bytes_byte") or
            al_equal(nm, "rt_b_bytes_u32") or
            al_equal(nm, "rt_b_bytes_u64") or
            al_equal(nm, "rt_b_bytes_concat") or
            al_equal(nm, "rt_b_bytes_crc32c")):
            return 1
        elif (al_equal(nm, "rt_b_bytes_u32_at") or
            al_equal(nm, "rt_b_bytes_u64_at") or
            al_equal(nm, "rt_b_bytes_i64_at") or
            al_equal(nm, "rt_b_bytes_u16_at") or
            al_equal(nm, "rt_b_bytes_u56_at") or
            al_equal(nm, "rt_b_bytes_u16be_at") or
            al_equal(nm, "rt_b_bytes_u32be_at") or
            al_equal(nm, "rt_b_bytes_f64_at") or
            al_equal(nm, "rt_b_bytes_f32_at") or
            al_equal(nm, "rt_b_bytes_f64be_at") or
            al_equal(nm, "rt_b_bytes_skip_ws") or
            al_equal(nm, "rt_b_bytes_find_non_ascii") or
            al_equal(nm, "rt_b_bytes_scan_atom")):
            return 2
        elif (al_equal(nm, "rt_b_bytes_patch_u32") or
            al_equal(nm, "rt_b_bytes_write_file") or
            al_equal(nm, "rt_b_bytes_find_byte")):
            return 3
        else:
            return -1
    elif al_equal(__xar_case_k, 99):
        if al_equal(nm, "rt_b_cons"):
            return 2
        elif al_equal(nm, "rt_b_char_code_at"):
            return 2
        elif al_equal(nm, "rt_b_cli_args"):
            return 0
        elif (al_equal(nm, "rt_b_car") or
            al_equal(nm, "rt_b_cdr") or
            al_equal(nm, "rt_b_cadr") or
            al_equal(nm, "rt_b_cddr") or
            al_equal(nm, "rt_b_caar") or
            al_equal(nm, "rt_b_cdar") or
            al_equal(nm, "rt_b_char_code")):
            return 1
        else:
            return -1
    elif al_equal(__xar_case_k, 101):
        if (al_equal(nm, "rt_b_eq") or al_equal(nm, "rt_b_equal") or al_equal(nm, "rt_b_elt")):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 102):
        if (al_equal(nm, "rt_b_functionp") or
            al_equal(nm, "rt_b_futurep") or
            al_equal(nm, "rt_b_f64p") or
            al_equal(nm, "rt_b_f64_vecp") or
            al_equal(nm, "rt_b_f32_vecp") or
            al_equal(nm, "rt_b_f64") or
            al_equal(nm, "rt_b_f64_to_int") or
            al_equal(nm, "rt_b_f64_to_str") or
            al_equal(nm, "rt_b_f64_sqrt") or
            al_equal(nm, "rt_b_format_sexp") or
            al_equal(nm, "rt_b_format_program") or
            al_equal(nm, "rt_b_force") or
            al_equal(nm, "rt_b_future") or
            al_equal(nm, "rt_b_f64_vec_from_list") or
            al_equal(nm, "rt_b_f64_vec_len") or
            al_equal(nm, "rt_b_f64_vec_sum") or
            al_equal(nm, "rt_b_f32_vec_from_list") or
            al_equal(nm, "rt_b_f32_vec_len") or
            al_equal(nm, "rt_b_f32_vec_sum")):
            return 1
        elif (al_equal(nm, "rt_b_f64_vec_axpy") or
            al_equal(nm, "rt_b_f64_vec_set") or
            al_equal(nm, "rt_b_f32_vec_set")):
            return 3
        elif (al_truthy(xav_str_starts_with_p(nm, "rt_b_fx")) or
            al_truthy(xav_str_starts_with_p(nm, "rt_b_f64_")) or
            al_truthy(xav_str_starts_with_p(nm, "rt_b_f32_"))):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 103):
        if (al_equal(nm, "rt_b_gt") or al_equal(nm, "rt_b_ge") or al_equal(nm, "rt_b_get")):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 104):
        if (al_equal(nm, "rt_b_hmac_sha256") or al_equal(nm, "rt_b_has")):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 105):
        if (al_equal(nm, "rt_b_int") or
            al_equal(nm, "rt_b_i64_vecp") or
            al_equal(nm, "rt_b_i32_vecp") or
            al_equal(nm, "rt_b_i64_vec_from_list") or
            al_equal(nm, "rt_b_i64_vec_len") or
            al_equal(nm, "rt_b_i64_vec_sum") or
            al_equal(nm, "rt_b_i32_vec_from_list") or
            al_equal(nm, "rt_b_i32_vec_len") or
            al_equal(nm, "rt_b_i32_vec_sum")):
            return 1
        elif (al_equal(nm, "rt_b_i64_vec_set") or al_equal(nm, "rt_b_i32_vec_set")):
            return 3
        elif (al_truthy(xav_str_starts_with_p(nm, "rt_b_i64_vec_")) or
            al_truthy(xav_str_starts_with_p(nm, "rt_b_i32_vec_"))):
            return 2
        else:
            return -1
    else:
        return -1

# Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`).
# local
def xav_amir_rt_arity_b_hi(nm: str, c5: int) -> int:
    __xar_case_k = c5
    if al_equal(__xar_case_k, 108):
        if (al_equal(nm, "rt_b_len") or al_equal(nm, "rt_b_length")):
            return 1
        elif (al_equal(nm, "rt_b_lt") or al_equal(nm, "rt_b_le")):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 109):
        if al_equal(nm, "rt_b_make_map"):
            return 0
        elif al_equal(nm, "rt_b_monotonic_ns"):
            return 0
        elif al_equal(nm, "rt_b_map_put"):
            return 3
        elif (al_equal(nm, "rt_b_mapp") or
            al_equal(nm, "rt_b_map_len") or
            al_equal(nm, "rt_b_map_keys") or
            al_equal(nm, "rt_b_map_from_pairs") or
            al_equal(nm, "rt_b_mmap_file") or
            al_equal(nm, "rt_b_monitor")):
            return 1
        elif (al_equal(nm, "rt_b_map_get") or
            al_equal(nm, "rt_b_map_has") or
            al_equal(nm, "rt_b_map_del") or
            al_equal(nm, "rt_b_map_get_raw") or
            al_equal(nm, "rt_b_map_has_raw") or
            al_equal(nm, "rt_b_map_get_sym_raw") or
            al_equal(nm, "rt_b_map_has_sym_raw") or
            al_equal(nm, "rt_b_map_merge") or
            al_equal(nm, "rt_b_member") or
            al_equal(nm, "rt_b_make_pid")):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 110):
        if al_equal(nm, "rt_b_nth"):
            return 2
        elif (al_equal(nm, "rt_b_null") or
            al_equal(nm, "rt_b_not") or
            al_equal(nm, "rt_b_numberp") or
            al_equal(nm, "rt_b_number_to_string")):
            return 1
        elif (al_equal(nm, "rt_b_num_eq") or al_equal(nm, "rt_b_node_listen")):
            return 2
        elif al_equal(nm, "rt_b_node_connect"):
            return 3
        else:
            return -1
    elif al_equal(__xar_case_k, 112):
        if al_equal(nm, "rt_b_pvec_new"):
            return 0
        elif al_equal(nm, "rt_b_put"):
            return 3
        elif al_equal(nm, "rt_b_pfold"):
            return 4
        elif (al_equal(nm, "rt_b_pairp") or
            al_equal(nm, "rt_b_pidp") or
            al_equal(nm, "rt_b_parse_lisp") or
            al_equal(nm, "rt_b_par_run") or
            al_equal(nm, "rt_b_proc_spawn") or
            al_equal(nm, "rt_b_proc_read_line") or
            al_equal(nm, "rt_b_proc_wait") or
            al_equal(nm, "rt_b_pvecp") or
            al_equal(nm, "rt_b_pvec_len")):
            return 1
        elif (al_equal(nm, "rt_b_pmap") or
            al_equal(nm, "rt_b_pmap_vec") or
            al_equal(nm, "rt_b_proc_write") or
            al_equal(nm, "rt_b_pvec_ref") or
            al_equal(nm, "rt_b_pvec_push")):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 114):
        if (al_equal(nm, "rt_b_read_line") or
            al_equal(nm, "rt_b_recv") or
            al_equal(nm, "rt_b_recv_stash_take")):
            return 0
        elif (al_equal(nm, "rt_b_reverse") or
            al_equal(nm, "rt_b_read_file") or
            al_equal(nm, "rt_b_sys_random_bytes") or
            al_equal(nm, "rt_b_recv_timeout") or
            al_equal(nm, "rt_b_recv_deadline") or
            al_equal(nm, "rt_b_recv_mbox_raw") or
            al_equal(nm, "rt_b_recv_stash_put")):
            return 1
        else:
            return -1
    elif al_equal(__xar_case_k, 115):
        if (al_equal(nm, "rt_b_sys_argv") or
            al_equal(nm, "rt_b_sys_time_ns") or
            al_equal(nm, "rt_b_sys_getcwd") or
            al_equal(nm, "rt_b_self") or
            al_equal(nm, "rt_b_strbuf_new")):
            return 0
        elif al_equal(nm, "rt_b_sys_fd_write_bytes"):
            return 4
        elif (al_equal(nm, "rt_b_substring") or
            al_equal(nm, "rt_b_string_eq_at") or
            al_equal(nm, "rt_b_string_find") or
            al_equal(nm, "rt_b_slice") or
            al_equal(nm, "rt_b_shm_ring_call") or
            al_equal(nm, "rt_b_sys_fd_read_ptr") or
            al_equal(nm, "rt_b_sys_fd_read_exact_ptr") or
            al_equal(nm, "rt_b_sys_fd_write_ptr")):
            return 3
        elif (al_equal(nm, "rt_b_string_ref") or
            al_equal(nm, "rt_b_string_join") or
            al_equal(nm, "rt_b_spawn") or
            al_equal(nm, "rt_b_send") or
            al_equal(nm, "rt_b_sys_rename") or
            al_equal(nm, "rt_b_sys_exec") or
            al_equal(nm, "rt_b_sys_fd_read_bytes") or
            al_equal(nm, "rt_b_slice_ref") or
            al_equal(nm, "rt_b_slice_eq") or
            al_truthy(xav_str_starts_with_p(nm, "rt_b_strbuf_push_"))):
            return 2
        elif (al_equal(nm, "rt_b_symbolp") or
            al_equal(nm, "rt_b_stringp") or
            al_equal(nm, "rt_b_slicep") or
            al_equal(nm, "rt_b_string_length") or
            al_equal(nm, "rt_b_slice_len") or
            al_equal(nm, "rt_b_str") or
            al_equal(nm, "rt_b_sym") or
            al_equal(nm, "rt_b_string_downcase") or
            al_equal(nm, "rt_b_string_to_symbol") or
            al_equal(nm, "rt_b_symbol_to_string") or
            al_equal(nm, "rt_b_string_to_number") or
            al_equal(nm, "rt_b_sha256") or
            al_equal(nm, "rt_b_sys_stat") or
            al_equal(nm, "rt_b_sys_lstat") or
            al_equal(nm, "rt_b_sys_readlink") or
            al_equal(nm, "rt_b_sys_mkdir") or
            al_equal(nm, "rt_b_sys_unlink") or
            al_equal(nm, "rt_b_sys_readdir") or
            al_equal(nm, "rt_b_slice_to_string") or
            al_equal(nm, "rt_b_slice_to_symbol") or
            al_equal(nm, "rt_b_shm_ring_attach") or
            al_equal(nm, "rt_b_shm_ring_close") or
            al_equal(nm, "rt_b_strbuf_len") or
            al_equal(nm, "rt_b_strbuf_to_str")):
            return 1
        else:
            return -1
    elif al_equal(__xar_case_k, 117):
        if (al_equal(nm, "rt_b_unix_read_line_bounded") or
            al_equal(nm, "rt_b_unix_write_bounded") or
            al_equal(nm, "rt_b_u8_vec_set") or
            al_equal(nm, "rt_b_u8_vec_find")):
            return 3
        elif (al_equal(nm, "rt_b_unix_write") or
            al_equal(nm, "rt_b_u8_vec_make") or
            al_equal(nm, "rt_b_u8_vec_ref")):
            return 2
        elif (al_equal(nm, "rt_b_unix_listen") or
            al_equal(nm, "rt_b_unix_accept") or
            al_equal(nm, "rt_b_unix_connect") or
            al_equal(nm, "rt_b_unix_read_line") or
            al_equal(nm, "rt_b_unix_close") or
            al_equal(nm, "rt_b_u8_vecp") or
            al_equal(nm, "rt_b_u8_vec_from_list") or
            al_equal(nm, "rt_b_u8_vec_len") or
            al_equal(nm, "rt_b_u8_vec_sum")):
            return 1
        else:
            return -1
    elif al_equal(__xar_case_k, 118):
        if al_equal(nm, "rt_b_vec_ref"):
            return 2
        elif al_equal(nm, "rt_b_vec_set"):
            return 3
        elif (al_equal(nm, "rt_b_vecp") or al_equal(nm, "rt_b_vec_len")):
            return 1
        else:
            return -1
    elif al_equal(__xar_case_k, 119):
        if al_equal(nm, "rt_b_write_stdout"):
            return 1
        elif (al_equal(nm, "rt_b_write_file") or al_equal(nm, "rt_b_write_elf_raw")):
            return 2
        else:
            return -1
    elif al_equal(__xar_case_k, 120):
        if al_equal(nm, "rt_b_xa_try"):
            return 1
        elif al_equal(nm, "rt_b_xa_jit_call"):
            return 3
        else:
            return -1
    else:
        return -1

# Return the fixed SysV argument count (`0..6`) for an `rt_*` target (using exact arity tables to avoid
# false positives on dead scratch registers left by `h.catch.enter` or prior operations).
# local
def xav_amir_rt_arity(tgt: str) -> int:
    if al_truthy(xav_trap_label_p(tgt)):
        return 0
    elif ((al_len(tgt) >= 6) and al_truthy(string_eq_at(tgt, 0, "rt_b_"))):
        c5 = al_at(tgt, 5)
        ar = (xav_amir_rt_arity_b_lo(tgt, c5) if (c5 < 108) else xav_amir_rt_arity_b_hi(tgt, c5))
        if (ar >= 0):
            return ar
        else:
            return 6
    elif (al_equal(tgt, "rt_arena_enter") or
        al_equal(tgt, "rt_arena_exit_mv") or
        al_equal(tgt, "rt_sandbox_tick") or
        al_equal(tgt, "rt_acr_poll") or
        al_equal(tgt, "rt_acr_self") or
        al_equal(tgt, "rt_freeze_const_globals") or
        al_equal(tgt, "rt_gc_entry")):
        return 0
    elif (al_equal(tgt, "rt_alloc") or
        al_equal(tgt, "rt_alloc_slow") or
        al_equal(tgt, "rt_arena_exit") or
        al_equal(tgt, "rt_tail_guard_chk") or
        al_equal(tgt, "rt_unwind_return") or
        al_equal(tgt, "rt_bad_ret") or
        al_equal(tgt, "rt_w1d_in_nursery") or
        al_equal(tgt, "rt_w1d_vec_writable") or
        al_equal(tgt, "rt_w1d_strbuf_writable") or
        al_equal(tgt, "rt_f64_box") or
        al_equal(tgt, "rt_f64_box_slow") or
        al_equal(tgt, "rt_f64_unbox") or
        al_equal(tgt, "rt_f64_to_str_raw") or
        al_equal(tgt, "rt_i64_to_val") or
        al_equal(tgt, "rt_u64_to_val") or
        al_equal(tgt, "rt_val_to_i64") or
        al_equal(tgt, "rt_val_to_raw_i64") or
        al_equal(tgt, "rt_neg") or
        al_equal(tgt, "rt_fbip_reverse") or
        al_equal(tgt, "rt_ffi_alloc_buf")):
        return 1
    elif (al_equal(tgt, "rt_add2") or
        al_equal(tgt, "rt_add2_fold") or
        al_equal(tgt, "rt_sub2") or
        al_equal(tgt, "rt_sub2_fold") or
        al_equal(tgt, "rt_mul2") or
        al_equal(tgt, "rt_mul2_fold") or
        al_equal(tgt, "rt_div2") or
        al_equal(tgt, "rt_mod2") or
        al_equal(tgt, "rt_cmp") or
        al_equal(tgt, "rt_cmp_i") or
        al_equal(tgt, "rt_equal_bool") or
        al_equal(tgt, "rt_str_append2") or
        al_equal(tgt, "rt_rem_slot") or
        al_equal(tgt, "rt_f64_both") or
        al_equal(tgt, "rt_arena_unwind_to_depth") or
        al_equal(tgt, "rt_cstr_to_num") or
        al_equal(tgt, "rt_ffi_free_buf")):
        return 2
    elif (al_equal(tgt, "rt_fbip_map_put") or
        al_equal(tgt, "rt_fbip_vec_set") or
        al_equal(tgt, "rt_slice_chk") or
        al_equal(tgt, "rt_str_range_to_str") or
        al_equal(tgt, "rt_str_range_to_sym") or
        al_equal(tgt, "rt_sha256_blocks_shani") or
        al_equal(tgt, "rt_crc32c_hw")):
        return 3
    elif (al_equal(tgt, "rt_map_get_str_range") or al_equal(tgt, "rt_str_range_eq")):
        return 4
    else:
        return 6

# Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer or TC-pointer targets
# (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
# local
def xav_amir_check_ind_tgt(treg: int, fpm: XaiFpMap, fn_name: str, idx: int) -> str:
    if al_num_eq(al_len(fpm), 0):
        return ""
    elif (al_wrap((treg + 16)) in fpm):
        return (fn_name + "@" + str(idx) + ": forbidden indirect transfer to thread-context pointer in " + xav_reg_name(treg))
    elif (treg in fpm):
        return (fn_name + "@" + str(idx) + ": forbidden indirect transfer to frame pointer in " + xav_reg_name(treg))
    else:
        return ""

# Intra-procedural argument provenance check for direct `rt_*` calls/jumps and indirect `call-r`/`jmp-r`.
# Enforces TC, local-code-label, exact-label, and frame-pointer rules (with audited exceptions for
# `rt_arena_unwind_to`, `rt_alloc_clo`, `rt_tail_guard`, `rt_call_clo`, and variadic staged arrays).
def xav_amir_call_prov_err(op: int, tgt, st: XaiAmirSt, fn_name: str, idx: int) -> str:
    fpm = al_at(st, 10)
    if (al_num_eq(op, 59) or al_num_eq(op, 60)):
        if numberp(tgt):
            return xav_amir_check_ind_tgt(tgt, fpm, fn_name, idx)
        else:
            return ""
    elif ((not stringp(tgt)) or (not al_truthy(string_eq_at(tgt, 0, "rt_")))):
        return ""
    elif al_truthy(xav_trap_label_p(tgt)):
        return ""
    elif al_equal(tgt, "rt_arena_unwind_to"):
        return (fn_name + "@" + str(idx) + ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block")
    elif al_equal(tgt, "rt_call_clo"):
        we = xav_amir_staged_window_err(st, 6, 2, tgt, fn_name, idx)
        if (not al_equal(we, "")):
            return we
        elif al_num_eq(al_len(fpm), 0):
            return ""
        else:
            return xav_amir_check_clo_regs(fpm, tgt, 2, fn_name, idx)
    elif al_truthy(xav_rt_variadic_name_p(tgt)):
        we = xav_amir_staged_window_err(st, 7, 6, tgt, fn_name, idx)
        if (not al_equal(we, "")):
            return we
        elif al_num_eq(al_len(fpm), 0):
            return ""
        else:
            return xav_amir_check_sysv_n(2, fpm, tgt, 6, -1, -1, fn_name, idx)
    elif al_num_eq(al_len(fpm), 0):
        return ""
    elif al_equal(tgt, "rt_alloc_clo"):
        return xav_amir_check_sysv_n(4, fpm, tgt, -1, 7, -1, fn_name, idx)
    elif al_equal(tgt, "rt_tail_guard"):
        return xav_amir_check_tg_regs(fpm, tgt, fn_name, idx)
    elif al_equal(tgt, "rt_call_clo_vec"):
        return xav_amir_check_clo_regs(fpm, tgt, -1, fn_name, idx)
    else:
        return xav_amir_check_sysv_n(xav_amir_rt_arity(tgt), fpm, tgt, -1, -1, -1, fn_name, idx)

