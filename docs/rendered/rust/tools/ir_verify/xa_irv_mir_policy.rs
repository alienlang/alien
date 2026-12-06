// [Alien pure view (rust) | 28 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Return true when `rt-tbls` carries the 7th-element `--strict-unpriv` policy flag (slot 5 is Wave-10 `mir-nhr`).
pub fn xav_rt_strict_unpriv_p(rt_tbls: Vec<Val>) -> bool {
    ((xav_list_len(rt_tbls) >= 7) && (!(nth(6, rt_tbls)).is_none()))
}

/// Construct `rt-tbls` with optional Tier B `--strict-unpriv` capability-free policy enabled (slot 5 = placeholder mir-nhr).
pub fn xav_make_rt_tables_opts(strict_unpriv: bool) -> Vec<Val> {
    append(xav_make_rt_tables(), vec![HashMap::new(), strict_unpriv])
}

/// Build the `xjtbl_* -> exact .data slot span` map from a function's 6th-element jump-table slot manifests.
pub fn xav_amir_build_jspan_map(jtbls: Val, acc: XaiStrIntMap) -> XaiStrIntMap {
    if (!pairp(jtbls)) {
        acc
    } else {
        let jt = head(jtbls);
        if (pairp(jt) && stringp(head(jt))) {
            xav_amir_build_jspan_map(tail(jtbls), map_put(acc, head(jt), xav_list_len(tail(jt))))
        } else {
            xav_amir_build_jspan_map(tail(jtbls), acc)
        }
    }
}

/// Delete every unsigned upper bound key (40 + r) whose register bit is set in `mask`.
pub fn xav_ubnd_del_mask_loop(fpm: XaiFpMap, mask: i64, r: i64) -> XaiFpMap {
    if ((r >= 16) || (mask == 0)) {
        fpm
    } else if ((!((mask & xav_bit(r)) == 0)) && fpm.contains_key(al_wrap((40 + r)))) {
        xav_ubnd_del_mask_loop(map_del(fpm, al_wrap((40 + r))), mask, al_wrap((r + 1)))
    } else {
        xav_ubnd_del_mask_loop(fpm, mask, al_wrap((r + 1)))
    }
}

/// Clear all unsigned upper bounds (fpm keys 40..55), used on catch-handler entry edges.
pub fn xav_ubnd_clear_all(fpm: XaiFpMap) -> XaiFpMap {
    xav_ubnd_del_mask_loop(fpm, 65535, 0)
}

/// Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`.
pub fn xav_ubnd_tighten(fpm: XaiFpMap, r: i64, u: i64) -> XaiFpMap {
    if ((r < 0) || (r >= 16) || (u <= 0)) {
        fpm
    } else {
        let k = al_wrap((40 + r));
        if fpm.contains_key(k) {
            let old = fpm.get(k);
            if (u < old) {
                map_put(fpm, k, u)
            } else {
                fpm
            }
        } else {
            map_put(fpm, k, u)
        }
    }
}

/// Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`).
// local
fn xav_ubnd_pow2(sh: i64) -> i64 {
    al_wrap((1 << (sh & 63)))
}

/// Advance per-GPR exclusive unsigned upper bounds (`fpm` keys `40..55`) across one MIR instruction.
/// Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
/// 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
/// 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
pub fn xav_ubnd_step_inst(ins: Vec<Val>, fpm: XaiFpMap) -> XaiFpMap {
    let op = head(ins);
    if ((op == 0) ||
        (op == 5) ||
        (op == 6) ||
        (op == 7) ||
        (op == 8) ||
        (op == 10) ||
        (op == 13) ||
        (op == 22) ||
        (op == 28) ||
        (op == 21) ||
        (op == 60)) {
        fpm
    } else if (op == 4) {
        let d = nth(1, ins);
        let imm = nth(2, ins);
        if (numberp(imm) && (imm >= 0) && (imm <= 2147483646)) {
            map_put(fpm, al_wrap((40 + d)), al_wrap((imm + 1)))
        } else {
            xav_ubnd_del_mask_loop(fpm, xav_bit(d), 0)
        }
    } else if (((op == 24) || ((op == 27) || (op == 163))) && (nth(1, ins) == nth(2, ins))) {
        map_put(fpm, al_wrap((40 + nth(1, ins))), 1)
    } else if (op == 1) {
        let d = nth(1, ins);
        let s = nth(2, ins);
        if fpm.contains_key(al_wrap((40 + s))) {
            map_put(fpm, al_wrap((40 + d)), fpm.get(al_wrap((40 + s))))
        } else {
            xav_ubnd_del_mask_loop(fpm, xav_bit(d), 0)
        }
    } else if (op == 31) {
        let d = nth(1, ins);
        let m = nth(2, ins);
        if (numberp(m) && (m >= 0) && (m <= 2147483646)) {
            map_put(fpm, al_wrap((40 + d)), al_wrap((m + 1)))
        } else {
            xav_ubnd_del_mask_loop(fpm, xav_bit(d), 0)
        }
    } else if (op == 35) {
        let d = nth(1, ins);
        let k = (if numberp(nth(2, ins)) { (nth(2, ins) & 63) } else { 0 });
        if ((k >= 33) && (k <= 63)) {
            map_put(fpm, al_wrap((40 + d)), xav_ubnd_pow2(al_wrap((64 - k))))
        } else {
            xav_ubnd_del_mask_loop(fpm, xav_bit(d), 0)
        }
    } else if (op == 141) {
        map_put(fpm, al_wrap((40 + nth(1, ins))), 256)
    } else if ((op == 9) || (op == 59)) {
        xav_ubnd_del_mask_loop(fpm, 4039, 0)
    } else if (op == 53) {
        xav_ubnd_del_mask_loop(fpm, 4039, 0)
    } else {
        xav_ubnd_del_mask_loop(fpm, xav_gpr_write_superset(ins), 0)
    }
}

/// Detect an adjacent `cmp-ri r, K` (`op 10`, `0 <= K < 2^31`) immediately followed by an unsigned conditional
/// jump (`op 5|6`, cc in ae/a/b/be/e) ending block `[s, e)` with distinct taken and fallthrough blocks.
/// Returns `(values target-blk reg exclusive-ubnd)`, or `(values -1 -1 0)` when no unsigned bound is proved.
pub fn xav_ubnd_branch_edge(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64) -> Val {
    let i0 = al_wrap((e - 1));
    if (i0 < al_wrap((s + 1))) {
        (-1, -1, 0)
    } else {
        let ins0 = al_at(imap, i0);
        let ins1 = al_at(imap, al_wrap((i0 - 1)));
        let op0 = head(ins0);
        let op1 = head(ins1);
        if (!((op1 == 10) &&
            ((op0 == 5) || (op0 == 6)) &&
            numberp(nth(1, ins1)) &&
            (nth(1, ins1) >= 0) &&
            (nth(1, ins1) < 16) &&
            numberp(nth(2, ins1)) &&
            (nth(2, ins1) >= 0) &&
            (nth(2, ins1) <= 2147483646))) {
            (-1, -1, 0)
        } else {
            let r = nth(1, ins1);
            let k = nth(2, ins1);
            let cc = nth(1, ins0);
            let tk = xav_lbl_key(nth(2, ins0));
            let tblk = (if l2b.contains_key(tk) { l2b.get(tk) } else { -1 });
            if ((tblk < 0) || (tblk == fall_blk)) {
                (-1, -1, 0)
            } else if ((cc == "ae") && (k >= 1)) {
                (fall_blk, r, k)
            } else if (cc == "a") {
                (fall_blk, r, al_wrap((k + 1)))
            } else if ((cc == "b") && (k >= 1)) {
                (tblk, r, k)
            } else if (cc == "be") {
                (tblk, r, al_wrap((k + 1)))
            } else if (cc == "e") {
                (tblk, r, al_wrap((k + 1)))
            } else {
                (-1, -1, 0)
            }
        }
    }
}

/// Apply an unsigned upper-bound refinement `(r < u)` to outgoing edges targeting `tgt-blk`.
pub fn xav_ubnd_mark_edges(edges: XaiEdgeList, tgt_blk: i64, r: i64, u: i64, acc: XaiEdgeList) -> XaiEdgeList {
    if edges.is_none() {
        reverse(acc)
    } else {
        let ed = head(edges);
        let b = head(ed);
        let st = tail(ed);
        if (b == tgt_blk) {
            let nfpm = xav_ubnd_tighten(nth(10, st), r, u);
            xav_ubnd_mark_edges(tail(edges), tgt_blk, r, u, cons(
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
        } else {
            xav_ubnd_mark_edges(tail(edges), tgt_blk, r, u, cons(ed, acc))
        }
    }
}

/// Locate the index of the `(44 dst base idx)` table-load instruction for a jump-table block ending at `e - 1`,
/// returning `(values load-idx tlbl)` or `(values -1 nil)`.
pub fn xav_amir_jtbl_load_site(imap: XaiInstVec, s: i64, cur: i64, dst_reg: i64, rem: i64) -> Val {
    if ((cur < s) || (rem < 0)) {
        (-1, None)
    } else {
        let ins = al_at(imap, cur);
        let op = head(ins);
        if ((op == 44) && (nth(1, ins) == dst_reg)) {
            if ((cur > s) && (xav_list_len(ins) == 4)) {
                let i2 = al_at(imap, al_wrap((cur - 1)));
                if ((head(i2) == 15) &&
                    (nth(1, i2) == nth(2, ins)) &&
                    stringp(nth(2, i2)) &&
                    al_truthy(&(xav_amir_user_ns_p(nth(2, i2), "xjtbl_")))) {
                    (cur, nth(2, i2))
                } else {
                    (-1, None)
                }
            } else {
                (-1, None)
            }
        } else if ((op == 9) || (op == 59) || (op == 53) || (op == 54) || (op == 55)) {
            (-1, None)
        } else if (!((xav_gpr_write_superset(ins) & xav_bit(dst_reg)) == 0)) {
            (-1, None)
        } else {
            xav_amir_jtbl_load_site(imap, s, al_wrap((cur - 1)), dst_reg, al_wrap((rem - 1)))
        }
    }
}

/// Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`.
pub fn xav_amir_jtbl_bounds_err(ins: Vec<Val>, st: Vec<Val>, tlbl: String, span: i64, fn_name: String, idx: i64) -> String {
    let ireg = nth(3, ins);
    let fpm = nth(10, st);
    let k = al_wrap((40 + ireg));
    if (span <= 0) {
        concat(fn_name, "@", idx.to_string(), ": jump-table dispatch ", tlbl, " has non-positive span")
    } else if (!fpm.contains_key(k)) {
        concat(fn_name, "@", idx.to_string(), ": jump-table dispatch ", tlbl, " index ", xav_reg_name(ireg), " not proven in [0, ", span.to_string(), ")")
    } else if (fpm.get(k) > span) {
        concat(fn_name, "@", idx.to_string(), ": jump-table dispatch ", tlbl, " index ", xav_reg_name(ireg), " bound ", fpm.get(k).to_string(), " exceeds table span ", span.to_string())
    } else {
        ""
    }
}

/// Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
// local
fn xav_amir_rt_core_allow_p(lbl: String) -> bool {
    xav_amir_str_in_p(
        lbl,
        vec![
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
}

/// Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR
/// (excludes scheduler/slab/uring/reactor/ctx/tc/desc internals).
// local
fn xav_amir_rt_acr_allow_p(lbl: String) -> bool {
    al_or(
        xav_str_starts_with_p(lbl, "rt_acr_io_"),
        || al_or(
            xav_str_starts_with_p(lbl, "rt_acr_tcp"),
            || al_or(
                xav_str_starts_with_p(lbl, "rt_acr_udp_"),
                || al_or(
                    xav_str_starts_with_p(lbl, "rt_acr_unix_"),
                    || al_or(
                        xav_str_starts_with_p(lbl, "rt_acr_node_"),
                        || al_or(
                            xav_str_starts_with_p(lbl, "rt_acr_recv"),
                            || xav_amir_str_in_p(
                                lbl,
                                vec![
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
}

/// Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
/// Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
/// `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
/// `rt_clone_thread`, `rt_jit_invoke_tramp`, and any uncatalogued runtime symbol.
pub fn xav_amir_rt_callable_p(lbl: Val) -> bool {
    if (!stringp(lbl)) {
        None
    } else if (!(al_truthy(&(xav_str_starts_with_p(lbl, "rt_"))))) {
        true
    } else if al_truthy(&(xav_amir_internal_unwind_p(lbl))) {
        None
    } else if al_truthy(&(xav_amir_rt_data_lbl_p(lbl))) {
        None
    } else if al_truthy(&(xav_trap_label_p(lbl))) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_b_"))) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_err_"))) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_prim_"))) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_fbip_"))) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_ffi_"))) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_acr_"))) {
        xav_amir_rt_acr_allow_p(lbl)
    } else {
        xav_amir_rt_core_allow_p(lbl)
    }
}

/// True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
// local
fn xav_amir_effectful_builtin_suffix_p(suf: String) -> bool {
    al_or(
        xav_str_starts_with_p(suf, "sys_"),
        || al_or(
            xav_str_starts_with_p(suf, "tcp_"),
            || al_or(
                xav_str_starts_with_p(suf, "tcp6_"),
                || al_or(
                    xav_str_starts_with_p(suf, "udp_"),
                    || al_or(
                        xav_str_starts_with_p(suf, "unix_"),
                        || al_or(
                            xav_str_starts_with_p(suf, "node_"),
                            || al_or(
                                xav_str_starts_with_p(suf, "proc_"),
                                || al_or(
                                    xav_str_starts_with_p(suf, "fd_"),
                                    || al_or(
                                        xav_str_starts_with_p(suf, "shm_"),
                                        || al_or(
                                            xav_str_starts_with_p(suf, "uring_"),
                                            || al_or(
                                                xav_str_starts_with_p(suf, "ffi_"),
                                                || al_or(
                                                    xav_str_starts_with_p(suf, "xa_jit_"),
                                                    || al_or(
                                                        xav_str_starts_with_p(suf, "print"),
                                                        || al_or(
                                                            xav_str_starts_with_p(suf, "read_"),
                                                            || al_or(
                                                                xav_str_starts_with_p(suf, "write_"),
                                                                || al_or(
                                                                    xav_str_starts_with_p(suf, "append_file"),
                                                                    || al_or(
                                                                        xav_str_starts_with_p(suf, "bytes_write_file"),
                                                                        || al_or(
                                                                            xav_str_starts_with_p(suf, "mmap_"),
                                                                            || al_or(
                                                                                xav_str_starts_with_p(suf, "spawn"),
                                                                                || al_or(
                                                                                    xav_str_starts_with_p(suf, "send"),
                                                                                    || al_or(
                                                                                        xav_str_starts_with_p(suf, "recv"),
                                                                                        || al_or(
                                                                                            xav_str_starts_with_p(suf, "monitor"),
                                                                                            || al_or(
                                                                                                xav_str_starts_with_p(suf, "demonitor"),
                                                                                                || al_or(
                                                                                                    xav_str_starts_with_p(suf, "link"),
                                                                                                    || al_or(
                                                                                                        xav_str_starts_with_p(suf, "unlink"),
                                                                                                        || al_or(
                                                                                                            xav_str_starts_with_p(suf, "trap_exit"),
                                                                                                            || al_or(
                                                                                                                xav_str_starts_with_p(suf, "exit_signal"),
                                                                                                                || al_or(
                                                                                                                    xav_str_starts_with_p(suf, "pid_alive"),
                                                                                                                    || al_or(
                                                                                                                        xav_str_starts_with_p(suf, "self"),
                                                                                                                        || al_or(
                                                                                                                            xav_str_starts_with_p(suf, "sleep"),
                                                                                                                            || al_or(
                                                                                                                                xav_str_starts_with_p(suf, "monotonic_"),
                                                                                                                                || al_or(
                                                                                                                                    xav_str_starts_with_p(suf, "wall_"),
                                                                                                                                    || al_or(
                                                                                                                                        xav_str_starts_with_p(suf, "cli_args"),
                                                                                                                                        || al_or(
                                                                                                                                            xav_str_starts_with_p(suf, "getenv"),
                                                                                                                                            || al_or(
                                                                                                                                                xav_str_starts_with_p(suf, "future"),
                                                                                                                                                || al_or(
                                                                                                                                                    xav_str_starts_with_p(suf, "force"),
                                                                                                                                                    || al_or(
                                                                                                                                                        xav_str_starts_with_p(suf, "par_run"),
                                                                                                                                                        || al_or(
                                                                                                                                                            xav_str_starts_with_p(suf, "pmap"),
                                                                                                                                                            || al_or(
                                                                                                                                                                xav_str_starts_with_p(suf, "pfold"),
                                                                                                                                                                || al_or(
                                                                                                                                                                    xav_str_starts_with_p(suf, "xa_try"),
                                                                                                                                                                    || al_or(
                                                                                                                                                                        xav_str_starts_with_p(suf, "eval"),
                                                                                                                                                                        || al_or(xav_str_starts_with_p(suf, "load"), || xav_str_starts_with_p(suf, "exit"))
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
}

/// Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
/// Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
pub fn xav_amir_rt_strict_unpriv_p(lbl: Val) -> bool {
    if (!al_truthy(&(xav_amir_rt_callable_p(lbl)))) {
        None
    } else if (!stringp(lbl)) {
        None
    } else if (!(al_truthy(&(xav_str_starts_with_p(lbl, "rt_"))))) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_ffi_"))) {
        None
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_fbip_ffi_"))) {
        None
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_acr_"))) {
        None
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_b_"))) {
        (!(al_truthy(&(xav_amir_effectful_builtin_suffix_p((&lbl[5..lbl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))))
    } else {
        true
    }
}

/// Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized.
pub fn xav_amir_clo_strict_unpriv_p(lbl: Val) -> bool {
    if (!stringp(lbl)) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(lbl, "rt_acr_clo_"))) {
        None
    } else if (!(al_truthy(&(xav_str_starts_with_p(lbl, "rt_clo_"))))) {
        true
    } else {
        (!(al_truthy(&(xav_amir_effectful_builtin_suffix_p((&lbl[7..lbl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))))
    }
}

/// Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
pub fn xav_amir_rt_variadic_p(lbl: String) -> bool {
    xav_amir_str_in_p(
        lbl,
        vec![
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
}

/// Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
/// unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
/// MUST be a tracked frame pointer at an aligned offset inside the counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)`
/// whose entire non-wrapping footprint `[off .. off + 8*N)` stays strictly below `-8`.
// local
fn xav_amir_staged_window_err(st: Vec<Val>, cnt_reg: i64, base_reg: i64, tgt: String, fn_name: String, idx: i64) -> String {
    let fpm = nth(10, st);
    let flags = nth(2, st);
    let framed = xav_flag_p(flags, 1);
    let has_pushi = xav_flag_p(flags, 2);
    let nslots = nth(1, st);
    let be = al_map_get_or(fpm, base_reg, None);
    let ck = al_wrap((40 + cnt_reg));
    if (!fpm.contains_key(ck)) {
        concat(fn_name, "@", idx.to_string(), ": staged-array count in ", xav_reg_name(cnt_reg), " has no proven upper bound for ", tgt)
    } else {
        let max_cnt = al_wrap((fpm.get(ck) - 1));
        if (max_cnt <= 0) {
            ""
        } else if (be.is_none() || (!al_truthy(&(framed))) || (!al_truthy(&(has_pushi))) || (!numberp(be))) {
            concat(fn_name, "@", idx.to_string(), ": staged-array base in ", xav_reg_name(base_reg), " is not a counted frame pointer for ", tgt)
        } else {
            let rbp_off = al_wrap((be + 8));
            let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
            if ((rbp_off < gc_lo) || (rbp_off >= -8) || (!((rbp_off & 7) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": staged-array base [rbp", rbp_off.to_string(), "] outside counted GC window for ", tgt)
            } else if (al_wrap((rbp_off + al_wrap((8 * max_cnt)))) > -8) {
                concat(fn_name, "@", idx.to_string(), ": staged-array footprint [rbp", rbp_off.to_string(), " + ", (al_wrap((8 * max_cnt))).to_string(), ") overlaps protected frame header for ", tgt)
            } else {
                ""
            }
        }
    }
}

/// Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil).
// local
fn xav_amir_check_arg_reg(r: i64, st: Vec<Val>, tgt: Val, allow_frame_r: i64, allow_elbl_r: i64, allow_tc_r: i64, fn_name: String, idx: i64) -> String {
    let fpm = nth(10, st);
    let bit = xav_bit(r);
    let tstr = (if tgt.is_none() { "<indirect>" } else { tgt.to_string() });
    if ((!(r == allow_tc_r)) && fpm.contains_key(al_wrap((r + 16)))) {
        concat(fn_name, "@", idx.to_string(), ": thread-context pointer passed in ", xav_reg_name(r), " to ", tstr)
    } else if (!((al_map_get_or(fpm, 36, 0) & bit) == 0)) {
        concat(fn_name, "@", idx.to_string(), ": local code label passed in ", xav_reg_name(r), " to ", tstr)
    } else if ((!(r == allow_elbl_r)) && (!((al_map_get_or(fpm, 37, 0) & bit) == 0))) {
        concat(fn_name, "@", idx.to_string(), ": rip-relative label address passed in ", xav_reg_name(r), " to ", tstr)
    } else if ((!(r == allow_frame_r)) && fpm.contains_key(r)) {
        concat(fn_name, "@", idx.to_string(), ": frame pointer passed in ", xav_reg_name(r), " to ", tstr)
    } else {
        ""
    }
}

/// Check a list of argument registers for provenance leaks at a call/jmp site.
// local
fn xav_amir_check_arg_regs(regs: XaiIntList, st: Vec<Val>, tgt: Val, allow_frame_r: i64, allow_elbl_r: i64, allow_tc_r: i64, fn_name: String, idx: i64) -> String {
    if regs.is_none() {
        ""
    } else {
        let e = xav_amir_check_arg_reg(head(regs), st, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
        if (!(e == "")) {
            e
        } else {
            xav_amir_check_arg_regs(tail(regs), st, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
        }
    }
}

/// Map fixed arity `n` (0..6) to the x86-64 System V GPR argument registers read by the callee.
// local
fn xav_amir_arity_regs(n: i64) -> XaiIntList {
    match n {
        0 => {
            None
        }
        1 => {
            vec![7]
        }
        2 => {
            vec![7, 6]
        }
        3 => {
            vec![7, 6, 2]
        }
        4 => {
            vec![7, 6, 2, 1]
        }
        5 => {
            vec![7, 6, 2, 1, 8]
        }
        _ => {
            vec![7, 6, 2, 1, 8, 9]
        }
    }
}

/// Exact fixed arity for `rt_b_*` helpers (low char buckets 'a'..'i', mirroring `xa-be-x64-rt-fixed-arity-b-lo`).
// local
fn xav_amir_rt_arity_b_lo(nm: String, c5: i64) -> i64 {
    match c5 {
        97 => {
            if (nm == "rt_b_assoc") {
                2
            } else if (nm == "rt_b_append_file") {
                2
            } else if (nm == "rt_b_at") {
                2
            } else {
                -1
            }
        }
        98 => {
            if ((nm == "rt_b_bytes_byte") ||
                (nm == "rt_b_bytes_u32") ||
                (nm == "rt_b_bytes_u64") ||
                (nm == "rt_b_bytes_concat") ||
                (nm == "rt_b_bytes_crc32c")) {
                1
            } else if ((nm == "rt_b_bytes_u32_at") ||
                (nm == "rt_b_bytes_u64_at") ||
                (nm == "rt_b_bytes_i64_at") ||
                (nm == "rt_b_bytes_u16_at") ||
                (nm == "rt_b_bytes_u56_at") ||
                (nm == "rt_b_bytes_u16be_at") ||
                (nm == "rt_b_bytes_u32be_at") ||
                (nm == "rt_b_bytes_f64_at") ||
                (nm == "rt_b_bytes_f32_at") ||
                (nm == "rt_b_bytes_f64be_at") ||
                (nm == "rt_b_bytes_skip_ws") ||
                (nm == "rt_b_bytes_find_non_ascii") ||
                (nm == "rt_b_bytes_scan_atom")) {
                2
            } else if ((nm == "rt_b_bytes_patch_u32") ||
                (nm == "rt_b_bytes_write_file") ||
                (nm == "rt_b_bytes_find_byte")) {
                3
            } else {
                -1
            }
        }
        99 => {
            if (nm == "rt_b_cons") {
                2
            } else if (nm == "rt_b_char_code_at") {
                2
            } else if (nm == "rt_b_cli_args") {
                0
            } else if ((nm == "rt_b_car") ||
                (nm == "rt_b_cdr") ||
                (nm == "rt_b_cadr") ||
                (nm == "rt_b_cddr") ||
                (nm == "rt_b_caar") ||
                (nm == "rt_b_cdar") ||
                (nm == "rt_b_char_code")) {
                1
            } else {
                -1
            }
        }
        101 => {
            if ((nm == "rt_b_eq") || (nm == "rt_b_equal") || (nm == "rt_b_elt")) {
                2
            } else {
                -1
            }
        }
        102 => {
            if ((nm == "rt_b_functionp") ||
                (nm == "rt_b_futurep") ||
                (nm == "rt_b_f64p") ||
                (nm == "rt_b_f64_vecp") ||
                (nm == "rt_b_f32_vecp") ||
                (nm == "rt_b_f64") ||
                (nm == "rt_b_f64_to_int") ||
                (nm == "rt_b_f64_to_str") ||
                (nm == "rt_b_f64_sqrt") ||
                (nm == "rt_b_format_sexp") ||
                (nm == "rt_b_format_program") ||
                (nm == "rt_b_force") ||
                (nm == "rt_b_future") ||
                (nm == "rt_b_f64_vec_from_list") ||
                (nm == "rt_b_f64_vec_len") ||
                (nm == "rt_b_f64_vec_sum") ||
                (nm == "rt_b_f32_vec_from_list") ||
                (nm == "rt_b_f32_vec_len") ||
                (nm == "rt_b_f32_vec_sum")) {
                1
            } else if ((nm == "rt_b_f64_vec_axpy") || (nm == "rt_b_f64_vec_set") || (nm == "rt_b_f32_vec_set")) {
                3
            } else if (al_truthy(&(xav_str_starts_with_p(nm, "rt_b_fx"))) ||
                al_truthy(&(xav_str_starts_with_p(nm, "rt_b_f64_"))) ||
                al_truthy(&(xav_str_starts_with_p(nm, "rt_b_f32_")))) {
                2
            } else {
                -1
            }
        }
        103 => {
            if ((nm == "rt_b_gt") || (nm == "rt_b_ge") || (nm == "rt_b_get")) {
                2
            } else {
                -1
            }
        }
        104 => {
            if ((nm == "rt_b_hmac_sha256") || (nm == "rt_b_has")) {
                2
            } else {
                -1
            }
        }
        105 => {
            if ((nm == "rt_b_int") ||
                (nm == "rt_b_i64_vecp") ||
                (nm == "rt_b_i32_vecp") ||
                (nm == "rt_b_i64_vec_from_list") ||
                (nm == "rt_b_i64_vec_len") ||
                (nm == "rt_b_i64_vec_sum") ||
                (nm == "rt_b_i32_vec_from_list") ||
                (nm == "rt_b_i32_vec_len") ||
                (nm == "rt_b_i32_vec_sum")) {
                1
            } else if ((nm == "rt_b_i64_vec_set") || (nm == "rt_b_i32_vec_set")) {
                3
            } else if (al_truthy(&(xav_str_starts_with_p(nm, "rt_b_i64_vec_"))) ||
                al_truthy(&(xav_str_starts_with_p(nm, "rt_b_i32_vec_")))) {
                2
            } else {
                -1
            }
        }
        _ => {
            -1
        }
    }
}

/// Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`).
// local
fn xav_amir_rt_arity_b_hi(nm: String, c5: i64) -> i64 {
    match c5 {
        108 => {
            if ((nm == "rt_b_len") || (nm == "rt_b_length")) {
                1
            } else if ((nm == "rt_b_lt") || (nm == "rt_b_le")) {
                2
            } else {
                -1
            }
        }
        109 => {
            if (nm == "rt_b_make_map") {
                0
            } else if (nm == "rt_b_monotonic_ns") {
                0
            } else if (nm == "rt_b_map_put") {
                3
            } else if ((nm == "rt_b_mapp") ||
                (nm == "rt_b_map_len") ||
                (nm == "rt_b_map_keys") ||
                (nm == "rt_b_map_from_pairs") ||
                (nm == "rt_b_mmap_file") ||
                (nm == "rt_b_monitor")) {
                1
            } else if ((nm == "rt_b_map_get") ||
                (nm == "rt_b_map_has") ||
                (nm == "rt_b_map_del") ||
                (nm == "rt_b_map_get_raw") ||
                (nm == "rt_b_map_has_raw") ||
                (nm == "rt_b_map_get_sym_raw") ||
                (nm == "rt_b_map_has_sym_raw") ||
                (nm == "rt_b_map_merge") ||
                (nm == "rt_b_member") ||
                (nm == "rt_b_make_pid")) {
                2
            } else {
                -1
            }
        }
        110 => {
            if (nm == "rt_b_nth") {
                2
            } else if ((nm == "rt_b_null") ||
                (nm == "rt_b_not") ||
                (nm == "rt_b_numberp") ||
                (nm == "rt_b_number_to_string")) {
                1
            } else if ((nm == "rt_b_num_eq") || (nm == "rt_b_node_listen")) {
                2
            } else if (nm == "rt_b_node_connect") {
                3
            } else {
                -1
            }
        }
        112 => {
            if (nm == "rt_b_pvec_new") {
                0
            } else if (nm == "rt_b_put") {
                3
            } else if (nm == "rt_b_pfold") {
                4
            } else if ((nm == "rt_b_pairp") ||
                (nm == "rt_b_pidp") ||
                (nm == "rt_b_parse_lisp") ||
                (nm == "rt_b_par_run") ||
                (nm == "rt_b_proc_spawn") ||
                (nm == "rt_b_proc_read_line") ||
                (nm == "rt_b_proc_wait") ||
                (nm == "rt_b_pvecp") ||
                (nm == "rt_b_pvec_len")) {
                1
            } else if ((nm == "rt_b_pmap") ||
                (nm == "rt_b_pmap_vec") ||
                (nm == "rt_b_proc_write") ||
                (nm == "rt_b_pvec_ref") ||
                (nm == "rt_b_pvec_push")) {
                2
            } else {
                -1
            }
        }
        114 => {
            if ((nm == "rt_b_read_line") || (nm == "rt_b_recv") || (nm == "rt_b_recv_stash_take")) {
                0
            } else if ((nm == "rt_b_reverse") ||
                (nm == "rt_b_read_file") ||
                (nm == "rt_b_sys_random_bytes") ||
                (nm == "rt_b_recv_timeout") ||
                (nm == "rt_b_recv_deadline") ||
                (nm == "rt_b_recv_mbox_raw") ||
                (nm == "rt_b_recv_stash_put")) {
                1
            } else {
                -1
            }
        }
        115 => {
            if ((nm == "rt_b_sys_argv") ||
                (nm == "rt_b_sys_time_ns") ||
                (nm == "rt_b_sys_getcwd") ||
                (nm == "rt_b_self") ||
                (nm == "rt_b_strbuf_new")) {
                0
            } else if (nm == "rt_b_sys_fd_write_bytes") {
                4
            } else if ((nm == "rt_b_substring") ||
                (nm == "rt_b_string_eq_at") ||
                (nm == "rt_b_string_find") ||
                (nm == "rt_b_slice") ||
                (nm == "rt_b_shm_ring_call") ||
                (nm == "rt_b_sys_fd_read_ptr") ||
                (nm == "rt_b_sys_fd_read_exact_ptr") ||
                (nm == "rt_b_sys_fd_write_ptr")) {
                3
            } else if ((nm == "rt_b_string_ref") ||
                (nm == "rt_b_string_join") ||
                (nm == "rt_b_spawn") ||
                (nm == "rt_b_send") ||
                (nm == "rt_b_sys_rename") ||
                (nm == "rt_b_sys_exec") ||
                (nm == "rt_b_sys_fd_read_bytes") ||
                (nm == "rt_b_slice_ref") ||
                (nm == "rt_b_slice_eq") ||
                al_truthy(&(xav_str_starts_with_p(nm, "rt_b_strbuf_push_")))) {
                2
            } else if ((nm == "rt_b_symbolp") ||
                (nm == "rt_b_stringp") ||
                (nm == "rt_b_slicep") ||
                (nm == "rt_b_string_length") ||
                (nm == "rt_b_slice_len") ||
                (nm == "rt_b_str") ||
                (nm == "rt_b_sym") ||
                (nm == "rt_b_string_downcase") ||
                (nm == "rt_b_string_to_symbol") ||
                (nm == "rt_b_symbol_to_string") ||
                (nm == "rt_b_string_to_number") ||
                (nm == "rt_b_sha256") ||
                (nm == "rt_b_sys_stat") ||
                (nm == "rt_b_sys_lstat") ||
                (nm == "rt_b_sys_readlink") ||
                (nm == "rt_b_sys_mkdir") ||
                (nm == "rt_b_sys_unlink") ||
                (nm == "rt_b_sys_readdir") ||
                (nm == "rt_b_slice_to_string") ||
                (nm == "rt_b_slice_to_symbol") ||
                (nm == "rt_b_shm_ring_attach") ||
                (nm == "rt_b_shm_ring_close") ||
                (nm == "rt_b_strbuf_len") ||
                (nm == "rt_b_strbuf_to_str")) {
                1
            } else {
                -1
            }
        }
        117 => {
            if ((nm == "rt_b_unix_read_line_bounded") ||
                (nm == "rt_b_unix_write_bounded") ||
                (nm == "rt_b_u8_vec_set") ||
                (nm == "rt_b_u8_vec_find")) {
                3
            } else if ((nm == "rt_b_unix_write") || (nm == "rt_b_u8_vec_make") || (nm == "rt_b_u8_vec_ref")) {
                2
            } else if ((nm == "rt_b_unix_listen") ||
                (nm == "rt_b_unix_accept") ||
                (nm == "rt_b_unix_connect") ||
                (nm == "rt_b_unix_read_line") ||
                (nm == "rt_b_unix_close") ||
                (nm == "rt_b_u8_vecp") ||
                (nm == "rt_b_u8_vec_from_list") ||
                (nm == "rt_b_u8_vec_len") ||
                (nm == "rt_b_u8_vec_sum")) {
                1
            } else {
                -1
            }
        }
        118 => {
            if (nm == "rt_b_vec_ref") {
                2
            } else if (nm == "rt_b_vec_set") {
                3
            } else if ((nm == "rt_b_vecp") || (nm == "rt_b_vec_len")) {
                1
            } else {
                -1
            }
        }
        119 => {
            if (nm == "rt_b_write_stdout") {
                1
            } else if ((nm == "rt_b_write_file") || (nm == "rt_b_write_elf_raw")) {
                2
            } else {
                -1
            }
        }
        120 => {
            if (nm == "rt_b_xa_try") {
                1
            } else if (nm == "rt_b_xa_jit_call") {
                3
            } else {
                -1
            }
        }
        _ => {
            -1
        }
    }
}

/// Return the SysV argument registers read by an `rt_*` target (using exact arity tables to avoid
/// false positives on dead scratch registers left by `h.catch.enter` or prior operations).
// local
fn xav_amir_rt_check_regs(tgt: Val) -> XaiIntList {
    if (!stringp(tgt)) {
        vec![7, 6, 2, 1, 8, 9]
    } else if al_truthy(&(xav_trap_label_p(tgt))) {
        None
    } else if (tgt == "rt_tail_guard") {
        vec![7, 6, 2, 1, 8, 9, 10, 0, 11]
    } else if ((tgt == "rt_call_clo") || (tgt == "rt_call_clo_vec")) {
        vec![7, 6, 2, 10]
    } else if al_truthy(&(xav_amir_rt_variadic_p(tgt))) {
        vec![7, 6]
    } else if (tgt == "rt_arena_unwind_to") {
        vec![7, 6]
    } else if (tgt == "rt_alloc_clo") {
        vec![7, 6, 2, 1]
    } else if ((tgt.len() >= 6) && al_truthy(&(xav_str_starts_with_p(tgt, "rt_b_")))) {
        let c5 = al_at(tgt, 5);
        let ar = (if (c5 < 108) { xav_amir_rt_arity_b_lo(tgt, c5) } else { xav_amir_rt_arity_b_hi(tgt, c5) });
        if (ar >= 0) {
            xav_amir_arity_regs(ar)
        } else {
            vec![7, 6, 2, 1, 8, 9]
        }
    } else if ((tgt == "rt_arena_enter") ||
        (tgt == "rt_arena_exit_mv") ||
        (tgt == "rt_sandbox_tick") ||
        (tgt == "rt_acr_poll") ||
        (tgt == "rt_acr_self") ||
        (tgt == "rt_freeze_const_globals") ||
        (tgt == "rt_gc_entry")) {
        None
    } else if ((tgt == "rt_alloc") ||
        (tgt == "rt_alloc_slow") ||
        (tgt == "rt_arena_exit") ||
        (tgt == "rt_tail_guard_chk") ||
        (tgt == "rt_unwind_return") ||
        (tgt == "rt_bad_ret") ||
        (tgt == "rt_w1d_in_nursery") ||
        (tgt == "rt_w1d_vec_writable") ||
        (tgt == "rt_w1d_strbuf_writable") ||
        (tgt == "rt_f64_box") ||
        (tgt == "rt_f64_box_slow") ||
        (tgt == "rt_f64_unbox") ||
        (tgt == "rt_f64_to_str_raw") ||
        (tgt == "rt_i64_to_val") ||
        (tgt == "rt_u64_to_val") ||
        (tgt == "rt_val_to_i64") ||
        (tgt == "rt_val_to_raw_i64") ||
        (tgt == "rt_neg") ||
        (tgt == "rt_fbip_reverse") ||
        (tgt == "rt_ffi_alloc_buf")) {
        vec![7]
    } else if ((tgt == "rt_add2") ||
        (tgt == "rt_add2_fold") ||
        (tgt == "rt_sub2") ||
        (tgt == "rt_sub2_fold") ||
        (tgt == "rt_mul2") ||
        (tgt == "rt_mul2_fold") ||
        (tgt == "rt_div2") ||
        (tgt == "rt_mod2") ||
        (tgt == "rt_cmp") ||
        (tgt == "rt_cmp_i") ||
        (tgt == "rt_equal_bool") ||
        (tgt == "rt_str_append2") ||
        (tgt == "rt_rem_slot") ||
        (tgt == "rt_f64_both") ||
        (tgt == "rt_arena_unwind_to_depth") ||
        (tgt == "rt_cstr_to_num") ||
        (tgt == "rt_ffi_free_buf")) {
        vec![7, 6]
    } else if ((tgt == "rt_fbip_map_put") ||
        (tgt == "rt_fbip_vec_set") ||
        (tgt == "rt_slice_chk") ||
        (tgt == "rt_str_range_to_str") ||
        (tgt == "rt_str_range_to_sym") ||
        (tgt == "rt_sha256_blocks_shani") ||
        (tgt == "rt_crc32c_hw")) {
        vec![7, 6, 2]
    } else if ((tgt == "rt_map_get_str_range") || (tgt == "rt_str_range_eq")) {
        vec![7, 6, 2, 1]
    } else {
        vec![7, 6, 2, 1, 8, 9]
    }
}

/// Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer or TC-pointer targets
/// (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
// local
fn xav_amir_check_ind_tgt(treg: i64, st: Vec<Val>, fn_name: String, idx: i64) -> String {
    let fpm = nth(10, st);
    if fpm.contains_key(al_wrap((treg + 16))) {
        concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer to thread-context pointer in ", xav_reg_name(treg))
    } else if fpm.contains_key(treg) {
        concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer to frame pointer in ", xav_reg_name(treg))
    } else {
        ""
    }
}

/// Intra-procedural argument provenance check for direct `rt_*` calls/jumps and indirect `call-r`/`jmp-r`.
/// Enforces TC, local-code-label, exact-label, and frame-pointer rules (with audited exceptions for
/// `rt_arena_unwind_to`, `rt_alloc_clo`, `rt_tail_guard`, `rt_call_clo`, and variadic staged arrays).
pub fn xav_amir_call_prov_err(op: i64, tgt: Val, st: Vec<Val>, fn_name: String, idx: i64) -> String {
    if ((op == 59) || (op == 60)) {
        if numberp(tgt) {
            xav_amir_check_ind_tgt(tgt, st, fn_name, idx)
        } else {
            ""
        }
    } else if ((!stringp(tgt)) || (!(al_truthy(&(xav_str_starts_with_p(tgt, "rt_")))))) {
        ""
    } else if al_truthy(&(xav_trap_label_p(tgt))) {
        ""
    } else if (tgt == "rt_arena_unwind_to") {
        concat(fn_name, "@", idx.to_string(), ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block")
    } else if (tgt == "rt_alloc_clo") {
        xav_amir_check_arg_regs(vec![7, 6, 2, 1], st, tgt, -1, 7, -1, fn_name, idx)
    } else if (tgt == "rt_tail_guard") {
        xav_amir_check_arg_regs(vec![7, 6, 2, 1, 8, 9, 10, 0, 11], st, tgt, -1, 11, -1, fn_name, idx)
    } else if (tgt == "rt_call_clo") {
        let we = xav_amir_staged_window_err(st, 6, 2, tgt, fn_name, idx);
        if (!(we == "")) {
            we
        } else {
            xav_amir_check_arg_regs(vec![7, 6, 2, 10], st, tgt, 2, -1, -1, fn_name, idx)
        }
    } else if al_truthy(&(xav_amir_rt_variadic_p(tgt))) {
        let we = xav_amir_staged_window_err(st, 7, 6, tgt, fn_name, idx);
        if (!(we == "")) {
            we
        } else {
            xav_amir_check_arg_regs(vec![7, 6], st, tgt, 6, -1, -1, fn_name, idx)
        }
    } else {
        xav_amir_check_arg_regs(xav_amir_rt_check_regs(tgt), st, tgt, -1, -1, -1, fn_name, idx)
    }
}

