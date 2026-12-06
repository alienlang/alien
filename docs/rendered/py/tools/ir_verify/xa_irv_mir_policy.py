# [Alien pure view (python) | 28 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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

# Delete every unsigned upper bound key (40 + r) whose register bit is set in `mask`.
def xav_ubnd_del_mask_loop(fpm: XaiFpMap, mask: int, r: int) -> XaiFpMap:
    if ((r >= 16) or al_num_eq(mask, 0)):
        return fpm
    elif ((not al_num_eq((mask & xav_bit(r)), 0)) and (al_wrap((40 + r)) in fpm)):
        return xav_ubnd_del_mask_loop(map_del(fpm, al_wrap((40 + r))), mask, al_wrap((r + 1)))
    else:
        return xav_ubnd_del_mask_loop(fpm, mask, al_wrap((r + 1)))

# Clear all unsigned upper bounds (fpm keys 40..55), used on catch-handler entry edges.
def xav_ubnd_clear_all(fpm: XaiFpMap) -> XaiFpMap:
    return xav_ubnd_del_mask_loop(fpm, 65535, 0)

# Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`.
def xav_ubnd_tighten(fpm: XaiFpMap, r: int, u: int) -> XaiFpMap:
    if ((r < 0) or (r >= 16) or (u <= 0)):
        return fpm
    else:
        k = al_wrap((40 + r))
        if (k in fpm):
            old = fpm.get(k)
            if (u < old):
                return map_put(fpm, k, u)
            else:
                return fpm
        else:
            return map_put(fpm, k, u)

# Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`).
# local
def xav_ubnd_pow2(sh: int) -> int:
    return al_wrap((1 << (sh & 63)))

# Advance per-GPR exclusive unsigned upper bounds (`fpm` keys `40..55`) across one MIR instruction.
# Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
# 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
# 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
def xav_ubnd_step_inst(ins: list[Any], fpm: XaiFpMap) -> XaiFpMap:
    op = head(ins)
    if (al_num_eq(op, 0) or
        al_num_eq(op, 5) or
        al_num_eq(op, 6) or
        al_num_eq(op, 7) or
        al_num_eq(op, 8) or
        al_num_eq(op, 10) or
        al_num_eq(op, 13) or
        al_num_eq(op, 22) or
        al_num_eq(op, 28) or
        al_num_eq(op, 21) or
        al_num_eq(op, 60)):
        return fpm
    elif al_num_eq(op, 4):
        d = nth(1, ins)
        imm = nth(2, ins)
        if (numberp(imm) and (imm >= 0) and (imm <= 2147483646)):
            return map_put(fpm, al_wrap((40 + d)), al_wrap((imm + 1)))
        else:
            return xav_ubnd_del_mask_loop(fpm, xav_bit(d), 0)
    elif (
        (al_bool(al_num_eq(op, 24)) or (al_bool(al_num_eq(op, 27)) or al_bool(al_num_eq(op, 163)))) and
        al_equal(nth(1, ins), nth(2, ins))
    ):
        return map_put(fpm, al_wrap((40 + nth(1, ins))), 1)
    elif al_num_eq(op, 1):
        d = nth(1, ins)
        s = nth(2, ins)
        if (al_wrap((40 + s)) in fpm):
            return map_put(fpm, al_wrap((40 + d)), fpm.get(al_wrap((40 + s))))
        else:
            return xav_ubnd_del_mask_loop(fpm, xav_bit(d), 0)
    elif al_num_eq(op, 31):
        d = nth(1, ins)
        m = nth(2, ins)
        if (numberp(m) and (m >= 0) and (m <= 2147483646)):
            return map_put(fpm, al_wrap((40 + d)), al_wrap((m + 1)))
        else:
            return xav_ubnd_del_mask_loop(fpm, xav_bit(d), 0)
    elif al_num_eq(op, 35):
        d = nth(1, ins)
        k = ((nth(2, ins) & 63) if numberp(nth(2, ins)) else 0)
        if ((k >= 33) and (k <= 63)):
            return map_put(fpm, al_wrap((40 + d)), xav_ubnd_pow2(al_wrap((64 - k))))
        else:
            return xav_ubnd_del_mask_loop(fpm, xav_bit(d), 0)
    elif al_num_eq(op, 141):
        return map_put(fpm, al_wrap((40 + nth(1, ins))), 256)
    elif (al_num_eq(op, 9) or al_num_eq(op, 59)):
        return xav_ubnd_del_mask_loop(fpm, 4039, 0)
    elif al_num_eq(op, 53):
        return xav_ubnd_del_mask_loop(fpm, 4039, 0)
    else:
        return xav_ubnd_del_mask_loop(fpm, xav_gpr_write_superset(ins), 0)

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
            numberp(nth(1, ins1)) and
            (nth(1, ins1) >= 0) and
            (nth(1, ins1) < 16) and
            numberp(nth(2, ins1)) and
            (nth(2, ins1) >= 0) and
            (nth(2, ins1) <= 2147483646))):
            return (-1, -1, 0)
        else:
            r = nth(1, ins1)
            k = nth(2, ins1)
            cc = nth(1, ins0)
            tk = xav_lbl_key(nth(2, ins0))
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
            nfpm = xav_ubnd_tighten(nth(10, st), r, u)
            return xav_ubnd_mark_edges(tail(edges), tgt_blk, r, u, cons(
                cons(
                    b,
                    xav_amir_mk_st(
                        nth(0, st),
                        nth(1, st),
                        nth(2, st),
                        nth(3, st),
                        nth(4, st),
                        nth(5, st),
                        nth(6, st),
                        nth(7, st),
                        nth(8, st),
                        nth(9, st),
                        nfpm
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
        if (al_num_eq(op, 44) and al_num_eq(nth(1, ins), dst_reg)):
            if ((cur > s) and al_num_eq(xav_list_len(ins), 4)):
                i2 = al_at(imap, al_wrap((cur - 1)))
                if (al_num_eq(head(i2), 15) and
                    al_num_eq(nth(1, i2), nth(2, ins)) and
                    stringp(nth(2, i2)) and
                    al_truthy(xav_amir_user_ns_p(nth(2, i2), "xjtbl_"))):
                    return (cur, nth(2, i2))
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
        elif (not al_num_eq((xav_gpr_write_superset(ins) & xav_bit(dst_reg)), 0)):
            return (-1, None)
        else:
            return xav_amir_jtbl_load_site(imap, s, al_wrap((cur - 1)), dst_reg, al_wrap((rem - 1)))

# Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`.
def xav_amir_jtbl_bounds_err(ins: list[Any], st: list[Any], tlbl: str, span: int, fn_name: str, idx: int) -> str:
    ireg = nth(3, ins)
    fpm = nth(10, st)
    k = al_wrap((40 + ireg))
    if (span <= 0):
        return (fn_name + "@" + str(idx) + ": jump-table dispatch " + tlbl + " has non-positive span")
    elif (not (k in fpm)):
        return (fn_name + "@" + str(idx) + ": jump-table dispatch " + tlbl + " index " + xav_reg_name(ireg) + " not proven in [0, " + str(span) + ")")
    elif (fpm.get(k) > span):
        return (fn_name + "@" + str(idx) + ": jump-table dispatch " + tlbl + " index " + xav_reg_name(ireg) + " bound " + str(fpm.get(k)) + " exceeds table span " + str(span))
    else:
        return ""

# Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
# local
def xav_amir_rt_core_allow_p(lbl: str) -> bool:
    return xav_amir_str_in_p(
        lbl,
        [
            "rt_alloc",
            "rt_alloc_slow",
            "rt_alloc_clo",
            "rt_call_clo",
            "rt_call_clo_vec",
            "rt_tail_guard",
            "rt_tail_guard_chk",
            "rt_unwind_return",
            "rt_bad_ret",
            "rt_arena_enter",
            "rt_arena_exit",
            "rt_arena_exit_mv",
            "rt_arena_unwind_to",
            "rt_arena_unwind_to_depth",
            "rt_gc_oom",
            "rt_div_zero",
            "rt_fx_ovf",
            "rt_type_err",
            "rt_error",
            "rt_fatal_str",
            "rt_sandbox_fuel_err",
            "rt_sandbox_tick",
            "rt_sb_cap_err",
            "rt_sb_stack_err",
            "rt_add2",
            "rt_add2_fold",
            "rt_sub2",
            "rt_sub2_fold",
            "rt_mul2",
            "rt_mul2_fold",
            "rt_div2",
            "rt_mod2",
            "rt_neg",
            "rt_cmp",
            "rt_cmp_i",
            "rt_equal_bool",
            "rt_big_cmp_abs",
            "rt_f64_both",
            "rt_f64_box",
            "rt_f64_box_slow",
            "rt_f64_to_str_raw",
            "rt_f64_unbox",
            "rt_i64_to_val",
            "rt_u64_to_val",
            "rt_val_to_i64",
            "rt_val_to_raw_i64",
            "rt_cstr_to_num",
            "rt_el_core",
            "rt_ryu_ent_mv",
            "rt_crc32c_hw",
            "rt_sha256_blocks_shani",
            "rt_rem_slot",
            "rt_slice_chk",
            "rt_map_get_str_range",
            "rt_str_append2",
            "rt_str_range_eq",
            "rt_str_range_to_str",
            "rt_str_range_to_sym",
            "rt_vref_f64s",
            "rt_vref_i64s",
            "rt_w1d_in_nursery",
            "rt_w1d_vec_writable",
            "rt_w1d_strbuf_writable"
        ]
    )

# Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR
# (excludes scheduler/slab/uring/reactor/ctx/tc/desc internals).
# local
def xav_amir_rt_acr_allow_p(lbl: str) -> bool:
    return al_or(
        xav_str_starts_with_p(lbl, "rt_acr_io_"),
        lambda: al_or(
            xav_str_starts_with_p(lbl, "rt_acr_tcp"),
            lambda: al_or(
                xav_str_starts_with_p(lbl, "rt_acr_udp_"),
                lambda: al_or(
                    xav_str_starts_with_p(lbl, "rt_acr_unix_"),
                    lambda: al_or(
                        xav_str_starts_with_p(lbl, "rt_acr_node_"),
                        lambda: al_or(
                            xav_str_starts_with_p(lbl, "rt_acr_recv"),
                            lambda: xav_amir_str_in_p(
                                lbl,
                                [
                                    "rt_acr_poll",
                                    "rt_acr_spawn",
                                    "rt_acr_send",
                                    "rt_acr_send_move",
                                    "rt_acr_self",
                                    "rt_acr_link",
                                    "rt_acr_unlink",
                                    "rt_acr_monitor",
                                    "rt_acr_demonitor",
                                    "rt_acr_trap_exit",
                                    "rt_acr_exit_signal",
                                    "rt_acr_pid_alive",
                                    "rt_acr_future",
                                    "rt_acr_force",
                                    "rt_acr_pmap",
                                    "rt_acr_pmap_vec",
                                    "rt_acr_pfold",
                                    "rt_acr_par_run",
                                    "rt_acr_monotonic_ns",
                                    "rt_acr_epoll_wait_fd"
                                ]
                            )
                        )
                    )
                )
            )
        )
    )

# Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
# Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
# `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
# `rt_clone_thread`, `rt_jit_invoke_tramp`, and any uncatalogued runtime symbol.
def xav_amir_rt_callable_p(lbl) -> bool:
    if (not stringp(lbl)):
        return None
    elif (not al_truthy(xav_str_starts_with_p(lbl, "rt_"))):
        return True
    elif al_truthy(xav_amir_internal_unwind_p(lbl)):
        return None
    elif al_truthy(xav_amir_rt_data_lbl_p(lbl)):
        return None
    elif al_truthy(xav_trap_label_p(lbl)):
        return True
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_b_")):
        return True
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_err_")):
        return True
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_prim_")):
        return True
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_fbip_")):
        return True
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_ffi_")):
        return True
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_acr_")):
        return xav_amir_rt_acr_allow_p(lbl)
    else:
        return xav_amir_rt_core_allow_p(lbl)

# True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
# local
def xav_amir_effectful_builtin_suffix_p(suf: str) -> bool:
    return al_or(
        xav_str_starts_with_p(suf, "sys_"),
        lambda: al_or(
            xav_str_starts_with_p(suf, "tcp_"),
            lambda: al_or(
                xav_str_starts_with_p(suf, "tcp6_"),
                lambda: al_or(
                    xav_str_starts_with_p(suf, "udp_"),
                    lambda: al_or(
                        xav_str_starts_with_p(suf, "unix_"),
                        lambda: al_or(
                            xav_str_starts_with_p(suf, "node_"),
                            lambda: al_or(
                                xav_str_starts_with_p(suf, "proc_"),
                                lambda: al_or(
                                    xav_str_starts_with_p(suf, "fd_"),
                                    lambda: al_or(
                                        xav_str_starts_with_p(suf, "shm_"),
                                        lambda: al_or(
                                            xav_str_starts_with_p(suf, "uring_"),
                                            lambda: al_or(
                                                xav_str_starts_with_p(suf, "ffi_"),
                                                lambda: al_or(
                                                    xav_str_starts_with_p(suf, "xa_jit_"),
                                                    lambda: al_or(
                                                        xav_str_starts_with_p(suf, "print"),
                                                        lambda: al_or(
                                                            xav_str_starts_with_p(suf, "read_"),
                                                            lambda: al_or(
                                                                xav_str_starts_with_p(suf, "write_"),
                                                                lambda: al_or(
                                                                    xav_str_starts_with_p(suf, "append_file"),
                                                                    lambda: al_or(
                                                                        xav_str_starts_with_p(suf, "bytes_write_file"),
                                                                        lambda: al_or(
                                                                            xav_str_starts_with_p(suf, "mmap_"),
                                                                            lambda: al_or(
                                                                                xav_str_starts_with_p(suf, "spawn"),
                                                                                lambda: al_or(
                                                                                    xav_str_starts_with_p(suf, "send"),
                                                                                    lambda: al_or(
                                                                                        xav_str_starts_with_p(suf, "recv"),
                                                                                        lambda: al_or(
                                                                                            xav_str_starts_with_p(suf, "monitor"),
                                                                                            lambda: al_or(
                                                                                                xav_str_starts_with_p(suf, "demonitor"),
                                                                                                lambda: al_or(
                                                                                                    xav_str_starts_with_p(suf, "link"),
                                                                                                    lambda: al_or(
                                                                                                        xav_str_starts_with_p(suf, "unlink"),
                                                                                                        lambda: al_or(
                                                                                                            xav_str_starts_with_p(suf, "trap_exit"),
                                                                                                            lambda: al_or(
                                                                                                                xav_str_starts_with_p(suf, "exit_signal"),
                                                                                                                lambda: al_or(
                                                                                                                    xav_str_starts_with_p(suf, "pid_alive"),
                                                                                                                    lambda: al_or(
                                                                                                                        xav_str_starts_with_p(suf, "self"),
                                                                                                                        lambda: al_or(
                                                                                                                            xav_str_starts_with_p(suf, "sleep"),
                                                                                                                            lambda: al_or(
                                                                                                                                xav_str_starts_with_p(suf, "monotonic_"),
                                                                                                                                lambda: al_or(
                                                                                                                                    xav_str_starts_with_p(suf, "wall_"),
                                                                                                                                    lambda: al_or(
                                                                                                                                        xav_str_starts_with_p(suf, "cli_args"),
                                                                                                                                        lambda: al_or(
                                                                                                                                            xav_str_starts_with_p(suf, "getenv"),
                                                                                                                                            lambda: al_or(
                                                                                                                                                xav_str_starts_with_p(suf, "future"),
                                                                                                                                                lambda: al_or(
                                                                                                                                                    xav_str_starts_with_p(suf, "force"),
                                                                                                                                                    lambda: al_or(
                                                                                                                                                        xav_str_starts_with_p(suf, "par_run"),
                                                                                                                                                        lambda: al_or(
                                                                                                                                                            xav_str_starts_with_p(suf, "pmap"),
                                                                                                                                                            lambda: al_or(
                                                                                                                                                                xav_str_starts_with_p(suf, "pfold"),
                                                                                                                                                                lambda: al_or(
                                                                                                                                                                    xav_str_starts_with_p(suf, "xa_try"),
                                                                                                                                                                    lambda: al_or(
                                                                                                                                                                        xav_str_starts_with_p(suf, "eval"),
                                                                                                                                                                        lambda: al_or(xav_str_starts_with_p(suf, "load"), lambda: xav_str_starts_with_p(suf, "exit"))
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

# Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
# Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
def xav_amir_rt_strict_unpriv_p(lbl) -> bool:
    if (not al_truthy(xav_amir_rt_callable_p(lbl))):
        return None
    elif (not stringp(lbl)):
        return None
    elif (not al_truthy(xav_str_starts_with_p(lbl, "rt_"))):
        return True
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_ffi_")):
        return None
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_fbip_ffi_")):
        return None
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_acr_")):
        return None
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_b_")):
        return al_bool((not al_truthy(xav_amir_effectful_builtin_suffix_p(al_sub(lbl, 5, al_len(lbl))))))
    else:
        return True

# Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized.
def xav_amir_clo_strict_unpriv_p(lbl) -> bool:
    if (not stringp(lbl)):
        return True
    elif al_truthy(xav_str_starts_with_p(lbl, "rt_acr_clo_")):
        return None
    elif (not al_truthy(xav_str_starts_with_p(lbl, "rt_clo_"))):
        return True
    else:
        return al_bool((not al_truthy(xav_amir_effectful_builtin_suffix_p(al_sub(lbl, 7, al_len(lbl))))))

# Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
def xav_amir_rt_variadic_p(lbl: str) -> bool:
    return xav_amir_str_in_p(
        lbl,
        [
            "rt_b_append",
            "rt_b_apply",
            "rt_b_add",
            "rt_b_error",
            "rt_b_funcall",
            "rt_b_fx_sub_v",
            "rt_b_list",
            "rt_b_mul",
            "rt_b_map_new",
            "rt_b_print",
            "rt_b_print_err",
            "rt_b_string_append",
            "rt_b_sub",
            "rt_b_vec",
            "rt_b_xa_jit_sandbox",
            "rt_b_xa_jit_sandbox_stats",
            "rt_b_xa_jit_sandbox_isolated"
        ]
    )

# Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
# unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
# MUST be a tracked frame pointer at an aligned offset inside the counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)`
# whose entire non-wrapping footprint `[off .. off + 8*N)` stays strictly below `-8`.
# local
def xav_amir_staged_window_err(st: list[Any], cnt_reg: int, base_reg: int, tgt: str, fn_name: str, idx: int) -> str:
    fpm = nth(10, st)
    flags = nth(2, st)
    framed = xav_flag_p(flags, 1)
    has_pushi = xav_flag_p(flags, 2)
    nslots = nth(1, st)
    be = al_map_get_or(fpm, base_reg, None)
    ck = al_wrap((40 + cnt_reg))
    if (not (ck in fpm)):
        return (fn_name + "@" + str(idx) + ": staged-array count in " + xav_reg_name(cnt_reg) + " has no proven upper bound for " + tgt)
    else:
        max_cnt = al_wrap((fpm.get(ck) - 1))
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
def xav_amir_check_arg_reg(r: int, st: list[Any], tgt, allow_frame_r: int, allow_elbl_r: int, allow_tc_r: int, fn_name: str, idx: int) -> str:
    fpm = nth(10, st)
    bit = xav_bit(r)
    tstr = ("<indirect>" if (tgt is None) else str(tgt))
    if ((not al_num_eq(r, allow_tc_r)) and (al_wrap((r + 16)) in fpm)):
        return (fn_name + "@" + str(idx) + ": thread-context pointer passed in " + xav_reg_name(r) + " to " + tstr)
    elif (not al_num_eq((al_map_get_or(fpm, 36, 0) & bit), 0)):
        return (fn_name + "@" + str(idx) + ": local code label passed in " + xav_reg_name(r) + " to " + tstr)
    elif ((not al_num_eq(r, allow_elbl_r)) and (not al_num_eq((al_map_get_or(fpm, 37, 0) & bit), 0))):
        return (fn_name + "@" + str(idx) + ": rip-relative label address passed in " + xav_reg_name(r) + " to " + tstr)
    elif ((not al_num_eq(r, allow_frame_r)) and (r in fpm)):
        return (fn_name + "@" + str(idx) + ": frame pointer passed in " + xav_reg_name(r) + " to " + tstr)
    else:
        return ""

# Check a list of argument registers for provenance leaks at a call/jmp site.
# local
def xav_amir_check_arg_regs(regs: XaiIntList, st: list[Any], tgt, allow_frame_r: int, allow_elbl_r: int, allow_tc_r: int, fn_name: str, idx: int) -> str:
    if (regs is None):
        return ""
    else:
        e = xav_amir_check_arg_reg(head(regs), st, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
        if (not al_equal(e, "")):
            return e
        else:
            return xav_amir_check_arg_regs(tail(regs), st, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)

# Map fixed arity `n` (0..6) to the x86-64 System V GPR argument registers read by the callee.
# local
def xav_amir_arity_regs(n: int) -> XaiIntList:
    __xar_case_k = n
    if al_equal(__xar_case_k, 0):
        return None
    elif al_equal(__xar_case_k, 1):
        return [7]
    elif al_equal(__xar_case_k, 2):
        return [7, 6]
    elif al_equal(__xar_case_k, 3):
        return [7, 6, 2]
    elif al_equal(__xar_case_k, 4):
        return [7, 6, 2, 1]
    elif al_equal(__xar_case_k, 5):
        return [7, 6, 2, 1, 8]
    else:
        return [7, 6, 2, 1, 8, 9]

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

# Return the SysV argument registers read by an `rt_*` target (using exact arity tables to avoid
# false positives on dead scratch registers left by `h.catch.enter` or prior operations).
# local
def xav_amir_rt_check_regs(tgt) -> XaiIntList:
    if (not stringp(tgt)):
        return [7, 6, 2, 1, 8, 9]
    elif al_truthy(xav_trap_label_p(tgt)):
        return None
    elif al_equal(tgt, "rt_tail_guard"):
        return [7, 6, 2, 1, 8, 9, 10, 0, 11]
    elif (al_equal(tgt, "rt_call_clo") or al_equal(tgt, "rt_call_clo_vec")):
        return [7, 6, 2, 10]
    elif al_truthy(xav_amir_rt_variadic_p(tgt)):
        return [7, 6]
    elif al_equal(tgt, "rt_arena_unwind_to"):
        return [7, 6]
    elif al_equal(tgt, "rt_alloc_clo"):
        return [7, 6, 2, 1]
    elif ((al_len(tgt) >= 6) and al_truthy(xav_str_starts_with_p(tgt, "rt_b_"))):
        c5 = al_at(tgt, 5)
        ar = (xav_amir_rt_arity_b_lo(tgt, c5) if (c5 < 108) else xav_amir_rt_arity_b_hi(tgt, c5))
        if (ar >= 0):
            return xav_amir_arity_regs(ar)
        else:
            return [7, 6, 2, 1, 8, 9]
    elif (al_equal(tgt, "rt_arena_enter") or
        al_equal(tgt, "rt_arena_exit_mv") or
        al_equal(tgt, "rt_sandbox_tick") or
        al_equal(tgt, "rt_acr_poll") or
        al_equal(tgt, "rt_acr_self") or
        al_equal(tgt, "rt_freeze_const_globals") or
        al_equal(tgt, "rt_gc_entry")):
        return None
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
        return [7]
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
        return [7, 6]
    elif (al_equal(tgt, "rt_fbip_map_put") or
        al_equal(tgt, "rt_fbip_vec_set") or
        al_equal(tgt, "rt_slice_chk") or
        al_equal(tgt, "rt_str_range_to_str") or
        al_equal(tgt, "rt_str_range_to_sym") or
        al_equal(tgt, "rt_sha256_blocks_shani") or
        al_equal(tgt, "rt_crc32c_hw")):
        return [7, 6, 2]
    elif (al_equal(tgt, "rt_map_get_str_range") or al_equal(tgt, "rt_str_range_eq")):
        return [7, 6, 2, 1]
    else:
        return [7, 6, 2, 1, 8, 9]

# Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer or TC-pointer targets
# (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
# local
def xav_amir_check_ind_tgt(treg: int, st: list[Any], fn_name: str, idx: int) -> str:
    fpm = nth(10, st)
    if (al_wrap((treg + 16)) in fpm):
        return (fn_name + "@" + str(idx) + ": forbidden indirect transfer to thread-context pointer in " + xav_reg_name(treg))
    elif (treg in fpm):
        return (fn_name + "@" + str(idx) + ": forbidden indirect transfer to frame pointer in " + xav_reg_name(treg))
    else:
        return ""

# Intra-procedural argument provenance check for direct `rt_*` calls/jumps and indirect `call-r`/`jmp-r`.
# Enforces TC, local-code-label, exact-label, and frame-pointer rules (with audited exceptions for
# `rt_arena_unwind_to`, `rt_alloc_clo`, `rt_tail_guard`, `rt_call_clo`, and variadic staged arrays).
def xav_amir_call_prov_err(op: int, tgt, st: list[Any], fn_name: str, idx: int) -> str:
    if (al_num_eq(op, 59) or al_num_eq(op, 60)):
        if numberp(tgt):
            return xav_amir_check_ind_tgt(tgt, st, fn_name, idx)
        else:
            return ""
    elif ((not stringp(tgt)) or (not al_truthy(xav_str_starts_with_p(tgt, "rt_")))):
        return ""
    elif al_truthy(xav_trap_label_p(tgt)):
        return ""
    elif al_equal(tgt, "rt_arena_unwind_to"):
        return (fn_name + "@" + str(idx) + ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block")
    elif al_equal(tgt, "rt_alloc_clo"):
        return xav_amir_check_arg_regs([7, 6, 2, 1], st, tgt, -1, 7, -1, fn_name, idx)
    elif al_equal(tgt, "rt_tail_guard"):
        return xav_amir_check_arg_regs([7, 6, 2, 1, 8, 9, 10, 0, 11], st, tgt, -1, 11, -1, fn_name, idx)
    elif al_equal(tgt, "rt_call_clo"):
        we = xav_amir_staged_window_err(st, 6, 2, tgt, fn_name, idx)
        if (not al_equal(we, "")):
            return we
        else:
            return xav_amir_check_arg_regs([7, 6, 2, 10], st, tgt, 2, -1, -1, fn_name, idx)
    elif al_truthy(xav_amir_rt_variadic_p(tgt)):
        we = xav_amir_staged_window_err(st, 7, 6, tgt, fn_name, idx)
        if (not al_equal(we, "")):
            return we
        else:
            return xav_amir_check_arg_regs([7, 6], st, tgt, 6, -1, -1, fn_name, idx)
    else:
        return xav_amir_check_arg_regs(xav_amir_rt_check_regs(tgt), st, tgt, -1, -1, -1, fn_name, idx)

